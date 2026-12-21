class_name Hud
extends CanvasLayer
## In-race HUD: rings, score, timer, lives/health, energy (boost / rift), ability cooldown,
## standings, connection state, centre call-outs and speed lines.

var level: Level
var player: Player
var online := false

var _rings_label: Label
var _ring_emblem: RingEmblem
var _score_label: Label
var _time_label: Label
var _lives_label: Label
var _health: HBoxContainer
var _energy: EnergyMeter
var _standings: VBoxContainer
var _net_label: Label
var _callout: Label
var _speed_lines: SpeedLines
var _last_rings := -1
var _flash := 0.0

func _ready() -> void:
	layer = 10
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_speed_lines = SpeedLines.new()
	root.add_child(_speed_lines)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	root.add_child(margin)

	# Top-left: rings / score
	var tl := _plate()
	tl.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tl.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	margin.add_child(tl)
	var tlc := UiKit.vbox(2)
	tl.add_child(tlc)
	var rrow := UiKit.hbox(10)
	_ring_emblem = RingEmblem.new()
	_ring_emblem.custom_minimum_size = Vector2(46, 46)
	_ring_emblem.spin_speed = 0.6
	rrow.add_child(_ring_emblem)
	_rings_label = UiKit.label("0", 44, Palette.GOLD, true)
	_rings_label.label_settings = Palette.label(44, Palette.GOLD, true, 8)
	_rings_label.custom_minimum_size.x = 90
	rrow.add_child(_rings_label)
	tlc.add_child(rrow)
	_score_label = UiKit.label("SCORE 0", 20, Palette.WHITE, true)
	tlc.add_child(_score_label)

	# Top-centre: timer
	_time_label = Label.new()
	_time_label.label_settings = Palette.label(40, Palette.WHITE, true, 8)
	_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_time_label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_time_label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	margin.add_child(_time_label)

	# Top-right: lives, health, connection
	var tr := UiKit.vbox(6)
	tr.size_flags_horizontal = Control.SIZE_SHRINK_END
	tr.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	tr.alignment = BoxContainer.ALIGNMENT_END
	margin.add_child(tr)
	var lp := _plate()
	tr.add_child(lp)
	var lrow := UiKit.hbox(10)
	lp.add_child(lrow)
	_health = UiKit.hbox(4)
	lrow.add_child(_health)
	_lives_label = UiKit.label("", 22, Palette.WHITE, true)
	lrow.add_child(_lives_label)
	_net_label = UiKit.label("", 16, Palette.SUCCESS, true, HORIZONTAL_ALIGNMENT_RIGHT)
	tr.add_child(_net_label)
	_standings = UiKit.vbox(4)
	tr.add_child(_standings)

	# Bottom-left: energy / ability
	_energy = EnergyMeter.new()
	_energy.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_energy.size_flags_vertical = Control.SIZE_SHRINK_END
	margin.add_child(_energy)

	# Centre call-out
	_callout = Label.new()
	_callout.set_anchors_preset(Control.PRESET_CENTER)
	_callout.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_callout.grow_vertical = Control.GROW_DIRECTION_BOTH
	_callout.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_callout.label_settings = Palette.label(96, Palette.GOLD, true, 16)
	_callout.modulate.a = 0.0
	root.add_child(_callout)

func bind(p_level: Level, p_player: Player, p_online: bool) -> void:
	level = p_level
	player = p_player
	online = p_online
	_energy.player = p_player
	for i in Player.MAX_HEALTH:
		var cell := HealthCell.new()
		cell.index = i
		cell.hud = self
		_health.add_child(cell)
	if player:
		player.hurt.connect(func(_p: Player) -> void: _flash = 1.0; Events.camera_shake.emit(8.0, 0.25))
		player.checkpoint_reached.connect(func(_p: Player, _i: int) -> void: callout("CHECKPOINT", Palette.CYAN, 48))

