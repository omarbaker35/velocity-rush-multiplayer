class_name Palette
extends RefCounted
## Velocity Rush colour system + typography. The single source of truth for UI colours and fonts.

const BLUE := Color("#087BFF")      # Bolt Blue (brief: "Sonic Blue")
const GOLD := Color("#FFD700")      # Ring Gold
const RED := Color("#E52535")       # Umbra Red (brief: "Shadow Red")
const NAVY := Color("#101522")      # Dark Navy
const WHITE := Color("#FFFFFF")
const CYAN := Color("#00D9FF")      # Energy Cyan

const NAVY_DEEP := Color("#080B13")
const NAVY_LIGHT := Color("#1A2236")
const NAVY_LIFT := Color("#24304A")
const GOLD_DARK := Color("#A86A00")
const GOLD_LIGHT := Color("#FFF6B0")
const TEXT_DIM := Color("#9AA6C0")
const SUCCESS := Color("#3CE07A")
const WARNING := Color("#FFB020")

static var _display: FontVariation
static var _body: FontVariation
static var _body_bold: FontVariation

## Arcade display face (Russo One, OFL). Headlines, buttons, HUD numbers.
static func display_font() -> Font:
	if _display == null:
		_display = FontVariation.new()
		_display.base_font = load("res://ui/fonts/RussoOne-Regular.ttf")
		_display.spacing_glyph = 1
	return _display

## Body face (Exo 2 variable, OFL).
static func body_font() -> Font:
	if _body == null:
		_body = FontVariation.new()
		_body.base_font = load("res://ui/fonts/Exo2.ttf")
		_body.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 500}
	return _body

static func body_bold() -> Font:
	if _body_bold == null:
		_body_bold = FontVariation.new()
		_body_bold.base_font = load("res://ui/fonts/Exo2.ttf")
		_body_bold.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 750}
	return _body_bold

static func character_color(id: StringName) -> Color:
	return RED if id == &"umbra" else BLUE

## LabelSettings factory for consistent text styling.
static func label(size: int, color: Color = WHITE, display := true, outline := 0, shadow := true) -> LabelSettings:
	var ls := LabelSettings.new()
	ls.font = display_font() if display else body_font()
	ls.font_size = size
	ls.font_color = color
	if outline > 0:
		ls.outline_size = outline
		ls.outline_color = NAVY_DEEP
	if shadow:
		ls.shadow_color = Color(0, 0, 0, 0.55)
		ls.shadow_offset = Vector2(0, 3)
		ls.shadow_size = 2
	return ls
