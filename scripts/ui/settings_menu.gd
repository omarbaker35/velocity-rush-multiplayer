## Settings - volume sliders, display options and player name.
## Works as an overlay (inside MainMenu / Pause) or as its own scene.
## Changes are applied immediately and saved with UISettings.
class_name SettingsMenu
extends UIScreen

signal settings_changed(settings: Dictionary)
signal closed

@onready var _panel: PanelContainer = %SettingsPanel
@onready var _master_slider: HSlider = %MasterSlider
@onready var _music_slider: HSlider = %MusicSlider
@onready var _sfx_slider: HSlider = %SfxSlider
@onready var _master_value: Label = %MasterValue
@onready var _music_value: Label = %MusicValue
@onready var _sfx_value: Label = %SfxValue
@onready var _fullscreen_check: CheckButton = %FullscreenCheck
@onready var _vsync_check: CheckButton = %VsyncCheck
@onready var _shake_check: CheckButton = %ShakeCheck
@onready var _name_edit: LineEdit = %NameEdit
@onready var _reset_button: Button = %ResetButton
@onready var _back_button: Button = %BackButton

var _loading_values: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # usable while a single-player game is paused
	setup_button_feedback()
	_back_button.set_meta("sfx", "back")
	_load_into_controls()
	_master_slider.value_changed.connect(_on_volume_changed.bind("master_volume", _master_value))
	_music_slider.value_changed.connect(_on_volume_changed.bind("music_volume", _music_value))
	_sfx_slider.value_changed.connect(_on_volume_changed.bind("sfx_volume", _sfx_value))
	_fullscreen_check.toggled.connect(_on_toggle.bind("fullscreen"))
	_vsync_check.toggled.connect(_on_toggle.bind("vsync"))
	_shake_check.toggled.connect(_on_toggle.bind("screen_shake"))
	_name_edit.text_submitted.connect(func(_t: String): _save_name())
	_name_edit.focus_exited.connect(_save_name)
	_reset_button.pressed.connect(_on_reset)
	_back_button.pressed.connect(close)
	if _is_standalone():
		UISettings.apply_all()
		UIAudio.play_music("menu")
		open()


func _is_standalone() -> bool:
	return get_tree().current_scene == self


## Show the settings panel with a pop animation.
func open() -> void:
	_load_into_controls()
	show()
	_panel.pivot_offset = _panel.size / 2.0
	_panel.scale = Vector2(0.9, 0.9)
	_panel.modulate.a = 0.0
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_panel, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_panel, "modulate:a", 1.0, 0.2)
	_master_slider.grab_focus()


func close() -> void:
	_save_name()
	closed.emit()
	if _is_standalone():
		if auto_navigate:
			UIRouter.go_to_main_menu()
		return
	var tween := create_tween()
	tween.tween_property(_panel, "modulate:a", 0.0, 0.15)
	tween.tween_callback(hide)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		UIAudio.play_sfx("back")
		close()


func _load_into_controls() -> void:
	_loading_values = true
	_master_slider.value = float(UISettings.get_value("master_volume")) * 100.0
	_music_slider.value = float(UISettings.get_value("music_volume")) * 100.0
	_sfx_slider.value = float(UISettings.get_value("sfx_volume")) * 100.0
	_master_value.text = "%d%%" % int(_master_slider.value)
	_music_value.text = "%d%%" % int(_music_slider.value)
	_sfx_value.text = "%d%%" % int(_sfx_slider.value)
	_fullscreen_check.button_pressed = bool(UISettings.get_value("fullscreen"))
	_vsync_check.button_pressed = bool(UISettings.get_value("vsync"))
	_shake_check.button_pressed = bool(UISettings.get_value("screen_shake"))
	_name_edit.text = str(UISettings.get_value("player_name"))
	_loading_values = false


func _on_volume_changed(value: float, key: String, value_label: Label) -> void:
	value_label.text = "%d%%" % int(value)
	if _loading_values:
		return
	UISettings.set_value(key, value / 100.0)
	if key == "sfx_volume":
		UIAudio.play_sfx("ring")  # preview the new SFX volume
	settings_changed.emit(UISettings.values.duplicate())


func _on_toggle(pressed: bool, key: String) -> void:
	if _loading_values:
		return
	UISettings.set_value(key, pressed)
	settings_changed.emit(UISettings.values.duplicate())


func _save_name() -> void:
	var clean := _name_edit.text.strip_edges().left(16)
	if clean == "":
		clean = "Player"
	_name_edit.text = clean
	if clean != str(UISettings.get_value("player_name")):
		UISettings.set_value("player_name", clean)
		settings_changed.emit(UISettings.values.duplicate())


func _on_reset() -> void:
	UISettings.reset_to_defaults()
	_load_into_controls()
	UIAnimator.pop(_panel, 1.03)
	settings_changed.emit(UISettings.values.duplicate())
