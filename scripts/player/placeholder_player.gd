extends CharacterBody2D
## Temporary player (a colored square) until Role 2's controller is ready.
## The owner sends input; only the host simulates; position is synced back.

const SPEED := 300.0
const JUMP_VELOCITY := -450.0
const GRAVITY := 1200.0

var peer_id := 1
var display_name := ""
var _direction := 0.0
var _jump := false


func _ready() -> void:
	$NameLabel.text = display_name
	$Body.color = Color.from_hsv(fposmod(peer_id * 0.618, 1.0), 0.7, 0.9)


func _physics_process(delta: float) -> void:
	if peer_id == multiplayer.get_unique_id():
		_send_input.rpc_id(1, Input.get_axis("ui_left", "ui_right"),
				Input.is_action_pressed("ui_accept"))
	if not multiplayer.is_server():
		return
	velocity.x = _direction * SPEED
	velocity.y += GRAVITY * delta
	if _jump and is_on_floor():
		velocity.y = JUMP_VELOCITY
	move_and_slide()


@rpc("any_peer", "call_local", "unreliable_ordered")
func _send_input(direction: float, jump: bool) -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != peer_id:
		return
	_direction = clampf(direction, -1.0, 1.0) if is_finite(direction) else 0.0
	_jump = jump
