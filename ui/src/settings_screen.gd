extends Control

const SETTINGS := preload("res://ui/services/settings_store.gd")


func _ready() -> void:
	GameState.set_phase(GameState.Phase.SETTINGS)
	var settings: Dictionary = SETTINGS.load_settings()
	%NameInput.text = str(settings.player_name)
	%BackendInput.text = str(settings.backend_url)
	%AgentInput.text = str(settings.agent_url)
	%MockCheck.button_pressed = bool(settings.use_mock)
	%SaveButton.pressed.connect(_save)
	%BackButton.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://ui/screens/main_menu.tscn")
	)


func _save() -> void:
	var display_name: String = %NameInput.text.strip_edges()
	if display_name.is_empty():
		%StatusLabel.text = "Name is required."
		return
	if display_name.length() > 16:
		%StatusLabel.text = "Name must be 16 characters or fewer."
		return
	SETTINGS.save_settings({
		"player_name": display_name,
		"backend_url": %BackendInput.text.strip_edges(),
		"agent_url": %AgentInput.text.strip_edges(),
		"use_mock": %MockCheck.button_pressed,
	})
	%StatusLabel.text = "Saved."
	get_tree().change_scene_to_file("res://ui/screens/main_menu.tscn")
