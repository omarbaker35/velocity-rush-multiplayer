extends Node
## ENet transport + RPC surface shared by the dedicated server and clients.
## The node lives at /root/Net on both sides so RPC paths match. Server-side logic lives in
## MatchServer (`server`), client-side state in MatchClient (`client`); this file only routes.
## All client→server RPCs are typed (Godot rejects mismatched types before dispatch) and are
## re-validated by MatchServer. Server relay is disabled so clients cannot message each other.

signal state_changed(state: StringName)

const RECONNECT_DELAYS := [1.0, 2.0, 3.0, 5.0, 5.0, 5.0]

var server: Node            ## MatchServer (dedicated server only)
var client: MatchClient     ## active client session
var state: StringName = &"offline" ## offline | connecting | connected | reconnecting
var peer: ENetMultiplayerPeer
var _endpoint := {}
var _attempt := 0
var _leaving := false
## Random id of this game window for LAN rooms (each window is its own player, even on one machine).
var client_id := ""
## PID of the LAN room server this window started with HOST GAME (0 = none).
var local_server_pid := 0
var _boot_retries := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var crypto := Crypto.new()
	client_id = crypto.generate_random_bytes(12).hex_encode()
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	multiplayer.peer_connected.connect(func(id: int) -> void: if server: server.on_peer_connected(id))
	multiplayer.peer_disconnected.connect(func(id: int) -> void: if server: server.on_peer_disconnected(id))

func _set_state(s: StringName) -> void:
	state = s
	state_changed.emit(s)
	Events.net_state_changed.emit(s)

func _configure_multiplayer() -> void:
	var sm := multiplayer as SceneMultiplayer
	if sm:
		sm.server_relay = false
		sm.max_sync_packet_size = 4096

# ------------------------------------------------------------------ server

func host(port: int, max_clients: int) -> Error:
	peer = ENetMultiplayerPeer.new()
	var err := peer.create_server(port, max_clients, 2)
	if err != OK:
		return err
	peer.host.compress(ENetConnection.COMPRESS_RANGE_CODER)
	multiplayer.multiplayer_peer = peer
	_configure_multiplayer()
	_set_state(&"connected")
	return OK

# ------------------------------------------------------------------ client

## Connects to a game server allocated by the backend. `ticket` is the signed join ticket.
func join(host_addr: String, port: int, ticket: String, character: StringName) -> void:
	leave_silently()
	_leaving = false
	_endpoint = {"host": host_addr, "port": port, "ticket": ticket, "character": character}
	if client == null:
		client = MatchClient.new()
		add_child(client)
	_attempt = 0
	_connect()

# ------------------------------------------------------------------ LAN rooms (no backend)

## Arguments that start another copy of this game: exported builds just need the flags, a run from
## source (`godot --path game`) must also point the engine at the project folder.
static func self_launch_args(engine_args: PackedStringArray, user_args: PackedStringArray) -> PackedStringArray:
	var args := PackedStringArray()
	if not OS.has_feature("template"):
		args.append_array(["--path", ProjectSettings.globalize_path("res://")])
	args.append_array(engine_args)
	args.append("--")
	args.append_array(user_args)
	return args

## HOST GAME: starts a headless authoritative room server as a child process of this window, then
## joins it over localhost like any other player. Returns the room code, or "" on failure.
func host_lan(port: int, level: StringName, character: StringName, player_name: String, code_hint := "") -> String:
	stop_local_server()
	var code := code_hint.to_upper() if code_hint.length() >= 4 else Protocol.random_code()
	var args := self_launch_args(["--headless"], ["--server", "--lan", "--port=%d" % port, "--code=" + code,
		"--owner=" + client_id, "--parent-pid=%d" % OS.get_process_id(), "--level=" + String(level), "--min-players=1"])
	var pid := OS.create_process(OS.get_executable_path(), args)
	if pid <= 0:
		_fail("Couldn't start the room server.")
		return ""
	local_server_pid = pid
	# The child needs a moment to boot and bind its port: retry the connection instead of guessing.
	await get_tree().create_timer(0.4).timeout
	if not OS.is_process_running(pid):
		local_server_pid = 0
		_fail("The room server stopped immediately — is UDP port %d already used by another room?" % port)
		return ""
	join_lan("127.0.0.1", port, code, character, player_name, 15)
	return code

## JOIN GAME: connects to a LAN room by address + room code.
func join_lan(host_addr: String, port: int, code: String, character: StringName, player_name: String, boot_retries := 0) -> void:
	join(host_addr, port, Protocol.make_lan_ticket(client_id, player_name, code.strip_edges().to_upper()), character)
	_boot_retries = boot_retries

func lan_port() -> int:
	return int(_endpoint.get("port", Protocol.DEFAULT_PORT))

func is_lan_host() -> bool:
	return local_server_pid > 0 and OS.is_process_running(local_server_pid)

