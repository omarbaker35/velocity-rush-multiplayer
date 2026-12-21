class_name PlayerVisual
extends Node2D
## Presentation for a Player: procedural vector character (or licensed SpriteFrames when supplied),
## speed trail, dust, boost aura and dash afterimages. Reads Player state; never mutates it.

var player: Player
var _phase := 0.0
var _spin := 0.0
var _tilt := 0.0
var _trail: SpeedTrail
var _dust: CPUParticles2D
var _sprite: AnimatedSprite2D
var _afterimages: Array = []
var _was_dashing := false
var _squash := 0.0
var _scarf_phase := 0.0
var preview_mode := false ## menus: draw without a live physics body
var preview_state: StringName = &"idle"
var preview_stats: CharacterStats

func stats() -> CharacterStats:
	return player.stats if player else preview_stats

func _ready() -> void:
	z_index = 5
	if player and player.stats.sprite_frames:
		_sprite = AnimatedSprite2D.new()
		_sprite.sprite_frames = player.stats.sprite_frames
		_sprite.position = Vector2(0, -28)
		add_child(_sprite)
	if not preview_mode:
		_trail = SpeedTrail.new()
		_trail.color = player.stats.trail_color
		_trail.top_level = true
		_trail.z_index = 4
		add_child(_trail)
		_dust = CPUParticles2D.new()
		_dust.texture = RingArt.soft_dot()
		_dust.emitting = false
		_dust.amount = 16
		_dust.lifetime = 0.4
		_dust.direction = Vector2(0, -1)
		_dust.spread = 50.0
		_dust.initial_velocity_min = 40.0
		_dust.initial_velocity_max = 120.0
		_dust.gravity = Vector2(0, 200)
		_dust.scale_amount_min = 0.25
		_dust.scale_amount_max = 0.5
		_dust.color = Color(1, 0.95, 0.85, 0.6)
		_dust.local_coords = false
		add_child(_dust)
		player.landed.connect(_on_landed)
		player.ability_used.connect(_on_ability)

func _on_landed(_p: Player, impact: float) -> void:
	if impact > 500.0:
		_squash = clampf(impact / 1500.0, 0.0, 0.35)
		Fx.burst(get_parent().get_parent(), player.global_position, Color(1, 0.95, 0.85, 0.7), 8, 120.0, 0.35, 0.3)

func _on_ability(_p: Player, kind: StringName) -> void:
	var root := player.get_parent()
	match kind:
		&"rift_dash":
			Fx.burst(root, player.global_position + Vector2(0, -26), player.stats.trail_color, 16, 260.0, 0.35, 0.35)
			Fx.shockwave(root, player.global_position + Vector2(0, -26), player.stats.trail_color, 50.0)
		&"boost":
			Fx.shockwave(root, player.global_position + Vector2(0, -26), player.stats.trail_color, 70.0)
		&"charge_roll":
			Fx.burst(root, player.global_position, Color(1, 0.95, 0.85, 0.8), 12, 200.0)

func _process(delta: float) -> void:
	if preview_mode:
		_phase += delta * (14.0 if preview_state == &"run" else 2.0)
		_scarf_phase += delta * 8.0
		_spin += delta * 20.0
		queue_redraw()
		return
	if player == null:
		return
	var spd := player.velocity.length()
	var grounded := player.grounded()
	_phase += delta * (3.0 + absf(player.ground_speed) * 0.035)
	_scarf_phase += delta * (5.0 + spd * 0.02)
	_squash = move_toward(_squash, 0.0, delta * 2.0)
	if is_ball():
		var dir := float(player.facing)
		_spin += delta * (12.0 + spd * 0.04) * dir
	# Align to slope when grounded and running.
	var target_tilt := 0.0
	if grounded and not is_ball():
		target_tilt = player.floor_normal().angle() + PI / 2.0
	_tilt = lerp_angle(_tilt, target_tilt, 1.0 - exp(-delta * 18.0))
	# Trail
	var fast := spd > player.stats.top_speed * 0.92 or player.boosting or player.dashing
	_trail.active = fast and not player.dead
	_trail.push(player.global_position + Vector2(0, -24), delta)
	# Dust when skidding, charging or rolling fast on the ground.
	var skidding := grounded and not player.rolling and absf(player.ground_speed) > 220.0 \
		and signf(InputFrame.axis_x(player.prev_bits)) == -signf(player.ground_speed)
	_dust.emitting = grounded and (skidding or player.charging or (player.rolling and absf(player.ground_speed) > 500.0))
	_dust.position = Vector2(-8 * player.facing, -2)
	# Dash afterimages
	if player.dashing:
		if Engine.get_physics_frames() % 2 == 0:
			_afterimages.append({"pos": player.global_position, "t": 0.25})
	for a in _afterimages:
		a["t"] -= delta
	_afterimages = _afterimages.filter(func(a: Dictionary) -> bool: return a["t"] > 0.0)
	if _sprite:
		_update_sprite()
	queue_redraw()

