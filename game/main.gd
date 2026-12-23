extends Node
## Entry point. Chooses the run mode from the command line:
##   (none)          client: boot → main menu
##   --server        headless authoritative match server (see net/match_server.gd)
##   --run-tests     run the automated test-suite and exit with its status
##   --export-meta   write shared/levels.json for the backend and exit
##   --bot-client    headless bot that matchmakes, joins and races (end-to-end tests)
##   --screenshot-tour  dev: capture every screen to PNG and exit (needs a window)
##   --ai-demo          dev: open ORBIT and ask demo questions (needs a window)
##   --npc-demo [--level=shores_1] [--character=bolt]  dev: solo race where the racer walks up to the
##                   talking NPC and a scripted conversation plays (needs a window + the local model)
##   --ui-tour          dev: slowly visit every screen (for screen recordings)
##   --check-content    verify this build contains every level map/config; exit 1 if not (CI/Docker)
##   --lan-join=HOST:PORT --code=ABCD [--player-name=N] [--character=bolt]
##                   open straight into a LAN room (used by OPEN 2ND GAME WINDOW)
##   --lan-host [--code=ABCD] [--level=shores_1] [--port=7777]
##                   open straight into HOST GAME (scripted demos / recording)
##   --demo-bot      LAN rooms only: this window's racer is driven by the built-in bot, auto-ready,
##                   and a hosting window starts the race once 2 racers are ready (recording demos)
##   --capture-dir=/abs/dir [--capture-every=4]  save a PNG of this window every N seconds
##   --realtime-pace=30  with the engine's --write-movie (which drops wall-clock sync): hold each
##                   frame to real time so a recorded networked race stays in step with the server

const DEV_MODES := {
	"run-tests": "res://tests/test_runner.gd",
	"export-meta": "res://tests/meta_exporter.gd",
	"bot-client": "res://tools/bot_client.gd",
	"screenshot-tour": "res://tools/screenshot_tour.gd",
	"ai-demo": "res://tools/ai_demo.gd",
	"npc-demo": "res://tools/npc_demo.gd",
	"ui-tour": "res://tools/ui_tour.gd",
	"bake-ui": "res://tools/bake_ui.gd",
	"perf": "res://tools/perf_probe.gd",
}

func _ready() -> void:
	if GameConfig.has_flag("realtime-pace"):
		_pace_ms = 1000.0 / maxf(1.0, float(GameConfig.get_arg("realtime-pace", "30")))
		process_mode = Node.PROCESS_MODE_ALWAYS
		_pace_start = Time.get_ticks_msec()
	if GameConfig.has_flag("capture-dir") and not GameConfig.is_headless():
		_start_capture(str(GameConfig.get_arg("capture-dir")), float(GameConfig.get_arg("capture-every", "4")))
	for flag: String in DEV_MODES:
		if GameConfig.has_flag(flag):
			# Player builds exclude tests/ and tools/ (see export_presets.cfg).
			if not ResourceLoader.exists(DEV_MODES[flag]):
				printerr("--%s is a development mode that is not included in this build." % flag)
				get_tree().quit(2)
				return
			add_child(load(DEV_MODES[flag]).new())
			return
	if GameConfig.has_flag("check-content"):
		get_tree().quit(_check_content())
		return
	if GameConfig.has_flag("server"):
		add_child(load("res://net/match_server.gd").new())
	elif GameConfig.has_flag("lan-host"):
		_apply_identity_args()
		Router.goto(&"lobby", {"mode": "lan", "autohost": {"port": int(GameConfig.get_arg("port", str(Protocol.DEFAULT_PORT))),
			"level": str(GameConfig.get_arg("level", "shores_1")), "code": str(GameConfig.get_arg("code", ""))}})
	elif GameConfig.has_flag("lan-join"):
		var target := str(GameConfig.get_arg("lan-join", "127.0.0.1"))
		_apply_identity_args()
		Router.goto(&"lobby", {"mode": "lan", "autojoin": {"host": target.get_slice(":", 0),
			"port": int(target.get_slice(":", 1)) if target.contains(":") else Protocol.DEFAULT_PORT,
			"code": str(GameConfig.get_arg("code", ""))}})
	else:
		Router.goto(&"boot")

var _pace_ms := 0.0
var _pace_start := 0
var _pace_frames := 0

func _process(_delta: float) -> void:
	if _pace_ms <= 0.0:
		return
	_pace_frames += 1
	var wait := int(_pace_start + _pace_frames * _pace_ms) - Time.get_ticks_msec()
	if wait > 0:
		OS.delay_msec(wait)

## --player-name / --character for windows started from the command line (not saved to the profile).
func _apply_identity_args() -> void:
	if GameConfig.has_flag("player-name"):
		GameState.player_name = str(GameConfig.get_arg("player-name")).substr(0, 24)
	var cid := StringName(str(GameConfig.get_arg("character", "")))
	if Registry.has_character(cid):
		GameState.character_id = cid

## Saves what this window actually renders (real frames, no compositing) every `every` seconds.
func _start_capture(dir: String, every: float) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var t := Timer.new()
	t.wait_time = maxf(every, 0.2)
	t.process_mode = Node.PROCESS_MODE_ALWAYS
	var n := [0]
	t.timeout.connect(func() -> void:
		n[0] += 1
		get_viewport().get_texture().get_image().save_png("%s/frame_%04d.png" % [dir, n[0]]))
	add_child(t)
	t.start()

## Release-pack smoke test: every level's map must load with a start and a goal, and the
## environment config must be present. Works in exported packs (unlike tests/, which are excluded).
func _check_content() -> int:
	var problems := PackedStringArray()
	if not FileAccess.file_exists("res://config/default.cfg"):
		problems.append("missing res://config/default.cfg")
	for info in Registry.levels():
		var rows := LevelBuilder.load_rows(info.map_path)
		var text := "\n".join(rows)
		if rows.size() < 5 or not text.contains("P") or not text.contains("G"):
			problems.append("level %s: map %s missing or incomplete" % [info.id, info.map_path])
	for p in problems:
		printerr("content check: ", p)
	print("content check: %s (%d levels, env %s)" % ["OK" if problems.is_empty() else "FAILED", Registry.levels().size(), GameConfig.environment_name])
	return 0 if problems.is_empty() else 1
