extends Node

const SETTINGS := preload("res://ui/services/settings_store.gd")


func _ready() -> void:
	var errors: Array[String] = []
	# This test checks the offline roster, so run in mock mode and restore after.
	var saved: Dictionary = SETTINGS.load_settings()
	var mocked := saved.duplicate()
	mocked.use_mock = true
	SETTINGS.save_settings(mocked)
	var menu: Node = load("res://ui/screens/main_menu.tscn").instantiate()
	add_child(menu)
	if menu.get_node_or_null("%PlayButton") == null:
		errors.append("main menu is missing Play")
	var roster: Node = menu.get_node_or_null("%Roster")
	if roster == null or roster.get_child_count() == 0:
		errors.append("main menu did not show the offline roster")
	var lobby: Node = load("res://ui/screens/lobby.tscn").instantiate()
	add_child(lobby)
	if lobby.get_node_or_null("%HostButton") == null or lobby.get_node_or_null("%PlayerInfoContainer") == null:
		errors.append("lobby is missing host controls or the player list")
	var info: Node = load("res://ui/components/player_info.tscn").instantiate()
	add_child(info)
	info.set_player({"name": "Rua'a", "ready": true, "host": true})
	if info.get_node("NameLabel").text != "Rua'a" or info.get_node("RoleLabel").text != "host":
		errors.append("player info did not render")
	var settings: Node = load("res://ui/screens/settings.tscn").instantiate()
	add_child(settings)
	if settings.get_script() == null:
		errors.append("settings script failed to load")
	if settings.get_node_or_null("%MockCheck") == null:
		errors.append("settings screen is missing the mock toggle")
	var game: Node = load("res://ui/screens/game_screen.tscn").instantiate()
	add_child(game)
	if game.get_node_or_null("%CoachInput") == null or game.get_node_or_null("%LoadingPanel") == null:
		errors.append("game screen is missing the coach or the loading state")
	if game.get_node_or_null("TestLevel") == null:
		errors.append("game screen is missing the test level")
	var loading: Node = load("res://ui/screens/loading_screen.tscn").instantiate()
	add_child(loading)
	loading.set_message("Checking")
	var failure: Node = load("res://ui/screens/error_screen.tscn").instantiate()
	add_child(failure)
	failure.set_message("Connection failed.")
	if failure.get_node("%Message").text != "Connection failed.":
		errors.append("error screen did not keep the message")
	SETTINGS.save_settings(saved)
	if errors.is_empty():
		print("SMOKE_OK")
		get_tree().quit(0)
		return
	for item in errors:
		push_error(item)
	print("SMOKE_FAIL")
	get_tree().quit(1)
