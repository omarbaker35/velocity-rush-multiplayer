extends Node
## Host-authoritative lobby networking. Only the host edits `players`;
## clients send requests and receive the full list back.

signal players_changed
signal connection_succeeded
signal connection_failed
signal server_closed
signal match_started(match_seed: int)
signal match_ended

const DEFAULT_PORT := 7777
const MAX_PLAYERS := 4
const MIN_PLAYERS := 2
const MAX_NAME_LENGTH := 16
## ENet drops a silent peer after 3-6 s instead of its 30 s default, so a
## crashed process leaves the match quickly. Arguments: RTT factor, min ms, max ms.
const PEER_TIMEOUT := [32, 3000, 6000]

## peer_id -> {"name": String, "ready": bool}
var players: Dictionary = {}
var in_match := false
var _local_name := "Player"
## Host only: peer_id -> {"direction": float, "jump": bool}, latest input per player.
var _inputs: Dictionary = {}


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func host_game(player_name: String, port: int = DEFAULT_PORT) -> Error:
	leave_game()
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_server(port, MAX_PLAYERS - 1)
	if error != OK:
		return error
	multiplayer.multiplayer_peer = peer
	_add_player(1, player_name)
	return OK


func join_game(player_name: String, address: String, port: int = DEFAULT_PORT) -> Error:
	leave_game()
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client(address, port)
	if error != OK:
		return error
	_local_name = player_name
	multiplayer.multiplayer_peer = peer
	return OK


func leave_game() -> void:
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	var was_in_match := in_match
	in_match = false
	players.clear()
	_inputs.clear()
	players_changed.emit()
	if was_in_match:
		match_ended.emit()


func set_ready(ready: bool) -> void:
	if multiplayer.is_server():
		_set_player_ready(1, ready)
	else:
		_request_ready.rpc_id(1, ready)


func can_start() -> bool:
	if not multiplayer.is_server() or in_match or players.size() < 2:
		return false
	return players.values().all(func(p: Dictionary) -> bool: return p.ready)


func start_match() -> void:
	if not can_start():
		return
	var peer := multiplayer.multiplayer_peer
	peer.refuse_new_connections = true
	# Drop anyone who connected but has not registered yet.
	for id in multiplayer.get_peers():
		if not players.has(id):
			peer.disconnect_peer(id)
	_begin_match.rpc(randi())


## Host only. Sends every peer back to the lobby and keeps them connected.
## Ready flags reset, so the next match needs a fresh round of Ready.
func end_match() -> void:
	if not multiplayer.is_server() or not in_match:
		return
	# The host unloads its level first, so the spawner's despawn messages reach
	# clients before the end RPC makes them unload theirs (same reliable channel).
	_finish_match()
	_end_match_remote.rpc()
	_broadcast_players()


## Called every physics tick by the player this peer controls.
## Input goes to this autoload rather than to the player node, so packets still
## in flight when a match ends land somewhere that exists and are dropped.
func send_input(direction: float, jump: bool) -> void:
	if multiplayer.is_server():
		_store_input(1, direction, jump)
	else:
		_submit_input.rpc_id(1, direction, jump)


## Host only: the latest input from one player, for the simulation to read.
func get_input(peer_id: int) -> Dictionary:
	return _inputs.get(peer_id, {"direction": 0.0, "jump": false})


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _submit_input(direction: float, jump: bool) -> void:
	if multiplayer.is_server():
		_store_input(multiplayer.get_remote_sender_id(), direction, jump)


func _store_input(id: int, direction: float, jump: bool) -> void:
	if not in_match or not players.has(id):
		return
	var clean := clampf(direction, -1.0, 1.0) if is_finite(direction) else 0.0
	_inputs[id] = {"direction": clean, "jump": jump}


@rpc("any_peer", "call_remote", "reliable")
func _register(player_name: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if multiplayer.is_server() and not in_match and not players.has(id):
		_add_player(id, player_name)


@rpc("any_peer", "call_remote", "reliable")
func _request_ready(ready: bool) -> void:
	if multiplayer.is_server():
		_set_player_ready(multiplayer.get_remote_sender_id(), ready)


@rpc("authority", "call_remote", "reliable")
func _sync_players(new_players: Dictionary) -> void:
	players = new_players
	players_changed.emit()


@rpc("authority", "call_local", "reliable")
func _begin_match(match_seed: int) -> void:
	in_match = true
	match_started.emit(match_seed)


@rpc("authority", "call_remote", "reliable")
func _end_match_remote() -> void:
	_finish_match()


func _finish_match() -> void:
	in_match = false
	_inputs.clear()
	for id: int in players:
		players[id].ready = false
	var peer := multiplayer.multiplayer_peer
	if multiplayer.is_server() and peer is ENetMultiplayerPeer:
		peer.refuse_new_connections = false
	match_ended.emit()


func _add_player(id: int, player_name: String) -> void:
	var clean := player_name.strip_edges().left(MAX_NAME_LENGTH)
	if clean.is_empty():
		clean = "Player %d" % (players.size() + 1)
	players[id] = {"name": clean, "ready": false}
	_broadcast_players()


func _set_player_ready(id: int, ready: bool) -> void:
	if in_match or not players.has(id):
		return
	players[id].ready = ready
	_broadcast_players()


func _broadcast_players() -> void:
	_sync_players.rpc(players)
	players_changed.emit()


func _set_peer_timeout(id: int) -> void:
	var peer := multiplayer.multiplayer_peer
	if peer is ENetMultiplayerPeer:
		var packet_peer: ENetPacketPeer = peer.get_peer(id)
		if packet_peer:
			packet_peer.set_timeout(PEER_TIMEOUT[0], PEER_TIMEOUT[1], PEER_TIMEOUT[2])


func _on_peer_connected(id: int) -> void:
	if multiplayer.is_server():
		_set_peer_timeout(id)


func _on_peer_disconnected(id: int) -> void:
	if not multiplayer.is_server() or not players.erase(id):
		return
	_inputs.erase(id)
	# A match with one player left is over: everyone still here goes back to the lobby.
	if in_match and players.size() < MIN_PLAYERS:
		end_match()
	else:
		_broadcast_players()


func _on_connected_to_server() -> void:
	_set_peer_timeout(1)
	_register.rpc_id(1, _local_name)
	connection_succeeded.emit()


func _on_connection_failed() -> void:
	leave_game()
	connection_failed.emit()


func _on_server_disconnected() -> void:
	leave_game()
	server_closed.emit()
