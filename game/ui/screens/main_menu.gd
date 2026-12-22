extends ScreenBase
## Cinematic main menu: logo, both racers on light pedestals, golden-ring navigation, live account
## and server status in the footer.

var _status: Label
var _server_dot: ColorRect
var _buttons: Array[Button] = []

func _ready() -> void:
	Audio.play_music(&"menu")
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 0)
	content.add_child(root)

	var logo := GameLogo.new()
	logo.title_size = 72
	logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	root.add_child(logo)
	_attach_logo_animation(logo)

	var mid := HBoxContainer.new()
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.add_theme_constant_override("separation", 40)
	root.add_child(mid)

	mid.add_child(_hero(Registry.character(&"bolt"), true))
	var menu := UiKit.vbox(8)
	menu.alignment = BoxContainer.ALIGNMENT_CENTER
	menu.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_child(menu)
	var items := [
		["PLAY", Palette.GOLD, func() -> void: Router.goto(&"level_select", {"mode": "play"})],
		["MULTIPLAYER", Palette.CYAN, func() -> void: Router.goto(&"lobby")],
		["CHARACTER SELECT", Palette.BLUE, func() -> void: Router.goto(&"character_select")],
		["LEVEL SELECT", Palette.BLUE, func() -> void: Router.goto(&"level_select", {"mode": "browse"})],
		["AI ASSISTANT", Palette.CYAN, func() -> void: Router.goto(&"ai_chat")],
		["PROFILE", Palette.BLUE, func() -> void: Router.goto(&"profile")],
		["SETTINGS", Palette.BLUE, func() -> void: Router.goto(&"settings")],
		["EXIT", Palette.RED, _quit],
	]
	for i in items.size():
		var b := RingButton.make(items[i][0], items[i][1], 330.0, 50.0)
		b.pressed.connect(items[i][2])
		menu.add_child(b)
		_buttons.append(b)
		UiKit.tween_in(b, 0.05 * i, Vector2(0, 16))
	mid.add_child(_hero(Registry.character(&"umbra"), false))

	var foot := UiKit.hbox(14)
	root.add_child(foot)
	_server_dot = ColorRect.new()
	_server_dot.custom_minimum_size = Vector2(10, 10)
	_server_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_server_dot.color = Palette.TEXT_DIM
	foot.add_child(_server_dot)
	_status = UiKit.label("", 15, Palette.TEXT_DIM)
	foot.add_child(_status)
	foot.add_child(UiKit.spacer())
	foot.add_child(UiKit.label("v%s · %s" % [GameConfig.version, GameConfig.build_channel], 15, Palette.TEXT_DIM))
	Events.auth_changed.connect(func(_l: bool) -> void: _refresh_status())
	_refresh_status()
	_check_server()
	focus_first(_buttons[0])

func on_back() -> void:
	pass # Root screen: Esc does nothing (EXIT is explicit).

func _hero(stats: CharacterStats, left: bool) -> Control:
	var box := UiKit.vbox(4)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	var prev := CharacterPreview.new()
	prev.set_stats(stats)
	prev.scale_factor = 3.4
	prev.custom_minimum_size = Vector2(260, 300)
	prev.state = &"idle"
	box.add_child(prev)
	var name := UiKit.label(stats.display_name.to_upper(), 34, Palette.character_color(stats.id).lightened(0.25), true, HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(name)
	box.add_child(UiKit.label(stats.tagline, 16, Palette.TEXT_DIM, false, HORIZONTAL_ALIGNMENT_CENTER))
	# Alternate idle/run poses so the presentation feels alive.
	var t := Timer.new()
	t.wait_time = 2.6 if left else 3.1
	t.autostart = true
	t.timeout.connect(func() -> void: prev.state = &"run" if prev.state == &"idle" else (&"ball" if randf() < 0.25 else &"idle"))
	box.add_child(t)
	UiKit.tween_in(box, 0.25, Vector2(-40 if left else 40, 0))
	return box

func _refresh_status() -> void:
	if Api.is_logged_in():
		_status.text = "Signed in as %s" % Api.display_name()
	else:
		_status.text = "Offline profile — sign in from PROFILE for online play & leaderboards"

func _check_server() -> void:
	var res: Dictionary = await Api.get_json("/healthz", false)
	if not is_inside_tree():
		return
	_server_dot.color = Palette.SUCCESS if res.ok else Palette.RED
	_server_dot.tooltip_text = "Online services available" if res.ok else "Online services unreachable: %s" % res.error

## Idle "breathing" glow on the logo, driven by an AnimationPlayer (Tween handles the one-shot
## entrances elsewhere; AnimationPlayer owns this looping, editor-style animation).
func _attach_logo_animation(logo: Control) -> void:
	var anim := Animation.new()
	anim.length = 3.0
	anim.loop_mode = Animation.LOOP_LINEAR
	var track := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(track, NodePath(".:modulate"))
	anim.value_track_set_update_mode(track, Animation.UPDATE_CONTINUOUS)
	anim.track_insert_key(track, 0.0, Color(1, 1, 1, 1))
	anim.track_insert_key(track, 1.5, Color(1.25, 1.2, 1.0, 1))
	anim.track_insert_key(track, 3.0, Color(1, 1, 1, 1))
	var lib := AnimationLibrary.new()
	lib.add_animation(&"idle", anim)
	var player := AnimationPlayer.new()
	player.name = "LogoAnimation"
	player.add_animation_library(&"", lib)
	logo.add_child(player) # root_node defaults to the parent, so ".:modulate" targets the logo
	player.speed_scale = Settings.motion_scale()
	player.play(&"idle")

func _quit() -> void:
	await get_tree().create_timer(0.15).timeout
	get_tree().quit()
