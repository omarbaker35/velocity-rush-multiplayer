## Pause menu overlay.
## IMPORTANT (multiplayer): this menu does NOT pause the shared multiplayer
## session. In multiplayer it only opens a local overlay; the race keeps
## running for everyone. Role 2 can use `menu_opened` / `menu_closed` to stop
## reading the LOCAL player's input while the menu is open.
## In single player it pauses the SceneTree (can be turned off with
## pause_tree_in_single_player).
class_name PauseMenu
extends UIScreen

signal resume_pressed
signal settings_pressed
signal coach_pressed
signal quit_to_menu_pressed
signal menu_opened(is_multiplayer: bool)
signal menu_closed

@export var pause_tree_in_single_player: bool = true
## If true, pressing ui_cancel (Esc) toggles the menu by itself.
@export var handle_escape_key: bool = true

@onready var _dim: ColorRect = %Dim
@onready var _panel: PanelContainer = %PausePanel
@onready var _title: Label = %PauseTitle
@onready var _mode_note: Label = %ModeNote
@onready var _resume_button: Button = %ResumeButton
@onready var _settings_button: Button = %SettingsButton
@onready var _coach_button: Button = %CoachButton
@onready var _quit_button: Button = %QuitButton
@onready var _settings: SettingsMenu = %Settings

var _is_open: bool = false
var _is_multiplayer: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	setup_button_feedback()
	_resume_button.set_meta("sfx", "back")
	_quit_button.set_meta("sfx", "back")
	_resume_button.pressed.connect(_on_resume)
	_settings_button.pressed.connect(_on_settings)
	_coach_button.pressed.connect(_on_coach)
	_quit_button.pressed.connect(_on_quit)
	_settings.closed.connect(func(): _settings_button.grab_focus())
	_settings.hide()
	hide()


## Open the menu. is_multiplayer = true keeps the game running.
func open(is_multiplayer: bool = false) -> void:
	if _is_open:
		return
	_is_open = true
	_is_multiplayer = is_multiplayer
	_mode_note.text = "MULTIPLAYER: THE RACE KEEPS GOING!\nOther players are still racing." if is_multiplayer \
		else "Game paused"
	_mode_note.add_theme_color_override("font_color", UIPalette.ORANGE if is_multiplayer else UIPalette.MUTED)
	_title.text = "MENU" if is_multiplayer else "PAUSED"
	if not is_multiplayer and pause_tree_in_single_player:
		get_tree().paused = true
	show()
	_dim.color.a = 0.35 if is_multiplayer else 0.6   # lighter in multiplayer so you can still see the race
	_dim.modulate.a = 0.0
	_panel.pivot_offset = _panel.size / 2.0
	_panel.scale = Vector2(0.85, 0.85)
	_panel.modulate.a = 0.0
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_dim, "modulate:a", 1.0, 0.2)
	tween.tween_property(_panel, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_panel, "modulate:a", 1.0, 0.2)
	UIAnimator.stagger_in(_panel.get_child(0).get_children(), 0.04, 0.05)
	_resume_button.grab_focus()
	menu_opened.emit(is_multiplayer)


func close() -> void:
	if not _is_open:
		return
	_is_open = false
	_settings.hide()
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_dim, "modulate:a", 0.0, 0.15)
	tween.tween_property(_panel, "modulate:a", 0.0, 0.15)
	tween.chain().tween_callback(hide)
	if get_tree().paused and not _is_multiplayer:
		get_tree().paused = false
	menu_closed.emit()


func is_open() -> bool:
	return _is_open


func toggle(is_multiplayer: bool = false) -> void:
	if _is_open:
		close()
	else:
		open(is_multiplayer)


func _unhandled_input(event: InputEvent) -> void:
	if not handle_escape_key or not event.is_action_pressed("ui_cancel"):
		return
	if _settings.visible:
		return  # Settings handles its own Esc
	get_viewport().set_input_as_handled()
	if _is_open:
		UIAudio.play_sfx("back")
		close()
		resume_pressed.emit()
	else:
		UIAudio.play_sfx("click")
		open(UIRouter.is_multiplayer())


func _on_resume() -> void:
	close()
	resume_pressed.emit()


func _on_settings() -> void:
	settings_pressed.emit()
	_settings.open()


func _on_coach() -> void:
	coach_pressed.emit()
	close()


func _on_quit() -> void:
	quit_to_menu_pressed.emit()
	if auto_navigate:
		close()
		UIRouter.go_to_main_menu()
