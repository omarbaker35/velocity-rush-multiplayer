class_name UiTheme
extends RefCounted
## Generates the global Theme: every stock Control is restyled in the golden-ring language so no
## default Godot widget ever appears. Applied once to the root window by Router.

static var _theme: Theme

static func get_theme() -> Theme:
	if _theme == null:
		_theme = _build()
	return _theme

static func box(bg: Color, border: Color = Color.TRANSPARENT, border_w := 0, radius := 10, shadow := 0, shadow_color := Color(0, 0, 0, 0.45)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.shadow_size = shadow
	sb.shadow_color = shadow_color
	sb.anti_aliasing = true
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb

static func _build() -> Theme:
	var t := Theme.new()
	t.default_font = Palette.body_font()
	t.default_font_size = 20

	# Labels
	t.set_color("font_color", "Label", Palette.WHITE)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.4))
	t.set_constant("shadow_offset_y", "Label", 2)

	# Buttons (skewed arcade plates with metallic gold rims)
	var normal := box(Color(Palette.NAVY_LIGHT, 0.92), Color(Palette.GOLD, 0.55), 2, 8, 6)
	normal.skew = Vector2(0.12, 0)
	normal.content_margin_left = 26
	normal.content_margin_right = 26
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Palette.NAVY_LIFT
	hover.border_color = Palette.GOLD
	hover.shadow_color = Color(Palette.GOLD, 0.35)
	hover.shadow_size = 12
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Palette.GOLD
	pressed.border_color = Palette.GOLD_LIGHT
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(Palette.NAVY_LIGHT, 0.5)
	disabled.border_color = Color(Palette.TEXT_DIM, 0.3)
	var focus := normal.duplicate() as StyleBoxFlat
	focus.draw_center = false
	focus.border_color = Palette.CYAN
	focus.set_border_width_all(3)
	focus.shadow_color = Color(Palette.CYAN, 0.35)
	focus.shadow_size = 10
	for cls in ["Button", "OptionButton", "MenuButton"]:
		t.set_stylebox("normal", cls, normal)
		t.set_stylebox("hover", cls, hover)
		t.set_stylebox("pressed", cls, pressed)
		t.set_stylebox("hover_pressed", cls, pressed)
		t.set_stylebox("disabled", cls, disabled)
		t.set_stylebox("focus", cls, focus)
		t.set_font("font", cls, Palette.display_font())
		t.set_font_size("font_size", cls, 22)
		t.set_color("font_color", cls, Palette.WHITE)
		t.set_color("font_hover_color", cls, Palette.GOLD_LIGHT)
		t.set_color("font_pressed_color", cls, Palette.NAVY)
		t.set_color("font_hover_pressed_color", cls, Palette.NAVY)
		t.set_color("font_focus_color", cls, Palette.WHITE)
		t.set_color("font_disabled_color", cls, Palette.TEXT_DIM)
		t.set_constant("h_separation", cls, 12)
	t.set_icon("arrow", "OptionButton", _chevron_icon())

	# Panels
	var panel := box(Color(Palette.NAVY, 0.94), Color(Palette.GOLD, 0.7), 2, 14, 16)
	panel.content_margin_left = 24
	panel.content_margin_right = 24
	panel.content_margin_top = 20
	panel.content_margin_bottom = 20
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_stylebox("panel", "Panel", panel)

	# Text input
	var le := box(Palette.NAVY_DEEP, Color(Palette.TEXT_DIM, 0.35), 2, 8)
	var le_focus := box(Palette.NAVY_DEEP, Palette.GOLD, 2, 8, 8, Color(Palette.GOLD, 0.25))
	for cls in ["LineEdit", "TextEdit"]:
		t.set_stylebox("normal", cls, le)
		t.set_stylebox("focus", cls, le_focus)
		t.set_stylebox("read_only", cls, le)
		t.set_color("font_color", cls, Palette.WHITE)
		t.set_color("font_placeholder_color", cls, Color(Palette.TEXT_DIM, 0.7))
		t.set_color("caret_color", cls, Palette.CYAN)
		t.set_color("selection_color", cls, Color(Palette.BLUE, 0.5))
		t.set_font_size("font_size", cls, 20)

	# Sliders: gold-ring grabber on a cyan energy track
	var track := box(Palette.NAVY_DEEP, Color(Palette.TEXT_DIM, 0.3), 1, 6)
	track.content_margin_top = 5
	track.content_margin_bottom = 5
	var fill := box(Palette.BLUE, Color.TRANSPARENT, 0, 6)
	fill.content_margin_top = 5
	fill.content_margin_bottom = 5
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", box(Palette.CYAN, Color.TRANSPARENT, 0, 6))
	var ring_icon := _ring_icon(28, false)
	t.set_icon("grabber", "HSlider", ring_icon)
	t.set_icon("grabber_highlight", "HSlider", _ring_icon(30, true))

	# Check boxes / buttons use ring icons
	for cls in ["CheckBox", "CheckButton"]:
		t.set_icon("checked", cls, _check_icon(true))
		t.set_icon("unchecked", cls, _check_icon(false))
		t.set_icon("checked_disabled", cls, _check_icon(true))
		t.set_icon("unchecked_disabled", cls, _check_icon(false))
		t.set_stylebox("normal", cls, StyleBoxEmpty.new())
		t.set_stylebox("hover", cls, StyleBoxEmpty.new())
		t.set_stylebox("pressed", cls, StyleBoxEmpty.new())
		t.set_stylebox("hover_pressed", cls, StyleBoxEmpty.new())
		t.set_stylebox("focus", cls, box(Color.TRANSPARENT, Palette.CYAN, 2, 6))
		t.set_color("font_color", cls, Palette.WHITE)
		t.set_color("font_hover_color", cls, Palette.GOLD_LIGHT)
		t.set_color("font_pressed_color", cls, Palette.WHITE)
		t.set_color("font_hover_pressed_color", cls, Palette.GOLD_LIGHT)
		t.set_color("font_focus_color", cls, Palette.WHITE)

	# Popups / option lists
	var popup := box(Palette.NAVY, Palette.GOLD, 2, 10, 12)
	t.set_stylebox("panel", "PopupMenu", popup)
	t.set_stylebox("hover", "PopupMenu", box(Palette.BLUE, Color.TRANSPARENT, 0, 6))
	t.set_color("font_color", "PopupMenu", Palette.WHITE)
	t.set_color("font_hover_color", "PopupMenu", Palette.WHITE)
	t.set_font("font", "PopupMenu", Palette.body_bold())
	t.set_font_size("font_size", "PopupMenu", 20)
	t.set_icon("radio_checked", "PopupMenu", _check_icon(true, 18))
	t.set_icon("radio_unchecked", "PopupMenu", _check_icon(false, 18))
	t.set_stylebox("panel", "TooltipPanel", box(Palette.NAVY_DEEP, Palette.CYAN, 1, 6))
	t.set_color("font_color", "TooltipLabel", Palette.WHITE)

	# Scrollbars
	for cls in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", cls, box(Color(Palette.NAVY_DEEP, 0.6), Color.TRANSPARENT, 0, 4))
		var g := box(Color(Palette.GOLD, 0.6), Color.TRANSPARENT, 0, 4)
		g.content_margin_left = 3
		g.content_margin_right = 3
		t.set_stylebox("grabber", cls, g)
		t.set_stylebox("grabber_highlight", cls, box(Palette.GOLD, Color.TRANSPARENT, 0, 4))
		t.set_stylebox("grabber_pressed", cls, box(Palette.GOLD_LIGHT, Color.TRANSPARENT, 0, 4))

	# Tabs
	var tab_sel := box(Palette.NAVY_LIFT, Palette.GOLD, 2, 8)
	tab_sel.border_width_bottom = 0
	var tab_un := box(Color(Palette.NAVY_LIGHT, 0.7), Color(Palette.GOLD, 0.25), 1, 8)
	tab_un.border_width_bottom = 0
	t.set_stylebox("tab_selected", "TabBar", tab_sel)
	t.set_stylebox("tab_unselected", "TabBar", tab_un)
	t.set_stylebox("tab_hovered", "TabBar", tab_sel)
	t.set_stylebox("tab_focus", "TabBar", box(Color.TRANSPARENT, Palette.CYAN, 2, 8))
	t.set_stylebox("tab_selected", "TabContainer", tab_sel)
	t.set_stylebox("tab_unselected", "TabContainer", tab_un)
	t.set_stylebox("tab_hovered", "TabContainer", tab_sel)
	t.set_stylebox("tab_focus", "TabContainer", box(Color.TRANSPARENT, Palette.CYAN, 2, 8))
	t.set_stylebox("panel", "TabContainer", box(Color(Palette.NAVY, 0.94), Color(Palette.GOLD, 0.7), 2, 12))
	for cls in ["TabBar", "TabContainer"]:
		t.set_font("font", cls, Palette.display_font())
		t.set_font_size("font_size", cls, 20)
		t.set_color("font_selected_color", cls, Palette.GOLD)
		t.set_color("font_unselected_color", cls, Palette.TEXT_DIM)
		t.set_color("font_hovered_color", cls, Palette.WHITE)

	# Rich text
	t.set_font("normal_font", "RichTextLabel", Palette.body_font())
	t.set_font("bold_font", "RichTextLabel", Palette.body_bold())
	t.set_font_size("normal_font_size", "RichTextLabel", 19)
	t.set_font_size("bold_font_size", "RichTextLabel", 19)
	t.set_color("default_color", "RichTextLabel", Palette.WHITE)

	# Separators
	t.set_stylebox("separator", "HSeparator", _line_box(Color(Palette.GOLD, 0.35)))
	t.set_constant("separation", "HSeparator", 12)
	return t

