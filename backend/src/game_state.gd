
extends Node
## Game state manager - Role 2.

enum Phase {
	MENU,
	LOBBY,
	LOADING,
	PLAYING,
	PAUSED,
	ERROR,
	SETTINGS,
	GAME_OVER,
	FINISHED
}

var phase: Phase = Phase.MENU
var previous_phase: Phase = Phase.MENU

signal phase_changed(next: Phase)


func set_phase(next: Phase) -> void:
	if phase == next:
		return

	previous_phase = phase
	phase = next

	phase_changed.emit(next)

	print("GameState: ", Phase.keys()[phase])


func open_menu() -> void:
	set_phase(Phase.MENU)


func open_lobby() -> void:
	set_phase(Phase.LOBBY)


func load_game() -> void:
	set_phase(Phase.LOADING)


func start_game() -> void:
	set_phase(Phase.PLAYING)


func pause_game() -> void:
	if phase == Phase.PLAYING:
		set_phase(Phase.PAUSED)


func resume_game() -> void:
	if phase == Phase.PAUSED:
		set_phase(Phase.PLAYING)


func finish_game() -> void:
	set_phase(Phase.FINISHED)


func game_over() -> void:
	set_phase(Phase.GAME_OVER)


func restart_game() -> void:
	set_phase(Phase.LOADING)


func is_playing() -> bool:
	return phase == Phase.PLAYING


func is_paused() -> bool:
	return phase == Phase.PAUSED
