class_name MatchServer
extends Node
## Authoritative dedicated game server: one process hosts one room.
##
## Responsibilities: verify join tickets, run the lobby, simulate every player from validated input
## frames, own rings/enemies/finishes, compute placements and scores, report results to the backend
## with the server key, and keep disconnected players' slots for reconnection.
##
## Configuration (secrets ONLY via environment):
##   --port=7777 --public-host=1.2.3.4 --backend=http://api:8080 --server-id=gs-1 --min-players=1
##   env MATCH_TICKET_SECRET, SERVER_API_KEY
##
## LAN mode (`--lan --code=ABCD --owner=<client id> --parent-pid=N`): started by a player's own game
## window when they press HOST GAME. No backend and no signed tickets: joiners present the room code
## (see Protocol.make_lan_ticket). The room exists from startup, answers LAN discovery queries on
## Protocol.LAN_DISCOVERY_PORT, and the session ends (everyone is told, then the process exits) when
## the owner leaves, the owner's window process disappears, or the room stays empty.

const HEARTBEAT_SEC := 5.0
const OWNER_GRACE_SEC := 8.0 ## LAN: how long the room waits for a disconnected host to come back

var port := Protocol.DEFAULT_PORT
var public_host := "127.0.0.1"
var server_id := ""
var backend_url := ""
var ticket_secret := ""
var server_key := ""
var min_players := 1

var state: int = Protocol.State.IDLE
var room: Dictionary = {}          # {id, code, level, max, private}
var level_id: StringName = &"shores_1"
var slots: Dictionary = {}         # user_id -> PlayerSlot
var peer_to_user: Dictionary = {}  # peer_id -> user_id
var host_user := ""
var level: Level
var tick := 0
var _state_timer := 0.0
var _countdown_left := 0
var _first_finish_tick := -1
var _race_started_unix := 0
var _empty_time := 0.0
var _hb_timer := 0.0
var _hb_busy := false
var _match_id := ""
var lan := false
var owner_user := ""
var parent_pid := 0
var _parent_check := 0.0
var _discovery: PacketPeerUDP
var _ending := false

class PlayerSlot:
	var user_id := ""
	var name := ""
	var peer := 0                 # transport (ENet) peer id: changes on every reconnect
	## Stable identity for the whole match (the first peer id). Everything clients compare against
	## their own id (lobby entries, roster, snapshots, results) uses this, never the transport id.
	var sim_id := 0
	var character: StringName = &"bolt"
	var ready := false
	var connected := true
	var loaded := false
	var disconnected_at := 0.0
	var player: Player
	var inputs: Dictionary = {}   # seq -> bits
	var next_seq := 1             # next input sequence to simulate
	var last_bits := 0
	var acked := 0
	var input_budget := 0.0       # rate limiting (anti speed-hack)
	var resync := true            # adopt the client's next sequence number (join / reconnect)

	func get_bits(_p: Player) -> int:
		var bits := last_bits
		if inputs.has(next_seq):
			bits = inputs[next_seq]
			inputs.erase(next_seq)
			acked = next_seq
			next_seq += 1
		last_bits = bits
		return bits

func _ready() -> void:
	name = "MatchServer"
	port = int(GameConfig.get_arg("port", Protocol.DEFAULT_PORT))
	public_host = str(GameConfig.get_arg("public-host", OS.get_environment("PUBLIC_HOST") if OS.get_environment("PUBLIC_HOST") != "" else "127.0.0.1"))
	server_id = str(GameConfig.get_arg("server-id", OS.get_environment("SERVER_ID")))
	if server_id.is_empty():
		server_id = "gs-%s-%d" % [OS.get_environment("HOSTNAME") if OS.get_environment("HOSTNAME") != "" else "local", port]
	backend_url = GameConfig.backend_url
	min_players = int(GameConfig.get_arg("min-players", OS.get_environment("MIN_PLAYERS") if OS.get_environment("MIN_PLAYERS") != "" else "1"))
	ticket_secret = OS.get_environment("MATCH_TICKET_SECRET")
	server_key = OS.get_environment("SERVER_API_KEY")
	lan = GameConfig.has_flag("lan")
	if lan:
		_setup_lan()
	elif ticket_secret.length() < 16:
		_log("fatal", "MATCH_TICKET_SECRET missing or too short; refusing to start")
		get_tree().quit(2)
		return
	Engine.max_fps = Protocol.TICK_RATE
	Net.server = self
	var err := Net.host(port, Protocol.MAX_PLAYERS + 2)
	if err != OK:
		_log("fatal", "cannot bind UDP port %d: %s" % [port, error_string(err)])
		get_tree().quit(3)
		return
	_log("info", "match server %s listening on udp/%d (public %s), backend %s" % [server_id, port, public_host, backend_url])
	if lan:
		_open_discovery()
	_heartbeat()

