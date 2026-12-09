## UI Preview - standalone test bench for every Role 1 screen.
## Pick a screen on the left, use the MOCK buttons to push fake data into it,
## and use the frame buttons to test responsive layouts (anchors/containers).
## All screens are loaded with auto_navigate = false, so nothing changes scene.
extends Control

const SCREENS := {
	"Main Menu": "res://scenes/ui/MainMenu.tscn",
	"Lobby": "res://scenes/ui/Lobby.tscn",
	"HUD": "res://scenes/ui/HUD.tscn",
	"Pause": "res://scenes/ui/Pause.tscn",
	"Settings": "res://scenes/ui/Settings.tscn",
	"Game Over": "res://scenes/ui/GameOver.tscn",
	"Coach Chat": "res://scenes/ui/CoachChat.tscn",
}

const FRAMES := {
	"Fill window": Vector2.ZERO,
	"1280x720 (16:9)": Vector2(1280, 720),
	"960x720 (4:3)": Vector2(960, 720),
	"1280x540 (21:9)": Vector2(1280, 540),
	"800x600 (small)": Vector2(800, 600),
}

@onready var _screen_buttons: VBoxContainer = %ScreenButtons
@onready var _mock_buttons: VBoxContainer = %MockButtons
@onready var _frame_buttons: VBoxContainer = %FrameButtons
@onready var _stage: Control = %Stage
@onready var _frame: Panel = %Frame
@onready var _log_label: Label = %LogLabel

var _current: Node
var _current_name: String = ""
var _frame_size: Vector2 = Vector2.ZERO
var _mock_rings: int = 0
var _mock_lives: int = 3
var _mock_opponent_count: int = 0
var _mock_players: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	UISettings.apply_all()
	for screen_name in SCREENS.keys():
		var button := _make_button(screen_name, _show_screen.bind(screen_name))
		button.theme_type_variation = &"GhostButton"
		_screen_buttons.add_child(button)
	for frame_name in FRAMES.keys():
		var button := _make_button(frame_name, _set_frame.bind(FRAMES[frame_name]))
		button.theme_type_variation = &"ChipButton"
		_frame_buttons.add_child(button)
	_stage.resized.connect(_layout_frame)
	_show_screen("Main Menu")


