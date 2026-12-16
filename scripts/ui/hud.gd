## Gameplay HUD - works for Single Player and Multiplayer (1-4 racers).
## Role 1 (UI). Contains NO game logic: Role 2 / Role 3 push values in with the
## public methods below. See docs/INTEGRATION.md.
class_name RaceHUD
extends UIScreen

signal coach_button_pressed
signal pause_button_pressed
## Emitted after "GO!" when play_countdown() finishes.
signal countdown_finished

const OPPONENT_ROW_SCENE := preload("res://scenes/ui/components/OpponentRow.tscn")
const LOW_TIME_COLOR := Color("FF4B4B")

@export var mode: UIRouter.Mode = UIRouter.Mode.SINGLE_PLAYER

@onready var _avatar: TextureRect = %PlayerAvatar
@onready var _player_name: Label = %PlayerName
@onready var _rings_label: Label = %RingsValue
@onready var _ring_icon: TextureRect = %RingIcon
@onready var _lives_label: Label = %LivesValue
@onready var _lives_box: Control = %LivesBox
@onready var _time_label: Label = %TimeValue
@onready var _position_box: Control = %PositionBox
@onready var _position_label: Label = %PositionValue
@onready var _speed_label: Label = %SpeedValue
@onready var _speed_bar: ProgressBar = %SpeedBar
@onready var _boost_label: Label = %BoostLabel
@onready var _opponents_panel: PanelContainer = %OpponentsPanel
@onready var _opponent_list: VBoxContainer = %OpponentList
@onready var _progress_bar: RaceProgressBar = %RaceProgress
@onready var _center_message: Label = %CenterMessage
@onready var _coach_button: Button = %CoachButton
@onready var _pause_button: Button = %PauseButton
@onready var _anim: AnimationPlayer = %HUDAnimation

var _rings: int = 0
var _lives: int = 3
var _local_id: int = 1
var _local_avatar: int = 0
var _position: int = 1
var _opponent_rows: Dictionary = {}   # id -> OpponentRow
var _message_tween: Tween
var _boost_active: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	setup_button_feedback()
	_coach_button.pressed.connect(func(): coach_button_pressed.emit())
	_pause_button.pressed.connect(func(): pause_button_pressed.emit())
	_center_message.hide()
	_boost_label.hide()
	set_mode(mode)
	set_rings(0, false)
	set_lives(3, false)
	set_time(0.0)
	set_speed(0.0, 1.0)


# ================================================================== PUBLIC API

## UIRouter.Mode.SINGLE_PLAYER hides opponents + position; MULTIPLAYER shows them.
func set_mode(new_mode: UIRouter.Mode) -> void:
	mode = new_mode
	var is_multi := mode == UIRouter.Mode.MULTIPLAYER
	_opponents_panel.visible = is_multi
	_position_box.visible = is_multi


## data: { "id": int, "name": String, "avatar": int }
func set_local_player(data: Dictionary) -> void:
	_local_id = int(data.get("id", 1))
	_local_avatar = int(data.get("avatar", 0))
	_player_name.text = str(data.get("name", "Player"))
	_player_name.add_theme_color_override("font_color", UIPalette.player_color(_local_avatar))
	_avatar.texture = UIPalette.avatar(_local_avatar)
	_progress_bar.set_racer(_local_id, 0.0, _local_avatar, true)


## speed and max_speed in any unit (pixels/second from the player controller).
func set_speed(speed: float, max_speed: float) -> void:
	var ratio := clampf(absf(speed) / maxf(max_speed, 0.001), 0.0, 1.5)
	_speed_bar.value = minf(ratio, 1.0) * 100.0
	_speed_label.text = "%03d" % int(absf(speed) / 10.0)  # shown as "km/h"-style arcade number
	var boosting := ratio > 1.0  # above top speed; running at top speed is not a boost
	if boosting != _boost_active:
		_boost_active = boosting
		_speed_bar.theme_type_variation = &"BoostBar" if boosting else &"SpeedBar"
		_boost_label.visible = boosting
		if boosting:
			UIAnimator.pop(_boost_label, 1.4)


func set_rings(rings: int, animate: bool = true) -> void:
	var gained := rings > _rings
	_rings = rings
	_rings_label.text = "%03d" % rings
	if animate and gained:
		_anim.stop()
		_anim.play("ring_pulse")
		UIAudio.play_sfx("ring", 0.05)
	elif animate and rings == 0:
		UIAnimator.flash(_rings_label, Color(2, 0.4, 0.4))


