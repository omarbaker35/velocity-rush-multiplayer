class_name RingEmblem
extends Control
## THE design-system component: a metallic golden ring with Y-axis spin, glow, specular sweep,
## hover/selected states and sparkle particles. Used in buttons, headers, loaders, HUD and transitions.

@export var spin_speed: float = 1.2       ## revolutions per second of the 3-D flip
@export var glow: float = 0.4             ## 0..1 halo intensity
@export var thickness: float = 0.26       ## band thickness as a fraction of the radius
@export var rim_color: Color = Palette.CYAN ## energy rim tint (blue for Bolt, red for Umbra)
@export var hovered: bool = false:
	set(v):
		hovered = v
		_target_boost = 1.0 if v or selected else 0.0
@export var selected: bool = false:
	set(v):
		selected = v
		_target_boost = 1.0 if v or hovered else 0.0
		if v and is_inside_tree():
			burst()
@export var flat: bool = false            ## draw face-on without flipping (counters / icons)

var _t := randf() * 10.0
var _boost := 0.0
var _target_boost := 0.0
var _sparks: Array = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(48, 48)

func _process(delta: float) -> void:
	var motion := 1.0 if Engine.is_editor_hint() else Settings.motion_scale()
	_boost = move_toward(_boost, _target_boost, delta * 4.0)
	_t += delta * spin_speed * (1.0 + _boost * 2.0) * motion
	for s in _sparks:
		s["life"] -= delta
		s["pos"] += s["vel"] * delta
		s["vel"] *= 0.94
	_sparks = _sparks.filter(func(s: Dictionary) -> bool: return s["life"] > 0.0)
	if is_visible_in_tree():
		queue_redraw()

## Emits a ring of golden sparkles (selection feedback).
func burst(count := 16) -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5
	for i in count:
		var a := TAU * i / count
		_sparks.append({"pos": c + Vector2(cos(a), sin(a)) * r * 0.8,
			"vel": Vector2(cos(a), sin(a)) * randf_range(60, 160), "life": randf_range(0.3, 0.6)})

func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5 * 0.82
	var band := r * thickness
	var g := glow + _boost * 0.5
	# Halo
	for i in 4:
		var rr := r + band * (0.6 + i * 0.5)
		draw_circle(c, rr, Color(rim_color, 0.06 * g * (4 - i)))
	draw_circle(c, r + band * 0.5, Color(Palette.GOLD, 0.08 * g))
	var sx := 1.0 if flat else maxf(absf(cos(_t * TAU * 0.5)), 0.08)
	draw_set_transform(c, 0.0, Vector2(sx, 1.0))
	var segments := 48
	var light := Vector2(-0.6, -0.8).normalized()
	# Outer dark rim, then the shaded band built from short arcs.
	draw_arc(Vector2.ZERO, r, 0, TAU, segments, Palette.GOLD_DARK.darkened(0.3), band + 3.0, true)
	for i in segments:
		var a0 := TAU * i / segments
		var a1 := TAU * (i + 1) / segments
		var dir := Vector2(cos((a0 + a1) * 0.5), sin((a0 + a1) * 0.5))
		var lum := clampf(0.5 + dir.dot(light) * 0.5, 0.0, 1.0)
		var col := Palette.GOLD_DARK.lerp(Palette.GOLD, lum * 1.4) if lum < 0.7 else Palette.GOLD.lerp(Palette.GOLD_LIGHT, (lum - 0.7) / 0.3)
		draw_arc(Vector2.ZERO, r, a0 - 0.01, a1 + 0.01, 3, col, band, true)
	# Inner bevel + specular sweep
	draw_arc(Vector2.ZERO, r - band * 0.32, PI * 1.05, PI * 1.55, 16, Color(Palette.GOLD_LIGHT, 0.9), band * 0.18, true)
	var sweep := fmod(_t * 1.3, TAU)
	draw_arc(Vector2.ZERO, r + band * 0.2, sweep, sweep + 0.5, 10, Color(1, 1, 1, 0.55 + _boost * 0.3), band * 0.14, true)
	draw_arc(Vector2.ZERO, r - band * 0.5, 0, TAU, segments, Color(Palette.GOLD_DARK, 0.6), 1.5, true)
	if selected or _boost > 0.0:
		draw_arc(Vector2.ZERO, r + band * 0.8, 0, TAU, segments, Color(rim_color, 0.7 * _boost), 2.0, true)
	draw_set_transform(Vector2.ZERO)
	for s in _sparks:
		var a: float = clampf(s["life"] / 0.5, 0.0, 1.0)
		draw_circle(s["pos"], 2.5 * a + 0.5, Color(Palette.GOLD_LIGHT, a))