func _make_button(text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(callback)
	return button


func _set_frame(frame_size: Vector2) -> void:
	_frame_size = frame_size
	_layout_frame()
	_log("Frame: %s" % ("window" if frame_size == Vector2.ZERO else str(frame_size)))


func _layout_frame() -> void:
	var available := _stage.size
	var target := available if _frame_size == Vector2.ZERO else _frame_size
	# Scale the frame down if it does not fit (keeps the aspect ratio).
	var fit := minf(1.0, minf(available.x / target.x, available.y / target.y))
	_frame.size = target
	_frame.scale = Vector2(fit, fit)
	_frame.position = (available - target * fit) / 2.0


func _show_screen(screen_name: String) -> void:
	get_tree().paused = false
	if _current:
		_current.queue_free()
	var scene: PackedScene = load(SCREENS[screen_name])
	_current = scene.instantiate()
	if "auto_navigate" in _current:
		_current.set("auto_navigate", false)
	if _current is Control:
		(_current as Control).set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame.add_child(_current)
	_current_name = screen_name
	_build_mock_controls(screen_name)
	_log("Showing " + screen_name)
	# Log every signal the screen emits, so integration can be checked visually.
	for sig in _current.get_signal_list():
		if sig["args"].size() <= 3 and _current.get_script() and _is_script_signal(sig["name"]):
			_current.connect(sig["name"], _on_screen_signal.bind(sig["name"]).unbind(sig["args"].size()))


func _is_script_signal(signal_name: String) -> bool:
	for sig in _current.get_script().get_script_signal_list():
		if sig["name"] == signal_name:
			return true
	return false


func _on_screen_signal(signal_name: String) -> void:
	_log("signal: %s" % signal_name)


func _log(text: String) -> void:
	_log_label.text = text


# ------------------------------------------------------------------ mock controls
func _build_mock_controls(screen_name: String) -> void:
	for child in _mock_buttons.get_children():
		child.queue_free()
	match screen_name:
		"HUD":
			_mock_rings = 0
			_mock_lives = 3
			_mock_opponent_count = 0
			var hud := _current as RaceHUD
			hud.set_local_player({"id": 1, "name": "Ruaa", "avatar": 0})
			_add_mock("Single player mode", func(): hud.set_mode(UIRouter.Mode.SINGLE_PLAYER))
			_add_mock("Multiplayer mode", func(): hud.set_mode(UIRouter.Mode.MULTIPLAYER))
			_add_mock("+5 rings", func():
				_mock_rings += 5
				hud.set_rings(_mock_rings)
			)
			_add_mock("Lose a life", func():
				_mock_lives = maxi(_mock_lives - 1, 0)
				hud.set_lives(_mock_lives)
			)
			_add_mock("Random speed", func(): hud.set_speed(randf_range(0, 1100), 900))
			_add_mock("Random time", func(): hud.set_time(randf_range(0, 200)))
			_add_mock("Add opponent", func():
				_mock_opponent_count = mini(_mock_opponent_count + 1, 1)
				hud.set_mode(UIRouter.Mode.MULTIPLAYER)
				hud.set_opponents(MockData.hud_opponents(_mock_opponent_count))
				hud.set_race_position(randi_range(1, _mock_opponent_count + 1), _mock_opponent_count + 1)
			)
			_add_mock("Remove opponent", func():
				_mock_opponent_count = maxi(_mock_opponent_count - 1, 0)
				hud.set_opponents(MockData.hud_opponents(_mock_opponent_count))
			)
			_add_mock("Shuffle progress", func():
				var list := MockData.hud_opponents(_mock_opponent_count)
				for o in list:
					o["progress"] = randf()
					o["position"] = randi_range(1, 2)
				hud.set_opponents(list)
				hud.set_local_progress(randf())
			)
			_add_mock("Countdown", func(): hud.play_countdown())
			_add_mock("Message", func(): hud.show_message("CHECKPOINT!", UIPalette.CYAN))
		"Lobby":
			var lobby := _current as LobbyScreen
			_add_mock("Room as host (2 players)", func():
				_mock_players = MockData.lobby_players(2, 0)
				lobby.show_room(true, 2, 1, "Your IP: 192.168.1.20 • Port 7000 (mock)")
				lobby.set_players(_mock_players)
			)
			_add_mock("Room as client (2 players)", func():
				_mock_players = MockData.lobby_players(2, 1)
				lobby.show_room(false, 2, 2, "Connected to 192.168.1.20 (mock)")
				lobby.set_players(_mock_players)
			)
			_add_mock("Add player", func():
				if _mock_players.size() < 2:
					_mock_players = MockData.lobby_players(_mock_players.size() + 1, 0)
					lobby.upsert_player(_mock_players.back())
			)
			_add_mock("Everyone ready", func():
				for p in _mock_players:
					p["is_ready"] = true
				lobby.set_players(_mock_players)
			)
			_add_mock("Remove last player", func():
				if _mock_players.size() > 1:
					var p: Dictionary = _mock_players.pop_back()
					lobby.remove_player(p["id"], "disconnected")
			)
			_add_mock("Show connecting", func(): lobby.show_connecting("Joining 192.168.1.20:7000..."))
			_add_mock("Show error", func(): lobby.show_error("Connection refused (mock)"))
			_add_mock("Host disconnected", func(): lobby.show_disconnected("The host closed the room (mock)"))
		"Game Over":
			var game_over := _current as GameOverScreen
			_add_mock("Single: completed", func(): game_over.show_single_results(MockData.single_results()))
			_add_mock("Single: game over", func(): game_over.show_single_results({"completed": false, "time": 42.0, "rings": 3, "lives": 0}))
			_add_mock("Multiplayer leaderboard", func(): game_over.show_multiplayer_results(MockData.multiplayer_results()))
			_add_mock("2-player leaderboard", func(): game_over.show_multiplayer_results(MockData.multiplayer_results().slice(0, 2)))
			game_over.show_single_results(MockData.single_results())
		"Coach Chat":
			var chat := _current as CoachChat
			chat.open()
			_add_mock("Open / close", func(): chat.toggle())
			_add_mock("Loading on/off", func(): chat.set_loading(not chat._is_loading))
			_add_mock("Error state", func(): chat.show_error("Request timed out (mock)"))
			_add_mock("Offline on/off", func(): chat.set_offline(not chat.is_offline()))
			_add_mock("Coach long reply", func(): chat.add_coach_message("This is a longer mock answer to test word wrapping inside the chat bubble. Keep your speed on slopes, use boost pads and avoid the lava pits!"))
		"Pause":
			var pause := _current as PauseMenu
			pause.pause_tree_in_single_player = false   # keep the preview responsive
			_add_mock("Open (single player)", func(): pause.open(false))
			_add_mock("Open (multiplayer)", func(): pause.open(true))
			_add_mock("Close", func(): pause.close())
			pause.open(false)
		"Settings":
			var settings := _current as SettingsMenu
			_add_mock("Open", func(): settings.open())


func _add_mock(text: String, callback: Callable) -> void:
	var button := _make_button(text, callback)
	button.theme_type_variation = &"ChipButton"
	_mock_buttons.add_child(button)
