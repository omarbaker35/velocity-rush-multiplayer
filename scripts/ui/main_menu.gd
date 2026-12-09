## Main Menu - Single Player / Multiplayer / Settings / Exit Game.
## Role 1 (UI). Emits signals; navigates by itself only when auto_navigate is true.
class_name MainMenuScreen
extends UIScreen

signal single_player_pressed
signal multiplayer_pressed
signal settings_pressed
signal exit_pressed

@onready var _logo: TextureRect = %Logo
@onready var _menu_panel: PanelContainer = %MenuPanel
@onready var _single_button: Button = %SinglePlayerButton
@onready var _multi_button: Button = %MultiplayerButton
@onready var _settings_button: Button = %SettingsButton
@onready var _exit_button: Button = %ExitButton
@onready var _settings_overlay: SettingsMenu = %Settings
@onready var _logo_animation: AnimationPlayer = %LogoAnimation
@onready var _footer: Label = %Footer


func _ready() -> void:
	UISettings.apply_all()
	UIAudio.play_music("menu")
	setup_button_feedback()
	_exit_button.set_meta("sfx", "back")
	_single_button.set_meta("sfx", "confirm")
	_multi_button.set_meta("sfx", "confirm")

	_single_button.pressed.connect(_on_single_player)
	_multi_button.pressed.connect(_on_multiplayer)
	_settings_button.pressed.connect(_on_settings)
	_exit_button.pressed.connect(_on_exit)
	_settings_overlay.closed.connect(_on_settings_closed)
	_settings_overlay.hide()

	# Exit makes no sense in a browser build.
	if OS.has_feature("web"):
		_exit_button.hide()

	if play_entrance_animation:
		_play_entrance()
	_single_button.grab_focus()


func _play_entrance() -> void:
	# Logo drops in, then the buttons appear one by one (Tween),
	# then the AnimationPlayer keeps the logo gently bouncing.
	_logo.pivot_offset = _logo.size / 2.0
	_logo.scale = Vector2(0.6, 0.6)
	_logo.modulate.a = 0.0
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_logo, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(_logo, "modulate:a", 1.0, 0.3)
	tween.chain().tween_callback(_logo_animation.play.bind("logo_idle"))
	UIAnimator.slide_in(_menu_panel, Vector2(0, 80), 0.5, 0.25)
	UIAnimator.stagger_in(_menu_panel.get_child(0).get_children(), 0.07, 0.4)
	UIAnimator.fade_in(_footer, 0.5, 0.8)


func _on_single_player() -> void:
	single_player_pressed.emit()
	if auto_navigate:
		UIRouter.start_single_player()


func _on_multiplayer() -> void:
	multiplayer_pressed.emit()
	if auto_navigate:
		UIRouter.open_lobby()


func _on_settings() -> void:
	settings_pressed.emit()
	_settings_overlay.open()


func _on_settings_closed() -> void:
	_settings_button.grab_focus()


func _on_exit() -> void:
	exit_pressed.emit()
	if auto_navigate:
		get_tree().quit()
