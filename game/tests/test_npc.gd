extends TestCase
## Talking NPC: personas, level placement, the scripted fallback, the dialogue window, the input gate
## (The real-model check lives in test_npc_llm.gd: it needs the 1.1 GB model and runs in its own process.)

func after_each() -> void:
	InputFrame.blocked = false

func test_personas_carry_game_knowledge() -> void:
	var kai := NpcBrain.persona_for(&"shores", "Solar Shores · Act 1")
	var vex := NpcBrain.persona_for(&"abyss", "Neon Abyss · Act 1")
	eq(kai["name"], "Kai", "shores NPC")
	eq(vex["name"], "Vex", "abyss NPC")
	for p in [kai, vex]:
		var sp: String = p["system_prompt"]
		for fact in ["Charge Roll", "Rift Dash", "Overdrive", "LAN", "NobodyWho", "Neon Abyss", "Solar Shores"]:
			check(sp.contains(fact), "%s prompt mentions %s" % [p["name"], fact])
		check(not str(p["greeting"]).is_empty(), "greeting")
	check(str(kai["system_prompt"]).contains("Solar Shores · Act 1"), "prompt names the current level")

func test_every_level_gets_one_npc_on_flat_ground() -> void:
	for id in [&"shores_1", &"shores_2", &"abyss_1", &"abyss_2"]:
		var lv := await make_level(id)
		LevelBuilder._add_npc(lv, lv.info, lv.grid, lv.summary["start"])
		var npcs: Array = lv.decor.get_children().filter(func(n: Node) -> bool: return n is NpcGuide)
		eq(npcs.size(), 1, "%s has one NPC" % id)
		if npcs.size() == 1:
			var npc: NpcGuide = npcs[0]
			var cell := lv.grid.world_to_cell(npc.position + Vector2(0, 1))
			eq(lv.grid.get_cell(cell), "#", "%s NPC stands on ground" % id)
			check(not lv.grid.is_solid(lv.grid.world_to_cell(npc.position - Vector2(0, 8))), "%s NPC not inside a wall" % id)
			gt(npc.position.x, lv.summary["start"].x, "%s NPC is ahead of the start" % id)
			eq(npc.persona["theme"], lv.info.theme, "%s persona matches the theme" % id)
		lv.queue_free()

func test_npc_is_not_part_of_the_synced_world() -> void:
	var lv := await make_level(&"shores_1")
	var before_entities := lv.entities.get_child_count()
	LevelBuilder._add_npc(lv, lv.info, lv.grid, lv.summary["start"])
	eq(lv.entities.get_child_count(), before_entities, "NPC is not an Entity")
	lv.queue_free()

func test_scripted_fallback_answers_and_streams() -> void:
	var saved := NpcBrain._load_failed
	NpcBrain._load_failed = true # force the fallback even if a model is installed
	var brain := NpcBrain.new(NpcBrain.persona_for(&"shores", "Solar Shores"))
	await brain.open()
	eq(brain.mode, NpcBrain.Mode.SCRIPTED, "falls back to scripted mode")
	var tokens: Array = []
	brain.token.connect(func(t: String) -> void: tokens.append(t))
	var result: Array = []
	brain.reply_done.connect(func(t: String) -> void: result.append(t))
	brain.ask("How do I do a Charge Roll?")
	for i in 120:
		if not result.is_empty():
			break
		await get_tree().create_timer(0.05).timeout
	check(not result.is_empty(), "reply finished")
	if not result.is_empty():
		check(str(result[0]).contains("Charge Roll"), "answer is about Charge Roll")
		check(not str(result[0]).contains("**"), "markdown stripped")
	gt(tokens.size(), 3, "reply streamed in several tokens")
	NpcBrain._load_failed = saved

func test_dialogue_window_opens_blocks_input_and_closes() -> void:
	var brain := NpcBrain.new(NpcBrain.persona_for(&"abyss", "Neon Abyss"))
	var d := NpcDialogue.new()
	d.brain = brain
	d.persona = brain.persona
	add_child(d)
	await get_tree().process_frame
	check(InputFrame.blocked, "gameplay input is blocked while the dialogue is open")
	Input.action_press(&"move_right")
	eq(InputFrame.from_actions(), 0, "typed keys do not move the racer")
	Input.action_release(&"move_right")
	d.close()
	await get_tree().process_frame
	check(not InputFrame.blocked, "input restored after closing")

func test_interact_action_is_bound_to_e() -> void:
	check(InputMap.has_action(&"interact"), "interact action exists")
	var keys := []
	for ev in InputMap.action_get_events(&"interact"):
		if ev is InputEventKey:
			keys.append((ev as InputEventKey).physical_keycode)
	check(KEY_E in keys, "E talks")