## Stops this window's room server. Normally the server ends itself (it notices the owner leaving or
## this process exiting) after telling the other players; this is the fallback.
func stop_local_server() -> void:
	if local_server_pid > 0 and OS.is_process_running(local_server_pid):
		OS.kill(local_server_pid)
	local_server_pid = 0

## Sends one LAN discovery query (broadcast + this machine) and collects answers for `wait_sec`.
func discover_lan_rooms(wait_sec := 1.0) -> Array:
	var udp := PacketPeerUDP.new()
	udp.set_broadcast_enabled(true)
	if udp.bind(0) != OK:
		return []
	var q := "VELOCITY_RUSH_DISCOVER".to_utf8_buffer()
	for addr in ["255.255.255.255", "127.0.0.1"]:
		udp.set_dest_address(addr, Protocol.LAN_DISCOVERY_PORT)
		udp.put_packet(q)
	var found := {}
	var until := Time.get_ticks_msec() + int(wait_sec * 1000.0)
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		while udp.get_available_packet_count() > 0:
			var data: Variant = JsonUtil.parse(udp.get_packet().get_string_from_utf8())
			var ip := udp.get_packet_ip()
			if data is Dictionary and data.get("game") == "velocity-rush" and int(data.get("protocol", 0)) == Protocol.VERSION:
				var room: Dictionary = data
				# The same room answers on loopback and on the LAN address; keep the LAN one if seen.
				var key := "%s:%d" % [room.get("code", ""), int(room.get("port", 0))]
				if not found.has(key) or ip != "127.0.0.1":
					room["address"] = ip
					found[key] = room
	udp.close()
	return found.values()

## This machine's IPv4 LAN addresses, shown to the host so the other player knows where to connect.
static func lan_addresses() -> PackedStringArray:
	var out := PackedStringArray()
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254."):
			out.append(a)
	return out

func _connect() -> void:
	peer = ENetMultiplayerPeer.new()
	var err := peer.create_client(_endpoint["host"], int(_endpoint["port"]), 2)
	if err != OK:
		_fail("Could not open a network connection (%s)." % error_string(err))
		return
	peer.host.compress(ENetConnection.COMPRESS_RANGE_CODER)
	peer.get_peer(1).set_timeout(0, 4000, 8000)
	multiplayer.multiplayer_peer = peer
	_configure_multiplayer()
	_set_state(&"connecting" if state != &"reconnecting" else &"reconnecting")

func _on_connected() -> void:
	_attempt = 0
	_boot_retries = 0
	_set_state(&"connected")
	c_hello.rpc_id(1, String(_endpoint["ticket"]), Protocol.VERSION, String(_endpoint["character"]))

func _on_connection_failed() -> void:
	if _boot_retries > 0 and not _leaving:
		# Our own room server may still be starting up.
		_boot_retries -= 1
		multiplayer.multiplayer_peer = null
		await get_tree().create_timer(0.3).timeout
		if not _leaving:
			_connect()
		return
	if state == &"reconnecting":
		_retry()
	else:
		_fail("Couldn't connect to the game server at %s:%d." % [_endpoint.get("host", "?"), int(_endpoint.get("port", 0))])

func _on_server_disconnected() -> void:
	if _leaving:
		return
	if client and client.wants_reconnect():
		client.on_link_interrupted()
		_set_state(&"reconnecting")
		_attempt = 0
		_retry()
	else:
		_fail("Disconnected from the game server.")

func _retry() -> void:
	if _attempt >= RECONNECT_DELAYS.size():
		_fail("Lost connection to the game server.")
		return
	var delay: float = RECONNECT_DELAYS[_attempt]
	_attempt += 1
	multiplayer.multiplayer_peer = null
	await get_tree().create_timer(delay).timeout
	if state == &"reconnecting" and not _leaving:
		await _refresh_ticket()
	if state == &"reconnecting" and not _leaving:
		_connect()

## Join tickets are short-lived (TICKET_TTL_SEC, default 60 s), so a reconnect asks the backend for a
## fresh one: room members may always rejoin their room, even mid-race. If the backend can't be
## reached the old ticket is tried anyway (it still works within its lifetime).
func _refresh_ticket() -> void:
	var code := str(client.lobby.get("code", "")) if client else ""
	if code.is_empty() or not Api.is_logged_in():
		return
	var res: Dictionary = await Api.post_json("/v1/matchmaking/join", {"code": code})
	if res.ok and res.data is Dictionary and res.data.has("ticket"):
		_endpoint["ticket"] = str(res.data["ticket"])
		_endpoint["host"] = str(res.data.get("host", _endpoint["host"]))
		_endpoint["port"] = int(res.data.get("port", _endpoint["port"]))

func _fail(reason: String) -> void:
	multiplayer.multiplayer_peer = null
	_set_state(&"offline")
	if client:
		client.on_connection_lost(reason)

