
class_name LevelCamera
extends Camera2D

@export var manual_control: bool = true
@export var pan_speed: float = 800.0
@export var min_zoom: float = 0.4
@export var max_zoom: float = 2.0

var _dragging: bool = false


func _process(delta: float) -> void:
	if not manual_control:
		return
	var direction := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	position += direction * pan_speed * delta / zoom.x
	_clamp_to_limits()


func _unhandled_input(event: InputEvent) -> void:
	if not manual_control:
		return
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index == MOUSE_BUTTON_WHEEL_UP and mouse.pressed:
			_set_zoom_level(zoom.x * 1.1)
		elif mouse.button_index == MOUSE_BUTTON_WHEEL_DOWN and mouse.pressed:
			_set_zoom_level(zoom.x / 1.1)
		elif mouse.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			_dragging = mouse.pressed
	elif event is InputEventMouseMotion and _dragging:
		position -= (event as InputEventMouseMotion).relative / zoom.x
		_clamp_to_limits()


func _set_zoom_level(value: float) -> void:
	var z := clampf(value, min_zoom, max_zoom)
	zoom = Vector2(z, z)


func _clamp_to_limits() -> void:
	var half := get_viewport_rect().size / (2.0 * zoom.x)
	position.x = clampf(position.x, limit_left + half.x, maxf(limit_left + half.x, limit_right - half.x))
	position.y = clampf(position.y, limit_top + half.y, maxf(limit_top + half.y, limit_bottom - half.y))
