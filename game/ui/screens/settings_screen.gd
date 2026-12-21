extends ScreenBase
## Settings: Audio, Video, Controls (rebinding), Accessibility, Language. Every control applies
## immediately and persists to user://settings.cfg.

var _tabs: TabContainer
var _bind_buttons: Dictionary = {}
var _waiting_action: StringName = &""

func _ready() -> void:
	var root := UiKit.vbox(16)
	content.add_child(root)
	var top := UiKit.hbox()
	top.add_child(UiKit.header("SETTINGS", "Changes apply instantly and are saved automatically."))
	top.add_child(UiKit.spacer())
	top.add_child(back_button())
	root.add_child(top)
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_tabs)
	_tabs.add_child(_audio_tab())
	_tabs.add_child(_video_tab())
	_tabs.add_child(_controls_tab())
	_tabs.add_child(_access_tab())
	_tabs.add_child(_language_tab())
	_tabs.add_child(_credits_tab())
	for i in _tabs.get_tab_count():
		_tabs.set_tab_title(i, ["AUDIO", "VIDEO", "CONTROLS", "ACCESSIBILITY", "LANGUAGE", "CREDITS"][i])
	focus_first(_tabs.get_tab_bar())

func _page(name: String) -> VBoxContainer:
	var v := UiKit.vbox(14)
	v.name = name
	return v

func _row(page: Control, title: String, control: Control, hint := "") -> void:
	var r := UiKit.hbox(20)
	var l := UiKit.label(title, 20, Palette.WHITE)
	l.custom_minimum_size.x = 280
	r.add_child(l)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL if control is HSlider else Control.SIZE_SHRINK_BEGIN
	r.add_child(control)
	if not hint.is_empty():
		r.add_child(UiKit.label(hint, 15, Palette.TEXT_DIM))
	page.add_child(r)

func _slider(value: float, min_v: float, max_v: float, step: float, on_change: Callable, fmt := "%d%%", mult := 100.0) -> HBoxContainer:
	var box := UiKit.hbox(12)
	box.custom_minimum_size.x = 520
	var s := HSlider.new()
	s.min_value = min_v
	s.max_value = max_v
	s.step = step
	s.value = value
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var v := UiKit.label(fmt % (value * mult), 18, Palette.GOLD, true)
	v.custom_minimum_size.x = 80
	s.value_changed.connect(func(x: float) -> void:
		v.text = fmt % (x * mult)
		on_change.call(x)
		Settings.save_settings())
	s.drag_ended.connect(func(_c: bool) -> void: Audio.sfx(&"ui_move"))
	box.add_child(s)
	box.add_child(v)
	return box

func _check(value: bool, on_change: Callable) -> CheckButton:
	var c := CheckButton.new()
	c.button_pressed = value
	c.toggled.connect(func(on: bool) -> void:
		Audio.sfx(&"ui_select")
		on_change.call(on)
		Settings.save_settings())
	return c

func _audio_tab() -> Control:
	var p := _page("Audio")
	_row(p, "Master Volume", _slider(Settings.master_volume, 0, 1, 0.05, func(x: float) -> void: Settings.master_volume = x; Settings.apply_audio()))
	_row(p, "Music", _slider(Settings.music_volume, 0, 1, 0.05, func(x: float) -> void: Settings.music_volume = x; Settings.apply_audio()))
	_row(p, "Sound Effects", _slider(Settings.sfx_volume, 0, 1, 0.05, func(x: float) -> void: Settings.sfx_volume = x; Settings.apply_audio(); Audio.sfx(&"ring")))
	return p

