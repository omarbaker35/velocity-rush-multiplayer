class_name UiKit
extends RefCounted
## Small factory helpers so screens stay declarative and visually consistent.

static func label(text: String, size := 20, color := Palette.WHITE, display := false, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.label_settings = Palette.label(size, color, display, 0, display)
	l.horizontal_alignment = align
	return l

static func wrap_label(text: String, size := 18, color := Palette.TEXT_DIM) -> Label:
	var l := label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 200
	return l

static func vbox(sep := 12) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v

static func hbox(sep := 12) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h

static func panel(accent: Color = Palette.GOLD, bg_alpha := 0.94) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := UiTheme.box(Color(Palette.NAVY, bg_alpha), Color(accent, 0.8), 2, 14, 16)
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.content_margin_top = 20
	sb.content_margin_bottom = 20
	p.add_theme_stylebox_override("panel", sb)
	return p

## Formats a number for display: integers (JSON numbers arrive as floats) get thousands separators.
static func num(v: Variant) -> String:
	if typeof(v) != TYPE_INT and typeof(v) != TYPE_FLOAT:
		return str(v)
	var f := float(v)
	if not is_equal_approx(f, roundf(f)):
		return "%.1f" % f
	var digits := str(absi(int(roundf(f))))
	var out := ""
	while digits.length() > 3:
		out = "," + digits.right(3) + out
		digits = digits.left(digits.length() - 3)
	return ("-" if f < 0 else "") + digits + out

static func spacer(h := true) -> Control:
	var c := Control.new()
	if h:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c

static func small_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(140, 44)
	b.set_meta(&"kit_small", true)  # lets tests tell built-in click-sound hooks from real handlers
	b.add_theme_font_size_override("font_size", 18)
	hook_small_button(b)
	return b

## Click / hover sounds of a small button. Buttons loaded from a scene call this from their screen script.
static func hook_small_button(b: Button) -> void:
	b.set_meta(&"kit_small", true)
	b.pressed.connect(func() -> void: Audio.sfx(&"ui_select"))
	b.mouse_entered.connect(func() -> void: Audio.sfx(&"ui_move", 0.02, -6.0))

## Header row: spinning ring + title + optional subtitle.
static func header(title: String, subtitle := "", accent := Palette.GOLD) -> HBoxContainer:
	var row := hbox(16)
	var e := RingEmblem.new()
	e.custom_minimum_size = Vector2(64, 64)
	e.spin_speed = 0.5
	e.glow = 0.6
	row.add_child(e)
	var col := vbox(0)
	var t := Label.new()
	t.text = title
	t.label_settings = Palette.label(44, accent, true, 8)
	col.add_child(t)
	if not subtitle.is_empty():
		col.add_child(label(subtitle, 18, Palette.TEXT_DIM))
	row.add_child(col)
	return row

## Entrance animation (fade + scale pop). Deliberately does NOT animate `position`: containers own
## their children's positions, and tweening it fights the layout (controls pile up at the origin).
## `offset` sets the pop direction: horizontal offsets pivot from that side.
static func tween_in(node: CanvasItem, delay := 0.0, offset := Vector2(0, 30)) -> void:
	if not (node is Control):
		return
	var c := node as Control
	c.modulate.a = 0.0
	var start := Vector2.ONE if Settings.reduced_motion else Vector2(0.94, 0.94)
	c.scale = start
	var set_pivot := func() -> void:
		var px := 0.0 if offset.x < 0.0 else (c.size.x if offset.x > 0.0 else c.size.x * 0.5)
		c.pivot_offset = Vector2(px, c.size.y * (0.5 if offset.y == 0.0 else 1.0))
	c.resized.connect(set_pivot)
	var tw := c.create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(set_pivot)
	tw.tween_property(c, "modulate:a", 1.0, 0.3)
	tw.parallel().tween_property(c, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
