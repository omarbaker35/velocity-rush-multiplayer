extends ScreenBase
## Settings: Audio, Video, Controls (rebinding), Accessibility, Language. Every control applies
## immediately and persists to user://settings.cfg.

var _bind_buttons: Dictionary = {}
var _waiting_action: StringName = &""

func _ready() -> void:
	# Layout: res://ui/scenes/settings.tscn (six tabs of labelled rows). This script puts the current
	# values into the controls and connects them; rows are found by the label on their left.
	wire_back(%BackButton)
	_wire_audio()
	_wire_video()
	_wire_controls()
	_wire_access()
	_wire_language()
	(%Credits.get_child(1) as RichTextLabel).text = credits_text()
	focus_first((%Tabs as TabContainer).get_tab_bar())

## The control on the row whose title label reads `title`.
func _ctl(page: Node, title: String) -> Control:
	for r in page.get_children():
		if r is HBoxContainer and r.get_child_count() > 1 and r.get_child(0) is Label and (r.get_child(0) as Label).text == title:
			return r.get_child(1)
	push_error("settings row not found: " + title)
	return null

func _slider(page: Node, title: String, value: float, on_change: Callable, fmt := "%d%%", mult := 100.0) -> void:
	var box := _ctl(page, title)
	var s: HSlider = box.get_child(0)
	var v: Label = box.get_child(1)
	s.set_value_no_signal(value)
	v.text = fmt % (value * mult)
	s.value_changed.connect(func(x: float) -> void:
		v.text = fmt % (x * mult)
		on_change.call(x)
		Settings.save_settings())
	s.drag_ended.connect(func(_c: bool) -> void: Audio.sfx(&"ui_move"))

func _check(page: Node, title: String, value: bool, on_change: Callable) -> void:
	var c := _ctl(page, title) as CheckButton
	c.set_pressed_no_signal(value)
	c.toggled.connect(func(on: bool) -> void:
		Audio.sfx(&"ui_select")
		on_change.call(on)
		Settings.save_settings())

func _wire_audio() -> void:
	_slider(%Audio, "Master Volume", Settings.master_volume, func(x: float) -> void: Settings.master_volume = x; Settings.apply_audio())
	_slider(%Audio, "Music", Settings.music_volume, func(x: float) -> void: Settings.music_volume = x; Settings.apply_audio())
	_slider(%Audio, "Sound Effects", Settings.sfx_volume, func(x: float) -> void: Settings.sfx_volume = x; Settings.apply_audio(); Audio.sfx(&"ring"))

func _wire_video() -> void:
	_check(%Video, "Fullscreen", Settings.fullscreen, func(on: bool) -> void: Settings.fullscreen = on; Settings.apply_video())
	_check(%Video, "V-Sync", Settings.vsync, func(on: bool) -> void: Settings.vsync = on; Settings.apply_video())
	var res := _ctl(%Video, "Resolution") as OptionButton
	res.clear()
	for i in Settings.RESOLUTIONS.size():
		var r: Vector2i = Settings.RESOLUTIONS[i]
		res.add_item("%d × %d" % [r.x, r.y], i)
		if r == Settings.resolution:
			res.select(i)
	res.item_selected.connect(func(i: int) -> void:
		Settings.resolution = Settings.RESOLUTIONS[i]
		Settings.apply_video()
		Settings.save_settings())
	var fps := _ctl(%Video, "Frame Limit") as OptionButton
	fps.clear()
	var caps := [0, 60, 120, 144, 240]
	for i in caps.size():
		fps.add_item("Unlimited" if caps[i] == 0 else str(caps[i]), i)
		if caps[i] == Settings.max_fps:
			fps.select(i)
	fps.item_selected.connect(func(i: int) -> void:
		Settings.max_fps = caps[i]
		Settings.apply_video()
		Settings.save_settings())
	_check(%Video, "Show FPS", Settings.show_fps, func(on: bool) -> void: Settings.show_fps = on)

