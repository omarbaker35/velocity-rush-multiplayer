## Game Over / Results screen - single player results OR multiplayer leaderboard.
## Role 1 (UI). Role 2/3 call show_single_results() or show_multiplayer_results().
## When opened as its own scene, it reads UIRouter.session["results"]
## (or shows MOCK results if nothing was passed).
class_name GameOverScreen
extends UIScreen

signal retry_pressed
signal back_to_lobby_pressed
signal main_menu_pressed

const ROW_SCENE := preload("res://scenes/ui/components/LeaderboardRow.tscn")
const STAR_ICON := preload("res://assets/art/icons/icon_star.png")

@onready var _panel: PanelContainer = %ResultsPanel
@onready var _title: Label = %ResultTitle
@onready var _subtitle: Label = %ResultSubtitle
@onready var _single_box: Control = %SingleResults
@onready var _time_value: Label = %TimeValue
@onready var _rings_value: Label = %RingsValue
@onready var _lives_value: Label = %LivesValue
@onready var _best_value: Label = %BestValue
@onready var _stars_box: HBoxContainer = %Stars
@onready var _multi_box: Control = %MultiResults
@onready var _rows: VBoxContainer = %LeaderboardRows
@onready var _retry_button: Button = %RetryButton
@onready var _lobby_button: Button = %LobbyButton
@onready var _menu_button: Button = %MenuButton

var _is_multiplayer: bool = false


func _ready() -> void:
	setup_button_feedback()
	_menu_button.set_meta("sfx", "back")
	_retry_button.pressed.connect(_on_retry)
	_lobby_button.pressed.connect(_on_lobby)
	_menu_button.pressed.connect(_on_menu)
	if get_tree().current_scene == self:
		UIAudio.play_music("menu")
		_show_from_session()


func _show_from_session() -> void:
	var results: Variant = UIRouter.session.get("results")
	if results is Array:
		show_multiplayer_results(results)
	elif results is Dictionary:
		show_single_results(results)
	elif UIRouter.is_multiplayer():
		show_multiplayer_results(MockData.multiplayer_results())
	else:
		show_single_results(MockData.single_results())


# ================================================================== PUBLIC API

## result: { "completed": bool, "time": float, "rings": int, "lives": int, "best_time": float (optional) }
func show_single_results(result: Dictionary) -> void:
	_is_multiplayer = false
	var completed := bool(result.get("completed", true))
	_title.text = "RACE COMPLETE!" if completed else "GAME OVER"
	_title.add_theme_color_override("font_color", UIPalette.GOLD if completed else UIPalette.RED)
	_subtitle.text = "Great run! Can you beat your time?" if completed else "Out of lives - try again!"
	_single_box.show()
	_multi_box.hide()
	_time_value.text = UIPalette.format_time(float(result.get("time", 0.0)))
	_rings_value.text = str(int(result.get("rings", 0)))
	_lives_value.text = "x%d" % int(result.get("lives", 0))
	var best := float(result.get("best_time", -1.0))
	_best_value.text = UIPalette.format_time(best) if best > 0.0 else "NEW!"
	var stars := 0
	if completed:
		stars = 1
		if int(result.get("rings", 0)) >= 50:
			stars += 1
		if int(result.get("lives", 0)) >= 3:
			stars += 1
	_show_stars(stars)
	_retry_button.text = "RETRY"
	_retry_button.show()
	_lobby_button.hide()
	_animate_in()
	UIAudio.play_sfx("confirm" if completed else "error")


## results: Array of { "id", "name", "avatar", "time" (-1 = DNF), "rings", "finished", "is_local" }
## Rows are sorted automatically: finished racers by time, then DNF racers.
func show_multiplayer_results(results: Array) -> void:
	_is_multiplayer = true
	_single_box.hide()
	_multi_box.show()
	for child in _rows.get_children():
		child.queue_free()
	var sorted := results.slice(0, 2).duplicate(true)
	sorted.sort_custom(_compare_results)
	var local_place := 0
	for i in sorted.size():
		var data: Dictionary = sorted[i]
		data["position"] = i + 1
		var row: LeaderboardRow = ROW_SCENE.instantiate()
		_rows.add_child(row)
		row.set_data(data)
		if bool(data.get("is_local", false)):
			local_place = i + 1 if bool(data.get("finished", true)) else 0
	if local_place == 1:
		_title.text = "YOU WIN!"
		_title.add_theme_color_override("font_color", UIPalette.GOLD)
	elif local_place > 0:
		_title.text = "%s PLACE" % UIPalette.ordinal(local_place)
		_title.add_theme_color_override("font_color", UIPalette.position_color(local_place))
	else:
		_title.text = "RACE OVER"
		_title.add_theme_color_override("font_color", UIPalette.CYAN)
	_subtitle.text = "Final leaderboard - %d racers" % sorted.size()
	_retry_button.hide()
	_lobby_button.show()
	_animate_in()
	UIAnimator.stagger_in(_rows.get_children(), 0.12, 0.45)
	UIAudio.play_sfx("confirm")


# ================================================================== internal
func _compare_results(a: Dictionary, b: Dictionary) -> bool:
	var a_done := bool(a.get("finished", true))
	var b_done := bool(b.get("finished", true))
	if a_done != b_done:
		return a_done
	if a_done:
		return float(a.get("time", 0.0)) < float(b.get("time", 0.0))
	return float(a.get("progress", 0.0)) > float(b.get("progress", 0.0))


func _show_stars(count: int) -> void:
	for child in _stars_box.get_children():
		child.queue_free()
	for i in 3:
		var star := TextureRect.new()
		star.texture = STAR_ICON
		star.custom_minimum_size = Vector2(48, 48)
		star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		star.modulate = Color.WHITE if i < count else Color(0.2, 0.22, 0.45)
		_stars_box.add_child(star)
	UIAnimator.stagger_in(_stars_box.get_children(), 0.15, 0.5)


func _animate_in() -> void:
	if not play_entrance_animation:
		return
	_title.pivot_offset = _title.size / 2.0
	UIAnimator.pop(_title, 1.3, 0.5)
	UIAnimator.fade_in(_panel, 0.3)


func _on_retry() -> void:
	retry_pressed.emit()
	if auto_navigate:
		UIRouter.start_single_player()


func _on_lobby() -> void:
	back_to_lobby_pressed.emit()
	if auto_navigate:
		UIRouter.open_lobby()


func _on_menu() -> void:
	main_menu_pressed.emit()
	if auto_navigate:
		UIRouter.go_to_main_menu()