func leave() -> void:
	if state == &"connected" and multiplayer.multiplayer_peer != null and not is_server():
		c_leave.rpc_id(1)
		await get_tree().create_timer(0.1).timeout
	leave_silently()
	if local_server_pid > 0:
		# The room server ends the session for everyone when its owner leaves; make sure it's gone.
		var pid := local_server_pid
		local_server_pid = 0
		await get_tree().create_timer(1.0).timeout
		if OS.is_process_running(pid):
			OS.kill(pid)

func leave_silently() -> void:
	_leaving = true
	if peer:
		peer.close()
	multiplayer.multiplayer_peer = null
	if state != &"offline":
		_set_state(&"offline")

func is_server() -> bool:
	return server != null

func local_id() -> int:
	return multiplayer.get_unique_id() if multiplayer.multiplayer_peer else 0

## Round-trip time to the server in ms (client side).
func rtt_ms() -> int:
	if peer == null or peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED or is_server():
		return 0
	return int(peer.get_peer(1).get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))

# ================================================================== RPC: client → server

@rpc("any_peer", "call_remote", "reliable", 0)
func c_hello(ticket: String, version: int, character: String) -> void:
	if server: server.on_hello(multiplayer.get_remote_sender_id(), ticket, version, character)

@rpc("any_peer", "call_remote", "reliable", 0)
func c_set_character(character: String) -> void:
	if server: server.on_set_character(multiplayer.get_remote_sender_id(), character)

@rpc("any_peer", "call_remote", "reliable", 0)
func c_set_ready(ready: bool) -> void:
	if server: server.on_set_ready(multiplayer.get_remote_sender_id(), ready)

@rpc("any_peer", "call_remote", "reliable", 0)
func c_set_level(level: String) -> void:
	if server: server.on_set_level(multiplayer.get_remote_sender_id(), level)

@rpc("any_peer", "call_remote", "reliable", 0)
func c_start() -> void:
	if server: server.on_start_request(multiplayer.get_remote_sender_id())

@rpc("any_peer", "call_remote", "reliable", 0)
func c_loaded() -> void:
	if server: server.on_loaded(multiplayer.get_remote_sender_id())

@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func c_input(last_seq: int, frames: PackedByteArray) -> void:
	if server: server.on_input(multiplayer.get_remote_sender_id(), last_seq, frames)

@rpc("any_peer", "call_remote", "reliable", 0)
func c_leave() -> void:
	if server: server.on_leave(multiplayer.get_remote_sender_id())

# ================================================================== RPC: server → client

@rpc("authority", "call_remote", "reliable", 0)
func s_welcome(your_id: int, lobby: Dictionary) -> void:
	if client: client.on_welcome(your_id, lobby)

@rpc("authority", "call_remote", "reliable", 0)
func s_reject(reason: String) -> void:
	_leaving = true
	if client: client.on_rejected(reason)

## The room is closing for good (LAN host left / closed their window): don't try to reconnect.
@rpc("authority", "call_remote", "reliable", 0)
func s_session_ended(reason: String) -> void:
	_leaving = true
	_fail(reason)

@rpc("authority", "call_remote", "reliable", 0)
func s_lobby(lobby: Dictionary) -> void:
	if client: client.on_lobby(lobby)

@rpc("authority", "call_remote", "reliable", 0)
func s_race_load(level_id: String, roster: Array, taken_rings: PackedInt32Array, taken_enemies: PackedInt32Array) -> void:
	if client: client.on_race_load(level_id, roster, taken_rings, taken_enemies)

@rpc("authority", "call_remote", "reliable", 0)
func s_countdown(seconds_left: int) -> void:
	if client: client.on_countdown(seconds_left)

@rpc("authority", "call_remote", "reliable", 0)
func s_race_start(server_tick: int) -> void:
	if client: client.on_race_start(server_tick)

@rpc("authority", "call_remote", "unreliable_ordered", 1)
func s_snapshot(tick: int, world_time: float, race_ticks: int, ack_seq: int, own_state: Array, remotes: Array) -> void:
	if client: client.on_snapshot(tick, world_time, race_ticks, ack_seq, own_state, remotes)

@rpc("authority", "call_remote", "reliable", 0)
func s_ring(ring_id: int, by_peer: int) -> void:
	if client: client.on_ring(ring_id, by_peer)

@rpc("authority", "call_remote", "reliable", 0)
func s_enemy(enemy_id: int, by_peer: int) -> void:
	if client: client.on_enemy(enemy_id, by_peer)

@rpc("authority", "call_remote", "reliable", 0)
func s_finish(by_peer: int, time_ms: int) -> void:
	if client: client.on_finish(by_peer, time_ms)

@rpc("authority", "call_remote", "reliable", 0)
func s_results(results: Dictionary) -> void:
	if client: client.on_results(results)
