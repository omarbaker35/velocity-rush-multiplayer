extends Node
## Writes shared/levels.json: the backend's source of truth for plausibility checks on submitted
## solo runs (ring/enemy totals, minimum possible time) and level metadata.
## Run: godot --headless --path game -- --export-meta

const MAX_POSSIBLE_SPEED := 1600.0 # px/s – above every character's sustained max

func _ready() -> void:
	await get_tree().process_frame
	var out: Array = []
	for info in Registry.levels():
		var lv := Level.new()
		lv.setup(info, &"server")
		lv.set_physics_process(false)
		add_child(lv)
		var s := lv.summary
		var dist: float = s["goal_x"] - s["start"].x
		out.append({
			"id": String(info.id), "name": "%s %s" % [info.display_name, info.subtitle], "theme": String(info.theme),
			"ringTotal": s["rings"], "enemyTotal": s["enemies"], "checkpoints": s["checkpoints"],
			"parTimeSec": info.par_time_sec, "timeLimitSec": info.time_limit_sec,
			"minTimeMs": int(dist / MAX_POSSIBLE_SPEED * 1000.0), "order": info.order,
			"unlockAfter": String(info.unlock_after),
		})
		lv.queue_free()
	var path := ProjectSettings.globalize_path("res://").path_join("../shared/levels.json").simplify_path()
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "  ") + "\n")
	f.close()
	print("wrote %s (%d levels)" % [path, out.size()])
	get_tree().quit(0)
