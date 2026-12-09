## UISettings - stores the player's UI/audio/display options in a ConfigFile.
## File: user://velocity_rush_settings.cfg  (section "ui")
##
## Role 2 owns the game's main save system. This file only keeps the options
## shown on the Settings screen, so the screen works standalone.
## Role 2 can read them with UISettings.get_value("player_name").
class_name UISettings
extends RefCounted

const SAVE_PATH := "user://velocity_rush_settings.cfg"
const SECTION := "ui"

const DEFAULTS := {
	"master_volume": 0.8,
	"music_volume": 0.6,
	"sfx_volume": 0.8,
	"fullscreen": false,
	"vsync": true,
	"screen_shake": true,
	"player_name": "Player",
}

static var values: Dictionary = {}
static var _loaded: bool = false


static func load_settings() -> Dictionary:
	values = DEFAULTS.duplicate()
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) == OK:
		for key in DEFAULTS.keys():
			values[key] = config.get_value(SECTION, key, DEFAULTS[key])
	_loaded = true
	return values


static func save_settings() -> void:
	var config := ConfigFile.new()
	for key in values.keys():
		config.set_value(SECTION, key, values[key])
	var error := config.save(SAVE_PATH)
	if error != OK:
		push_warning("UISettings: could not save settings (error %d)" % error)


static func get_value(key: String) -> Variant:
	if not _loaded:
		load_settings()
	return values.get(key, DEFAULTS.get(key))


static func set_value(key: String, value: Variant, save_now: bool = true) -> void:
	if not _loaded:
		load_settings()
	values[key] = value
	apply_setting(key)
	if save_now:
		save_settings()


static func reset_to_defaults() -> void:
	values = DEFAULTS.duplicate()
	_loaded = true
	apply_all()
	save_settings()


static func apply_all() -> void:
	if not _loaded:
		load_settings()
	for key in values.keys():
		apply_setting(key)


static func apply_setting(key: String) -> void:
	var value: Variant = values.get(key)
	match key:
		"master_volume":
			UIAudio.set_bus_volume("Master", float(value))
		"music_volume":
			UIAudio.set_bus_volume(UIAudio.MUSIC_BUS, float(value))
		"sfx_volume":
			UIAudio.set_bus_volume(UIAudio.SFX_BUS, float(value))
		"fullscreen":
			var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if bool(value) else DisplayServer.WINDOW_MODE_WINDOWED
			if DisplayServer.window_get_mode() != mode:
				DisplayServer.window_set_mode(mode)
		"vsync":
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if bool(value) else DisplayServer.VSYNC_DISABLED)
