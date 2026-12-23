extends ScreenBase
## Cinematic main menu: logo, both racers on light pedestals, golden-ring navigation, live account
## and server status in the footer.

## The layout lives in res://ui/scenes/main_menu.tscn (open it in the Godot editor); this script only
## wires the buttons, fills in the racers and keeps the status line live.

@onready var _status: Label = %StatusLabel
@onready var _server_dot: ColorRect = %ServerDot
@onready var _menu: VBoxContainer = %Menu
var _buttons: Array[Button] = []

func _ready() -> void:
	Audio.play_music(&"menu")
	_attach_logo_animation(%Logo)
	var actions := {
		%PlayButton: func() -> void: Router.goto(&"level_select", {"mode": "play"}),
		%MultiplayerButton: func() -> void: Router.goto(&"lobby"),
		%CharacterButton: func() -> void: Router.goto(&"character_select"),
		%LevelsButton: func() -> void: Router.goto(&"level_select", {"mode": "browse"}),
		%AiButton: func() -> void: Router.goto(&"ai_chat"),
		%ProfileButton: func() -> void: Router.goto(&"profile"),
		%SettingsButton: func() -> void: Router.goto(&"settings"),
		%ExitButton: _quit,
	}
	var i := 0
	for b: Button in actions:
		b.pressed.connect(actions[b])
		_buttons.append(b)
		UiKit.tween_in(b, 0.05 * i, Vector2(0, 16))
		i += 1
	_hero(Registry.character(&"bolt"), %BoltHero, %BoltPreview, %BoltName, %BoltTagline, %BoltTimer, true)
	_hero(Registry.character(&"umbra"), %UmbraHero, %UmbraPreview, %UmbraName, %UmbraTagline, %UmbraTimer, false)
	%VersionLabel.text = "v%s · %s" % [GameConfig.version, GameConfig.build_channel]
	Events.auth_changed.connect(func(_l: bool) -> void: _refresh_status())
	_refresh_status()
	_check_server()
	focus_first(_buttons[0])

func on_back() -> void:
	pass # Root screen: Esc does nothing (EXIT is explicit).

func _hero(stats: CharacterStats, box: Control, prev: CharacterPreview, title: Label, tagline: Label, timer: Timer, left: bool) -> void:
	prev.set_stats(stats)
	title.text = stats.display_name.to_upper()
	title.label_settings = Palette.label(34, Palette.character_color(stats.id).lightened(0.25), true, 0, true)
	tagline.text = stats.tagline
	# Alternate idle/run poses so the presentation feels alive.
	timer.timeout.connect(func() -> void: prev.state = &"run" if prev.state == &"idle" else (&"ball" if randf() < 0.25 else &"idle"))
	UiKit.tween_in(box, 0.25, Vector2(-40 if left else 40, 0))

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