# ------------------------------------------------------------------ LAN rooms

func _setup_lan() -> void:
	backend_url = ""  # LAN races are unranked: never heartbeat or report results
	server_key = ""
	ticket_secret = ""
	var code := str(GameConfig.get_arg("code", Protocol.random_code())).to_upper()
	owner_user = "lan-" + str(GameConfig.get_arg("owner", ""))
	parent_pid = int(GameConfig.get_arg("parent-pid", "0"))
	var lid := StringName(str(GameConfig.get_arg("level", "shores_1")))
	level_id = lid if Registry.has_level(lid) else &"shores_1"
	room = {"id": "lan-" + code, "code": code, "max": Protocol.LAN_ROOM_MAX, "private": true}
	state = Protocol.State.LOBBY
	server_id = "lan-%s-%d" % [code, port]

func _open_discovery() -> void:
	_discovery = PacketPeerUDP.new()
	var err := _discovery.bind(Protocol.LAN_DISCOVERY_PORT)
	if err != OK:
		# Another room on this machine already answers discovery; joining by address still works.
		_log("warn", "LAN discovery unavailable (udp/%d busy)" % Protocol.LAN_DISCOVERY_PORT)
		_discovery = null

func _poll_discovery() -> void:
	while _discovery and _discovery.get_available_packet_count() > 0:
		var pkt := _discovery.get_packet().get_string_from_utf8()
		if pkt != "VELOCITY_RUSH_DISCOVER":
			continue
		var host_name := "Room"
		if slots.has(owner_user):
			host_name = (slots[owner_user] as PlayerSlot).name
		var info := {"game": "velocity-rush", "protocol": Protocol.VERSION, "code": room.get("code", ""),
			"port": port, "host": host_name, "players": _connected_count(), "max": room.get("max", 4),
			"state": Protocol.state_name(state), "level": String(level_id)}
		_discovery.set_dest_address(_discovery.get_packet_ip(), _discovery.get_packet_port())
		_discovery.put_packet(JSON.stringify(info).to_utf8_buffer())

func _lan_tick(delta: float) -> void:
	_poll_discovery()
	_parent_check += delta
	if _parent_check >= 1.0:
		_parent_check = 0.0
		if parent_pid > 0 and not _parent_alive():
			_end_lan_session("The host's game window closed.")
		# Owner's link gone for good (crash, network drop, Windows where the PID probe is skipped).
		if slots.has(owner_user):
			var o: PlayerSlot = slots[owner_user]
			if not o.connected and Time.get_unix_time_from_system() - o.disconnected_at > OWNER_GRACE_SEC:
				_end_lan_session("Lost connection to the host.")

## OS.is_process_running() only sees our own children, and the owner is our parent, so ask the OS.
## Unix: `kill -0` (signal 0 = existence check). Elsewhere we rely on the owner's link (above).
func _parent_alive() -> bool:
	if OS.get_name() == "Windows":
		return true
	return OS.execute("kill", ["-0", str(parent_pid)]) == 0

## Tells every connected player why the room is going away, then exits this process.
func _end_lan_session(reason: String) -> void:
	if _ending:
		return
	_ending = true
	_log("info", "LAN session ended", {"reason": reason})
	if Net.multiplayer.multiplayer_peer:
		Net.s_session_ended.rpc(reason)
	await get_tree().create_timer(0.5).timeout
	get_tree().quit(0)

func _log(level_name: String, msg: String, extra: Dictionary = {}) -> void:
	var rec := {"ts": Time.get_datetime_string_from_system(true), "level": level_name, "msg": msg, "server": server_id}
	rec.merge(extra)
	print(JSON.stringify(rec))

# ------------------------------------------------------------------ lifecycle / ticking