func set_lives(lives: int, animate: bool = true) -> void:
	var lost := lives < _lives
	_lives = lives
	_lives_label.text = "x%d" % lives
	if animate and lost:
		_anim.stop()
		_anim.play("life_lost")


func set_time(seconds: float, time_limit: float = -1.0) -> void:
	_time_label.text = UIPalette.format_time(seconds)
	var low := time_limit > 0.0 and (time_limit - seconds) < 10.0
	_time_label.add_theme_color_override("font_color", LOW_TIME_COLOR if low else UIPalette.WHITE)


## Local racer position, e.g. set_race_position(2, 4) -> "2ND / 4"
func set_race_position(position_in_race: int, total_racers: int) -> void:
	if position_in_race != _position:
		UIAnimator.pop(_position_label, 1.35)
	_position = position_in_race
	_position_label.text = "%s/%d" % [UIPalette.ordinal(position_in_race), total_racers]
	_position_label.add_theme_color_override("font_color", UIPalette.position_color(position_in_race))


## progress: 0.0 (start) .. 1.0 (finish line)
func set_local_progress(progress: float) -> void:
	_progress_bar.set_racer(_local_id, progress, _local_avatar, true)


## Replace all opponents. Each item: { id, name, avatar, rings, position, progress, finished, connection }
func set_opponents(opponents: Array) -> void:
	var keep := {}
	for data in opponents.slice(0, 1):
		keep[int(data.get("id", -1))] = true
	for id in _opponent_rows.keys():
		if not keep.has(id):
			remove_opponent(id)
	for data in opponents.slice(0, 1):
		update_opponent(data)


## Add or update one opponent (the list grows dynamically - not limited to 2 players).
func update_opponent(data: Dictionary) -> void:
	var id := int(data.get("id", -1))
	var row: OpponentRow = _opponent_rows.get(id)
	if row == null:
		if _opponent_rows.size() >= 1:
			return
		row = OPPONENT_ROW_SCENE.instantiate()
		_opponent_list.add_child(row)
		_opponent_rows[id] = row
		UIAnimator.fade_in(row, 0.25)
	row.set_data(data)
	_progress_bar.set_racer(id, float(data.get("progress", 0.0)), int(data.get("avatar", 0)), false)
	_sort_opponent_rows()


func remove_opponent(id: int) -> void:
	var row: OpponentRow = _opponent_rows.get(id)
	if row:
		_opponent_rows.erase(id)
		row.queue_free()
	_progress_bar.remove_racer(id)


## Big centred text. Example: show_message("CHECKPOINT!")
func show_message(text: String, color: Color = UIPalette.GOLD, duration: float = 1.2) -> void:
	if _message_tween and _message_tween.is_valid():
		_message_tween.kill()
	_center_message.text = text
	_center_message.add_theme_color_override("font_color", color)
	_center_message.show()
	_center_message.pivot_offset = _center_message.size / 2.0
	_center_message.scale = Vector2(2.2, 2.2)
	_center_message.modulate.a = 0.0
	_message_tween = create_tween()
	_message_tween.set_parallel(true)
	_message_tween.tween_property(_center_message, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_message_tween.tween_property(_center_message, "modulate:a", 1.0, 0.15)
	_message_tween.chain().tween_interval(duration)
	_message_tween.chain().tween_property(_center_message, "modulate:a", 0.0, 0.25)
	_message_tween.chain().tween_callback(_center_message.hide)


## 3, 2, 1, GO!  Emits countdown_finished at the end.
func play_countdown(from: int = 3) -> void:
	for i in range(from, 0, -1):
		UIAudio.play_sfx("countdown")
		show_message(str(i), UIPalette.WHITE, 0.45)
		await get_tree().create_timer(1.0).timeout
	UIAudio.play_sfx("go")
	show_message("GO!", UIPalette.GOLD, 0.6)
	countdown_finished.emit()


func set_coach_button_visible(show_button: bool) -> void:
	_coach_button.visible = show_button


# ================================================================== internal
func _sort_opponent_rows() -> void:
	var rows: Array = _opponent_rows.values()
	rows.sort_custom(func(a, b): return a._last_position < b._last_position)
	for i in rows.size():
		_opponent_list.move_child(rows[i], i)