func is_ball() -> bool:
	if preview_mode:
		return preview_state == &"ball"
	return player.jumping or player.rolling or player.charging

func _update_sprite() -> void:
	var anim := &"idle"
	if player.hurt_timer > 0.0: anim = &"hurt"
	elif player.dashing or player.boosting: anim = &"ability"
	elif is_ball(): anim = &"roll"
	elif not player.grounded(): anim = &"jump"
	elif absf(player.ground_speed) > player.stats.top_speed * 0.9: anim = &"sprint"
	elif absf(player.ground_speed) > 20.0: anim = &"run"
	if _sprite.sprite_frames.has_animation(anim) and _sprite.animation != anim:
		_sprite.play(anim)
	_sprite.flip_h = player.facing < 0
	_sprite.rotation = _tilt

func _draw() -> void:
	if _sprite:
		return
	var s: CharacterStats = stats()
	if s == null:
		return
	# Afterimages (world-space positions converted to local).
	for a in _afterimages:
		var lp: Vector2 = a["pos"] - global_position
		var alpha: float = a["t"] / 0.25 * 0.5
		draw_circle(lp + Vector2(0, -24), 20.0, Color(s.trail_color, alpha * 0.6))
		draw_circle(lp + Vector2(0, -24), 14.0, Color(s.primary_color, alpha))
	if not preview_mode:
		if player.invuln_timer > 0.0 and not player.dashing and int(player.invuln_timer * 20.0) % 2 == 0:
			return
		if player.boosting:
			_draw_boost_aura(s)
	var flip := float(player.facing) if not preview_mode else 1.0
	if is_ball():
		_draw_ball(s)
		return
	var sq := Vector2(1.0 + _squash * 0.6, 1.0 - _squash)
	draw_set_transform(Vector2.ZERO, _tilt, Vector2(flip, 1.0) * sq)
	var spd := 0.0 if preview_mode else absf(player.ground_speed)
	var running := spd > 20.0 or (preview_mode and preview_state == &"run")
	var sprint := spd > s.top_speed * 0.92
	var air := not preview_mode and not player.grounded()
	var hurt := not preview_mode and player.hurt_timer > 0.0
	_draw_character(s, running, sprint, air, hurt)
	draw_set_transform(Vector2.ZERO)

func _draw_boost_aura(s: CharacterStats) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var f := float(player.facing)
	var c := s.trail_color
	for i in 3:
		var r := 34.0 + i * 5.0 + sin(t * 30.0 + i) * 2.0
		draw_arc(Vector2(6 * f, -26), r, -0.9 if f > 0 else PI - 0.9, 0.9 if f > 0 else PI + 0.9, 18, Color(c, 0.55 - i * 0.15), 3.0, true)
	draw_circle(Vector2(0, -26), 30.0, Color(c, 0.12))

func _draw_ball(s: CharacterStats) -> void:
	var center := Vector2(0, -22)
	var r := 19.0
	draw_circle(center, r + 3.0, Color(s.trail_color, 0.25))
	draw_circle(center, r, s.primary_color)
	for i in 3:
		var a := _spin + i * TAU / 3.0
		draw_arc(center, r - 4.0, a, a + 1.4, 10, s.primary_color.lightened(0.35), 4.0, true)
	draw_arc(center, r * 0.45, _spin * 1.3, _spin * 1.3 + 2.0, 8, s.secondary_color, 3.0, true)
	if s.ear_style == 0:
		var e := Vector2(cos(_spin), sin(_spin)) * (r - 2.0)
		draw_line(center + e, center + e * 1.25, s.primary_color, 5.0)

