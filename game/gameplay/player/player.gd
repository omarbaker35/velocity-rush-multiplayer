class_name Player
extends CharacterBody2D
## High-speed platformer character.
##
## Movement uses a ground-speed model: while grounded the scalar `ground_speed` is projected onto the
## floor tangent; slopes add or remove speed; landing converts velocity back into ground speed so
## momentum is preserved. `simulate()` is a deterministic function of (state, input bits, delta) so
## the authoritative server and the predicting client run identical code.

signal rings_changed(total: int)
signal hurt(player: Player)
signal died(player: Player)
signal respawned(player: Player)
signal checkpoint_reached(player: Player, index: int)
signal finished(player: Player)
signal enemy_destroyed(player: Player)
signal ability_used(player: Player, kind: StringName)
signal jumped(player: Player)
signal landed(player: Player, impact: float)

const LAYER_WORLD := 1
const LAYER_ENTITIES := 4
const DT := 1.0 / 60.0
const MAX_HEALTH := 3
const HURT_RING_LOSS := 10
const RESPAWN_DELAY := 1.4

@export var stats: CharacterStats

## Network/peer id in multiplayer, or local index in single-player.
var player_id: int = 1
var display_name: String = "Player"
## True when this simulation's results count (single-player, or the server). Clients predicting a
## networked player run with authority = false: they move, but never award rings/finishes.
var authority: bool = true
## Set while the network client re-simulates unacknowledged inputs; entities skip side effects.
var replaying: bool = false
var is_local: bool = true
var unlimited_lives: bool = false
## Remote (interpolated) players on a client: position is driven by snapshots, not physics.
var remote_mode: bool = false
var remote_on_floor: bool = true

# --- Movement state (all of it is part of a network snapshot) ---
var ground_speed: float = 0.0
var facing: int = 1
var rolling: bool = false
var charging: bool = false
var charge_power: float = 0.0
var jumping: bool = false
var boosting: bool = false
var dashing: bool = false
var dash_dir: Vector2 = Vector2.RIGHT
var dash_timer: float = 0.0
var dash_cooldown: float = 0.0
var air_dash_used: bool = false
var energy: float = 50.0
var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var control_lock: float = 0.0
var force_air: int = 0
var hurt_timer: float = 0.0
var invuln_timer: float = 0.0
var in_water: bool = false
var prev_bits: int = 0

# --- Race state ---
var health: int = MAX_HEALTH
var lives: int = 3
var rings: int = 0
var enemies: int = 0
var dead: bool = false
var respawn_timer: float = 0.0
var checkpoint_index: int = -1
var checkpoint_pos: Vector2 = Vector2.ZERO
var has_finished: bool = false
var finish_time_ms: int = 0
var kill_y: float = 100000.0
var input_enabled: bool = true

var visual: Node2D
var _riding: MovingPlatform
var _floor_normal := Vector2.UP
## Floor contact restored from a network state; consumed by the next simulate() so a rewound body
## sees exactly the floor the original tick saw.
var _restored_floor: Variant = null
var _query: PhysicsShapeQueryParameters2D
var _touching: Dictionary = {}

func _init() -> void:
	collision_layer = 2
	collision_mask = LAYER_WORLD
	floor_snap_length = 22.0
	floor_max_angle = deg_to_rad(52.0)
	floor_stop_on_slope = true
	floor_constant_speed = false
	safe_margin = 0.1
	# Moving platforms are carried explicitly in simulate() for determinism.
	platform_floor_layers = 0
	platform_wall_layers = 0
	platform_on_leave = CharacterBody2D.PLATFORM_ON_LEAVE_DO_NOTHING

func _ready() -> void:
	if get_node_or_null("Shape") == null:
		var shape := CollisionShape2D.new()
		shape.name = "Shape"
		var capsule := CapsuleShape2D.new()
		capsule.radius = 13.0
		capsule.height = 48.0
		shape.shape = capsule
		shape.position = Vector2(0, -24)
		add_child(shape)
	_query = PhysicsShapeQueryParameters2D.new()
	var q_shape := RectangleShape2D.new()
	q_shape.size = Vector2(30, 50)
	_query.shape = q_shape
	_query.collide_with_areas = true
	_query.collide_with_bodies = false
	_query.collision_mask = LAYER_ENTITIES
	if checkpoint_pos == Vector2.ZERO:
		checkpoint_pos = global_position
	energy = stats.energy_max * 0.5 if stats else 50.0

