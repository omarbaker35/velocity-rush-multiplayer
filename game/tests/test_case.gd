class_name TestCase
extends Node
## Base class for suites: assertion helpers that report to the runner.

var runner: Node
var _current := ""

func check(cond: bool, msg: String) -> bool:
	if not cond:
		runner._fail(get_script().resource_path.get_file(), msg)
	return cond

func eq(actual: Variant, expected: Variant, msg: String = "") -> bool:
	return check(actual == expected, "%s expected %s, got %s" % [msg, str(expected), str(actual)])

func near(actual: float, expected: float, tol: float, msg: String = "") -> bool:
	return check(absf(actual - expected) <= tol, "%s expected %.3f ± %.3f, got %.3f" % [msg, expected, tol, actual])

func gt(a: float, b: float, msg: String = "") -> bool:
	return check(a > b, "%s expected %.3f > %.3f" % [msg, a, b])

func lt(a: float, b: float, msg: String = "") -> bool:
	return check(a < b, "%s expected %.3f < %.3f" % [msg, a, b])

## Builds a level in the tree and waits until TileMapLayer collision is registered.
func make_level(level_id: StringName, mode: StringName = &"solo") -> Level:
	var lv := Level.new()
	lv.setup(Registry.level(level_id), mode)
	lv.set_physics_process(false)
	add_child(lv)
	for i in 3:
		await get_tree().physics_frame
	return lv

func spawn(lv: Level, char_id: StringName, driver: Object = null, slot := 0) -> Player:
	var p := lv.spawn_player(Registry.character(char_id), 100 + slot, "T", true, slot, driver)
	await get_tree().physics_frame
	p.input_enabled = true
	return p

func settle(p: Player, ticks := 30) -> void:
	for i in ticks:
		p.simulate(0)
