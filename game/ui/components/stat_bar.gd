class_name StatBar
extends HBoxContainer
## Label + 10 segmented pips that fill with an animated sweep.

@export var title := ""
@export var value := 5
@export var color := Palette.CYAN
var _shown := 0.0
var _pips: Control

static func make(title: String, p_value: int, p_color: Color) -> StatBar:
	var s := StatBar.new()
	s.value = p_value
	s.color = p_color
	s.title = title
	return s

func _ready() -> void:
	add_theme_constant_override("separation", 12)
	var l := UiKit.label(title, 16, Palette.TEXT_DIM, true)
	l.custom_minimum_size.x = 110
	add_child(l)
	_pips = Control.new()
	_pips.custom_minimum_size = Vector2(180, 18)
	_pips.draw.connect(_draw_pips)
	add_child(_pips)

func set_value(v: int) -> void:
	value = v
	_shown = 0.0

func _process(delta: float) -> void:
	if _shown < value:
		_shown = minf(_shown + delta * 18.0, value)
		_pips.queue_redraw()

func _draw_pips() -> void:
	for i in 10:
		var r := Rect2(i * 22, 2, 18, 14)
		var on := i < int(_shown)
		var sb := StyleBoxFlat.new()
		sb.skew = Vector2(0.3, 0)
		sb.bg_color = color if on else Color(Palette.NAVY_LIGHT, 0.9)
		sb.border_color = Color(color.lightened(0.4), 0.8) if on else Color(Palette.TEXT_DIM, 0.25)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(2)
		_pips.draw_style_box(sb, r)
