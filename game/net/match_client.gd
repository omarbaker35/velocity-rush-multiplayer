class_name MatchClient
extends Node
## Client half of a networked match.
## * Lobby mirror for the UI (signals).
## * Local player: client-side prediction. Every tick the local input is simulated immediately and
##   sent (with redundancy) to the server; snapshots carry the server's state for us plus the last
##   input sequence it processed. If our prediction at that sequence diverged, we rewind to the
##   server state and replay the unacknowledged inputs (the visual is smoothed to hide the snap).
## * Remote players: rendered 100 ms in the past, interpolated between buffered snapshots.

signal lobby_changed(lobby: Dictionary)
signal rejected(reason: String)
signal connection_lost(reason: String)
signal race_loading(level_id: StringName)
signal countdown(seconds_left: int)
signal race_started
signal player_finished(peer: int, time_ms: int)
signal results_received(results: Dictionary)

const RECONCILE_EPSILON := 3.0

var my_id := 0
var lobby: Dictionary = {}
var roster: Array = []
var level: Level
var local_player: Player
var remote: Dictionary = {}       # peer -> Player
var racing := false
var in_match := false
var last_results: Dictionary = {}
var _pending_load: Dictionary = {}
var _seq := 0
var _history: Dictionary = {}     # seq -> {bits, pos}
var _sent: PackedByteArray = PackedByteArray()
var _buffers: Dictionary = {}     # peer -> Array of {tick, data}
var _server_tick := 0.0
var _last_snapshot_tick := -1
var _visual_offset := Vector2.ZERO
var _corrections := 0
var _queued_snapshot: Array = []
## Optional input source with get_bits(player) (bots / automated tests). Null = keyboard/gamepad.
var input_driver: Object = null

func _ready() -> void:
	process_physics_priority = -10

func wants_reconnect() -> bool:
	return not lobby.is_empty()

func is_host() -> bool:
	for p in lobby.get("players", []):
		if int(p.get("peer", 0)) == my_id:
			return bool(p.get("host", false))
	return false

func my_entry() -> Dictionary:
	for p in lobby.get("players", []):
		if int(p.get("peer", 0)) == my_id:
			return p
	return {}

func corrections() -> int:
	return _corrections

# ------------------------------------------------------------------ lobby requests (server validates)

func _can_send() -> bool:
	return Net.state == &"connected" and multiplayer.multiplayer_peer != null and not lobby.is_empty()

func set_character(id: StringName) -> void:
	if _can_send():
		Net.c_set_character.rpc_id(1, String(id))

func set_ready(ready: bool) -> void:
	if _can_send():
		Net.c_set_ready.rpc_id(1, ready)

func set_level(id: StringName) -> void:
	if _can_send() and is_host():
		Net.c_set_level.rpc_id(1, String(id))

func request_start() -> void:
	if _can_send() and is_host():
		Net.c_start.rpc_id(1)

# ------------------------------------------------------------------ server events

func on_welcome(your_id: int, p_lobby: Dictionary) -> void:
	my_id = your_id
	on_lobby(p_lobby)

func on_rejected(reason: String) -> void:
	lobby = {}
	rejected.emit(reason)

## The link dropped and Net is trying to reconnect: stop predicting/sending until the server
## re-sends race_load + race_start, so no inputs from the old sequence reach the server afterwards.
func on_link_interrupted() -> void:
	racing = false

func on_connection_lost(reason: String) -> void:
	lobby = {}
	racing = false
	in_match = false
	connection_lost.emit(reason)

func on_lobby(p_lobby: Dictionary) -> void:
	lobby = p_lobby
	lobby_changed.emit(lobby)
	Events.lobby_updated.emit(lobby)

func on_race_load(level_id: String, p_roster: Array, taken_rings: PackedInt32Array, taken_enemies: PackedInt32Array) -> void:
	roster = p_roster
	in_match = true
	racing = false
	_pending_load = {"rings": taken_rings, "enemies": taken_enemies}
	_seq = 0
	_history.clear()
	_buffers.clear()
	_sent.clear()
	_last_snapshot_tick = -1
	if level and is_instance_valid(level) and String(level.info.id) == level_id:
		_apply_taken()
		c_loaded()
		return
	race_loading.emit(StringName(level_id))
	Router.goto(&"game", {"mode": "online", "level": StringName(level_id)})

