extends Node
## Dev tool for recordings: `--npc-demo [--level=shores_1] [--character=bolt] [--npc-model=file] [--quit-after-s=70]`.
## Starts a solo race. The racer runs to the talking NPC (Drivers.NpcWalker), the dialogue opens by
## itself (NpcGuide, `--npc-demo`) and NpcDialogue types four questions. Needs a window.

func _ready() -> void:
	var cid := StringName(str(GameConfig.get_arg("character", "bolt")))
	if Registry.has_character(cid):
		GameState.character_id = cid
	GameState.rivals = 1
	Router.goto(&"game", {"mode": "solo", "level": StringName(str(GameConfig.get_arg("level", "shores_1")))}, false)
	var secs := float(GameConfig.get_arg("quit-after-s", "70"))
	await get_tree().create_timer(secs, true, false, true).timeout
	get_tree().quit()