func _physics_process(delta: float) -> void:
	if lan:
		_lan_tick(delta)
	_hb_timer += delta
	if _hb_timer >= HEARTBEAT_SEC:
		_hb_timer = 0.0
		_heartbeat()
	_expire_disconnected()
	match state:
		Protocol.State.IDLE:
			pass
		Protocol.State.LOBBY:
			_empty_time = _empty_time + delta if _connected_count() == 0 else 0.0
			if _empty_time > Protocol.IDLE_ROOM_TIMEOUT_SEC:
				if lan:
					_end_lan_session("room empty")
				else:
					_reset_to_idle("room empty")
		Protocol.State.LOADING:
			_state_timer += delta
			var all_loaded := _active_slots().all(func(s: PlayerSlot) -> bool: return s.loaded or not s.connected)
			if all_loaded or _state_timer > Protocol.LOAD_TIMEOUT_SEC:
				_begin_countdown()
		Protocol.State.COUNTDOWN:
			_state_timer += delta
			level.step()
			if _state_timer >= 1.0:
				_state_timer -= 1.0
				_countdown_left -= 1
				if _countdown_left > 0:
					Net.s_countdown.rpc(_countdown_left)
				else:
					_start_race()
		Protocol.State.RACING:
			_tick_race()
		Protocol.State.RESULTS:
			_state_timer += delta
			if _state_timer >= Protocol.RESULTS_SEC:
				_return_to_lobby()

func _tick_race() -> void:
	tick += 1
	for s in _active_slots():
		# Catch up if the client is ahead (bounded), so latency stays low without enabling speed hacks.
		if s.inputs.size() > 4 and s.player:
			s.player.simulate(s.get_bits(s.player))
		s.input_budget = minf(s.input_budget + 1.0, 6.0)
	level.step()
	if tick % Protocol.SNAPSHOT_EVERY == 0:
		_broadcast_snapshot()
	var everyone := level.everyone_done()
	var timeout := _first_finish_tick >= 0 and (tick - _first_finish_tick) > int(Protocol.FINISH_GRACE_SEC * Protocol.TICK_RATE)
	var hard_limit := level.race_time_ms() > int(level.info.time_limit_sec * 1000.0)
	var nobody_connected := _connected_count() == 0
	if everyone or timeout or hard_limit or nobody_connected:
		_end_race()

func _broadcast_snapshot() -> void:
	var remotes: Array = []
	for s in _active_slots():
		if s.player:
			remotes.append(Protocol.encode_remote(s.player))
	for s in _active_slots():
		if s.connected and s.player and s.peer > 0:
			Net.s_snapshot.rpc_id(s.peer, tick, level.world_time, level.race_ticks, s.acked, s.player.get_state(), remotes)

# ------------------------------------------------------------------ connection handling

func on_peer_connected(peer_id: int) -> void:
	_log("info", "peer connected", {"peer": peer_id})
	# Connections that never authenticate would otherwise hold an ENet slot forever and could
	# lock real players out; drop them after a short handshake deadline.
	get_tree().create_timer(Protocol.HELLO_TIMEOUT_SEC).timeout.connect(func() -> void:
		if not peer_to_user.has(peer_id) and Net.multiplayer.multiplayer_peer \
				and peer_id in Net.multiplayer.get_peers():
			_log("warn", "peer dropped: no valid hello", {"peer": peer_id})
			Net.multiplayer.multiplayer_peer.disconnect_peer(peer_id))

func on_peer_disconnected(peer_id: int) -> void:
	var uid: String = peer_to_user.get(peer_id, "")
	peer_to_user.erase(peer_id)
	if uid.is_empty() or not slots.has(uid):
		return
	var s: PlayerSlot = slots[uid]
	if s.peer != peer_id:
		return
	if lan and uid == owner_user and state == Protocol.State.LOBBY:
		# Keep the host's slot briefly: a short drop reconnects; otherwise _lan_tick ends the session.
		s.connected = false
		s.peer = 0
		s.disconnected_at = Time.get_unix_time_from_system()
		_send_lobby()
		return
	if state == Protocol.State.LOBBY or state == Protocol.State.IDLE:
		slots.erase(uid)
		_log("info", "player left lobby", {"user": uid})
		_fix_host()
		_send_lobby()
	else:
		s.connected = false
		s.peer = 0
		s.disconnected_at = Time.get_unix_time_from_system()
		_log("info", "player disconnected mid-match; holding slot", {"user": uid})
		_send_lobby()

