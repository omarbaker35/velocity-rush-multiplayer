## UIPalette - the Velocity Rush colour palette and player colours/avatars.
## Keep colours here so every screen stays consistent.
class_name UIPalette
extends RefCounted

const NAVY := Color("0B1030")
const INDIGO := Color("1A1F4D")
const PANEL := Color("2A3170")
const BLUE := Color("2E8BFF")
const CYAN := Color("3FE0FF")
const GOLD := Color("FFC93C")
const ORANGE := Color("FF7A1A")
const MAGENTA := Color("FF3E8A")
const GREEN := Color("3DDC6B")
const RED := Color("FF4B4B")
const WHITE := Color("F4F6FF")
const MUTED := Color("9AA3D6")

## One colour per player slot (supports up to 4 players).
const PLAYER_COLORS := [BLUE, MAGENTA, GREEN, GOLD]

const AVATARS := [
	preload("res://assets/art/avatars/avatar_1_blue.png"),
	preload("res://assets/art/avatars/avatar_2_magenta.png"),
	preload("res://assets/art/avatars/avatar_3_green.png"),
	preload("res://assets/art/avatars/avatar_4_gold.png"),
]

const ICON_READY := preload("res://assets/art/icons/icon_check.png")
const ICON_NOT_READY := preload("res://assets/art/icons/icon_cross.png")


static func player_color(index: int) -> Color:
	return PLAYER_COLORS[posmod(index, PLAYER_COLORS.size())]


static func avatar(index: int) -> Texture2D:
	return AVATARS[posmod(index, AVATARS.size())]


## Returns "1ST", "2ND", "3RD", "4TH" ...
static func ordinal(position: int) -> String:
	match position:
		1:
			return "1ST"
		2:
			return "2ND"
		3:
			return "3RD"
		_:
			return "%dTH" % position


static func position_color(position: int) -> Color:
	match position:
		1:
			return GOLD
		2:
			return Color("C9D3F0")
		3:
			return ORANGE
		_:
			return MUTED


## 83.456 -> "01:23.45"
static func format_time(seconds: float) -> String:
	if seconds < 0.0:
		return "--:--.--"
	var minutes := int(seconds) / 60
	var secs := int(seconds) % 60
	var hundredths := int(fmod(seconds, 1.0) * 100.0)
	return "%02d:%02d.%02d" % [minutes, secs, hundredths]