func _plate() -> PanelContainer:
	var p := PanelContainer.new()
	var hc := Settings.high_contrast
	var sb := UiTheme.box(Color(Palette.NAVY_DEEP, 0.92 if hc else 0.62), Color(Palette.GOLD, 0.9 if hc else 0.45), 2, 12, 0)
	sb.skew = Vector2(0.1, 0)
	sb.content_margin_left = 18
	sb.content_margin_right = 22
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

## Big centre text with a punchy scale-in.
func callout(text: String, color: Color = Palette.GOLD, size_px := 96, hold := 0.7) -> void:
	_callout.text = tr(text)
	_callout.label_settings = Palette.label(size_px, color, true, 16)
	_callout.pivot_offset = _callout.size * 0.5
	_callout.modulate.a = 1.0
	_callout.scale = Vector2(1.6, 1.6) if not Settings.reduced_motion else Vector2.ONE
	var tw := create_tween()
	tw.tween_property(_callout, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(hold)
	tw.tween_property(_callout, "modulate:a", 0.0, 0.3)

func _process(delta: float) -> void:
	if level == null:
		return
	_time_label.text = Scoring.format_time(level.race_time_ms())
	if player and is_instance_valid(player):
		if player.rings != _last_rings:
			if player.rings > _last_rings and _last_rings >= 0:
				_rings_label.scale = Vector2(1.25, 1.25)
				create_tween().tween_property(_rings_label, "scale", Vector2.ONE, 0.15)
			_last_rings = player.rings
			_rings_label.text = str(player.rings)
		_rings_label.pivot_offset = _rings_label.size * Vector2(0.2, 0.5)
		var zero_blink := player.rings == 0 and int(Time.get_ticks_msec() / 300) % 2 == 0
		_rings_label.modulate = Palette.RED if (zero_blink or _flash > 0.0) else Color.WHITE
		_score_label.text = "SCORE %d" % (player.rings * Scoring.RING_POINTS + player.enemies * Scoring.ENEMY_POINTS)
		_lives_label.text = "∞" if player.unlimited_lives else "× %d" % maxi(player.lives, 0)
		_speed_lines.intensity = clampf((player.velocity.length() - player.stats.top_speed * 0.9) / 500.0, 0.0, 1.0) * Settings.motion_scale()
		_speed_lines.color = player.stats.trail_color
	_flash = maxf(_flash - delta * 2.0, 0.0)
	_update_standings()
	if online:
		var st := Net.state
		var ms := Net.rtt_ms()
		if st == &"reconnecting":
			_net_label.text = "RECONNECTING…"
			_net_label.modulate = Palette.WARNING
		elif st != &"connected":
			_net_label.text = "OFFLINE"
			_net_label.modulate = Palette.RED
		else:
			var bars := "▮▮▮▮" if ms < 60 else ("▮▮▮▯" if ms < 120 else ("▮▮▯▯" if ms < 200 else "▮▯▯▯"))
			_net_label.text = "%s  %d ms" % [bars, ms]
			_net_label.modulate = Palette.SUCCESS if ms < 120 else (Palette.WARNING if ms < 200 else Palette.RED)

func _update_standings() -> void:
	if level.players.size() < 2:
		_standings.visible = false
		return
	_standings.visible = true
	var order := level.standings()
	while _standings.get_child_count() < order.size():
		var l := UiKit.label("", 17, Palette.WHITE, true, HORIZONTAL_ALIGNMENT_RIGHT)
		_standings.add_child(l)
	for i in _standings.get_child_count():
		var l: Label = _standings.get_child(i)
		if i >= order.size():
			l.text = ""
			continue
		var p := order[i]
		var tag := " ✔" if p.has_finished else ""
		l.text = "%d  %s%s" % [i + 1, p.display_name, tag]
		l.modulate = Palette.GOLD if p == player else Palette.character_color(p.stats.id).lightened(0.4)


class HealthCell extends Control:
	var index := 0
	var hud: Hud
	func _ready() -> void:
		custom_minimum_size = Vector2(22, 26)
	func _process(_d: float) -> void:
		queue_redraw()
	func _draw() -> void:
		var on: bool = hud.player != null and hud.player.health > index
		var c := Vector2(11, 13)
		var pts := PackedVector2Array()
		for k in 6:
			var a := PI / 6.0 + k * TAU / 6.0
			pts.append(c + Vector2(cos(a), sin(a)) * 11.0)
		draw_colored_polygon(pts, Palette.CYAN if on else Color(Palette.NAVY_LIGHT, 0.9))
		pts.append(pts[0])
		draw_polyline(pts, Palette.WHITE if on else Color(Palette.TEXT_DIM, 0.5), 2.0, true)


class EnergyMeter extends Control:
	var player: Player
	var _shown := 0.0
	func _ready() -> void:
		custom_minimum_size = Vector2(330, 64)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(delta: float) -> void:
		if player and is_instance_valid(player):
			_shown = lerpf(_shown, player.energy / player.stats.energy_max, 1.0 - exp(-delta * 12.0))
		queue_redraw()
	func _draw() -> void:
		if player == null or not is_instance_valid(player):
			return
		var s := player.stats
		var font := Palette.display_font()
		var col := s.trail_color
		draw_string_outline(font, Vector2(4, 20), s.ability_name.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 6, Palette.NAVY_DEEP)
		draw_string(font, Vector2(4, 20), s.ability_name.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Palette.WHITE)
		var bar := Rect2(4, 30, 300, 22)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(Palette.NAVY_DEEP, 0.75)
		sb.border_color = Color(Palette.GOLD, 0.6)
		sb.set_border_width_all(2)
		sb.skew = Vector2(0.35, 0)
		sb.set_corner_radius_all(3)
		draw_style_box(sb, bar)
		var fill := Rect2(bar.position + Vector2(4, 4), Vector2((bar.size.x - 8) * _shown, bar.size.y - 8))
		var fb := StyleBoxFlat.new()
		var active := player.boosting or player.dashing
		fb.bg_color = col.lightened(0.3) if active else col
		fb.skew = Vector2(0.35, 0)
		draw_style_box(fb, fill)
		# Threshold ticks: boost start threshold / dash cost multiples.
		if s.ability_kind == &"boost":
			var x := bar.position.x + 4 + (bar.size.x - 8) * (s.boost_min_energy / s.energy_max)
			draw_line(Vector2(x, bar.position.y + 2), Vector2(x, bar.end.y - 2), Palette.WHITE, 2.0)
		else:
			var n := int(s.energy_max / s.dash_cost)
			for k in range(1, n + 1):
				var x2 := bar.position.x + 4 + (bar.size.x - 8) * (k * s.dash_cost / s.energy_max)
				draw_line(Vector2(x2, bar.position.y + 2), Vector2(x2, bar.end.y - 2), Color(Palette.WHITE, 0.6), 2.0)
			# Cooldown ring
			var ready := player.dash_cooldown <= 0.0 and player.energy >= s.dash_cost
			var c := Vector2(316, 41)
			draw_arc(c, 10.0, 0, TAU, 24, Color(Palette.NAVY_DEEP, 0.8), 5.0, true)
			var frac := 1.0 - player.dash_cooldown / s.dash_cooldown
			draw_arc(c, 10.0, -PI / 2.0, -PI / 2.0 + TAU * frac, 24, col if ready else Palette.TEXT_DIM, 4.0, true)
		var key := Settings.key_name(&"ability")
		draw_string(font, Vector2(bar.end.x - 70, 20), "[%s]" % key, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.TEXT_DIM)


class SpeedLines extends Control:
	var intensity := 0.0
	var color := Palette.CYAN
	var _rng := RandomNumberGenerator.new()
	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(_d: float) -> void:
		queue_redraw()
	func _draw() -> void:
		if intensity <= 0.01:
			return
		var n := int(18 * intensity)
		for i in n:
			var y := _rng.randf() * size.y
			var edge := minf(y, size.y - y) / (size.y * 0.5)
			if edge > 0.45 and _rng.randf() < 0.7:
				continue
			var x := _rng.randf() * size.x
			var len := 80.0 + _rng.randf() * 200.0 * intensity
			draw_line(Vector2(x, y), Vector2(x - len, y), Color(color.lightened(0.5), 0.18 * intensity), 2.0)