func _expire_disconnected() -> void:
	var now := Time.get_unix_time_from_system()
	for uid in slots.keys():
		var s: PlayerSlot = slots[uid]
		if not s.connected and now - s.disconnected_at > Protocol.RECONNECT_GRACE_SEC:
			if state == Protocol.State.RACING or state == Protocol.State.COUNTDOWN:
				if s.player:
					s.player.input_enabled = false
			elif state != Protocol.State.RESULTS:
				slots.erase(uid)
				_fix_host()
				_send_lobby()

func on_hello(peer_id: int, ticket: String, version: int, character: String) -> void:
	if version != Protocol.VERSION:
		_reject(peer_id, "Game version mismatch. Both players need the same Velocity Rush version.")
		return
	var claims: Dictionary
	if lan:
		claims = Protocol.parse_lan_ticket(ticket)
		if claims.is_empty():
			_reject(peer_id, "Invalid join request.")
			return
		if claims["code"] != str(room.get("code", "")):
			_reject(peer_id, "Wrong room code.")
			return
	else:
		claims = Protocol.verify_ticket(ticket, ticket_secret, int(Time.get_unix_time_from_system()))
	if claims.is_empty():
		_reject(peer_id, "Invalid or expired match ticket.")
		return
	var uid := str(claims["user"])
	if lan:
		pass # the LAN room exists from startup
	elif state == Protocol.State.IDLE:
		_adopt_room(claims)
	elif str(claims["room"]) != str(room.get("id", "")):
		_reject(peer_id, "This ticket is for a different room.")
		return
	var char_id := StringName(character)
	if not Registry.has_character(char_id):
		char_id = &"bolt"
	if slots.has(uid):
		# Reconnection (or duplicate login): rebind the slot to the new peer.
		var s: PlayerSlot = slots[uid]
		if s.connected and s.peer != peer_id and s.peer > 0:
			peer_to_user.erase(s.peer)
			Net.multiplayer.multiplayer_peer.disconnect_peer(s.peer)
		s.peer = peer_id
		s.connected = true
		peer_to_user[peer_id] = uid
		_log("info", "player reconnected", {"user": uid})
		Net.s_welcome.rpc_id(peer_id, s.sim_id, _lobby_dict())
		s.resync = true
		s.inputs.clear()
		if state >= Protocol.State.LOADING and state <= Protocol.State.RACING:
			Net.s_race_load.rpc_id(peer_id, String(level_id), _roster(), _taken(level.rings), _taken(level.enemies))
			if state == Protocol.State.RACING:
				Net.s_race_start.rpc_id(peer_id, tick)
		_send_lobby()
		return
	if state != Protocol.State.LOBBY:
		_reject(peer_id, "A race is already in progress in this room.")
		return
	if slots.size() >= int(room.get("max", Protocol.MAX_PLAYERS)):
		_reject(peer_id, "Room is full.")
		return
	var slot := PlayerSlot.new()
	slot.user_id = uid
	slot.name = str(claims["name"]).substr(0, 24)
	slot.peer = peer_id
	slot.sim_id = peer_id
	slot.character = char_id
	slots[uid] = slot
	peer_to_user[peer_id] = uid
	_fix_host()
	_log("info", "player joined", {"user": uid, "peer": peer_id})
	Net.s_welcome.rpc_id(peer_id, slot.sim_id, _lobby_dict())
	_send_lobby()

func _reject(peer_id: int, reason: String) -> void:
	_log("warn", "rejected peer", {"peer": peer_id, "reason": reason})
	Net.s_reject.rpc_id(peer_id, reason)
	get_tree().create_timer(0.3).timeout.connect(func() -> void:
		if Net.multiplayer.multiplayer_peer:
			Net.multiplayer.multiplayer_peer.disconnect_peer(peer_id))

func _adopt_room(claims: Dictionary) -> void:
	room = {"id": str(claims["room"]), "code": str(claims.get("code", "")), "max": clampi(int(claims.get("max", 4)), 1, Protocol.MAX_PLAYERS), "private": bool(claims.get("private", false))}
	var lid := StringName(str(claims["level"]))
	level_id = lid if Registry.has_level(lid) else &"shores_1"
	state = Protocol.State.LOBBY
	_empty_time = 0.0
	_log("info", "room adopted", {"room": room["id"], "level": String(level_id)})
	_heartbeat()

func _slot_for_peer(peer_id: int) -> PlayerSlot:
	var uid: String = peer_to_user.get(peer_id, "")
	return slots.get(uid) if not uid.is_empty() else null

