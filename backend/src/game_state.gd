extends Node
## In-engine screen phase for the Godot client.
## Persistent players, sessions, and room records live in the Python backend.
## Live peer state lives in NetworkManager.

enum Phase { MENU, LOBBY, LOADING, PLAYING, PAUSED, ERROR, SETTINGS }

var phase: Phase = Phase.MENU

signal phase_changed(next: Phase)


func set_phase(next: Phase) -> void:
	phase = next
	phase_changed.emit(next)
