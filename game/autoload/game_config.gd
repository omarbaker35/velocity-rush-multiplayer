extends Node
## Environment configuration. Loads res://config/default.cfg, then the selected environment file,
## then command-line overrides (--backend=URL). Contains no secrets by design.

var environment_name: String = "development"
var backend_url: String = "http://127.0.0.1:8080"
var http_timeout_sec: float = 10.0
var build_channel: String = "development"
var version: String = "0.1.0"
## Raw user arguments after `--` on the command line, parsed into key/value pairs.
var cli: Dictionary = {}

func _init() -> void:
	cli = _parse_cli(OS.get_cmdline_user_args())
	version = str(ProjectSettings.get_setting("application/config/version", "0.1.0"))
	environment_name = str(cli.get("env", OS.get_environment("RING_RUSH_ENV")))
	if environment_name.is_empty():
		# Exported builds carry a custom feature tag from their export preset (export_presets.cfg).
		if OS.has_feature("production"):
			environment_name = "production"
		elif OS.has_feature("staging"):
			environment_name = "staging"
		else:
			environment_name = "development"
	_load_file("res://config/default.cfg")
	if environment_name != "development":
		_load_file("res://config/%s.cfg" % environment_name)
	if cli.has("backend"):
		backend_url = str(cli["backend"])
	elif not OS.get_environment("RING_RUSH_BACKEND").is_empty():
		backend_url = OS.get_environment("RING_RUSH_BACKEND")
	backend_url = backend_url.trim_suffix("/")

func _load_file(path: String) -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	backend_url = str(cfg.get_value("backend", "url", backend_url))
	http_timeout_sec = float(cfg.get_value("backend", "timeout_sec", http_timeout_sec))
	build_channel = str(cfg.get_value("build", "channel", build_channel))

static func _parse_cli(args: PackedStringArray) -> Dictionary:
	var out := {}
	for a in args:
		var s := a.trim_prefix("--")
		var eq := s.find("=")
		if eq >= 0:
			out[s.substr(0, eq)] = s.substr(eq + 1)
		else:
			out[s] = true
	return out

func has_flag(name: String) -> bool:
	return cli.has(name)

func get_arg(name: String, default_value: Variant = null) -> Variant:
	return cli.get(name, default_value)

func is_headless() -> bool:
	return DisplayServer.get_name() == "headless"
