## PlayerCard - one card in the multiplayer lobby (dynamic, 2-4 players).
##
## Player Dictionary format (same everywhere in the UI):
## {
##   "id": int,                # peer id from the multiplayer engineer
##   "name": String,
##   "avatar": int,            # 0..3 (colour / avatar slot)
##   "is_host": bool,
##   "is_ready": bool,
##   "is_local": bool,         # true for "you"
##   "connection": String,     # "connected" | "connecting" | "lagging" | "disconnected"
##   "ping_ms": int
## }
class_name PlayerCard
extends PanelContainer

var player_id: int = -1
var _data: Dictionary = {}
var _is_empty: bool = true
var _slot_index: int = 0

@onready var _host_badge: Control = %HostBadge
@onready var _you_tag: Label = %YouTag
@onready var _avatar: TextureRect = %Avatar
@onready var _color_bar: ColorRect = %ColorBar
@onready var _name_label: Label = %NameLabel
@onready var _ready_icon: TextureRect = %ReadyIcon
@onready var _ready_label: Label = %ReadyLabel
@onready var _connection_label: Label = %ConnectionLabel


func _ready() -> void:
	if _is_empty:
		_apply_empty()
	else:
		_apply_player(false)


## Show a player. Animates when the ready state changes.
func set_player(data: Dictionary) -> void:
	var was_ready: bool = _data.get("is_ready", false)
	var was_empty := _is_empty
	_data = data.duplicate()
	_is_empty = false
	player_id = int(data.get("id", -1))
	if is_node_ready():
		_apply_player(was_ready != bool(data.get("is_ready", false)) and not was_empty)
		if was_empty:
			UIAnimator.pop(self, 1.08, 0.35)


## Show an empty "waiting for player" slot.
func set_empty(slot_index: int) -> void:
	_is_empty = true
	_slot_index = slot_index
	_data = {}
	player_id = -1
	if is_node_ready():
		_apply_empty()


func is_empty() -> bool:
	return _is_empty


func _apply_player(animate_ready: bool) -> void:
	var avatar_index := int(_data.get("avatar", 0))
	var is_local := bool(_data.get("is_local", false))
	var is_ready := bool(_data.get("is_ready", false))
	theme_type_variation = &"CardPanelLocal" if is_local else &"CardPanel"
	modulate = Color.WHITE
	_avatar.texture = UIPalette.avatar(avatar_index)
	_avatar.modulate = Color.WHITE
	_color_bar.color = UIPalette.player_color(avatar_index)
	_name_label.text = str(_data.get("name", "Player"))
	_host_badge.visible = bool(_data.get("is_host", false))
	_you_tag.visible = is_local
	_ready_icon.visible = true
	_ready_icon.texture = UIPalette.ICON_READY if is_ready else UIPalette.ICON_NOT_READY
	_ready_label.text = "READY" if is_ready else "NOT READY"
	_ready_label.add_theme_color_override("font_color", UIPalette.GREEN if is_ready else UIPalette.RED)
	_update_connection()
	if animate_ready:
		UIAnimator.pop(_ready_label, 1.35)
		UIAnimator.pop(_ready_icon, 1.5)


func _update_connection() -> void:
	var state := str(_data.get("connection", "connected"))
	var ping := int(_data.get("ping_ms", 0))
	match state:
		"connecting":
			_connection_label.text = "CONNECTING..."
			_connection_label.add_theme_color_override("font_color", UIPalette.GOLD)
		"lagging":
			_connection_label.text = "LAG  %d MS" % ping
			_connection_label.add_theme_color_override("font_color", UIPalette.ORANGE)
		"disconnected":
			_connection_label.text = "DISCONNECTED"
			_connection_label.add_theme_color_override("font_color", UIPalette.RED)
			modulate = Color(1, 1, 1, 0.55)
		_:
			_connection_label.text = ("PING %d MS" % ping) if ping > 0 else "CONNECTED"
			_connection_label.add_theme_color_override("font_color", UIPalette.MUTED)


func _apply_empty() -> void:
	theme_type_variation = &"CardPanelEmpty"
	_avatar.texture = UIPalette.avatar(_slot_index)
	_avatar.modulate = Color(0.1, 0.12, 0.3, 0.8)  # silhouette
	_color_bar.color = Color(UIPalette.MUTED, 0.3)
	_name_label.text = "OPEN SLOT"
	_host_badge.visible = false
	_you_tag.visible = false
	_ready_icon.visible = false
	_ready_label.text = "WAITING..."
	_ready_label.add_theme_color_override("font_color", UIPalette.MUTED)
	_connection_label.text = "SLOT %d" % (_slot_index + 1)
	_connection_label.add_theme_color_override("font_color", UIPalette.MUTED)
