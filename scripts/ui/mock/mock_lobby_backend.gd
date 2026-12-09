## *** MOCK DATA ONLY - NOT REAL NETWORKING ***
## Pretends to be the multiplayer backend so the Lobby UI can be tested alone.
## The real implementation belongs to the Multiplayer Engineer (Role 3).
## Remove this node (or set Lobby.use_mock_backend = false) when integrating.
##
## Test tricks:
##   * Join with IP "10.0.0.99"  -> simulated "connection timed out" error
##   * Join with any other valid IP -> joins a mock room hosted by "MockHost"
##   * Host -> mock bots join one by one and become ready
##   * Press F8 in the room -> simulates a bot disconnecting
##   * Press F9 in the room -> simulates losing connection to the host
extends Node

const MOCK_NAMES := ["MockBot_Zip", "MockBot_Dash", "MockBot_Nova", "MockBot_Bolt"]
const FAIL_ADDRESS := "10.0.0.99"

var _lobby: LobbyScreen
var _players: Array[Dictionary] = []
var _next_id: int = 2
var _max_players: int = 2
var _active: bool = false
var _local_is_host: bool = false


func attach(lobby: LobbyScreen) -> void:
	_lobby = lobby
	_lobby.host_requested.connect(_on_host_requested)
	_lobby.join_requested.connect(_on_join_requested)
	_lobby.ready_changed.connect(_on_ready_changed)
	_lobby.start_race_requested.connect(_on_start_race)
	_lobby.disconnect_requested.connect(_on_disconnect)
	_lobby.max_players_changed.connect(func(n: int): _max_players = n)
	print("[MockLobbyBackend] MOCK networking active - for UI testing only.")


func _on_host_requested(player_name: String, port: int, max_players: int) -> void:
	_active = true
	_local_is_host = true
	_max_players = 2
	_players = [_make_player(1, player_name, 0, true, true)]
	_next_id = 2
	await get_tree().create_timer(0.8).timeout
	if not _active:
		return
	_lobby.show_room(true, max_players, 1, "Share your IP with friends • Port %d (mock)" % port)
	_lobby.set_players(_players)
	_bots_join_over_time()


func _on_join_requested(player_name: String, address: String, port: int) -> void:
	_active = true
	_local_is_host = false
	await get_tree().create_timer(1.2).timeout
	if not _active:
		return
	if address == FAIL_ADDRESS:
		_active = false
		_lobby.show_error("Connection timed out: no host found at %s:%d (mock)" % [address, port])
		return
	_max_players = 2
	_players = [
		_make_player(1, "MockHost", 1, true, false),
		_make_player(7, player_name, 0, false, true),
	]
	_players[0]["is_ready"] = true
	_lobby.show_room(false, _max_players, 7, "Connected to %s:%d (mock)" % [address, port])
	_lobby.set_players(_players)
	await get_tree().create_timer(1.5).timeout
	if _active and _players.size() < _max_players:
		var bot := _make_player(9, MOCK_NAMES[2], 2, false, false)
		_players.append(bot)
		_lobby.upsert_player(bot)


func _bots_join_over_time() -> void:
	var bot_index := 0
	while _active and _players.size() < _max_players:
		await get_tree().create_timer(1.4).timeout
		if not _active or _players.size() >= _max_players:
			return
		var bot := _make_player(_next_id, MOCK_NAMES[bot_index % MOCK_NAMES.size()], _players.size(), false, false)
		bot["connection"] = "connecting"
		_next_id += 1
		bot_index += 1
		_players.append(bot)
		_lobby.upsert_player(bot)
		_make_bot_ready_later(bot["id"])


func _make_bot_ready_later(bot_id: int) -> void:
	await get_tree().create_timer(0.7).timeout
	_update_player(bot_id, {"connection": "connected", "ping_ms": randi_range(20, 90)})
	await get_tree().create_timer(randf_range(1.0, 2.5)).timeout
	_update_player(bot_id, {"is_ready": true})


func _update_player(id: int, changes: Dictionary) -> void:
	if not _active:
		return
	for player in _players:
		if player["id"] == id:
			player.merge(changes, true)
			_lobby.upsert_player(player)
			return


func _on_ready_changed(is_ready: bool) -> void:
	for player in _players:
		if player["is_local"]:
			player["is_ready"] = is_ready
			_lobby.upsert_player(player)
	# In a joined (non-host) room, the mock host starts the race when everyone is ready.
	if not _local_is_host and is_ready:
		await get_tree().create_timer(1.5).timeout
		if _active and _all_ready():
			_lobby.show_toast("Host started the race! (mock)")
			await get_tree().create_timer(1.0).timeout
			if _active:
				_on_start_race()


func _all_ready() -> bool:
	for player in _players:
		if not player["is_ready"]:
			return false
	return true


func _on_start_race() -> void:
	_active = false
	UIAudio.play_sfx("go")
	if _lobby.auto_navigate:
		UIRouter.start_multiplayer_race(_players)


func _on_disconnect() -> void:
	_active = false
	_players.clear()


func _unhandled_input(event: InputEvent) -> void:
	if not _active or not (event is InputEventKey) or not event.is_pressed() or event.is_echo():
		return
	var key := (event as InputEventKey).keycode
	if key == KEY_F8:
		for player in _players:
			if not player["is_local"] and not player["is_host"]:
				var id: int = player["id"]
				_players.erase(player)
				_lobby.remove_player(id, "disconnected (mock)")
				return
	elif key == KEY_F9:
		_active = false
		_players.clear()
		_lobby.show_disconnected("Lost connection to the host (mock)")


func _make_player(id: int, player_name: String, avatar: int, is_host: bool, is_local: bool) -> Dictionary:
	return {
		"id": id,
		"name": player_name,
		"avatar": avatar,
		"is_host": is_host,
		"is_ready": false,
		"is_local": is_local,
		"connection": "connected",
		"ping_ms": 0 if is_local else randi_range(25, 80),
	}
