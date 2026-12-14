
extends Node
## Headless check that ServiceBridge wires the Role 1 screens to the services.
## Run: godot --headless --path . ui/tests/integration_smoke.tscn

const SETTINGS := preload("res://ui/services/settings_store.gd")
const TEST_PORT := 7791

var _errors: Array[String] = []


func _ready() -> void:

	# No backend in CI: keep services offline and restore settings afterwards.
	var saved: Dictionary = SETTINGS.load_settings()
	var mocked := saved.duplicate()

	mocked.use_mock = true
	SETTINGS.save_settings(mocked)

	# Create lobby.
	var lobby: LobbyScreen = load(
		"res://scenes/ui/Lobby.tscn"
	).instantiate()

	add_child(lobby)

	# Create coach chat.
	var chat: CoachChat = load(
		"res://scenes/ui/CoachChat.tscn"
	).instantiate()

	add_child(chat)

	# Wait for deferred service links.
	await get_tree().process_frame
	await get_tree().process_frame

	# Check lobby integration.
	_check(
		not lobby.use_mock_backend,
		"lobby still uses the mock backend"
	)

	_check(
		lobby.has_node("ServiceLink"),
		"lobby has no service link"
	)

	_check(
		not lobby.has_node("MockBackend"),
		"lobby mock backend was not removed"
	)

	var port_edit := lobby.get_node_or_null(
		"%HostPortEdit"
	) as LineEdit

	_check(
		port_edit != null
		and port_edit.text == str(NetworkManager.DEFAULT_PORT),
		"lobby port is not the NetworkManager port"
	)

	# Check coach chat integration.
	_check(
		not chat.use_mock_responder,
		"coach chat still uses the mock responder"
	)

	_check(
		chat.has_node("ServiceLink"),
		"coach chat has no service link"
	)

	# Test hosting.
	lobby.host_requested.emit("Tester", TEST_PORT, 2)

	_check(
		NetworkManager.players.size() == 1,
		"hosting did not register the host in NetworkManager"
	)

	_check(
		lobby.get_players().size() == 1
		and lobby.get_players()[0].name == "Tester",
		"lobby did not show the hosted player"
	)

	# Test ready state.
	lobby.ready_changed.emit(true)

	_check(
		bool(NetworkManager.players[1].ready),
		"ready toggle did not reach NetworkManager"
	)

	# Test disconnect.
	lobby.disconnect_requested.emit()

	_check(
		NetworkManager.players.is_empty(),
		"disconnect did not leave the session"
	)

	# Test coach response.
	chat.message_submitted.emit("How do I jump?")

	var history := chat.get_history()

	_check(
		str(history.back().text).contains("Space"),
		"coach reply from AIService was not shown"
	)

	# Test online race scene.
	var race: Node = load(
		"res://ui/integration/online_race.tscn"
	).instantiate()

	add_child(race)

	_check(
		race.get_node_or_null("%HUD") is RaceHUD,
		"online race has no HUD"
	)

	_check(
		race.get_node_or_null("Level/Spawner") != null,
		"online race has no spawner"
	)

	# IMPORTANT: Clean up test scenes before quitting.
	await _cleanup_test(lobby, chat, race)

	# Restore original settings.
	SETTINGS.save_settings(saved)

	if _errors.is_empty():

		print("INTEGRATION_OK")

		get_tree().quit(0)

		return

	for item in _errors:
		push_error(item)

	print("INTEGRATION_FAIL")

	get_tree().quit(1)


# ==========================================
# Test cleanup
# ==========================================

func _cleanup_test(
	lobby: Node,
	chat: Node,
	race: Node
) -> void:

	# Free scenes in reverse creation order.
	for node in [race, chat, lobby]:

		if is_instance_valid(node):
			node.queue_free()

	# Allow queued nodes and their children to exit.
	await get_tree().process_frame
	await get_tree().process_frame

	# Stop menu/race music if the audio singleton exists.
	var audio := get_tree().root.get_node_or_null("UIAudio")

	if audio != null:
		UIAudio.stop_music()

	# Allow the music fade and short sound effects to finish.
	await get_tree().create_timer(1.2).timeout

	await get_tree().process_frame


# ==========================================
# Assertions
# ==========================================

func _check(condition: bool, message: String) -> void:

	if not condition:
		_errors.append(message)