func setup(p_stats: CharacterStats, p_id: int, p_name: String) -> void:
	stats = p_stats
	player_id = p_id
	display_name = p_name
	energy = stats.energy_max * 0.5

# ---------------------------------------------------------------- simulation

## Advances the character one tick. Call from _physics_process (or a network driver) exactly once per
## tick with a constant delta.
func simulate(bits: int, delta: float = DT) -> void:
	if not InputFrame.is_valid(bits):
		bits = 0
	if not input_enabled or has_finished:
		bits = 0
	if hurt_timer > 0.0:
		bits = 0
	var pressed := bits & ~prev_bits
	prev_bits = bits

	if dead:
		respawn_timer -= delta
		if respawn_timer <= 0.0 and (lives > 0 or unlimited_lives):
			_respawn()
		return

	_tick_timers(delta)
	if _riding and is_instance_valid(_riding) and is_on_floor():
		global_position += _riding.last_delta
	var x := InputFrame.axis_x(bits)
	var floor_now := is_on_floor()
	if _restored_floor != null:
		floor_now = _restored_floor[0]
		_floor_normal = _restored_floor[1]
		_restored_floor = null
	elif floor_now:
		_floor_normal = get_floor_normal()
	var on_floor := floor_now and force_air <= 0
	if force_air > 0:
		force_air -= 1
	if pressed & InputFrame.JUMP:
		jump_buffer_timer = stats.jump_buffer
	if on_floor:
		coyote_timer = stats.coyote_time
		air_dash_used = false

	_update_ability(bits, pressed, on_floor, delta)

	if dashing:
		_simulate_dash(delta)
	elif on_floor:
		_simulate_ground(bits, pressed, x, delta)
	else:
		_simulate_air(bits, x, delta)

	var pre_velocity := velocity
	var was_on_floor := on_floor
	_move_fixed()
	_riding = null
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if c.get_collider() is MovingPlatform and c.get_normal().y < -0.5:
			_riding = c.get_collider()
	_after_move(bits, pre_velocity, was_on_floor)
	_touch_entities()
	if global_position.y > kill_y:
		die()

func _tick_timers(delta: float) -> void:
	coyote_timer = maxf(coyote_timer - delta, 0.0)
	jump_buffer_timer = maxf(jump_buffer_timer - delta, 0.0)
	control_lock = maxf(control_lock - delta, 0.0)
	hurt_timer = maxf(hurt_timer - delta, 0.0)
	invuln_timer = maxf(invuln_timer - delta, 0.0)
	dash_cooldown = maxf(dash_cooldown - delta, 0.0)

func _update_ability(bits: int, pressed: int, on_floor: bool, delta: float) -> void:
	var holding := bits & InputFrame.ABILITY != 0
	if stats.ability_kind == &"boost":
		var can_start := energy >= stats.boost_min_energy or boosting
		var was := boosting
		boosting = holding and energy > 0.0 and can_start and not charging
		if boosting:
			energy = maxf(energy - stats.boost_drain_per_sec * delta, 0.0)
			rolling = false
			if not was:
				ability_used.emit(self, &"boost")
	elif stats.ability_kind == &"rift_dash":
		if pressed & InputFrame.ABILITY and not dashing and dash_cooldown <= 0.0 \
				and energy >= stats.dash_cost and (on_floor or not air_dash_used):
			var dir := Vector2(InputFrame.axis_x(bits), InputFrame.axis_y(bits))
			if dir == Vector2.ZERO:
				dir = Vector2(facing, 0)
			if on_floor and dir.y > 0.0:
				dir.y = 0.0
				if dir.x == 0.0:
					dir.x = facing
			dash_dir = dir.normalized()
			dashing = true
			charging = false
			rolling = false
			dash_timer = stats.dash_time
			dash_cooldown = stats.dash_cooldown
			energy -= stats.dash_cost
			if not on_floor:
				air_dash_used = true
			if dash_dir.y < -0.1:
				force_air = 2
			if dash_dir.x != 0.0:
				facing = int(signf(dash_dir.x))
			ability_used.emit(self, &"rift_dash")
	if not boosting and not dashing:
		energy = minf(energy + stats.energy_regen_per_sec * delta, stats.energy_max)

func _simulate_dash(delta: float) -> void:
	dash_timer -= delta
	velocity = dash_dir * stats.dash_speed
	if dash_timer <= 0.0:
		dashing = false
		velocity *= stats.dash_carry
		if dash_dir.y < 0.0:
			jumping = true

