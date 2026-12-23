class_name OrbitAvatar
extends Control
## Animated ORBIT avatar: a cyan ring with an orbiting spark and a pulsing core.

var thinking := false
var _t := 0.0
func _process(delta: float) -> void:
	_t += delta * (2.4 if thinking else 1.0) * Settings.motion_scale()
	queue_redraw()
func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5 - 4.0
	draw_circle(c, r + 3.0, Color(Palette.CYAN, 0.12 + (0.1 * sin(_t * 3.0) if thinking else 0.0)))
	draw_arc(c, r, 0, TAU, 64, Palette.CYAN, 5.0, true)
	draw_arc(c, r - 6.0, _t, _t + PI * 0.9, 32, Color(Palette.GOLD, 0.9), 3.0, true)
	var core := 0.32 + 0.05 * sin(_t * 4.0)
	draw_circle(c, r * core, Palette.NAVY_LIFT)
	draw_circle(c, r * core * 0.55, Palette.CYAN.lightened(0.3))
	var spark := c + Vector2(cos(_t * 1.6), sin(_t * 1.6)) * (r - 1.0)
	draw_circle(spark, 5.0, Palette.WHITE)
