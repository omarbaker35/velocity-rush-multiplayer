class_name LevelBackground
extends Node2D
## Layered parallax backdrop drawn procedurally per theme (sky, far, mid, near layers).

var theme: StringName = &"shores"

func _ready() -> void:
	z_index = -100
	var sky_layer := CanvasLayer.new()
	sky_layer.layer = -20
	add_child(sky_layer)
	var sky := TextureRect.new()
	sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sky.stretch_mode = TextureRect.STRETCH_SCALE
	var g := Gradient.new()
	if theme == &"shores":
		g.set_color(0, Color("#2E8BFF"))
		g.set_color(1, Color("#FFD9A0"))
	else:
		g.set_color(0, Color("#05060B"))
		g.set_color(1, Color("#3A0812"))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 256
	sky.texture = gt
	sky_layer.add_child(sky)
	_add_layer(BgLayer.FAR, 0.12, 1600.0)
	_add_layer(BgLayer.MID, 0.3, 1400.0)
	_add_layer(BgLayer.NEAR, 0.55, 1200.0)

func _add_layer(kind: int, scale: float, width: float) -> void:
	var p := Parallax2D.new()
	p.scroll_scale = Vector2(scale, scale * 0.5)
	p.repeat_size = Vector2(width, 0)
	p.repeat_times = 4
	p.scroll_offset = Vector2(0, 0)
	var l := BgLayer.new()
	l.kind = kind
	l.theme = theme
	l.width = width
	p.add_child(l)
	add_child(p)


class BgLayer extends Node2D:
	enum { FAR, MID, NEAR }
	var kind := 0
	var theme: StringName = &"shores"
	var width := 1400.0
	var _rng := RandomNumberGenerator.new()

	func _process(_d: float) -> void:
		if theme == &"abyss" or kind == FAR:
			queue_redraw()

	func _draw() -> void:
		_rng.seed = kind * 7919 + (1 if theme == &"abyss" else 0)
		var t := Time.get_ticks_msec() / 1000.0
		if theme == &"shores":
			_draw_shores(t)
		else:
			_draw_abyss(t)

	func _draw_shores(t: float) -> void:
		match kind:
			FAR:
				draw_circle(Vector2(width * 0.7, 120), 70.0, Color(1, 0.95, 0.7, 0.35))
				draw_circle(Vector2(width * 0.7, 120), 48.0, Color("#FFF4C8"))
				for i in 5:
					var cx := fmod(i * 330.0 + t * 8.0, width)
					var cy := 80.0 + (i % 3) * 40.0
					for j in 4:
						draw_circle(Vector2(cx + j * 26.0, cy + sin(j) * 6.0), 22.0 - absf(j - 1.5) * 4.0, Color(1, 1, 1, 0.85))
				var pts := PackedVector2Array([Vector2(0, 520)])
				for i in 17:
					var x := i * width / 16.0
					pts.append(Vector2(x, 330.0 + sin(i * 1.7) * 50.0 + cos(i * 0.6) * 30.0))
				pts.append(Vector2(width, 520))
				draw_colored_polygon(pts, Color("#7E8FD6"))
				draw_rect(Rect2(0, 440, width, 400), Color("#3BA6E8"))
				for i in 24:
					var sx := _rng.randf() * width
					var sy := 450.0 + _rng.randf() * 60.0
					draw_line(Vector2(sx, sy), Vector2(sx + 18, sy), Color(1, 1, 1, 0.35 + 0.3 * sin(t * 2.0 + i)), 2.0)
			MID:
				var pts := PackedVector2Array([Vector2(0, 900)])
				for i in 33:
					var x := i * width / 32.0
					pts.append(Vector2(x, 470.0 + sin(i * 0.9) * 40.0))
				pts.append(Vector2(width, 900))
				draw_colored_polygon(pts, Color("#3E9B58"))
				for i in 6:
					var y := 520.0 + i * 40.0
					draw_line(Vector2(0, y), Vector2(width, y + 10), Color(0.2, 0.5, 0.3, 0.25), 6.0)
			NEAR:
				for i in 7:
					var x := i * width / 7.0 + 60.0
					var h := 220.0 + _rng.randf() * 80.0
					draw_rect(Rect2(x, 640 - h, 70, h + 400), Color("#C98B4B"))
					draw_rect(Rect2(x, 640 - h, 70, 14), Color("#5CCF5C"))
					draw_rect(Rect2(x + 52, 640 - h + 14, 18, h + 400), Color(0, 0, 0, 0.12))

	func _draw_abyss(t: float) -> void:
		match kind:
			FAR:
				for i in 60:
					var sx := _rng.randf() * width
					var sy := _rng.randf() * 400.0
					draw_circle(Vector2(sx, sy), 1.0 + _rng.randf(), Color(1, 0.6, 0.6, 0.3 + 0.3 * sin(t + i)))
				draw_circle(Vector2(width * 0.3, 160), 90.0, Color(0.9, 0.1, 0.2, 0.15))
				draw_arc(Vector2(width * 0.3, 160), 60.0, 0, TAU, 48, Color(1, 0.2, 0.3, 0.6), 3.0, true)
			MID:
				for i in 14:
					var x := i * width / 14.0
					var h := 200.0 + _rng.randf() * 260.0
					draw_rect(Rect2(x, 700 - h, 80, h + 300), Color("#0E1018"))
					for wy in int(h / 26.0):
						for wx in 3:
							if _rng.randf() < 0.45:
								var c := Color("#E52535") if _rng.randf() < 0.7 else Color("#00D9FF")
								draw_rect(Rect2(x + 10 + wx * 22, 700 - h + 12 + wy * 26, 10, 8), Color(c, 0.55))
			NEAR:
				for i in 8:
					var x := i * width / 8.0
					draw_rect(Rect2(x, 0, 16, 1400), Color("#151821"))
					var y := fmod(t * 120.0 + i * 170.0, 900.0)
					draw_rect(Rect2(x + 4, y, 8, 40), Color(0.9, 0.15, 0.25, 0.5))
				draw_line(Vector2(0, 690), Vector2(width, 690), Color(0.9, 0.15, 0.25, 0.35), 3.0)