static func _line_box(c: Color) -> StyleBoxLine:
	var l := StyleBoxLine.new()
	l.color = c
	l.thickness = 2
	return l

static func _ring_icon(size: int, bright: bool) -> Texture2D:
	var img := RingArt.make_ring_image(size, 0.95, 0.5)
	if bright:
		img.adjust_bcs(1.15, 1.0, 1.0)
	return ImageTexture.create_from_image(img)

static func _check_icon(checked: bool, size := 26) -> Texture2D:
	var img: Image
	if checked:
		img = RingArt.make_ring_image(size, 0.95, 0.45)
		var c := Vector2(size, size) * 0.5
		for y in size:
			for x in size:
				if Vector2(x + 0.5, y + 0.5).distance_to(c) < size * 0.18:
					img.set_pixel(x, y, Palette.CYAN)
	else:
		img = Image.create(size, size, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		var c2 := Vector2(size, size) * 0.5
		for y in size:
			for x in size:
				var d := Vector2(x + 0.5, y + 0.5).distance_to(c2)
				if d < size * 0.47 and d > size * 0.36:
					img.set_pixel(x, y, Color(Palette.TEXT_DIM, 0.8))
	return ImageTexture.create_from_image(img)

static func _chevron_icon() -> Texture2D:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for i in 6:
		for w in 2:
			img.set_pixel(2 + i, 5 + i + w - 1 if 5 + i + w - 1 < 16 else 15, Palette.GOLD)
			img.set_pixel(13 - i, 5 + i + w - 1 if 5 + i + w - 1 < 16 else 15, Palette.GOLD)
	return ImageTexture.create_from_image(img)
