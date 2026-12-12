

extends CharacterBody2D
## Sonic-style player controller - Role 2.
## Supports single player and host-authoritative multiplayer.

const SPEED := 600.0
const ACCELERATION := 1000.0
const DECELERATION := 800.0
const AIR_ACCELERATION := 500.0
const JUMP_VELOCITY := -500.0
const GRAVITY := 1200.0

const BOOST_DURATION := 1.5

var peer_id := 1
var display_name := ""
var _direction := 0.0
var _jump := false

var _boost_timer: float = 0.0
var _boost_multiplier: float = 1.0


func _ready() -> void:
	$NameLabel.text = display_name
	$Body.color = Color.from_hsv(
		fposmod(peer_id * 0.618, 1.0), 0.7, 0.9
	)


func _physics_process(delta: float) -> void:

	# Single player input
	if not multiplayer.has_multiplayer_peer():
		_direction = Input.get_axis("ui_left", "ui_right")
		_jump = Input.is_action_pressed("ui_accept")

	# Multiplayer input
	elif peer_id == multiplayer.get_unique_id():
		if multiplayer.is_server():
			_direction = Input.get_axis("ui_left", "ui_right")
			_jump = Input.is_action_pressed("ui_accept")
		else:
			_send_input.rpc_id(
				1,
				Input.get_axis("ui_left", "ui_right"),
				Input.is_action_pressed("ui_accept")
			)

	# Only the host simulates multiplayer physics
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		return

	# Update boost duration
	_boost_timer = maxf(_boost_timer - delta, 0.0)

	if _boost_timer <= 0.0:
		_boost_multiplier = 1.0

	# Horizontal movement
	var target_speed := _direction * SPEED * _boost_multiplier

	if _direction != 0.0:
		var acceleration := ACCELERATION

		if not is_on_floor():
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

	# Gravity
	velocity.y += GRAVITY * delta

	# Jump
	if _jump and is_on_floor():
		velocity.y = JUMP_VELOCITY

	move_and_slide()

	# Detect boost tiles
	_check_boost_tiles()


func _check_boost_tiles() -> void:
	for i in range(get_slide_collision_count()):
		var collision := get_slide_collision(i)

		var collider = collision.get_collider()

		if not collider is TileMapLayer:
			continue

		# Only detect surfaces below the player
		if collision.get_normal().y > -0.5:
			continue

		var tile_info := TileQuery.get_tile_info_for_body_rid(
			collider,
			collision.get_collider_rid()
		)

		if tile_info.is_empty():
			continue

		var multiplier := float(
			tile_info.get(TileQuery.SPEED_MULTIPLIER, 1.0)
		)

		if multiplier > 1.0:
			_activate_boost(multiplier)


func _activate_boost(multiplier: float) -> void:
	if _boost_timer <= 0.0:
		print("BOOST ACTIVATED!")

	_boost_multiplier = multiplier
	_boost_timer = BOOST_DURATION


func reset_boost() -> void:
	_boost_timer = 0.0
	_boost_multiplier = 1.0


@rpc("any_peer", "call_local", "unreliable_ordered")
func _send_input(direction: float, jump: bool) -> void:
	if not multiplayer.is_server():
		return

	if multiplayer.get_remote_sender_id() != peer_id:
		return

	_direction = clampf(direction, -1.0, 1.0) if is_finite(direction) else 0.0
	_jump = jump
