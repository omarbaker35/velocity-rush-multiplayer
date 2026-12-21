class_name PlayerCamera
extends Camera2D
## Follow camera with velocity look-ahead, vertical deadzone and accessible screen shake.

var target: Player
var bounds: Rect2
var _shake_strength := 0.0
var _shake_time := 0.0
var _look := Vector2.ZERO
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	limit_left = int(bounds.position.x)
	limit_top = int(bounds.position.y) - 256
	limit_right = int(bounds.end.x)
	limit_bottom = int(bounds.end.y)
	position_smoothing_enabled = true
	position_smoothing_speed = 9.0
	process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	Events.camera_shake.connect(shake)
	make_current()

func snap_to_target() -> void:
	if target:
		global_position = target.global_position + Vector2(0, -40)
		reset_smoothing()

func shake(strength: float, duration: float) -> void:
	var s := strength * Settings.screen_shake * Settings.motion_scale()
	if s > _shake_strength:
		_shake_strength = s
		_shake_time = duration

func _physics_process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	var v := target.velocity
	var want := Vector2(clampf(v.x * 0.22, -200.0, 200.0), clampf(v.y * 0.08, -40.0, 90.0))
	_look = _look.lerp(want, 1.0 - exp(-delta * 3.0))
	global_position = target.global_position + Vector2(0, -40) + _look
	if _shake_time > 0.0:
		_shake_time -= delta
		offset = Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * _shake_strength
		if _shake_time <= 0.0:
			_shake_strength = 0.0
			offset = Vector2.ZERO
