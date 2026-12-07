extends Control
## Main menu. Offline roster comes from the API client mock until the backend is up.

const INFO := preload("res://ui/components/player_info.tscn")
const SETTINGS := preload("res://ui/services/settings_store.gd")

@onready var roster: VBoxContainer = %Roster
@onready var status_label: Label = %StatusLabel


func _ready() -> void:
	GameState.set_phase(GameState.Phase.MENU)
	%PlayButton.pressed.connect(_on_play)
	%SettingsButton.pressed.connect(_on_settings)
	%QuitButton.pressed.connect(func() -> void: get_tree().quit())
	%RefreshButton.pressed.connect(func() -> void: ApiClient.load_players())
	ApiClient.players_loaded.connect(_show_roster)
	ApiClient.request_failed.connect(_on_request_failed)
	var settings: Dictionary = SETTINGS.load_settings()
	%NamePreview.text = "Playing as %s" % str(settings.player_name)
	ApiClient.load_players()


func _on_play() -> void:
	get_tree().change_scene_to_file("res://ui/screens/lobby.tscn")


func _on_settings() -> void:
	GameState.set_phase(GameState.Phase.SETTINGS)
	get_tree().change_scene_to_file("res://ui/screens/settings.tscn")


func _show_roster(players: Array) -> void:
	for child in roster.get_children():
		child.free()
	if players.is_empty():
		status_label.text = "No players to show."
		return
	for player in players:
		var row := INFO.instantiate()
		roster.add_child(row)
		row.set_player(player)
	var source := "offline mock" if ApiClient.using_mock() else "backend"
	status_label.text = "Roster loaded (%s)." % source


func _on_request_failed(message: String) -> void:
	status_label.text = message
