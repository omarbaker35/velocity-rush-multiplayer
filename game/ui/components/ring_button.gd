class_name RingButton
extends Button
## Primary menu button: skewed arcade plate + spinning RingEmblem icon. Animates on hover/focus,
## plays UI sounds, and is fully keyboard / gamepad navigable.

var emblem: RingEmblem
@export var accent: Color = Palette.CYAN
var subtitle: String = ""
var _base_scale := Vector2.ONE

static func make(label_text: String, p_accent: Color = Palette.CYAN, min_width := 340.0, height := 58.0) -> RingButton:
	var b := RingButton.new()
	b.text = label_text
	b.accent = p_accent
	b.custom_minimum_size = Vector2(min_width, height)
	return b

func _ready() -> void:
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	focus_mode = Control.FOCUS_ALL
	add_theme_constant_override("h_separation", 14)
	emblem = RingEmblem.new()
	emblem.custom_minimum_size = Vector2(36, 36)
	emblem.rim_color = accent
	emblem.spin_speed = 0.35
	emblem.glow = 0.2
	emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	emblem.position = Vector2(14, (custom_minimum_size.y - 36) * 0.5)
	emblem.size = Vector2(36, 36)
	add_child(emblem)
	add_theme_constant_override("icon_max_width", 0)
	# Leave room for the emblem on the left.
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var sb := get_theme_stylebox(state).duplicate() as StyleBox
		sb.content_margin_left = 62
		add_theme_stylebox_override(state, sb)
	mouse_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))
	focus_entered.connect(_on_hover.bind(true))
	focus_exited.connect(_on_hover.bind(false))
	pressed.connect(_on_pressed)
	resized.connect(func() -> void:
		pivot_offset = size * 0.5
		emblem.position = Vector2(14, (size.y - 36) * 0.5))

func _on_hover(on: bool) -> void:
	if disabled:
		return
	emblem.hovered = on or has_focus()
	var target := Vector2(1.04, 1.04) if (on or has_focus()) else Vector2.ONE
	create_tween().tween_property(self, "scale", target, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if on:
		Audio.sfx(&"ui_move", 0.02, -4.0)

func _on_pressed() -> void:
	Audio.sfx(&"ui_select", 0.02)
	emblem.burst(10)
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(0.97, 0.97), 0.05)
	tw.tween_property(self, "scale", Vector2(1.04, 1.04), 0.1)
