extends Control
## Standalone loading state. The match itself uses the overlay on the game screen
## so the multiplayer spawner is in the tree immediately.


func _ready() -> void:
	GameState.set_phase(GameState.Phase.LOADING)


func set_message(message: String) -> void:
	%Label.text = message
