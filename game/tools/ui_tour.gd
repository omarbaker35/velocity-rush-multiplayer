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
	[&"profile", {}],
	[&"results", {}],
]

func _ready() -> void:
	GameState.last_results = {"mode": "solo", "levelId": "shores_1", "players": [
		{"name": "You", "characterId": "bolt", "placement": 1, "timeMs": 31000, "rings": 40, "score": 9000, "finished": true, "isLocal": true},
		{"name": "Kestrel", "characterId": "umbra", "placement": 2, "timeMs": 36500, "rings": 22, "score": 5200, "finished": true}],
		"local": {"name": "You", "characterId": "bolt", "placement": 1, "timeMs": 31000, "rings": 40, "score": 9000, "enemies": 3, "finished": true, "isLocal": true}, "progress": {}}
	var dwell := float(GameConfig.get_arg("dwell", "4"))
	for step in STEPS:
		Router._busy = false
		Router.goto(step[0], step[1], false)
		await get_tree().create_timer(dwell, true, false, true).timeout
	get_tree().quit()
