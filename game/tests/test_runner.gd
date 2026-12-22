extends Node
## Headless test runner:  godot --headless --path game -- --run-tests [--suite=name] [--fast]
## Discovers tests/test_*.gd, runs every `test_*` method (await-able), prints a summary, and exits
## with status 0 (all passed) or 1.

const SUITES := [
	"res://tests/test_scoring.gd",
	"res://tests/test_core.gd",
	"res://tests/test_protocol.gd",
	"res://tests/test_registry.gd",
	"res://tests/test_physics.gd",
	"res://tests/test_netcode.gd",
	"res://tests/test_ui.gd",
	"res://tests/test_project_requirements.gd",
	"res://tests/test_npc.gd",
	"res://tests/test_audio.gd",
	"res://tests/test_levels_bot.gd",
]

var passed := 0
var failed := 0
var failures: PackedStringArray = []

func _ready() -> void:
	await get_tree().process_frame
	var only := str(GameConfig.get_arg("suite", ""))
	var t0 := Time.get_ticks_msec()
	var suites: Array = SUITES.duplicate()
	if GameConfig.get_arg("suite-path", "") != "":
		suites = [str(GameConfig.get_arg("suite-path"))]
	for path in suites:
		if not only.is_empty() and not path.contains(only):
			continue
		var script: GDScript = load(path)
		if script == null:
			_fail(path, "could not load suite")
			continue
		var suite: Node = script.new()
		suite.set("runner", self)
		add_child(suite)
		print("\n=== %s" % path.get_file())
		for m in suite.get_method_list():
			var mname: String = m["name"]
			if not mname.begins_with("test_"):
				continue
			if suite.has_method("before_each"):
				await suite.before_each()
			var before := failed
			var start := Time.get_ticks_msec()
			await suite.call(mname)
			var ms := Time.get_ticks_msec() - start
			if failed == before:
				passed += 1
				print("  ✔ %s (%d ms)" % [mname, ms])
			else:
				print("  ✘ %s" % mname)
			if suite.has_method("after_each"):
				await suite.after_each()
		suite.queue_free()
		await get_tree().process_frame
	print("\n%d passed, %d failed  (%.1fs)" % [passed, failed, (Time.get_ticks_msec() - t0) / 1000.0])
	for f in failures:
		print("  FAIL: " + f)
	get_tree().quit(0 if failed == 0 else 1)

func _fail(where: String, msg: String) -> void:
	failed += 1
	failures.append("%s: %s" % [where, msg])
	printerr("    ✘ " + msg)
