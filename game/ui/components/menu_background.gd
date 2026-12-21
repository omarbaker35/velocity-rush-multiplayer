class_name MenuBackground
extends Control
## Animated backdrop shared by every menu: deep navy gradient, drifting energy streaks in Bolt blue
## and Umbra red, parallax golden rings and dust motes. Gives all screens one visual identity.

var accent_left: Color = Palette.BLUE
var accent_right: Color = Palette.RED
var _t := 0.0
var _rings: Array = []
var _motes: Array = []
var _bg: TextureRect

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg = TextureRect.new()
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.stretch_mode = TextureRect.STRETCH_SCALE
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	g.colors = PackedColorArray([Color("#1A2A55"), Palette.NAVY, Palette.NAVY_DEEP])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.35)
	gt.fill_to = Vector2(1.1, 1.0)
	gt.width = 256
	gt.height = 256
	_bg.texture = gt
	add_child(_bg)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in 18:
		_rings.append({"x": rng.randf(), "y": rng.randf(), "depth": rng.randf_range(0.3, 1.0), "phase": rng.randf() * TAU})
	for i in 60:
		_motes.append({"x": rng.randf(), "y": rng.randf(), "s": rng.randf_range(0.5, 2.0), "v": rng.randf_range(0.01, 0.04)})

func _process(delta: float) -> void:
	_t += delta * Settings.motion_scale()
	queue_redraw()

func _draw() -> void:
	var w := size.x
	var h := size.y
	# Energy streaks
	for i in 7:
		var left := i % 2 == 0
		var col := accent_left if left else accent_right
		var y := h * (0.15 + i * 0.12) + sin(_t * 0.6 + i) * 20.0
		var x := fmod(_t * (120.0 + i * 30.0) + i * 400.0, w + 600.0) - 300.0
		if not left:
			x = w - x
		var len := 260.0 + i * 20.0
		var dir := 1.0 if left else -1.0
		for k in 6:
			var tt := k / 6.0
			draw_line(Vector2(x - dir * len * tt, y), Vector2(x - dir * len * (tt + 0.17), y), Color(col, 0.22 * (1.0 - tt)), 3.0 + 3.0 * (1.0 - tt), true)
	# Big faint ring motif behind content
	var c := Vector2(w * 0.5, h * 0.42)
	var big := minf(w, h) * 0.36
	draw_arc(c, big, 0, TAU, 96, Color(Palette.GOLD, 0.06), 22.0, true)
	draw_arc(c, big, _t * 0.4, _t * 0.4 + 1.2, 32, Color(Palette.GOLD, 0.16), 4.0, true)
	draw_arc(c, big * 1.25, -_t * 0.25, -_t * 0.25 + 0.8, 32, Color(Palette.CYAN, 0.12), 3.0, true)
	# Parallax rings
	for r in _rings:
		var d: float = r["depth"]
		var px: float = fmod(r["x"] * w + _t * 18.0 * d, w + 80.0) - 40.0
		var py: float = r["y"] * h + sin(_t + r["phase"]) * 12.0 * d
		var rad := 6.0 + 10.0 * d
		var sx := maxf(absf(cos(_t * 2.0 + r["phase"])), 0.12)
		draw_set_transform(Vector2(px, py), 0.0, Vector2(sx, 1.0))
		draw_arc(Vector2.ZERO, rad, 0, TAU, 24, Color(Palette.GOLD, 0.25 + 0.45 * d), 2.5 + 2.0 * d, true)
		draw_set_transform(Vector2.ZERO)
	for m in _motes:
		var mx: float = m["x"] * w
		var my: float = fmod(m["y"] * h - _t * m["v"] * h + h, h)
		draw_circle(Vector2(mx, my), m["s"], Color(1, 1, 1, 0.25))
	# Vignette edges
	draw_rect(Rect2(0, h - 120, w, 120), Color(0, 0, 0, 0.25))