## Called by GameScreen once it has built the Level in client mode.
func attach_level(p_level: Level) -> void:
	level = p_level
	remote.clear()
	local_player = null
	for r in roster:
		var peer := int(r["peer"])
		var is_me := peer == my_id
		var p := level.spawn_player(Registry.character(StringName(str(r["character"]))), peer, str(r["name"]), is_me, int(r["slot"]))
		p.authority = false
		if is_me:
			local_player = p
		else:
			p.set_physics_process(false)
			p.remote_mode = true
			remote[peer] = p
	_apply_taken()
	c_loaded()

func _apply_taken() -> void:
	if level == null:
		return
	for id in _pending_load.get("rings", PackedInt32Array()):
		var r := level.ring_by_id(id)
		if r: r.hide_collected(false)
	for id in _pending_load.get("enemies", PackedInt32Array()):
		var e := level.enemy_by_id(id)
		if e: e.destroy(false)

func c_loaded() -> void:
	if Net.state == &"connected":
		Net.c_loaded.rpc_id(1)

func on_countdown(seconds_left: int) -> void:
	countdown.emit(seconds_left)
	Events.race_countdown.emit(seconds_left)

func on_race_start(server_tick: int) -> void:
	racing = true
	_server_tick = server_tick
	if level:
		level.start_race()
	race_started.emit()
	Events.race_started.emit()

func on_ring(ring_id: int, by_peer: int) -> void:
	if level == null:
		return
	var r := level.ring_by_id(ring_id)
	if r:
		r.hide_collected(by_peer == my_id and r.visible)
	var p := _player(by_peer)
	if p:
		Events.ring_collected.emit(by_peer, p.rings + (1 if p != local_player else 0))

func on_enemy(enemy_id: int, by_peer: int) -> void:
	if level == null:
		return
	var e := level.enemy_by_id(enemy_id)
	if e:
		e.destroy(true)

func on_finish(by_peer: int, time_ms: int) -> void:
	var p := _player(by_peer)
	if p:
		p.finish(time_ms)
	player_finished.emit(by_peer, time_ms)

func on_results(results: Dictionary) -> void:
	set_meta("demo_races", int(get_meta("demo_races", 0)) + 1)
	racing = false
	in_match = false
	last_results = results
	results_received.emit(results)

func _player(peer: int) -> Player:
	if local_player and local_player.player_id == peer:
		return local_player
	return remote.get(peer)

# ------------------------------------------------------------------ simulation

func _physics_process(_delta: float) -> void:
	if level == null or not is_instance_valid(level):
		level = null
		return
	if not _queued_snapshot.is_empty():
		var q := _queued_snapshot
		_queued_snapshot = []
		_apply_snapshot(q[0], q[1], q[2], q[3], q[4], q[5])
	level.world_time += Player.DT
	_server_tick += 1.0
	if racing:
		level.race_ticks += 1
	level.update_world()
	if local_player and is_instance_valid(local_player):
		_seq += 1
		var bits := 0
		if racing:
			bits = input_driver.get_bits(local_player) if input_driver else InputFrame.from_actions()
		local_player.simulate(bits)
		_history[_seq] = {"bits": bits, "pos": local_player.global_position}
		_history.erase(_seq - 240)
		_sent.append(bits)
		if _sent.size() > Protocol.INPUT_REDUNDANCY:
			_sent = _sent.slice(_sent.size() - Protocol.INPUT_REDUNDANCY)
		if racing and Net.state == &"connected":
			Net.c_input.rpc_id(1, _seq, _sent)
		_visual_offset = _visual_offset.lerp(Vector2.ZERO, 0.2)
		if local_player.visual:
			local_player.visual.position = _visual_offset
	_interpolate_remotes()

## RPCs arrive on idle frames; keep only the newest snapshot and apply it on the next physics tick
## so reconciliation replays run with the fixed simulation step.
func on_snapshot(tick: int, world_time: float, race_ticks: int, ack_seq: int, own_state: Array, remotes: Array) -> void:
	if _queued_snapshot.is_empty() or int(_queued_snapshot[0]) < tick:
		_queued_snapshot = [tick, world_time, race_ticks, ack_seq, own_state, remotes]

