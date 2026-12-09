## *** MOCK RACE - UI PREVIEW ONLY ***
## Shows the real HUD, Pause menu and Coach Chat on top of the real TileMapLayer
## demo level, driven by FAKE race data (no player controller, no networking).
## Role 2 replaces this scene with the real gameplay scene
## (see UIRouter.gameplay_scene and docs/INTEGRATION.md).
extends Node2D

@export var race_length_seconds: float = 40.0
@export var max_speed: float = 900.0

@onready var _level: DemoLevel = $Level
@onready var _hud: RaceHUD = %HUD
@onready var _chat: CoachChat = %CoachChat
@onready var _pause: PauseMenu = %Pause

var _is_multiplayer: bool = false
var _running: bool = false
var _time: float = 0.0
var _progress: float = 0.0
var _rings: int = 0
var _lives: int = 3
var _ring_timer: float = 0.0
var _checkpoint_shown: bool = false
var _life_lost_shown: bool = false
var _local: Dictionary = {}
var _opponents: Array[Dictionary] = []


func _ready() -> void:
	UIAudio.play_music("race")
	_is_multiplayer = UIRouter.is_multiplayer()
	_hud.set_mode(UIRouter.Mode.MULTIPLAYER if _is_multiplayer else UIRouter.Mode.SINGLE_PLAYER)
	_setup_players()
	_hud.coach_button_pressed.connect(_chat.toggle)
	_hud.pause_button_pressed.connect(func(): _pause.open(_is_multiplayer))
	_pause.coach_pressed.connect(_chat.open)
	_level.camera.manual_control = false
	_chat.add_system_message("MOCK RACE - fake data for UI testing")
	await _hud.play_countdown()
	_running = true


func _setup_players() -> void:
	var players: Array = UIRouter.session.get("players", [])
	if _is_multiplayer and players.size() < 2:
		players = MockData.lobby_players(2)
	if _is_multiplayer:
		for p in players:
			if bool(p.get("is_local", false)) and _local.is_empty():
				_local = p
			else:
				_opponents.append({
					"id": int(p.get("id", 0)), "name": str(p.get("name", "?")), "avatar": int(p.get("avatar", 0)),
					"rings": 0, "position": 0, "progress": 0.0, "finished": false,
					"connection": "connected", "speed_factor": randf_range(0.88, 1.08),
				})
	if _local.is_empty():
		_local = {"id": 1, "name": str(UISettings.get_value("player_name")), "avatar": 0}
	_hud.set_local_player(_local)
	for opponent in _opponents:
		_hud.update_opponent(opponent)


func _process(delta: float) -> void:
	if not _running:
		return
	_time += delta
	# --- fake local racer -----------------------------------------------------
	var speed := max_speed * (0.62 + 0.3 * sin(_time * 0.9))
	if fmod(_time, 8.0) < 1.0:
		speed = max_speed * 1.15   # pretend we hit a boost pad
	_progress = minf(_progress + delta / race_length_seconds * (speed / (max_speed * 0.75)), 1.0)
	_hud.set_speed(speed, max_speed)
	_hud.set_time(_time)
	_hud.set_local_progress(_progress)
	_ring_timer += delta
	if _ring_timer > 0.9:
		_ring_timer = 0.0
		_rings += randi_range(1, 3)
		_hud.set_rings(_rings)
	if _progress > 0.5 and not _checkpoint_shown:
		_checkpoint_shown = true
		_hud.show_message("CHECKPOINT!", UIPalette.CYAN)
	if _time > 12.0 and not _life_lost_shown:
		_life_lost_shown = true
		_lives -= 1
		_rings = 0
		_hud.set_lives(_lives)
		_hud.set_rings(0)
		_hud.show_message("OUCH!", UIPalette.RED, 0.6)
	_move_camera()
	# --- fake opponents -------------------------------------------------------
	if _is_multiplayer:
		_update_opponents(delta)
	if _progress >= 1.0:
		_finish()


func _move_camera() -> void:
	var rect := _level.get_level_rect()
	var half := get_viewport_rect().size / 2.0
	var x := lerpf(rect.position.x + half.x, rect.end.x - half.x, _progress)
	_level.camera.position = Vector2(x, rect.end.y - half.y)


func _update_opponents(delta: float) -> void:
	for opponent in _opponents:
		if not opponent["finished"]:
			var step: float = delta / race_length_seconds * opponent["speed_factor"] * 1.05
			opponent["progress"] = minf(opponent["progress"] + step, 1.0)
			if randf() < delta * 1.1:
				opponent["rings"] += 1
			if opponent["progress"] >= 1.0:
				opponent["finished"] = true
				opponent["time"] = _time
	# positions: sort everyone (including local) by progress
	var everyone: Array = _opponents.duplicate()
	everyone.append({"id": _local["id"], "progress": _progress, "is_local_marker": true})
	everyone.sort_custom(func(a, b): return a["progress"] > b["progress"])
	for i in everyone.size():
		if everyone[i].has("is_local_marker"):
			_hud.set_race_position(i + 1, everyone.size())
		else:
			everyone[i]["position"] = i + 1
	for opponent in _opponents:
		_hud.update_opponent(opponent)


func _finish() -> void:
	_running = false
	_hud.show_message("FINISH!", UIPalette.GOLD, 1.5)
	UIAudio.play_sfx("confirm")
	await get_tree().create_timer(2.0).timeout
	if _is_multiplayer:
		var results := [{"id": _local["id"], "name": _local["name"], "avatar": _local.get("avatar", 0),
			"time": _time, "rings": _rings, "finished": true, "is_local": true}]
		for o in _opponents:
			var done: bool = o["finished"]
			results.append({"id": o["id"], "name": o["name"], "avatar": o["avatar"],
				"time": o.get("time", -1.0) if done else _time / maxf(o["progress"], 0.01),
				"rings": o["rings"], "finished": done or o["progress"] > 0.9, "progress": o["progress"],
				"is_local": false})
		UIRouter.show_results(results)
	else:
		UIRouter.show_results({"completed": true, "time": _time, "rings": _rings, "lives": _lives, "best_time": -1.0})
