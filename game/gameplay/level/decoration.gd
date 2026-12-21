class_name Decoration
extends Node2D
## Non-colliding scenery: palms (Solar Shores) or neon pylons (Neon Abyss).

var theme: StringName = &"shores"
var variant := 0

func _ready() -> void:
	z_index = -1
	OffscreenCull.attach(self, Rect2(-160, -360, 320, 400))

func _process(_delta: float) -> void:
	if theme == &"abyss":
		queue_redraw()

func _draw() -> void:
	if theme == &"shores":
		_draw_palm()
	else:
		_draw_pylon()

func _draw_palm() -> void:
	var h := 110.0 + variant * 20.0
	var lean := 18.0 if variant % 2 == 0 else -14.0
	var trunk := Color("#8B5A2B")
	var pts := PackedVector2Array()
	for i in 9:
		var t := i / 8.0
		pts.append(Vector2(lean * t * t, -h * t))
	draw_polyline(pts, trunk, 9.0)
	for i in 8:
		var p := pts[i]
		draw_line(p + Vector2(-5, 0), p + Vector2(5, -2), trunk.darkened(0.3), 2.0)
	var top := pts[8]
	var leaf := Color("#2FA84F")
	for a in [-2.6, -2.0, -1.4, -0.9, -0.4, 0.2]:
		var tip := top + Vector2(cos(a), sin(a) * 0.6 + 0.35) * 58.0
		var mid := top + (tip - top) * 0.5 + Vector2(0, -14)
		draw_polyline(PackedVector2Array([top, mid, tip]), leaf, 7.0)
		draw_polyline(PackedVector2Array([top, mid, tip]), leaf.lightened(0.3), 2.0)
	draw_circle(top + Vector2(4, 6), 6.0, Color("#6B3E1E"))

func _draw_pylon() -> void:
	var h := 140.0 + variant * 30.0
	draw_rect(Rect2(-6, -h, 12, h), Color("#1C1F2B"))
	draw_rect(Rect2(-10, -h - 6, 20, 8), Color("#2A2F3E"))
	var t := Time.get_ticks_msec() / 1000.0
	var glow := 0.6 + 0.4 * sin(t * 2.0 + variant)
	var c := Color("#E52535") if variant != 1 else Color("#00D9FF")
	for i in 4:
		var y := -h + 20 + i * (h - 30) / 4.0
		draw_rect(Rect2(-4, y, 8, 10), Color(c, glow))
	draw_circle(Vector2(0, -h - 10), 5.0, Color(c, glow))