func on_set_character(peer_id: int, character: String) -> void:
	var s := _slot_for_peer(peer_id)
	if s == null or state != Protocol.State.LOBBY or not Registry.has_character(StringName(character)):
		return
	s.character = StringName(character)
	s.ready = false
	_send_lobby()

func on_set_ready(peer_id: int, ready: bool) -> void:
	var s := _slot_for_peer(peer_id)
	if s == null or state != Protocol.State.LOBBY:
		return
	s.ready = ready
	_send_lobby()

func on_set_level(peer_id: int, level_name: String) -> void:
	var s := _slot_for_peer(peer_id)
	if s == null or s.user_id != host_user or state != Protocol.State.LOBBY or not Registry.has_level(StringName(level_name)):
		return
	level_id = StringName(level_name)
	for slot: PlayerSlot in slots.values():
		slot.ready = false
	_send_lobby()

func on_start_request(peer_id: int) -> void:
	var s := _slot_for_peer(peer_id)
	if s == null or s.user_id != host_user or state != Protocol.State.LOBBY:
		return
	var active := _active_slots()
	if active.size() < min_players:
		return
	if not active.all(func(x: PlayerSlot) -> bool: return x.ready or x.user_id == host_user):
		return
	_load_race()

func on_loaded(peer_id: int) -> void:
	var s := _slot_for_peer(peer_id)
	if s:
		s.loaded = true

func on_input(peer_id: int, last_seq: int, frames: PackedByteArray) -> void:
	var s := _slot_for_peer(peer_id)
	if s == null or s.player == null or frames.size() == 0 or frames.size() > Protocol.INPUT_REDUNDANCY:
		return
	if s.resync:
		s.resync = false
		s.next_seq = maxi(1, last_seq - frames.size() + 1)
		s.inputs.clear()
	if last_seq < s.next_seq or last_seq > s.next_seq + 120:
		if last_seq > s.next_seq + 120 or last_seq < s.next_seq - 120:
			# The client's sequence jumped far ahead or restarted from 1 (reconnect / race reload):
			# adopt it, otherwise every new input would be discarded as "old" until it caught up.
			s.next_seq = maxi(1, last_seq - frames.size() + 1)
			s.inputs.clear()
		else:
			return
	# Rate limit: at most ~1 new frame per tick on average (+ small burst budget).
	var decoded := Protocol.decode_inputs(frames)
	for i in decoded.size():
		var seq := last_seq - (decoded.size() - 1 - i)
		if seq < s.next_seq or s.inputs.has(seq):
			continue
		if s.input_budget <= 0.0 and state == Protocol.State.RACING:
			break
		s.inputs[seq] = decoded[i]
		s.input_budget -= 1.0
	while s.inputs.size() > Protocol.MAX_INPUT_QUEUE:
		var oldest: int = s.inputs.keys().min()
		s.inputs.erase(oldest)
		s.next_seq = maxi(s.next_seq, oldest + 1)

func on_leave(peer_id: int) -> void:
	var uid: String = peer_to_user.get(peer_id, "")
	if uid.is_empty():
		return
	_log("info", "player left (requested)", {"user": uid, "state": Protocol.state_name(state)})
	if state == Protocol.State.LOBBY:
		slots.erase(uid)
	elif slots.has(uid):
		var s: PlayerSlot = slots[uid]
		s.connected = false
		s.peer = 0
		s.disconnected_at = Time.get_unix_time_from_system() - Protocol.RECONNECT_GRACE_SEC # no grace when leaving on purpose
		if s.player:
			s.player.input_enabled = false
	peer_to_user.erase(peer_id)
	if lan and uid == owner_user:
		_end_lan_session("The host closed the room.")
		return
	_fix_host()
	_send_lobby()

# ------------------------------------------------------------------ match flow

