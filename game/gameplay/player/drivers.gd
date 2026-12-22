class_name Drivers
extends RefCounted
## Input sources for Player.simulate(). Each driver exposes get_bits(player) -> int.


## Keyboard / gamepad through the InputMap. `prefix` "p1_" / "p2_" selects one of the two
## same-keyboard player action sets (see Settings.PLAYER_ACTIONS); "" uses the shared actions.
class LocalDriver extends RefCounted:
	var prefix := ""
	func _init(p_prefix: String = "") -> void:
		prefix = p_prefix
	func get_bits(_p: Player) -> int:
		return InputFrame.from_actions(prefix)


## Recording helper (`--npc-demo`): runs the course like a CPU racer, but stops next to the talking NPC
## and stays there so the conversation can be filmed.
class NpcWalker extends RefCounted:
	var level: Level
	var stop_distance := 200.0
	var _bot := BotDriver.new(1.0, 7)
	func get_bits(p: Player) -> int:
		if level != null:
			for n in level.decor.get_children():
				if n is NpcGuide:
					if n.is_talking() or (not n.demo_done and absf(n.global_position.x - p.global_position.x) <= stop_distance):
						return 0
					break
		return _bot.get_bits(p)


## Fixed scripted input (tests).
class ScriptedDriver extends RefCounted:
	var bits := 0
	func get_bits(_p: Player) -> int:
		return bits


## CPU racer. Reads the world with ray casts: jumps walls, gaps and hazards, recovers when stuck,
## and uses its character's ability. Also used for automated "level is completable" tests.
class BotDriver extends RefCounted:
	var skill := 1.0 ## 0..1 – lower values react later and use abilities less
	var _jump_hold := 0
	var _stuck_time := 0.0
	var _last_x := -1e9
	var _back_off := 0
	var _tick := 0
	var _rng := RandomNumberGenerator.new()
	var _ray := PhysicsRayQueryParameters2D.new()
	var _shape_q := PhysicsShapeQueryParameters2D.new()

	func _init(p_skill: float = 1.0, seed_value: int = 1) -> void:
		skill = p_skill
		_rng.seed = seed_value
		_ray.collision_mask = Player.LAYER_WORLD
		var r := RectangleShape2D.new()
		r.size = Vector2(56, 60)
		_shape_q.shape = r
		_shape_q.collide_with_areas = true
		_shape_q.collide_with_bodies = false
		_shape_q.collision_mask = Player.LAYER_ENTITIES

	func get_bits(p: Player) -> int:
		_tick += 1
		var bits := 0
		if p.dead or p.has_finished:
			return 0
		var space := p.get_world_2d().direct_space_state
		var pos := p.global_position
		var on_floor := p.is_on_floor()

		# Progress / stuck detection
		if pos.x > _last_x + 4.0:
			_last_x = pos.x
			_stuck_time = 0.0
		else:
			_stuck_time += Player.DT

		if _back_off > 0:
			_back_off -= 1
			bits |= InputFrame.LEFT
			return bits
		bits |= InputFrame.RIGHT

		var look := clampf(absf(p.velocity.x) * 0.22, 36.0, 150.0)
		var want_jump := false
		if on_floor:
			# Wall ahead (knee / chest)? Walkable slopes don't count.
			for h in [-10.0, -30.0]:
				_ray.from = pos + Vector2(0, h)
				_ray.to = pos + Vector2(look, h)
				var hit := space.intersect_ray(_ray)
				if not hit.is_empty() and absf(hit["normal"].x) > 0.75:
					want_jump = true
			# Gap ahead: nothing under a point in front of us.
			var probe := pos + Vector2(look + 20.0, -8.0)
			if not _cast(space, probe, probe + Vector2(0, 160)):
				want_jump = true
			# Hazards ahead.
			if _danger_ahead(space, p, look + 30.0):
				want_jump = true
			if _stuck_time > 0.6:
				want_jump = true
		# Landed early: stop holding so the next jump gets a fresh press.
		if on_floor and not p.jumping and _jump_hold > 0 and _jump_hold < 22:
			_jump_hold = 0
		if want_jump and on_floor and _jump_hold == 0 and _rng.randf() < 0.75 + 0.25 * skill:
			if p.prev_bits & InputFrame.JUMP == 0:
				_jump_hold = 26
		if _jump_hold > 0:
			_jump_hold -= 1
			bits |= InputFrame.JUMP
		if _stuck_time > 2.2:
			_stuck_time = 0.0
			_back_off = 25
			_last_x = -1e9

		# Abilities
		if p.stats.ability_kind == &"boost":
			if on_floor and p.energy > 60.0 * (2.0 - skill) and not want_jump and _rng.randf() < skill:
				bits |= InputFrame.ABILITY
			elif p.boosting and p.energy > 5.0 and not want_jump:
				bits |= InputFrame.ABILITY
		else:
			var falling_short := not on_floor and p.velocity.y > 200.0 and not _cast(space, pos, pos + Vector2(0, 260))
			if (falling_short or _stuck_time > 1.0) and p.energy >= p.stats.dash_cost and _tick % 2 == 0:
				bits |= InputFrame.ABILITY | InputFrame.UP
		return bits

	func _cast(space: PhysicsDirectSpaceState2D, from: Vector2, to: Vector2) -> bool:
		_ray.from = from
		_ray.to = to
		return not space.intersect_ray(_ray).is_empty()

	func _danger_ahead(space: PhysicsDirectSpaceState2D, p: Player, dist: float) -> bool:
		_shape_q.transform = Transform2D(0.0, p.global_position + Vector2(dist, -24))
		for h in space.intersect_shape(_shape_q, 8):
			var c: Object = h.collider
			if c is Spikes or (c is Enemy and not p.is_attacking()) or (c is Laser and c.is_active()):
				return true
		return false