func _draw_character(s: CharacterStats, running: bool, sprint: bool, air: bool, hurt: bool) -> void:
	var body := s.primary_color
	var belly := s.secondary_color if s.ear_style == 0 else Color("#3A3550")
	var accent := s.accent_color
	var mark := s.trail_color
	var outline := body.darkened(0.55)
	var bob := sin(_phase * 2.0) * (1.5 if running else 1.0)
	var lean := (0.25 if sprint else (0.12 if running else 0.0))
	var hip := Vector2(-2, -18 + bob)
	var chest := hip + Vector2(6 + lean * 20.0, -14)
	var head := chest + Vector2(4 + lean * 10.0, -14)

	# Scarf (Bolt) / tail (both)
	if s.ear_style == 0:
		var sp := PackedVector2Array()
		for i in 6:
			var t := i / 5.0
			sp.append(chest + Vector2(-4 - t * (20.0 + (24.0 if running else 6.0)), -2 + sin(_scarf_phase - t * 4.0) * (3.0 + t * 5.0) + t * (2.0 if running else 10.0)))
		draw_polyline(sp, mark, 5.0)
		draw_circle(hip + Vector2(-12, 2), 5.0, belly)
	else:
		draw_circle(hip + Vector2(-12, -2), 6.0, body)
		draw_circle(hip + Vector2(-15, -3), 3.0, Color.WHITE)

	# Back leg & arm
	_draw_limbs(hip, chest, body, accent, outline, running, sprint, air, hurt, true)
	# Torso
	var torso := PackedVector2Array([hip + Vector2(-9, 4), hip + Vector2(8, 4), chest + Vector2(8, 2), chest + Vector2(-6, -2)])
	draw_colored_polygon(torso, body)
	draw_colored_polygon(PackedVector2Array([hip + Vector2(-2, 2), hip + Vector2(6, 2), chest + Vector2(6, 2), chest + Vector2(0, 0)]), belly)
	if s.ear_style == 1:
		for i in 2:
			draw_line(hip + Vector2(-8 + i * 5, -2), chest + Vector2(-5 + i * 5, 2), s.secondary_color, 2.0)
	# Head
	var hr := 13.0
	if s.ear_style == 0:
		var ear_sway := sin(_phase) * 0.15 + (0.6 if running else 0.0) + lean
		for k in 2:
			var base := head + Vector2(-3 - k * 5, -9)
			var ang := -PI / 2.0 - ear_sway - k * 0.25
			var tip := base + Vector2(cos(ang), sin(ang)) * 26.0
			var side := Vector2(cos(ang + PI / 2), sin(ang + PI / 2)) * 5.0
			draw_colored_polygon(PackedVector2Array([base - side, tip, base + side]), body if k == 1 else body.darkened(0.15))
			if k == 1:
				draw_colored_polygon(PackedVector2Array([base - side * 0.4, base + (tip - base) * 0.8, base + side * 0.4]), Color("#FFC9D2"))
	else:
		for k in 2:
			var base := head + Vector2(-2 - k * 8, -8)
			var tip := base + Vector2(-3, -15)
			draw_colored_polygon(PackedVector2Array([base + Vector2(-5, 0), tip, base + Vector2(5, 0)]), body)
			draw_line(tip, tip + Vector2(-1, -6), s.secondary_color, 2.0)
	draw_circle(head, hr, body)
	draw_circle(head + Vector2(7, 4), 7.0, belly if s.ear_style == 0 else Color("#4A4462"))
	draw_circle(head + Vector2(13, 3), 2.2, Color("#101522"))
	if s.ear_style == 1:
		draw_line(head + Vector2(2, -4), head + Vector2(12, -2), s.secondary_color, 2.0)
		draw_line(head + Vector2(0, 2), head + Vector2(-8, 6), s.secondary_color, 2.0)
	# Eye
	var eye := head + Vector2(5, -3)
	if hurt:
		draw_line(eye + Vector2(-3, -3), eye + Vector2(3, 3), Color.WHITE, 2.0)
		draw_line(eye + Vector2(-3, 3), eye + Vector2(3, -3), Color.WHITE, 2.0)
	else:
		draw_circle(eye, 4.5, Color.WHITE)
		draw_circle(eye + Vector2(1.5, 0), 2.6, Color("#1E9E5A") if s.ear_style == 0 else Color("#FFD700"))
		draw_circle(eye + Vector2(2, 0), 1.2, Color("#101522"))
	# Front limbs
	_draw_limbs(hip, chest, body, accent, outline, running, sprint, air, hurt, false)

