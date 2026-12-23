extends ScreenBase
## Character select: animated previews, real stat ratings derived from tuning data, ability details,
## selection burst. `setup({"next": &"level_select"})` continues the PLAY flow after confirming.

var _next: StringName = &""
var _cards: Dictionary = {} # id -> {panel, emblem, preview, button}

func setup(params: Dictionary) -> void:
	_next = params.get("next", &"")

func _ready() -> void:
	# Layout: res://ui/scenes/character_select.tscn. Two cards (Bolt, Umbra); this script fills in the
	# live racer data and wires the SELECT buttons.
	wire_back(%BackButton)
	var first: Button
	var i := 0
	for c in Registry.characters():
		var k := "Bolt" if i == 0 else "Umbra"
		_setup_card(c, k)
		if first == null:
			first = _cards[c.id]["button"]
		i += 1
	_refresh()
	focus_first(_cards[GameState.character_id]["button"] if _cards.has(GameState.character_id) else first)

func _n(k: String, part: String) -> Node:
	return get_node("%" + k + part)

func _setup_card(c: CharacterStats, k: String) -> void:
	var accent := Palette.character_color(c.id)
	var panel: PanelContainer = _n(k, "Card")
	(_n(k, "Emblem") as RingEmblem).rim_color = accent
	var title: Label = _n(k, "Name")
	title.text = c.display_name.to_upper()
	title.label_settings = Palette.label(40, accent.lightened(0.3), true, 0, true)
	(_n(k, "Species") as Label).text = c.species + " — \"" + c.tagline + "\""
	var prev: CharacterPreview = _n(k, "Preview")
	prev.set_stats(c)
	(_n(k, "StatSpeed") as StatBar).set_value(c.rating_speed())
	(_n(k, "StatAccel") as StatBar).set_value(c.rating_accel())
	(_n(k, "StatControl") as StatBar).set_value(c.rating_control())
	(_n(k, "StatJump") as StatBar).set_value(c.rating_jump())
	var traits := "Charge Roll · " if c.can_charge_roll else "Air Dash · "
	traits += "Heavy landing" if c.gravity > 1600 else "Light & bouncy"
	(_n(k, "Traits") as Label).text = traits
	(_n(k, "AbilityName") as Label).text = c.ability_name.to_upper()
	(_n(k, "AbilityText") as Label).text = c.ability_description
	(_n(k, "Description") as Label).text = c.description
	var btn: RingButton = _n(k, "SelectButton")
	btn.pressed.connect(_select.bind(c.id))
	btn.focus_entered.connect(func() -> void: prev.state = &"run")
	btn.focus_exited.connect(func() -> void: prev.state = &"idle")
	btn.mouse_entered.connect(func() -> void: prev.state = &"run")
	btn.mouse_exited.connect(func() -> void: prev.state = &"idle" if not btn.has_focus() else &"run")
	_cards[c.id] = {"panel": panel, "emblem": _n(k, "Emblem"), "preview": prev, "button": btn}
	UiKit.tween_in(panel, 0.1 * _cards.size(), Vector2(0, 30))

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
