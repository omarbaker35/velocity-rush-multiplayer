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
const MAX_NAME_LENGTH := 16

## peer_id -> {"name": String, "ready": bool}
var players: Dictionary = {}
var in_match := false
var _local_name := "Player"


func _ready() -> void:
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


## `max_players` counts the host. The Role 1 lobby shows two seats and passes 2.
func host_game(player_name: String, port: int = DEFAULT_PORT, max_players: int = MAX_PLAYERS) -> Error:
	leave_game()
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_server(port, clampi(max_players, 2, MAX_PLAYERS) - 1)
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


func _on_peer_disconnected(id: int) -> void:
	if multiplayer.is_server() and players.erase(id):
		_broadcast_players()


func _on_connected_to_server() -> void:
	_register.rpc_id(1, _local_name)
	connection_succeeded.emit()


func _on_connection_failed() -> void:
	leave_game()
	connection_failed.emit()


func _on_server_disconnected() -> void:
	leave_game()
	server_closed.emit()