func _apply_snapshot(tick: int, world_time: float, race_ticks: int, ack_seq: int, own_state: Array, remotes: Array) -> void:
	if level == null or tick <= _last_snapshot_tick:
		return
	_last_snapshot_tick = tick
	# Keep our clocks close to the server's (estimated one-way latency ahead).
	var lead := Net.rtt_ms() / 2000.0
	var target_time := world_time + lead
	if absf(level.world_time - target_time) > 0.25:
		level.world_time = target_time
	else:
		level.world_time = lerpf(level.world_time, target_time, 0.1)
	if racing and absi(level.race_ticks - race_ticks) > 30:
		level.race_ticks = race_ticks
	if absf(_server_tick - tick) > 30.0:
		_server_tick = tick
	for data in remotes:
		var d := Protocol.decode_remote(data)
		var peer: int = d["id"]
		if peer == my_id:
			continue
		if not _buffers.has(peer):
			_buffers[peer] = []
		var buf: Array = _buffers[peer]
		buf.append({"tick": tick, "d": d})
		while buf.size() > 20:
			buf.pop_front()
	if local_player and own_state.size() >= 23:
		_reconcile(ack_seq, own_state)

func _reconcile(ack_seq: int, server_state: Array) -> void:
	for k in _history.keys():
		if k < ack_seq:
			_history.erase(k)
	var predicted: Dictionary = _history.get(ack_seq, {})
	var server_pos: Vector2 = server_state[0]
	var needs := predicted.is_empty() or (predicted["pos"] as Vector2).distance_to(server_pos) > RECONCILE_EPSILON
	# Race counters are always authoritative.
	if local_player.rings != int(server_state[17]):
		local_player.rings = int(server_state[17])
		local_player.rings_changed.emit(local_player.rings)
	local_player.enemies = int(server_state[18])
	local_player.health = int(server_state[19])
	if not needs:
		return
	_corrections += 1
	var before := local_player.global_position
	local_player.set_state(server_state)
	local_player.replaying = true
	var seqs := _history.keys()
	seqs.sort()
	for s in seqs:
		if s > ack_seq:
			local_player.simulate(_history[s]["bits"])
			_history[s]["pos"] = local_player.global_position
	local_player.replaying = false
	var delta_pos := before - local_player.global_position
	if delta_pos.length() < 120.0:
		_visual_offset += delta_pos
	else:
		_visual_offset = Vector2.ZERO

func _interpolate_remotes() -> void:
	var render_tick := _server_tick - Protocol.INTERP_DELAY_TICKS - Net.rtt_ms() / 1000.0 * 30.0
	for peer in remote:
		var p: Player = remote[peer]
		var buf: Array = _buffers.get(peer, [])
		if buf.is_empty() or not is_instance_valid(p):
			continue
		var a: Dictionary = buf[0]
		var b: Dictionary = buf[buf.size() - 1]
		for i in range(buf.size() - 1):
			if float(buf[i]["tick"]) <= render_tick and float(buf[i + 1]["tick"]) >= render_tick:
				a = buf[i]
				b = buf[i + 1]
				break
		var span := float(b["tick"] - a["tick"])
		var t := clampf((render_tick - float(a["tick"])) / span, 0.0, 1.0) if span > 0.0 else 1.0
		if render_tick > float(b["tick"]):
			t = 1.0
		var da: Dictionary = a["d"]
		var db: Dictionary = b["d"]
		p.global_position = (da["pos"] as Vector2).lerp(db["pos"], t)
		p.velocity = (da["vel"] as Vector2).lerp(db["vel"], t)
		p.facing = db["facing"]
		var flags: int = db["flags"]
		var was_finished := p.has_finished
		p._set_flags(flags)
		if was_finished:
			p.has_finished = true
		p.remote_on_floor = Player.flags_on_floor(flags)
		p.visible = not p.dead
		p.energy = db["energy"]
		if p.rings != int(db["rings"]):
			p.rings = int(db["rings"])
			p.rings_changed.emit(p.rings)

func detach_level() -> void:
	level = null
	local_player = null
	remote.clear()