func _load_race() -> void:
	state = Protocol.State.LOADING
	_state_timer = 0.0
	_first_finish_tick = -1
	tick = 0
	_match_id = ""
	if level:
		level.queue_free()
	level = Level.new()
	level.setup(Registry.level(level_id), &"server")
	add_child(level)
	var slot_idx := 0
	for s: PlayerSlot in _active_slots():
		s.loaded = false
		s.inputs.clear()
		s.next_seq = 1
		s.resync = true
		s.acked = 0
		s.last_bits = 0
		s.player = level.spawn_player(Registry.character(s.character), s.sim_id, s.name, false, slot_idx, s)
		s.player.set_meta("user_id", s.user_id)
		s.player.set_meta("slot", slot_idx)
		slot_idx += 1
	level.ring_taken.connect(func(id: int, p: Player) -> void: Net.s_ring.rpc(id, p.player_id))
	level.enemy_taken.connect(func(id: int, p: Player) -> void: Net.s_enemy.rpc(id, p.player_id))
	level.player_finished.connect(_on_player_finished)
	level.set_physics_process(false) # stepped explicitly by the server state machine
	_log("info", "race loading", {"level": String(level_id), "players": slot_idx})
	Net.s_race_load.rpc(String(level_id), _roster(), PackedInt32Array(), PackedInt32Array())
	_send_lobby()

func _roster() -> Array:
	var out: Array = []
	for s: PlayerSlot in _active_slots():
		if s.player:
			out.append({"peer": s.player.player_id, "user": s.user_id, "name": s.name, "character": String(s.character), "slot": int(s.player.get_meta("slot"))})
	return out

func _taken(list: Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	for e in list:
		if (e is Ring and e.collected) or (e is Enemy and e.destroyed):
			out.append(e.entity_id)
	return out

func _begin_countdown() -> void:
	state = Protocol.State.COUNTDOWN
	_state_timer = 0.0
	_countdown_left = Protocol.COUNTDOWN_SEC
	Net.s_countdown.rpc(_countdown_left)
	_send_lobby()

func _start_race() -> void:
	state = Protocol.State.RACING
	_race_started_unix = int(Time.get_unix_time_from_system())
	level.start_race()
	for s: PlayerSlot in _active_slots():
		if not s.connected and s.player:
			s.player.input_enabled = false
	Net.s_race_start.rpc(tick)
	_log("info", "race started")
	_send_lobby()

func _on_player_finished(p: Player) -> void:
	if _first_finish_tick < 0:
		_first_finish_tick = tick
	Net.s_finish.rpc(p.player_id, p.finish_time_ms)

func _end_race() -> void:
	state = Protocol.State.RESULTS
	_state_timer = 0.0
	var standings := level.standings()
	var n := standings.size()
	var rows: Array = []
	for i in n:
		var p := standings[i]
		var placement := i + 1
		var finished := p.has_finished
		var time_ms := p.finish_time_ms if finished else level.race_time_ms()
		var score := Scoring.compute(p.rings, p.enemies, time_ms, level.info.par_time_sec, placement if finished else 0, n) if finished else p.rings * Scoring.RING_POINTS + p.enemies * Scoring.ENEMY_POINTS
		rows.append({"userId": str(p.get_meta("user_id")), "peer": p.player_id, "name": p.display_name,
			"characterId": String(p.stats.id), "placement": placement, "finished": finished,
			"timeMs": time_ms, "rings": p.rings, "enemies": p.enemies, "score": score})
	var results := {"roomId": str(room.get("id", "")), "levelId": String(level_id), "players": rows,
		"startedAt": _race_started_unix, "durationMs": level.race_time_ms(), "rewards": {}}
	_log("info", "race finished", {"players": n})
	var rewards := await _report_results(results)
	results["rewards"] = rewards
	results["verified"] = not rewards.is_empty()
	Net.s_results.rpc(results)
	_send_lobby()

## Posts authoritative results to the backend. Returns per-user rewards ({} on failure).
func _report_results(results: Dictionary) -> Dictionary:
	if backend_url.is_empty() or server_key.is_empty() or str(room.get("id", "")).is_empty():
		return {}
	var body := results.duplicate(true)
	body["serverId"] = server_id
	for attempt in 3:
		var res := await _backend_post("/internal/v1/matches/%s/result" % room["id"], body)
		if res.get("ok", false):
			var data: Dictionary = res.get("data", {})
			_match_id = str(data.get("matchId", ""))
			return data.get("rewards", {}) if data.get("rewards") is Dictionary else {}
		await get_tree().create_timer(1.0 + attempt).timeout
	_log("error", "failed to report results to backend after retries")
	return {}

func _return_to_lobby() -> void:
	state = Protocol.State.LOBBY
	if level:
		level.queue_free()
		level = null
	for uid in slots.keys():
		var s: PlayerSlot = slots[uid]
		s.player = null
		s.ready = false
		if not s.connected:
			slots.erase(uid)
	_fix_host()
	_send_lobby()

func _reset_to_idle(reason: String) -> void:
	_log("info", "resetting to idle", {"reason": reason})
	for peer_id in peer_to_user.keys():
		Net.multiplayer.multiplayer_peer.disconnect_peer(peer_id)
	slots.clear()
	peer_to_user.clear()
	room = {}
	host_user = ""
	state = Protocol.State.IDLE
	if level:
		level.queue_free()
		level = null
	_heartbeat()

# ------------------------------------------------------------------ lobby state

func _active_slots() -> Array[PlayerSlot]:
	var out: Array[PlayerSlot] = []
	for s: PlayerSlot in slots.values():
		out.append(s)
	return out

func _connected_count() -> int:
	return slots.values().filter(func(s: PlayerSlot) -> bool: return s.connected).size()

func _fix_host() -> void:
	if lan and slots.has(owner_user) and slots[owner_user].connected:
		host_user = owner_user # the window that runs the room is always its host
		return
	if slots.has(host_user) and slots[host_user].connected:
		return
	host_user = ""
	for s: PlayerSlot in slots.values():
		if s.connected:
			host_user = s.user_id
			return

func _lobby_dict() -> Dictionary:
	var players: Array = []
	for s: PlayerSlot in slots.values():
		var ping := 0
		if s.connected and s.peer > 0 and Net.peer:
			var pp := Net.peer.get_peer(s.peer)
			if pp:
				ping = int(pp.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))
		players.append({"peer": s.sim_id, "user": s.user_id, "name": s.name, "character": String(s.character),
			"ready": s.ready, "host": s.user_id == host_user, "connected": s.connected, "ping": ping})
	return {"room": room.get("id", ""), "code": room.get("code", ""), "private": room.get("private", false),
		"max": room.get("max", Protocol.MAX_PLAYERS), "level": String(level_id), "state": Protocol.state_name(state),
		"players": players, "minPlayers": min_players}

