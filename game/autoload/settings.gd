extends Node
## Persistent user settings: audio, video, controls (rebindable), accessibility and language.
## Stored in user://settings.cfg. Emits Events.settings_changed after any apply().

const PATH := "user://settings.cfg"
const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down", &"jump", &"ability", &"pause", &"interact"]
const ACTION_LABELS := {
	&"move_left": "Move Left", &"move_right": "Move Right", &"move_up": "Look Up",
	&"move_down": "Crouch / Roll", &"jump": "Jump", &"ability": "Ability", &"pause": "Pause", &"interact": "Talk / Interact",
}
const DEFAULT_KEYS := {
	&"move_left": [KEY_A, KEY_LEFT], &"move_right": [KEY_D, KEY_RIGHT],
	&"move_up": [KEY_W, KEY_UP], &"move_down": [KEY_S, KEY_DOWN],
	&"jump": [KEY_SPACE, KEY_K], &"ability": [KEY_SHIFT, KEY_J], &"pause": [KEY_ESCAPE, KEY_P], &"interact": [KEY_E],
}
const DEFAULT_PADS := {
	&"move_left": [JOY_BUTTON_DPAD_LEFT], &"move_right": [JOY_BUTTON_DPAD_RIGHT],
	&"move_up": [JOY_BUTTON_DPAD_UP], &"move_down": [JOY_BUTTON_DPAD_DOWN],
	&"jump": [JOY_BUTTON_A], &"ability": [JOY_BUTTON_X], &"pause": [JOY_BUTTON_START], &"interact": [JOY_BUTTON_Y],
}
## Same-keyboard two-player action sets: p1_move_left, p2_jump, ... (not user-rebindable; the
## shared actions above stay the default for a single window).
const PLAYER_ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down", &"jump", &"ability"]
const PLAYER_KEYS := {
	"p1_": {&"move_left": KEY_A, &"move_right": KEY_D, &"move_up": KEY_W, &"move_down": KEY_S, &"jump": KEY_SPACE, &"ability": KEY_SHIFT},
	"p2_": {&"move_left": KEY_LEFT, &"move_right": KEY_RIGHT, &"move_up": KEY_UP, &"move_down": KEY_DOWN, &"jump": KEY_ENTER, &"ability": KEY_SLASH},
}
const RESOLUTIONS: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]
const LANGUAGES := {"en": "English", "es": "Español", "fr": "Français"}

var master_volume: float = 0.9
var music_volume: float = 0.7
var sfx_volume: float = 0.85
var fullscreen: bool = false
var vsync: bool = true
var resolution: Vector2i = Vector2i(1280, 720)
var max_fps: int = 0
var show_fps: bool = false
var screen_shake: float = 1.0
var reduced_motion: bool = false
var high_contrast: bool = false
var ui_scale: float = 1.0
var language: String = "en"
## action -> primary keyboard keycode chosen by the user (overrides DEFAULT_KEYS[action][0]).
var key_overrides: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	I18n.register()
	load_settings()
	apply()

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	master_volume = clampf(float(cfg.get_value("audio", "master", master_volume)), 0.0, 1.0)
	music_volume = clampf(float(cfg.get_value("audio", "music", music_volume)), 0.0, 1.0)
	sfx_volume = clampf(float(cfg.get_value("audio", "sfx", sfx_volume)), 0.0, 1.0)
	fullscreen = bool(cfg.get_value("video", "fullscreen", fullscreen))
	vsync = bool(cfg.get_value("video", "vsync", vsync))
	var res: Variant = cfg.get_value("video", "resolution", resolution)
	if res is Vector2i:
		resolution = res
	max_fps = int(cfg.get_value("video", "max_fps", max_fps))
	show_fps = bool(cfg.get_value("video", "show_fps", show_fps))
	screen_shake = clampf(float(cfg.get_value("access", "screen_shake", screen_shake)), 0.0, 1.0)
	reduced_motion = bool(cfg.get_value("access", "reduced_motion", reduced_motion))
	high_contrast = bool(cfg.get_value("access", "high_contrast", high_contrast))
	ui_scale = clampf(float(cfg.get_value("access", "ui_scale", ui_scale)), 0.75, 1.5)
	language = str(cfg.get_value("general", "language", language))
	if not LANGUAGES.has(language):
		language = "en"
	var keys: Variant = cfg.get_value("controls", "keys", {})
	if keys is Dictionary:
		for k in keys:
			if StringName(k) in ACTIONS:
				key_overrides[StringName(k)] = int(keys[k])