func _simulate_ground(bits: int, pressed: int, x: float, delta: float) -> void:
	var normal := _floor_normal
	var tangent := Vector2(-normal.y, normal.x)
	var slope := tangent.y # > 0 when moving right goes downhill
	var down := bits & InputFrame.DOWN != 0
	if control_lock > 0.0:
		x = 0.0

	if charging:
		ground_speed = move_toward(ground_speed, 0.0, stats.friction * 3.0 * delta)
		charge_power = maxf(charge_power - charge_power * 1.8 * delta, 0.0)
		if pressed & InputFrame.JUMP:
			charge_power = minf(charge_power + stats.charge_per_tap, stats.charge_max - stats.charge_base)
			jump_buffer_timer = 0.0
		if x != 0.0:
			facing = int(x)
		if not down:
			charging = false
			rolling = true
			ground_speed = facing * (stats.charge_base + charge_power)
			charge_power = 0.0
			ability_used.emit(self, &"charge_roll")
	elif stats.can_charge_roll and down and jump_buffer_timer > 0.0 and absf(ground_speed) < stats.roll_min_speed:
		charging = true
		rolling = false
		charge_power = 0.0
		jump_buffer_timer = 0.0
	elif not rolling and down and absf(ground_speed) >= stats.roll_min_speed and not boosting:
		rolling = true

	if rolling and not charging:
		var downhill := signf(ground_speed) == signf(slope)
		ground_speed += slope * (stats.roll_slope_down if downhill else stats.roll_slope_up) * delta
		ground_speed = move_toward(ground_speed, 0.0, stats.roll_friction * delta)
		if x != 0.0 and signf(x) != signf(ground_speed):
			ground_speed = move_toward(ground_speed, 0.0, stats.roll_brake * delta)
		if absf(ground_speed) < 50.0:
			rolling = false
	elif not charging:
		if absf(slope) > 0.08 and (absf(ground_speed) > 20.0 or absf(slope) > 0.45):
			ground_speed += slope * stats.slope_factor * delta
		var top := stats.top_speed * (0.7 if in_water else 1.0)
		if boosting:
			if ground_speed * facing < stats.boost_speed:
				ground_speed = move_toward(ground_speed, facing * stats.boost_speed, stats.accel * 4.0 * delta)
		elif x != 0.0:
			if ground_speed != 0.0 and signf(ground_speed) != signf(x):
				ground_speed += x * stats.brake * delta
			elif absf(ground_speed) < top:
				ground_speed = minf(absf(ground_speed) + stats.accel * delta, top) * x
			facing = int(x)
		else:
			ground_speed = move_toward(ground_speed, 0.0, stats.friction * delta)
		if boosting and x != 0.0 and signf(x) != facing:
			facing = int(x)
	ground_speed = clampf(ground_speed, -stats.max_speed, stats.max_speed)

	if jump_buffer_timer > 0.0 and coyote_timer > 0.0 and not charging:
		_do_jump(tangent * ground_speed, normal)
	else:
		velocity = tangent * ground_speed

func _do_jump(base_velocity: Vector2, normal: Vector2) -> void:
	var dir := (normal + Vector2.UP).normalized()
	velocity = base_velocity + dir * stats.jump_velocity * (0.8 if in_water else 1.0)
	jumping = true
	rolling = false
	coyote_timer = 0.0
	jump_buffer_timer = 0.0
	force_air = 2
	jumped.emit(self)

func _simulate_air(bits: int, x: float, delta: float) -> void:
	if coyote_timer > 0.0 and jump_buffer_timer > 0.0 and not jumping:
		_do_jump(velocity, Vector2.UP)
		return
	if control_lock > 0.0:
		x = 0.0
	var top := stats.top_speed
	if boosting:
		top = stats.boost_speed
		velocity.x = move_toward(velocity.x, facing * stats.boost_speed, stats.air_accel * 2.0 * delta)
	if x != 0.0:
		if signf(velocity.x) != signf(x) or absf(velocity.x) < top:
			velocity.x += x * stats.air_accel * delta
			if signf(velocity.x) == signf(x) and absf(velocity.x) > top:
				velocity.x = top * x
		facing = int(x)
	if velocity.y < 0.0 and velocity.y > -260.0:
		velocity.x *= pow(stats.air_drag, delta * 60.0)
	if jumping and bits & InputFrame.JUMP == 0 and velocity.y < -stats.jump_velocity * stats.jump_cut:
		velocity.y = -stats.jump_velocity * stats.jump_cut
	var g := stats.gravity * (0.5 if in_water else 1.0)
	velocity.y = minf(velocity.y + g * delta, stats.max_fall_speed * (0.5 if in_water else 1.0))

