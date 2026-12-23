extends ScreenBase
## Character select: animated previews, real stat ratings derived from tuning data, ability details,
## selection burst. `setup({"next": &"level_select"})` continues the PLAY flow after confirming.

var _next: StringName = &""
var _cards: Dictionary = {} # id -> {panel, emblem, preview, button}

func setup(params: Dictionary) -> void:
	_next = params.get("next", &"")

func _ready() -> void:
	var root := UiKit.vbox(12)
	content.add_child(root)
	var top := UiKit.hbox()
	top.add_child(UiKit.header("CHARACTER SELECT", "Two racers, two completely different ways to move."))
	top.add_child(UiKit.spacer())
	top.add_child(back_button())
	root.add_child(top)
	var row := UiKit.hbox(36)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(row)
	var first: Button
	for c in Registry.characters():
		var card := _card(c)
		row.add_child(card)
		if first == null:
			first = _cards[c.id]["button"]
	_refresh()
	focus_first(_cards[GameState.character_id]["button"] if _cards.has(GameState.character_id) else first)

func _card(c: CharacterStats) -> Control:
	var accent := Palette.character_color(c.id)
	var panel := UiKit.panel(accent)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col := UiKit.vbox(7)
	panel.add_child(col)
	var head := UiKit.hbox(14)
	var emblem := RingEmblem.new()
	emblem.custom_minimum_size = Vector2(54, 54)
	emblem.rim_color = accent
	head.add_child(emblem)
	var names := UiKit.vbox(0)
	names.add_child(UiKit.label(c.display_name.to_upper(), 40, accent.lightened(0.3), true))
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_child(UiKit.wrap_label(c.species + " — \"" + c.tagline + "\"", 16, Palette.TEXT_DIM))
	head.add_child(names)
	col.add_child(head)
	var body := UiKit.hbox(16)
	col.add_child(body)
	var prev := CharacterPreview.new()
	prev.set_stats(c)
	prev.scale_factor = 2.2
	prev.custom_minimum_size = Vector2(170, 176)
	body.add_child(prev)
	var stats_col := UiKit.vbox(8)
	stats_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(stats_col)
	stats_col.add_child(StatBar.make("SPEED", c.rating_speed(), accent))
	stats_col.add_child(StatBar.make("ACCEL", c.rating_accel(), accent))
	stats_col.add_child(StatBar.make("AIR CTRL", c.rating_control(), accent))
	stats_col.add_child(StatBar.make("JUMP", c.rating_jump(), accent))
	var traits := "Charge Roll · " if c.can_charge_roll else "Air Dash · "
	traits += "Heavy landing" if c.gravity > 1600 else "Light & bouncy"
	stats_col.add_child(UiKit.label(traits, 15, Palette.GOLD_LIGHT))
	col.add_child(HSeparator.new())
	var ab := UiKit.hbox(10)
	ab.add_child(UiKit.label("ABILITY", 16, Palette.TEXT_DIM, true))
	ab.add_child(UiKit.label(c.ability_name.to_upper(), 20, Palette.GOLD, true))
	col.add_child(ab)
	var desc := UiKit.wrap_label(c.ability_description, 17, Palette.WHITE)
	col.add_child(desc)
	var d2 := UiKit.wrap_label(c.description, 15, Palette.TEXT_DIM)
	col.add_child(d2)
	var btn := RingButton.make("SELECT", accent, 220.0, 52.0)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.pressed.connect(_select.bind(c.id))
	btn.focus_entered.connect(func() -> void: prev.state = &"run")
	btn.focus_exited.connect(func() -> void: prev.state = &"idle")
	btn.mouse_entered.connect(func() -> void: prev.state = &"run")
	btn.mouse_exited.connect(func() -> void: prev.state = &"idle" if not btn.has_focus() else &"run")
	col.add_child(btn)
	_cards[c.id] = {"panel": panel, "emblem": emblem, "preview": prev, "button": btn}
	UiKit.tween_in(panel, 0.1 * _cards.size(), Vector2(0, 30))
	return panel

func _select(id: StringName) -> void:
	GameState.character_id = id
	GameState.save_progress()
	Audio.sfx(&"select_char")
	_refresh()
	Events.toast.emit("%s selected" % Registry.character(id).display_name, &"gold")
	if _next != &"":
		await get_tree().create_timer(0.35).timeout
		Router.goto(_next, {"mode": "play"}, false)

func _refresh() -> void:
	for id in _cards:
		var c: Dictionary = _cards[id]
		var sel: bool = id == GameState.character_id
		(c["emblem"] as RingEmblem).selected = sel
		(c["button"] as Button).text = "SELECTED" if sel else "SELECT"
		var accent := Palette.character_color(id)
		var sb := UiTheme.box(Color(Palette.NAVY, 0.94), Palette.GOLD if sel else Color(accent, 0.6), 3 if sel else 2, 14, 24 if sel else 10, Color(Palette.GOLD, 0.35) if sel else Color(0, 0, 0, 0.45))
		sb.content_margin_left = 24
		sb.content_margin_right = 24
		sb.content_margin_top = 20
		sb.content_margin_bottom = 20
		(c["panel"] as PanelContainer).add_theme_stylebox_override("panel", sb)