func _video_tab() -> Control:
	var p := _page("Video")
	_row(p, "Fullscreen", _check(Settings.fullscreen, func(on: bool) -> void: Settings.fullscreen = on; Settings.apply_video()))
	_row(p, "V-Sync", _check(Settings.vsync, func(on: bool) -> void: Settings.vsync = on; Settings.apply_video()))
	var res := OptionButton.new()
	for i in Settings.RESOLUTIONS.size():
		var r: Vector2i = Settings.RESOLUTIONS[i]
		res.add_item("%d × %d" % [r.x, r.y], i)
		if r == Settings.resolution:
			res.select(i)
	res.item_selected.connect(func(i: int) -> void:
		Settings.resolution = Settings.RESOLUTIONS[i]
		Settings.apply_video()
		Settings.save_settings())
	_row(p, "Resolution", res, "Windowed mode")
	var fps := OptionButton.new()
	var caps := [0, 60, 120, 144, 240]
	for i in caps.size():
		fps.add_item("Unlimited" if caps[i] == 0 else str(caps[i]), i)
		if caps[i] == Settings.max_fps:
			fps.select(i)
	fps.item_selected.connect(func(i: int) -> void:
		Settings.max_fps = caps[i]
		Settings.apply_video()
		Settings.save_settings())
	_row(p, "Frame Limit", fps)
	_row(p, "Show FPS", _check(Settings.show_fps, func(on: bool) -> void: Settings.show_fps = on))
	return p

func _controls_tab() -> Control:
	var p := _page("Controls")
	p.add_child(UiKit.label("Select an action, then press the new key. Gamepads use fixed bindings (A jump, X ability, Start pause).", 16, Palette.TEXT_DIM))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 30)
	grid.add_theme_constant_override("v_separation", 10)
	p.add_child(grid)
	for action in Settings.ACTIONS:
		var l := UiKit.label(Settings.ACTION_LABELS[action], 20)
		l.custom_minimum_size.x = 260
		grid.add_child(l)
		var b := UiKit.small_button(Settings.key_name(action))
		b.custom_minimum_size.x = 220
		b.pressed.connect(_start_rebind.bind(action))
		grid.add_child(b)
		_bind_buttons[action] = b
	var reset := UiKit.small_button("RESET CONTROLS")
	reset.custom_minimum_size.x = 260
	reset.pressed.connect(func() -> void:
		Settings.reset_controls()
		_refresh_binds()
		Events.toast.emit("Controls reset to defaults", &"info"))
	p.add_child(reset)
	return p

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

func _access_tab() -> Control:
	var p := _page("Accessibility")
	_row(p, "Screen Shake", _slider(Settings.screen_shake, 0, 1, 0.1, func(x: float) -> void: Settings.screen_shake = x))
	_row(p, "Reduced Motion", _check(Settings.reduced_motion, func(on: bool) -> void: Settings.reduced_motion = on), "Calmer menus, fewer particles and trails")
	_row(p, "High-Contrast HUD", _check(Settings.high_contrast, func(on: bool) -> void: Settings.high_contrast = on), "Solid HUD backplates")
	_row(p, "UI Scale", _slider(Settings.ui_scale, 0.75, 1.5, 0.05, func(x: float) -> void: Settings.ui_scale = x; Settings.apply_video(), "%d%%"))
	return p

func _language_tab() -> Control:
	var p := _page("Language")
	var opt := OptionButton.new()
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
	_row(p, "LANGUAGE", opt)
	p.add_child(UiKit.wrap_label("Menus and HUD call-outs are translated. ORBIT AI answers in the language you write to it.", 16, Palette.TEXT_DIM))
	return p

## Credits and third-party notices. Distributing a Godot game requires shipping the engine's MIT
## license and its third-party notices; the fonts' OFL texts ship in res://ui/fonts/.
func _credits_tab() -> Control:
	var page := _page("Credits")
	page.add_child(UiKit.wrap_label("Velocity Rush — original game. Characters, levels, art and audio were created for this project (procedurally, in code). See LICENSING.md.", 17, Palette.WHITE))
	var text := RichTextLabel.new()
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text.bbcode_enabled = false
	text.selection_enabled = true
	text.focus_mode = Control.FOCUS_ALL
	text.add_theme_font_size_override("normal_font_size", 14)
	text.text = credits_text()
	page.add_child(text)
	return page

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
