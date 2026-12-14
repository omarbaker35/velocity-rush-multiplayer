
extends CharacterBody2D
## Integrated Role 2 movement and Role 3 network synchronization.

const SPEED := 600.0
const ACCELERATION := 1000.0
const DECELERATION := 800.0
const AIR_ACCELERATION := 500.0
const JUMP_VELOCITY := -500.0
const GRAVITY := 1200.0
const BOOST_DURATION := 1.5

var peer_id := 1
var display_name := ""

var lives: int = 3
var rings: int = 0
var checkpoint_index: int = -1
var race_finished: bool = false
var eliminated: bool = false
var respawn_revision: int = 0

var _on_floor := false
var _boost_timer: float = 0.0
var _boost_multiplier: float = 1.0


func _ready() -> void:

	$NameLabel.text = display_name

	$Body.color = Color.from_hsv(
		fposmod(peer_id * 0.618, 1.0),
		0.7,
		0.9
	)

	var net_sync := get_node_or_null("NetSync")

	if net_sync != null and not _is_online():
		net_sync.set_physics_process(false)
		net_sync.set_process(false)


func _is_online() -> bool:

	return multiplayer.has_multiplayer_peer() \
		and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)


func _physics_process(delta: float) -> void:

	if _is_online():
		return

	var player_input := read_input()

	step(
		float(player_input[0]),
		bool(player_input[1]),
		delta
	)


func read_input() -> Array:

	if eliminated or race_finished:
		return [0.0, false]

	return [
		Input.get_axis("ui_left", "ui_right"),
		Input.is_action_pressed("ui_accept")
	]


func step(direction: float, jump: bool, delta: float) -> void:

	if eliminated or race_finished:
		velocity = Vector2.ZERO
		return

	direction = clampf(direction, -1.0, 1.0) \
		if is_finite(direction) else 0.0

	# Update boost duration.
	_boost_timer = maxf(_boost_timer - delta, 0.0)

	if _boost_timer <= 0.0:
		_boost_multiplier = 1.0

	# Horizontal movement.
	var target_speed := direction * SPEED * _boost_multiplier

	if direction != 0.0:

		var acceleration := ACCELERATION

		if not _on_floor:
			acceleration = AIR_ACCELERATION

		velocity.x = move_toward(
			velocity.x,
			target_speed,
			acceleration * _boost_multiplier * delta
		)

	else:

		velocity.x = move_toward(
			velocity.x,
			0.0,
			DECELERATION * delta
		)

	# Gravity.
	velocity.y += GRAVITY * delta

	# Jump.
	if jump and _on_floor:
		velocity.y = JUMP_VELOCITY

	move_and_slide()

	_on_floor = is_on_floor()

	_check_boost_tiles()


func _check_boost_tiles() -> void:

	for i in range(get_slide_collision_count()):

		var collision := get_slide_collision(i)
		var collider = collision.get_collider()

		if not collider is TileMapLayer:
			continue

		if collision.get_normal().y > -0.5:
			continue

		var tile_info := TileQuery.get_tile_info_for_body_rid(
			collider,
			collision.get_collider_rid()
		)

		if tile_info.is_empty():
			continue

		var multiplier := float(
			tile_info.get(
				TileQuery.SPEED_MULTIPLIER,
				1.0
			)
		)

		if multiplier > 1.0:
			_activate_boost(multiplier)


func _activate_boost(multiplier: float) -> void:

	_boost_multiplier = multiplier
	_boost_timer = BOOST_DURATION


func reset_boost() -> void:

	_boost_timer = 0.0
	_boost_multiplier = 1.0


# ==========================================
# Multiplayer Gameplay
# ==========================================

func respawn_at(spawn_position: Vector2) -> void:

	if _is_online() and not multiplayer.is_server():
		return

	global_position = spawn_position

	velocity = Vector2.ZERO

	_on_floor = false

	reset_boost()

	respawn_revision += 1

	print("Player ", peer_id, " respawned.")


func eliminate_player() -> void:

	if _is_online() and not multiplayer.is_server():
		return

	eliminated = true
	lives = 0

	velocity = Vector2.ZERO

	reset_boost()

	respawn_revision += 1

	print("Player ", peer_id, " eliminated.")


func finish_player() -> void:

	if _is_online() and not multiplayer.is_server():
		return

	race_finished = true

	velocity = Vector2.ZERO

	reset_boost()

	respawn_revision += 1

	print("Player ", peer_id, " finished the race.")


# ==========================================
# Network State
# ==========================================

func capture_state() -> Array:

	return [
		position,
		velocity,
		_on_floor,
		_boost_timer,
		_boost_multiplier,
		lives,
		rings,
		checkpoint_index,
		race_finished,
		eliminated,
		respawn_revision
	]


func restore_state(state: Array) -> void:

	if state.size() != 11:
		return

	position = state[0]
	velocity = state[1]
	_on_floor = bool(state[2])

	_boost_timer = float(state[3])
	_boost_multiplier = float(state[4])

	lives = int(state[5])
	rings = int(state[6])
	checkpoint_index = int(state[7])

	race_finished = bool(state[8])
	eliminated = bool(state[9])

	respawn_revision = int(state[10])
