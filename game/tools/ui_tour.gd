extends Node
## Dev tool for recordings: `--ui-tour [--dwell=4]`. Visits the screens slowly (menu, character select,
## level select, settings, lobby, AI assistant) and quits. Needs a window.

const STEPS := [
	[&"boot", {}],
	[&"main_menu", {}],
	[&"character_select", {}],
	[&"level_select", {"mode": "browse"}],
	[&"settings", {}],
	[&"lobby", {}],
	[&"ai_chat", {}],
]

func _ready() -> void:
	var dwell := float(GameConfig.get_arg("dwell", "4"))
	for step in STEPS:
		Router._busy = false
		Router.goto(step[0], step[1], false)
		await get_tree().create_timer(dwell, true, false, true).timeout
	get_tree().quit()
