extends Control


func _ready() -> void:
	GameState.set_phase(GameState.Phase.ERROR)
	%BackButton.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://ui/screens/main_menu.tscn")
	)


func set_message(message: String) -> void:
	%Message.text = message
