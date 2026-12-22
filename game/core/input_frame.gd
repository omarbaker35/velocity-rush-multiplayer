class_name InputFrame
extends RefCounted
## Compact, network-friendly input state for one physics tick. The bitmask is what travels over the
## wire; "just pressed" edges are derived inside Player.simulate() from the previous frame, so the
## server reproduces exactly what the client predicted.

const LEFT := 1
const RIGHT := 2
const UP := 4
const DOWN := 8
const JUMP := 16
const ABILITY := 32
const ALL := 63

## While a text field has the player's attention (NPC dialogue), typed letters must not move the racer.
static var blocked := false

## `prefix` selects an action set: "" = the shared actions, "p1_" / "p2_" = the two local-player sets.
static func from_actions(prefix: String = "") -> int:
	var b := 0
	if blocked:
		return b
	if Input.is_action_pressed(StringName(prefix + "move_left")): b |= LEFT
	if Input.is_action_pressed(StringName(prefix + "move_right")): b |= RIGHT
	if Input.is_action_pressed(StringName(prefix + "move_up")): b |= UP
	if Input.is_action_pressed(StringName(prefix + "move_down")): b |= DOWN
	if Input.is_action_pressed(StringName(prefix + "jump")): b |= JUMP
	if Input.is_action_pressed(StringName(prefix + "ability")): b |= ABILITY
	return b

static func axis_x(bits: int) -> float:
	return float(int(bits & RIGHT != 0) - int(bits & LEFT != 0))

static func axis_y(bits: int) -> float:
	return float(int(bits & DOWN != 0) - int(bits & UP != 0))

static func is_valid(bits: int) -> bool:
	return bits >= 0 and bits <= ALL
