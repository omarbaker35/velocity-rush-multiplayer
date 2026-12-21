class_name LevelThumb
extends Control
## Miniature animated preview of a stage's theme (sky, terrain silhouette, rings).

var info: LevelInfo
var locked := false
var _t := 0.0

func _process(delta: float) -> void:
	_t += delta * Settings.motion_scale()
	queue_redraw()

func _draw() -> void:
	if info == null:
		return
	var r := Rect2(Vector2.ZERO, size)
	var shores := info.theme == &"shores"
	var top := Color("#2E8BFF") if shores else Color("#06070C")
	var bottom := Color("#FFD9A0") if shores else Color("#3A0812")
	var steps := 24
	for i in steps:
		var y0 := size.y * i / steps
		draw_rect(Rect2(0, y0, size.x, size.y / steps + 1), top.lerp(bottom, float(i) / steps))
	if shores:
		draw_circle(Vector2(size.x * 0.78, size.y * 0.25), size.y * 0.12, Color("#FFF4C8"))
		var pts := PackedVector2Array([Vector2(0, size.y)])
		for i in 13:
			var x := size.x * i / 12.0
			pts.append(Vector2(x, size.y * 0.62 + sin(i * 0.9 + _t * 0.5) * 8.0))
		pts.append(Vector2(size.x, size.y))
		draw_colored_polygon(pts, Color("#3FC34A"))
		draw_rect(Rect2(0, size.y * 0.8, size.x, size.y * 0.2), Color("#B8743A"))
		for i in 4:
			draw_rect(Rect2(0, size.y * 0.82 + i * 6, size.x, 3), Color("#9A5A2A"))
	else:
		for i in 9:
			var x := size.x * i / 9.0
			var h := size.y * (0.3 + 0.35 * fmod(i * 0.37, 1.0))
			draw_rect(Rect2(x, size.y - h, size.x / 11.0, h), Color("#0E1018"))
			draw_rect(Rect2(x + 4, size.y - h + 8, 4, 4), Color(Palette.RED, 0.5 + 0.5 * sin(_t * 3.0 + i)))
		draw_rect(Rect2(0, size.y * 0.8, size.x, size.y * 0.2), Color("#1C1F2B"))
		draw_rect(Rect2(0, size.y * 0.8, size.x, 3), Palette.RED)
		var lx := size.x * 0.55
		draw_rect(Rect2(lx, size.y * 0.5, 4, size.y * 0.3), Color(Palette.RED, 0.6 + 0.4 * sin(_t * 8.0)))
	for i in 6:
		var x := size.x * (0.12 + i * 0.12)
		var y := size.y * 0.55 - sin(float(i) / 5.0 * PI) * size.y * 0.18
		var sx := maxf(absf(cos(_t * 3.0 + i * 0.5)), 0.15)
		draw_set_transform(Vector2(x, y), 0.0, Vector2(sx, 1.0))
		draw_arc(Vector2.ZERO, 6.0, 0, TAU, 16, Palette.GOLD, 2.5, true)
		draw_set_transform(Vector2.ZERO)
	if locked:
		draw_rect(r, Color(0, 0, 0, 0.6))
		var c := size * 0.5
		draw_rect(Rect2(c + Vector2(-16, -4), Vector2(32, 26)), Palette.TEXT_DIM)
		draw_arc(c + Vector2(0, -6), 11.0, PI, TAU, 16, Palette.TEXT_DIM, 4.0, true)
	draw_rect(r, Color(Palette.GOLD, 0.6), false, 2.0)
