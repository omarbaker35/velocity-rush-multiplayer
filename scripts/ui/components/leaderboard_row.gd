## LeaderboardRow - one row of the multiplayer results table.
## Data: { "position": int, "name": String, "avatar": int, "time": float (seconds, -1 = DNF),
##         "rings": int, "finished": bool, "is_local": bool }
class_name LeaderboardRow
extends PanelContainer

@onready var _position_label: Label = %PositionLabel
@onready var _trophy: TextureRect = %Trophy
@onready var _avatar: TextureRect = %Avatar
@onready var _name_label: Label = %NameLabel
@onready var _time_label: Label = %TimeLabel
@onready var _rings_label: Label = %RingsLabel


func set_data(data: Dictionary) -> void:
	var place := int(data.get("position", 0))
	var finished := bool(data.get("finished", true))
	theme_type_variation = &"RowPanelLocal" if bool(data.get("is_local", false)) else &"RowPanel"
	_position_label.text = UIPalette.ordinal(place) if finished else "DNF"
	_position_label.add_theme_color_override("font_color", UIPalette.position_color(place) if finished else UIPalette.RED)
	_trophy.visible = finished and place == 1
	_avatar.texture = UIPalette.avatar(int(data.get("avatar", 0)))
	_name_label.text = str(data.get("name", "?"))
	_time_label.text = UIPalette.format_time(float(data.get("time", -1.0))) if finished else "--:--.--"
	_rings_label.text = str(int(data.get("rings", 0)))
