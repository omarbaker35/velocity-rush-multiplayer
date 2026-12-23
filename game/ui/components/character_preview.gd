class_name CharacterPreview
extends Control
## Large animated character render for menus (uses the same PlayerVisual as gameplay).

var stats: CharacterStats
@export var state: StringName = &"idle":
	set(v):
		state = v
		if _visual:
			_visual.preview_state = v
@export var scale_factor := 3.0
var _visual: PlayerVisual
var _t := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(220, 240)
	_visual = PlayerVisual.new()
	_visual.preview_mode = true
	_visual.preview_stats = stats
	_visual.preview_state = state
	_visual.scale = Vector2.ONE * scale_factor
	add_child(_visual)
	resized.connect(_layout)
	_layout()

func set_stats(s: CharacterStats) -> void:
	stats = s
	if _visual:
		_visual.preview_stats = s

func _layout() -> void:
	if _visual:
		_visual.position = Vector2(size.x * 0.5, size.y * 0.86)

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()

func _draw() -> void:
	if stats == null:
		return
	var base := Vector2(size.x * 0.5, size.y * 0.86)
	var c := stats.trail_color
	draw_set_transform(base, 0.0, Vector2(1.0, 0.25))
	draw_circle(Vector2.ZERO, 26.0 * scale_factor, Color(c, 0.18))
	draw_arc(Vector2.ZERO, 26.0 * scale_factor, 0, TAU, 48, Color(c, 0.6), 3.0, true)
	draw_arc(Vector2.ZERO, 26.0 * scale_factor, _t, _t + 1.5, 16, Color(Palette.GOLD, 0.9), 4.0, true)
	draw_set_transform(Vector2.ZERO)