func _send_lobby() -> void:
	if Net.multiplayer.multiplayer_peer == null:
		return
	var d := _lobby_dict()
	for s: PlayerSlot in slots.values():
		if s.connected and s.peer > 0:
			Net.s_lobby.rpc_id(s.peer, d)

# ------------------------------------------------------------------ backend

func _heartbeat() -> void:
	if backend_url.is_empty() or server_key.is_empty() or _hb_busy:
		return
	_hb_busy = true
	var body := {"serverId": server_id, "host": public_host, "port": port, "state": Protocol.state_name(state),
		"roomId": room.get("id", null), "players": _connected_count(), "maxPlayers": Protocol.MAX_PLAYERS,
		"version": GameConfig.version, "protocol": Protocol.VERSION}
	var res := await _backend_post("/internal/v1/servers/heartbeat", body)
	_hb_busy = false
	if not res.get("ok", false):
		return
	var data: Dictionary = res.get("data", {})
	# The backend may tell an idle server which room it has been allocated (tickets also carry it).
	if state == Protocol.State.IDLE and data.get("assignment") is Dictionary:
		var a: Dictionary = data["assignment"]
		_adopt_room({"room": a.get("roomId", ""), "code": a.get("code", ""), "level": a.get("levelId", "shores_1"),
			"max": a.get("maxPlayers", 4), "private": a.get("isPrivate", false), "user": "", "name": "", "exp": 0})
	elif state != Protocol.State.IDLE and data.get("roomClosed", false):
		_reset_to_idle("backend closed room")

func _backend_post(path: String, body: Dictionary) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = 5.0
	add_child(http)
	var headers := PackedStringArray(["Content-Type: application/json", "X-Server-Key: %s" % server_key])
	var err := http.request(backend_url + path, headers, HTTPClient.METHOD_POST, JSON.stringify(body))
	if err != OK:
		http.queue_free()
		return {"ok": false}
	var r: Array = await http.request_completed
	http.queue_free()
	var ok: bool = r[0] == HTTPRequest.RESULT_SUCCESS and r[1] >= 200 and r[1] < 300
	var parsed: Variant = JsonUtil.parse((r[3] as PackedByteArray).get_string_from_utf8())
	if not ok:
		_log("warn", "backend request failed", {"path": path, "status": r[1], "result": r[0]})
	return {"ok": ok, "data": parsed if parsed is Dictionary else {}}
