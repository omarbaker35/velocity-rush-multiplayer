extends Control
## Match shell around the existing test level. Pause is local UI only.
## Pausing the SceneTree would desync peers, so this overlay does not pause physics.

@onready var pause_panel: Control = %PausePanel
@onready var loading_panel: Control = %LoadingPanel
@onready var coach_log: RichTextLabel = %CoachLog
@onready var coach_input: LineEdit = %CoachInput


func _ready() -> void:
	GameState.set_phase(GameState.Phase.PLAYING)
	pause_panel.hide()
	loading_panel.show()
	get_tree().create_timer(0.45).timeout.connect(func() -> void: loading_panel.hide())
	%LeaveButton.pressed.connect(func() -> void: NetworkManager.leave_game())
	%ResumeButton.pressed.connect(_resume)
	%SendButton.pressed.connect(_ask_coach)
	coach_input.text_submitted.connect(func(_text: String) -> void: _ask_coach())
	AIService.reply_received.connect(_on_reply)
	_append_coach("Coach", "Ask about host, join, ready, move, or jump.")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		pause_panel.visible = not pause_panel.visible
		if pause_panel.visible:
			GameState.set_phase(GameState.Phase.PAUSED)
		else:
			GameState.set_phase(GameState.Phase.PLAYING)
		get_viewport().set_input_as_handled()


func _resume() -> void:
	pause_panel.hide()
	GameState.set_phase(GameState.Phase.PLAYING)


func _ask_coach() -> void:
	var text := coach_input.text.strip_edges()
	if text.is_empty():
		return
	coach_input.text = ""
	_append_coach("You", text)
	AIService.ask(text, {"phase": "playing"})


func _on_reply(text: String, provider: String) -> void:
	_append_coach("Coach (%s)" % provider, text)


func _append_coach(speaker: String, text: String) -> void:
	coach_log.append_text("[b]%s:[/b] %s\n" % [speaker, text])
