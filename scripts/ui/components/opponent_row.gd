## OpponentRow - one line in the HUD opponent list (multiplayer only).
## Data: { "id", "name", "avatar", "rings", "position", "progress" (0..1),
##         "finished": bool, "connection": String }
class_name OpponentRow
extends PanelContainer

var player_id: int = -1
var _last_position: int = 0

@onready var _position_label: Label = %PositionLabel
@onready var _avatar: TextureRect = %Avatar
@onready var _name_label: Label = %NameLabel
@onready var _rings_label: Label = %RingsLabel
@onready var _status_label: Label = %StatusLabel


func set_data(data: Dictionary) -> void:
	player_id = int(data.get("id", -1))
	var place := int(data.get("position", 0))
	_avatar.texture = UIPalette.avatar(int(data.get("avatar", 0)))
	_name_label.text = str(data.get("name", "?"))
	_name_label.add_theme_color_override("font_color", UIPalette.player_color(int(data.get("avatar", 0))))
	_rings_label.text = str(int(data.get("rings", 0)))
	_position_label.text = UIPalette.ordinal(place) if place > 0 else "-"
	_position_label.add_theme_color_override("font_color", UIPalette.position_color(place))
	var connection := str(data.get("connection", "connected"))
	if connection == "disconnected":
		_status_label.text = "DC"
		_status_label.add_theme_color_override("font_color", UIPalette.RED)
		modulate.a = 0.5
	elif bool(data.get("finished", false)):
		_status_label.text = "FIN"
		_status_label.add_theme_color_override("font_color", UIPalette.GREEN)
		modulate.a = 1.0
	else:
		_status_label.text = "%d%%" % int(float(data.get("progress", 0.0)) * 100.0)
		_status_label.add_theme_color_override("font_color", UIPalette.MUTED)
		modulate.a = 1.0
	if _last_position != 0 and place != _last_position:
		UIAnimator.pop(_position_label, 1.4)
	_last_position = place
