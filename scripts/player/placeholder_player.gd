extends CharacterBody2D
## Temporary player (a colored square) until Role 2's controller is ready.
## The NetSync child decides who runs step(): the host for every player, and
## the owning client for its own square (prediction). See docs/networking.md.

const SPEED := 300.0
const JUMP_VELOCITY := -450.0
const GRAVITY := 1200.0

var peer_id := 1
var display_name := ""
## is_on_floor() as of the last step. Kept as state so a replay starts from
## the floor contact the host had, not the one this peer last computed.
var _on_floor := false


func _ready() -> void:
	$NameLabel.text = display_name
	$Body.color = Color.from_hsv(fposmod(peer_id * 0.618, 1.0), 0.7, 0.9)


## The local player's input this tick: [direction, jump].
func read_input() -> Array:
	return [Input.get_axis("ui_left", "ui_right"), Input.is_action_pressed("ui_accept")]


## One tick of movement. Depends only on the input and capture_state().
func step(direction: float, jump: bool, delta: float) -> void:
	velocity.x = direction * SPEED
	velocity.y += GRAVITY * delta
	if jump and _on_floor:
		velocity.y = JUMP_VELOCITY
	move_and_slide()
	_on_floor = is_on_floor()


func capture_state() -> Array:
	return [position, velocity, _on_floor]


func restore_state(state: Array) -> void:
	if state.size() != 3:
		return
	position = state[0]
	velocity = state[1]
	_on_floor = state[2]
