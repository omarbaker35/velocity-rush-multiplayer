class_name TypingDots
extends Control
## Three bouncing dots shown while waiting for the first token.

var _t := 0.0
func _init() -> void:
	custom_minimum_size = Vector2(84, 40)
func _process(delta: float) -> void:
	_t += delta
	queue_redraw()
func _draw() -> void:
	draw_style_box(UiTheme.box(Palette.NAVY_LIGHT, Color(Palette.CYAN, 0.6), 2, 16), Rect2(Vector2.ZERO, size))
	for i in 3:
		var y := size.y * 0.5 - maxf(0.0, sin(_t * 7.0 - i * 0.9)) * 6.0 * Settings.motion_scale()
		draw_circle(Vector2(24 + i * 18, y), 5.0, Palette.CYAN.lerp(Palette.WHITE, 0.3 * i))
