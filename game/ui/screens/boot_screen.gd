extends Control
## Studio-style intro: ring ignites, logo resolves, "press any button". Refreshes a saved session in
## the background so the main menu can show account state immediately.

var _logo: GameLogo
var _prompt: Label
var _ready_for_input := false
var _t := 0.0

func _ready() -> void:
	# Layout: res://ui/scenes/boot.tscn (Logo, PressPrompt, VersionLabel).
	_logo = %Logo
	_prompt = %PressPrompt
	%VersionLabel.text = "v%s · %s" % [GameConfig.version, GameConfig.build_channel]
	_prompt.modulate.a = 0.0
	_logo.modulate.a = 0.0
	_logo.scale = Vector2(0.85, 0.85)
	var tw := create_tween()
	tw.tween_interval(0.2)
	tw.tween_callback(func() -> void: Audio.sfx(&"logo"))
	tw.tween_property(_logo, "modulate:a", 1.0, 0.6)
	tw.parallel().tween_property(_logo, "scale", Vector2.ONE, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void: _ready_for_input = true)
	_logo.resized.connect(func() -> void: _logo.pivot_offset = _logo.size * 0.5)
	Audio.play_music(&"menu")
	if not Api.refresh_token.is_empty():
		Api.refresh()

func _process(delta: float) -> void:
	_t += delta
	if _ready_for_input:
		_prompt.modulate.a = 0.55 + 0.45 * sin(_t * 4.0)

func _input(event: InputEvent) -> void:
	if not _ready_for_input:
		return
	var pressed: bool = (event is InputEventKey and event.pressed and not event.echo) \
		or (event is InputEventMouseButton and event.pressed) \
		or (event is InputEventJoypadButton and event.pressed)
	if pressed:
		_ready_for_input = false
		get_viewport().set_input_as_handled()
		Audio.sfx(&"ui_select")
		Router.goto(&"main_menu", {}, false)
