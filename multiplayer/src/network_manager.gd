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
## Inputs resent in every packet, and the most the host keeps waiting per player.
const INPUT_REDUNDANCY := 4
const INPUT_QUEUE_MAX := 8

## peer_id -> {"name": String, "ready": bool}
var players: Dictionary = {}
var in_match := false
var _local_name := "Player"
## Inputs the host has not simulated yet: peer_id -> Array of [seq, direction, jump].
var _input_queues: Dictionary = {}
## Highest seq queued per player, to drop the repeats in each packet.
var _newest_input_seq: Dictionary = {}
## Owner side: the last few inputs sent, resent with every packet.
var _recent_inputs: Array = []


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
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
	_clear_inputs()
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


## Owner side, every physics tick: one numbered input for the player this peer
## controls. Input goes to this autoload rather than to the player node, so
## packets still in flight when a match ends land somewhere that exists.
## Each packet repeats the last few inputs, so one lost packet loses nothing.
func send_input(seq: int, direction: float, jump: bool) -> void:
	if multiplayer.is_server():
		_queue_inputs(1, [[seq, direction, jump]])
		return
	_recent_inputs.append([seq, direction, jump])
	if _recent_inputs.size() > INPUT_REDUNDANCY:
		_recent_inputs.pop_front()
	_submit_inputs.rpc_id(1, _recent_inputs)


## Host side, once per physics tick per player: the inputs to simulate now,
## oldest first, each {"seq": int, "direction": float, "jump": bool}.
## The host only ever replays the owner's real inputs in order, so its result
## matches the owner's prediction:
## - nothing has arrived: [] and the player holds still this tick;
## - inputs piled up (a late packet, then a burst): two, to catch up.
func take_inputs(peer_id: int) -> Array:
	var queue: Array = _input_queues.get(peer_id, [])
	var taken: Array = []
	var count := 2 if queue.size() > 1 else queue.size()
	for i in count:
		var entry: Array = queue.pop_front()
		taken.append({"seq": entry[0], "direction": entry[1], "jump": entry[2]})
	return taken


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _submit_inputs(batch: Array) -> void:
	if multiplayer.is_server():
		_queue_inputs(multiplayer.get_remote_sender_id(), batch)


func _queue_inputs(id: int, batch: Array) -> void:
	if not in_match or not players.has(id) or batch.size() > INPUT_REDUNDANCY:
		return
	var queue: Array = _input_queues.get_or_add(id, [])
	var newest: int = _newest_input_seq.get(id, 0)
	for entry in batch:
		if not (entry is Array) or entry.size() != 3 or not (entry[0] is int) \
				or not (entry[1] is float) or not (entry[2] is bool):
			continue
		if entry[0] <= newest:
			continue  # already queued, a repeat for redundancy
		newest = entry[0]
		var direction: float = clampf(entry[1], -1.0, 1.0) if is_finite(entry[1]) else 0.0
		queue.append([newest, direction, entry[2]])
	_newest_input_seq[id] = newest
	# Catching up two per tick keeps this short; past the cap, a client is
	# flooding, so drop its oldest (the owner gets one correction).
	while queue.size() > INPUT_QUEUE_MAX:
		queue.pop_front()


func _clear_inputs() -> void:
	_input_queues.clear()
	_newest_input_seq.clear()
	_recent_inputs.clear()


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
	_clear_inputs()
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
	_input_queues.erase(id)
	_newest_input_seq.erase(id)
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