func _after_move(bits: int, pre_velocity: Vector2, was_on_floor: bool) -> void:
	var now_on_floor := is_on_floor()
	if now_on_floor:
		_floor_normal = get_floor_normal()
	if now_on_floor and not was_on_floor and force_air <= 0:
		var n := get_floor_normal()
		var t := Vector2(-n.y, n.x)
		ground_speed = clampf(pre_velocity.dot(t), -stats.max_speed, stats.max_speed)
		var impact := pre_velocity.y
		jumping = false
		air_dash_used = false
		if bits & InputFrame.DOWN == 0 or absf(ground_speed) < stats.roll_min_speed:
			rolling = false
		landed.emit(self, impact)
	elif not now_on_floor and was_on_floor:
		charging = false
	if now_on_floor and is_on_wall():
		var wn := get_wall_normal()
		if wn.x * ground_speed < 0.0:
			ground_speed = 0.0
	if is_on_ceiling() and velocity.y < 0.0:
		velocity.y = 0.0

## move_and_slide() implicitly uses the *idle* frame delta when called outside a physics frame
## (RPC handlers, coroutines). Rescale velocity so every step advances exactly DT seconds,
## keeping the simulation deterministic wherever it runs.
func _move_fixed() -> void:
	var d := get_physics_process_delta_time() if Engine.is_in_physics_frame() else get_process_delta_time()
	if d <= 0.0 or is_equal_approx(d, DT):
		move_and_slide()
		return
	var k := DT / d
	velocity *= k
	move_and_slide()
	velocity /= k

# ---------------------------------------------------------------- interactions

func _touch_entities() -> void:
	if not is_inside_tree():
		return
	var space := get_world_2d().direct_space_state
	_query.transform = Transform2D(0.0, global_position + Vector2(0, -25))
	var hits := space.intersect_shape(_query, 16)
	in_water = false
	var now := {}
	for h in hits:
		var e: Object = h.collider
		if e == null or not e.has_method("touch"):
			continue
		var id := e.get_instance_id()
		now[id] = true
		e.touch(self, not _touching.has(id))
	_touching = now

## True while the player can break enemies on contact.
func is_attacking() -> bool:
	return jumping or rolling or charging or boosting or dashing

func is_invulnerable() -> bool:
	return invuln_timer > 0.0 or dashing or dead or has_finished

## Spring / boost-pad style launch. `lock` disables steering for that many seconds.
func launch(new_velocity: Vector2, lock: float = 0.0) -> void:
	if absf(new_velocity.y) < 1.0 and is_on_floor():
		ground_speed = new_velocity.x
		velocity = new_velocity
	else:
		velocity = new_velocity
		force_air = 3
		jumping = false
		rolling = false
		ground_speed = new_velocity.x
	dashing = false
	charging = false
	control_lock = maxf(control_lock, lock)
	if new_velocity.x != 0.0:
		facing = int(signf(new_velocity.x))

func bounce_off_enemy() -> void:
	if not is_on_floor() and not dashing:
		velocity.y = -maxf(absf(velocity.y), 460.0)
		force_air = 2

func add_ring(amount: int = 1) -> void:
	rings += amount
	energy = minf(energy + stats.energy_per_ring * amount, stats.energy_max)
	rings_changed.emit(rings)

func register_enemy_kill() -> void:
	enemies += 1
	enemy_destroyed.emit(self)

func take_hit(from_position: Vector2) -> void:
	if is_invulnerable():
		return
	health -= 1
	var lost := mini(rings, HURT_RING_LOSS)
	rings -= lost
	if not replaying:
		rings_changed.emit(rings)
	if health <= 0:
		die()
		return
	var dir := signf(global_position.x - from_position.x)
	if dir == 0.0:
		dir = -facing
	velocity = Vector2(dir * 320.0, -420.0)
	ground_speed = 0.0
	force_air = 3
	rolling = false
	boosting = false
	charging = false
	jumping = false
	hurt_timer = 0.45
	invuln_timer = 1.6
	if not replaying:
		hurt.emit(self)

func die() -> void:
	if dead or has_finished:
		return
	dead = true
	if not unlimited_lives:
		lives -= 1
	respawn_timer = RESPAWN_DELAY
	velocity = Vector2.ZERO
	ground_speed = 0.0
	visible = false
	if not replaying:
		died.emit(self)

