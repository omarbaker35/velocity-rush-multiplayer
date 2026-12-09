extends CharacterBody2D
## Temporary player (a colored square) until Role 2's controller is ready.
## The owner sends input through NetworkManager; only the host simulates;
## position is synced back.

const SPEED := 300.0
const JUMP_VELOCITY := -450.0
const GRAVITY := 1200.0

var peer_id := 1
var display_name := ""


func _ready() -> void:
	$NameLabel.text = display_name
	$Body.color = Color.from_hsv(fposmod(peer_id * 0.618, 1.0), 0.7, 0.9)


func _physics_process(delta: float) -> void:
	if peer_id == multiplayer.get_unique_id():
		NetworkManager.send_input(Input.get_axis("ui_left", "ui_right"),
				Input.is_action_pressed("ui_accept"))
	if not multiplayer.is_server():
		return
	var input: Dictionary = NetworkManager.get_input(peer_id)
	velocity.x = input.direction * SPEED
	velocity.y += GRAVITY * delta
	if input.jump and is_on_floor():
		velocity.y = JUMP_VELOCITY
	move_and_slide()