func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master", master_volume)
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("video", "fullscreen", fullscreen)
	cfg.set_value("video", "vsync", vsync)
	cfg.set_value("video", "resolution", resolution)
	cfg.set_value("video", "max_fps", max_fps)
	cfg.set_value("video", "show_fps", show_fps)
	cfg.set_value("access", "screen_shake", screen_shake)
	cfg.set_value("access", "reduced_motion", reduced_motion)
	cfg.set_value("access", "high_contrast", high_contrast)
	cfg.set_value("access", "ui_scale", ui_scale)
	cfg.set_value("general", "language", language)
	var keys := {}
	for a in key_overrides:
		keys[String(a)] = key_overrides[a]
	cfg.set_value("controls", "keys", keys)
	cfg.save(PATH)

func apply() -> void:
	apply_input_map()
	apply_audio()
	apply_video()
	TranslationServer.set_locale(language)
	Events.settings_changed.emit()

func apply_audio() -> void:
	ensure_buses()
	_set_bus("Master", master_volume)
	_set_bus("Music", music_volume)
	_set_bus("SFX", sfx_volume)

static func ensure_buses() -> void:
	for bus_name in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")

func _set_bus(bus_name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	AudioServer.set_bus_mute(idx, linear <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear, 0.0001)))

func apply_video() -> void:
	Engine.max_fps = max_fps
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	if fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		var screen_size := DisplayServer.screen_get_size()
		var size := Vector2i(mini(resolution.x, screen_size.x), mini(resolution.y, screen_size.y))
		if DisplayServer.window_get_size() != size:
			DisplayServer.window_set_size(size)
			DisplayServer.window_set_position((screen_size - size) / 2)
	var win := get_window()
	if win:
		win.content_scale_factor = ui_scale

func apply_input_map() -> void:
	for action in ACTIONS:
		if InputMap.has_action(action):
			InputMap.action_erase_events(action)
		else:
			InputMap.add_action(action, 0.35)
		var keys: Array = DEFAULT_KEYS[action].duplicate()
		if key_overrides.has(action):
			keys[0] = key_overrides[action]
		for code in keys:
			var ev := InputEventKey.new()
			ev.physical_keycode = code
			InputMap.action_add_event(action, ev)
		for btn in DEFAULT_PADS[action]:
			var jb := InputEventJoypadButton.new()
			jb.button_index = btn
			InputMap.action_add_event(action, jb)
	_add_axis(&"move_left", JOY_AXIS_LEFT_X, -1.0)
	_add_axis(&"move_right", JOY_AXIS_LEFT_X, 1.0)
	_add_axis(&"move_up", JOY_AXIS_LEFT_Y, -1.0)
	_add_axis(&"move_down", JOY_AXIS_LEFT_Y, 1.0)
	var rt := InputEventJoypadMotion.new()
	rt.axis = JOY_AXIS_TRIGGER_RIGHT
	rt.axis_value = 1.0
	InputMap.action_add_event(&"ability", rt)
	_apply_player_actions()

## Registers the p1_* / p2_* actions used by two players sharing one keyboard.
func _apply_player_actions() -> void:
	for prefix in PLAYER_KEYS:
		for action in PLAYER_ACTIONS:
			var act := StringName(prefix + String(action))
			if InputMap.has_action(act):
				InputMap.action_erase_events(act)
			else:
				InputMap.add_action(act, 0.35)
			var ev := InputEventKey.new()
			ev.physical_keycode = PLAYER_KEYS[prefix][action]
			InputMap.action_add_event(act, ev)

func _add_axis(action: StringName, axis: JoyAxis, value: float) -> void:
	var m := InputEventJoypadMotion.new()
	m.axis = axis
	m.axis_value = value
	InputMap.action_add_event(action, m)

func primary_key(action: StringName) -> int:
	if key_overrides.has(action):
		return key_overrides[action]
	return DEFAULT_KEYS[action][0]

func key_name(action: StringName) -> String:
	return OS.get_keycode_string(primary_key(action))

## Rebinds the primary key; a key already used as another action's primary is swapped.
func rebind(action: StringName, keycode: int) -> void:
	for other in ACTIONS:
		if other != action and primary_key(other) == keycode:
			key_overrides[other] = primary_key(action)
	key_overrides[action] = keycode
	apply_input_map()
	save_settings()

func reset_controls() -> void:
	key_overrides.clear()
	apply_input_map()
	save_settings()

func motion_scale() -> float:
	return 0.25 if reduced_motion else 1.0
