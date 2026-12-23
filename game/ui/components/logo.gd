class_name GameLogo
extends Control
## "VELOCITY RUSH" wordmark: gold gradient fill, navy outline, blue/red energy underline and a spinning
## ring standing in for the space between the words.

const LEFT_WORD := "VELOCITY"
const RIGHT_WORD := "RUSH"

@export var title_size := 96
var _t := 0.0
var _emblem: RingEmblem

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var font := Palette.display_font()
	var words_w := font.get_string_size(LEFT_WORD + RIGHT_WORD, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x
	custom_minimum_size = Vector2(words_w + title_size * 2.2, title_size * 1.6)
	_emblem = RingEmblem.new()
	_emblem.custom_minimum_size = Vector2(title_size * 1.25, title_size * 1.25)
	_emblem.size = _emblem.custom_minimum_size
	_emblem.glow = 0.9
	_emblem.spin_speed = 0.45
	add_child(_emblem)
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	_emblem.position = Vector2(size.x * 0.5 - _emblem.size.x * 0.5, size.y * 0.42 - _emblem.size.y * 0.5)

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()

func _draw() -> void:
	var font := Palette.display_font()
	var y := size.y * 0.42 + title_size * 0.36
	var gap := title_size * 0.7
	var left := LEFT_WORD
	var right := RIGHT_WORD
	var lw := font.get_string_size(left, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x
	var rw := font.get_string_size(right, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x
	# The ring sits between the words; centre the whole group (the words differ in length).
	var total := lw + gap * 2.0 + rw
	var lx := size.x * 0.5 - total * 0.5
	var rx := lx + lw + gap * 2.0
	_emblem.position = Vector2(lx + lw + gap - _emblem.size.x * 0.5, _emblem.position.y)
	for pair in [[left, lx], [right, rx]]:
		var s: String = pair[0]
		var x: float = pair[1]
		# Drop shadow + thick outline
		draw_string_outline(font, Vector2(x + 4, y + 7), s, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size, 18, Color(0, 0, 0, 0.5))
		draw_string_outline(font, Vector2(x, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size, 16, Palette.NAVY_DEEP)
		draw_string_outline(font, Vector2(x, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size, 6, Palette.GOLD_DARK)
		# Two-tone gold fill: draw lower half darker using clipping by layering.
		draw_string(font, Vector2(x, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size, Palette.GOLD)
		draw_string(font, Vector2(x, y - 2), s, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size, Color(Palette.GOLD_LIGHT, 0.35))
	# Energy underline
	var uy := y + title_size * 0.22
	var half := size.x * 0.42
	var pulse := 0.6 + 0.4 * sin(_t * 3.0)
	draw_line(Vector2(size.x * 0.5 - half, uy), Vector2(size.x * 0.5 - 10, uy), Color(Palette.BLUE, pulse), 6.0, true)
	draw_line(Vector2(size.x * 0.5 + 10, uy), Vector2(size.x * 0.5 + half, uy), Color(Palette.RED, pulse), 6.0, true)
	var sweep := fmod(_t * 0.5, 1.0)
	draw_circle(Vector2(size.x * 0.5 - half + half * 2.0 * sweep, uy), 5.0, Color(1, 1, 1, 0.8))