func _draw_limbs(hip: Vector2, chest: Vector2, body: Color, shoe: Color, outline: Color, running: bool, sprint: bool, air: bool, hurt: bool, back: bool) -> void:
	var ph := _phase * 2.0 + (PI if back else 0.0)
	var leg_col := body.darkened(0.2) if back else body
	var shoe_col := shoe.darkened(0.25) if back else shoe
	var foot: Vector2
	var knee: Vector2
	if hurt:
		foot = hip + Vector2(-8 if back else 6, 14)
		knee = hip + Vector2(-4 if back else 4, 8)
	elif air:
		foot = hip + Vector2(-10 if back else 8, 12)
		knee = hip + Vector2(-2 if back else 8, 6)
	elif sprint:
		# Sprint: legs become a whirl (motion-blur alternative suited to 2D).
		draw_arc(hip + Vector2(2, 10), 10.0, 0, TAU, 20, Color(shoe, 0.35), 6.0, true)
		draw_arc(hip + Vector2(2, 10), 6.0, ph, ph + 2.5, 10, Color(shoe, 0.8), 4.0, true)
		_draw_arm(chest, leg_col, ph, true, back)
		return
	elif running:
		foot = hip + Vector2(cos(ph) * 12.0, 16 + minf(sin(ph), 0.0) * 6.0)
		knee = hip + (foot - hip) * 0.5 + Vector2(4, -2)
	else:
		foot = hip + Vector2(-5 if back else 4, 18)
		knee = hip + Vector2(-3 if back else 3, 9)
	draw_polyline(PackedVector2Array([hip, knee, foot]), leg_col, 5.0)
	draw_colored_polygon(PackedVector2Array([foot + Vector2(-5, -4), foot + Vector2(9, -3), foot + Vector2(10, 1), foot + Vector2(-5, 2)]), shoe_col)
	draw_line(foot + Vector2(-4, -1), foot + Vector2(9, -1), Color("#00D9FF") if not back else Color(0, 0, 0, 0.2), 1.5)
	_draw_arm(chest, leg_col, ph, running, back)

func _draw_arm(chest: Vector2, col: Color, ph: float, running: bool, back: bool) -> void:
	var shoulder := chest + Vector2(0, 2)
	var hand: Vector2
	if running:
		hand = shoulder + Vector2(-cos(ph) * 11.0, 9)
	else:
		hand = shoulder + Vector2(3, 11)
	draw_line(shoulder, hand, col, 4.0)
	draw_circle(hand, 3.5, Color.WHITE if stats().ear_style == 0 else Color("#E52535"))


class SpeedTrail extends Node2D:
	var color := Color.CYAN
	var active := false
	var points: Array[Vector2] = []
	const MAX_POINTS := 14

	func push(p: Vector2, _delta: float) -> void:
		if active:
			points.push_front(p)
		elif points.size() > 0:
			points.pop_back()
		while points.size() > MAX_POINTS:
			points.pop_back()
		queue_redraw()

	func _draw() -> void:
		if points.size() < 2:
			return
		for i in points.size() - 1:
			var t := 1.0 - float(i) / points.size()
			draw_line(points[i], points[i + 1], Color(color, 0.55 * t), 26.0 * t, true)
			draw_line(points[i], points[i + 1], Color(1, 1, 1, 0.35 * t), 6.0 * t, true)