func _wire_controls() -> void:
	var grid: GridContainer = %Controls.get_child(1)
	var i := 0
	for action in Settings.ACTIONS:
		var l: Label = grid.get_child(i * 2)
		l.text = Settings.ACTION_LABELS[action]
		var b: Button = grid.get_child(i * 2 + 1)
		UiKit.hook_small_button(b)
		b.text = Settings.key_name(action)
		b.pressed.connect(_start_rebind.bind(action))
		_bind_buttons[action] = b
		i += 1
	var reset: Button = %Controls.get_child(2)
	UiKit.hook_small_button(reset)
	reset.pressed.connect(func() -> void:
		Settings.reset_controls()
		_refresh_binds()
		Events.toast.emit("Controls reset to defaults", &"info"))

func _start_rebind(action: StringName) -> void:
	_waiting_action = action
	_bind_buttons[action].text = tr("Press a key…")

func _input(event: InputEvent) -> void:
	if _waiting_action == &"" or not (event is InputEventKey) or not event.pressed:
		return
	get_viewport().set_input_as_handled()
	var key := (event as InputEventKey).physical_keycode
	if key == KEY_ESCAPE and _waiting_action != &"pause":
		_waiting_action = &""
		_refresh_binds()
		return
	Settings.rebind(_waiting_action, key)
	Audio.sfx(&"ui_select")
	_waiting_action = &""
	_refresh_binds()

func _refresh_binds() -> void:
	for a in _bind_buttons:
		_bind_buttons[a].text = Settings.key_name(a)

func _wire_access() -> void:
	_slider(%Accessibility, "Screen Shake", Settings.screen_shake, func(x: float) -> void: Settings.screen_shake = x)
	_check(%Accessibility, "Reduced Motion", Settings.reduced_motion, func(on: bool) -> void: Settings.reduced_motion = on)
	_check(%Accessibility, "High-Contrast HUD", Settings.high_contrast, func(on: bool) -> void: Settings.high_contrast = on)
	_slider(%Accessibility, "UI Scale", Settings.ui_scale, func(x: float) -> void: Settings.ui_scale = x; Settings.apply_video(), "%d%%")

func _wire_language() -> void:
	var opt := _ctl(%Language, "LANGUAGE") as OptionButton
	opt.clear()
	var codes := Settings.LANGUAGES.keys()
	for i in codes.size():
		opt.add_item(Settings.LANGUAGES[codes[i]], i)
		if codes[i] == Settings.language:
			opt.select(i)
	opt.item_selected.connect(func(i: int) -> void:
		Settings.language = codes[i]
		TranslationServer.set_locale(Settings.language)
		Settings.save_settings()
		Events.settings_changed.emit())

## Credits and third-party notices (shown in the Credits tab). Distributing a Godot game requires
## shipping the engine's MIT license and its third-party notices; the fonts' OFL texts ship in res://ui/fonts/.
static func credits_text() -> String:
	var out := PackedStringArray()
	out.append("FONTS")
	for f in ["res://ui/fonts/OFL-RussoOne.txt", "res://ui/fonts/OFL-Exo2.txt"]:
		if FileAccess.file_exists(f):
			out.append(FileAccess.get_file_as_string(f))
	out.append("\nGODOT ENGINE\n" + Engine.get_license_text())
	out.append("\nTHIRD-PARTY COMPONENTS IN GODOT ENGINE")
	for c in Engine.get_copyright_info():
		var parts := PackedStringArray()
		for part in c.get("parts", []):
			parts.append("%s — %s" % [", ".join(part.get("copyright", [])), part.get("license", "")])
		out.append("• %s: %s" % [c.get("name", ""), "; ".join(parts)])
	var licenses := Engine.get_license_info()
	for name in licenses:
		out.append("\n%s\n%s" % [name, licenses[name]])
	return "\n".join(out)