func _respawn() -> void:
	dead = false
	visible = true
	health = MAX_HEALTH
	global_position = checkpoint_pos
	velocity = Vector2.ZERO
	ground_speed = 0.0
	rolling = false
	charging = false
	boosting = false
	dashing = false
	jumping = false
	invuln_timer = 2.0
	force_air = 0
	respawned.emit(self)

func reach_checkpoint(index: int, pos: Vector2) -> void:
	if index <= checkpoint_index:
		return
	checkpoint_index = index
	checkpoint_pos = pos
	health = MAX_HEALTH
	checkpoint_reached.emit(self, index)

func finish(time_ms: int) -> void:
	if has_finished or dead:
		return
	has_finished = true
	finish_time_ms = time_ms
	boosting = false
	dashing = false
	finished.emit(self)

func speed() -> float:
	return velocity.length()

## Grounded state that also works for interpolated remote players.
func grounded() -> bool:
	return remote_on_floor if remote_mode else is_on_floor()

func floor_normal() -> Vector2:
	return Vector2.UP if remote_mode or not is_on_floor() else get_floor_normal()

# ---------------------------------------------------------------- networking

## Full movement + race state for snapshots and reconciliation.
func get_state() -> Array:
	return [
		global_position, velocity, ground_speed, facing,
		_flags(), dash_dir, dash_timer, dash_cooldown, energy, coyote_timer, jump_buffer_timer,
		control_lock, force_air, hurt_timer, invuln_timer, prev_bits, charge_power,
		rings, enemies, health, checkpoint_index, checkpoint_pos, respawn_timer,
		_floor_normal, lives,
	]

func set_state(s: Array) -> void:
	global_position = s[0]
	velocity = s[1]
	ground_speed = s[2]
	facing = s[3]
	_set_flags(s[4])
	dash_dir = s[5]
	dash_timer = s[6]
	dash_cooldown = s[7]
	energy = s[8]
	coyote_timer = s[9]
	jump_buffer_timer = s[10]
	control_lock = s[11]
	force_air = s[12]
	hurt_timer = s[13]
	invuln_timer = s[14]
	prev_bits = s[15]
	charge_power = s[16]
	if rings != s[17]:
		rings = s[17]
		rings_changed.emit(rings)
	enemies = s[18]
	health = s[19]
	checkpoint_index = s[20]
	checkpoint_pos = s[21]
	respawn_timer = s[22]
	if s.size() > 24:
		_floor_normal = s[23]
		lives = s[24]
	_restored_floor = [flags_on_floor(s[4]), _floor_normal]
	_resync_body(flags_on_floor(s[4]))
	_resync_touching()
	visible = not dead

func _flags() -> int:
	return int(rolling) | int(charging) << 1 | int(jumping) << 2 | int(boosting) << 3 \
		| int(dashing) << 4 | int(air_dash_used) << 5 | int(dead) << 6 | int(has_finished) << 7 \
		| int(is_on_floor()) << 8

func _set_flags(f: int) -> void:
	rolling = f & 1 != 0
	charging = f & 2 != 0
	jumping = f & 4 != 0
	boosting = f & 8 != 0
	dashing = f & 16 != 0
	air_dash_used = f & 32 != 0
	dead = f & 64 != 0
	has_finished = f & 128 != 0

## After a rewind the engine-side contact state (used inside move_and_slide) is stale. Re-derive it
## at the restored position without moving the body.
func _resync_body(on_floor: bool) -> void:
	if not is_inside_tree():
		return
	var pos := global_position
	var vel := velocity
	velocity = Vector2.ZERO if on_floor else Vector2(0, -1)
	move_and_slide()
	if on_floor:
		apply_floor_snap()
	global_position = pos
	velocity = vel

## Rebuild the entity-contact set and water flag at the restored position without triggering touches.
func _resync_touching() -> void:
	if not is_inside_tree() or _query == null:
		return
	_query.transform = Transform2D(0.0, global_position + Vector2(0, -25))
	_touching = {}
	in_water = false
	for h in get_world_2d().direct_space_state.intersect_shape(_query, 16):
		var e: Object = h.collider
		if e and e.has_method("touch"):
			_touching[e.get_instance_id()] = true
			if e is WaterZone:
				in_water = true

static func flags_on_floor(f: int) -> bool:
	return f & 256 != 0
