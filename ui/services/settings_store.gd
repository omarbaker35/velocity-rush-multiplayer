extends RefCounted
## Local UI settings. This is not the backend player database.

const PATH := "user://velocity_rush.cfg"


static func defaults() -> Dictionary:
	return {
		"player_name": "Player",
		"backend_url": "http://127.0.0.1:8000",
		"agent_url": "http://127.0.0.1:8001",
		"use_mock": false,
	}


static func load_settings() -> Dictionary:
	var data := defaults()
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return data
	for key in data.keys():
		data[key] = cfg.get_value("settings", key, data[key])
	return data


static func save_settings(data: Dictionary) -> void:
	var cfg := ConfigFile.new()
	for key in data.keys():
		cfg.set_value("settings", key, data[key])
	cfg.save(PATH)
