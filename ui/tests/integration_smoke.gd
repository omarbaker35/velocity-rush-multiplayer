extends Node
## Headless check that ServiceBridge wires the Role 1 screens to the services.
## Run: godot --headless --path . ui/tests/integration_smoke.tscn

const SETTINGS := preload("res://ui/services/settings_store.gd")
const TEST_PORT := 7791

var _errors: Array[String] = []


func _ready() -> void:
	# No backend in CI: keep ApiClient and AIService offline, restore afterwards.
	var saved: Dictionary = SETTINGS.load_settings()
	var mocked := saved.duplicate()
	mocked.use_mock = true
	SETTINGS.save_settings(mocked)

	var lobby: LobbyScreen = load("res://scenes/ui/Lobby.tscn").instantiate()
	add_child(lobby)
	var chat: CoachChat = load("res://scenes/ui/CoachChat.tscn").instantiate()
	add_child(chat)
	# Links are added deferred, after each screen's _ready.
	await get_tree().process_frame
	await get_tree().process_frame

	_check(not lobby.use_mock_backend, "lobby still uses the mock backend")
	_check(lobby.has_node("ServiceLink"), "lobby has no service link")
	_check(not lobby.has_node("MockBackend"), "lobby mock backend was not removed")
	var port_edit := lobby.get_node_or_null("%HostPortEdit") as LineEdit
	_check(port_edit != null and port_edit.text == str(NetworkManager.DEFAULT_PORT), "lobby port is not the NetworkManager port")
	_check(not chat.use_mock_responder, "coach chat still uses the mock responder")
	_check(chat.has_node("ServiceLink"), "coach chat has no service link")

	# Hosting from the Role 1 lobby goes through NetworkManager.
	lobby.host_requested.emit("Tester", TEST_PORT, 2)
	_check(NetworkManager.players.size() == 1, "hosting did not register the host in NetworkManager")
	_check(lobby.get_players().size() == 1 and lobby.get_players()[0].name == "Tester", "lobby did not show the hosted player")
	lobby.ready_changed.emit(true)
	_check(bool(NetworkManager.players[1].ready), "ready toggle did not reach NetworkManager")
	lobby.disconnect_requested.emit()
	_check(NetworkManager.players.is_empty(), "disconnect did not leave the session")

	# Coach replies come back through AIService (offline reply in mock mode).
	chat.message_submitted.emit("How do I jump?")
	var history := chat.get_history()
	_check(str(history.back().text).contains("Space"), "coach reply from AIService was not shown")

	# The online race scene loads with the Role 1 overlay.
	var race: Node = load("res://ui/integration/online_race.tscn").instantiate()
	add_child(race)
	_check(race.get_node_or_null("%HUD") is RaceHUD, "online race has no HUD")
	_check(race.get_node_or_null("Level/Spawner") != null, "online race has no spawner")

	SETTINGS.save_settings(saved)
	if _errors.is_empty():
		print("INTEGRATION_OK")
		get_tree().quit(0)
		return
	for item in _errors:
		push_error(item)
	print("INTEGRATION_FAIL")
	get_tree().quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_errors.append(message)
