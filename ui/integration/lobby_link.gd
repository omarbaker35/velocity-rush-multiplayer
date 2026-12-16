extends Node
## Child of the Role 1 LobbyScreen. Turns its signals into NetworkManager calls
## and pushes NetworkManager state back into the screen. Added by ServiceBridge.

const RACE_SCENE := preload("res://ui/integration/online_race.tscn")
const LobbyPlayers := preload("res://ui/integration/lobby_players.gd")
## The Role 1 lobby has two seats. NetworkManager enforces the same cap.
const ROOM_SIZE := 2
const RACE_NODE_NAME := "OnlineRace"
## Set by the race scene before it returns here, e.g. "The host closed the room".
const NOTICE_KEY := "lobby_notice"

var _lobby: LobbyScreen
var _address := ""
var _known_ids: Array = []


func _ready() -> void:
	_lobby = get_parent() as LobbyScreen
	GameState.set_phase(GameState.Phase.LOBBY)
	UIRouter.session["mode"] = UIRouter.Mode.MULTIPLAYER

	# Role 1 defaults to port 7000; the team lobby listens on 7777.
	for path in ["%HostPortEdit", "%JoinPortEdit"]:
		var edit := _lobby.get_node_or_null(path) as LineEdit
		if edit:
			edit.text = str(NetworkManager.DEFAULT_PORT)

	_lobby.host_requested.connect(_on_host_requested)
	_lobby.join_requested.connect(_on_join_requested)
	_lobby.ready_changed.connect(_on_ready_changed)
	_lobby.start_race_requested.connect(_on_start_requested)
	_lobby.disconnect_requested.connect(_on_disconnect_requested)

	NetworkManager.players_changed.connect(_on_players_changed)
	NetworkManager.connection_succeeded.connect(_on_connection_succeeded)
	NetworkManager.connection_failed.connect(_on_connection_failed)
	NetworkManager.server_closed.connect(_on_server_closed)
	NetworkManager.match_started.connect(_on_match_started)
	ApiClient.room_recorded.connect(_on_room_recorded)

	if _in_session():
		# Back from a match that ended while connected (the host ended it, or
		# everyone else left): reopen the room, not the host/join form.
		UIRouter.session.erase(NOTICE_KEY)
		_lobby.show_room(multiplayer.is_server(), ROOM_SIZE, multiplayer.get_unique_id(),
				"Match over - press Ready to race again")
		_on_players_changed()
	elif UIRouter.session.has(NOTICE_KEY):
		_lobby.show_disconnected(str(UIRouter.session[NOTICE_KEY]))
		UIRouter.session.erase(NOTICE_KEY)


## Still hosting, or still connected to a host, with our own entry in the lobby.
func _in_session() -> bool:
	var peer := multiplayer.multiplayer_peer
	return peer is ENetMultiplayerPeer \
			and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED \
			and NetworkManager.players.has(multiplayer.get_unique_id())


# ------------------------------------------------------------ screen -> network
func _on_host_requested(player_name: String, port: int, _max_players: int) -> void:
	ServiceBridge.sync_player_name()
	var error := NetworkManager.host_game(player_name, port, ROOM_SIZE)
	if error != OK:
		_lobby.show_error("Could not host on port %d (%s)" % [port, error_string(error)])
		return
	_lobby.show_room(true, ROOM_SIZE, multiplayer.get_unique_id(), "UDP port %d - friends join with your LAN IP" % port)
	_on_players_changed()
	# Best effort: a missing backend never blocks hosting.
	ApiClient.create_room(player_name)


func _on_join_requested(player_name: String, address: String, port: int) -> void:
	ServiceBridge.sync_player_name()
	_address = "%s:%d" % [address, port]
	var error := NetworkManager.join_game(player_name, address, port)
	if error != OK:
		_lobby.show_error("Could not join %s (%s)" % [_address, error_string(error)])


func _on_ready_changed(is_ready: bool) -> void:
	NetworkManager.set_ready(is_ready)


func _on_start_requested() -> void:
	if NetworkManager.can_start():
		NetworkManager.start_match()
	else:
		_lobby.show_toast("Everyone must be ready, with at least two players", true)


func _on_disconnect_requested() -> void:
	NetworkManager.leave_game()


# ------------------------------------------------------------ network -> screen
func _on_connection_succeeded() -> void:
	_lobby.show_room(false, ROOM_SIZE, multiplayer.get_unique_id(), "Connected to %s" % _address)


func _on_connection_failed() -> void:
	_lobby.show_error("Could not reach %s. Check the address and port, or the room may be full." % _address)


func _on_server_closed() -> void:
	_lobby.show_disconnected("The host closed the room")


func _on_players_changed() -> void:
	var players := LobbyPlayers.for_ui()
	var ids := players.map(func(p: Dictionary) -> int: return p.id)
	# Toast for people who left while we are still in the room.
	if not players.is_empty():
		for id in _known_ids:
			if not ids.has(id):
				_lobby.remove_player(id, "left the room")
	_known_ids = ids
	_lobby.set_players(players)


func _on_room_recorded(room: Dictionary) -> void:
	if room.has("id") and not ApiClient.using_mock():
		_lobby.show_toast("Room saved on the backend (%s)" % str(room.id))


func _on_match_started(match_seed: int) -> void:
	var tree := get_tree()
	var old := tree.root.get_node_or_null(RACE_NODE_NAME)
	if old:
		tree.root.remove_child(old)
		old.queue_free()
	# The race is added now, under the same path on every peer, so the host's
	# spawn messages (which arrive right after the start RPC) find the spawner.
	var race := RACE_SCENE.instantiate()
	race.name = RACE_NODE_NAME
	race.set("match_seed", match_seed)
	tree.root.add_child(race)
	tree.current_scene = race
	_lobby.queue_free()

