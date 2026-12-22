extends TestCase
## Real local-LLM check through NobodyWho. Needs the addon libraries and a .gguf model
## (scripts/setup_nobodywho.sh --model), so it is NOT in the default suite list; run it on its own:
##   godot --headless --path game -- --run-tests --suite-path=res://tests/test_npc_llm.gd [--npc-model=<file>]
## Without the addon or model it reports a skip and passes.

func test_real_local_llm_answers() -> void:
	if not NpcBrain.local_llm_possible():
		print("    (skipped: NobodyWho addon or .gguf model not installed — see scripts/setup_nobodywho.sh)")
		return
	var brain := NpcBrain.new(NpcBrain.persona_for(&"shores", "Solar Shores"))
	await brain.open()
	eq(brain.mode, NpcBrain.Mode.LOCAL_LLM, "model loaded through NobodyWho")
	var tokens: Array = []
	brain.token.connect(func(t: String) -> void: tokens.append(t))
	var result: Array = []
	brain.reply_done.connect(func(t: String) -> void: result.append(t))
	brain.ask("How do I do a Charge Roll?")
	for i in 900:
		if not result.is_empty():
			break
		await get_tree().create_timer(0.1).timeout
	check(not result.is_empty(), "the local model produced an answer")
	if not result.is_empty():
		print("    local LLM said: ", str(result[0]).left(240))
		gt(str(result[0]).length(), 10, "non-trivial answer")
		gt(tokens.size(), 2, "streamed token by token")

func test_two_npcs_share_one_model_but_not_memory() -> void:
	if not NpcBrain.local_llm_possible():
		return
	var kai := NpcBrain.new(NpcBrain.persona_for(&"shores", "Solar Shores"))
	var vex := NpcBrain.new(NpcBrain.persona_for(&"abyss", "Neon Abyss"))
	await kai.open()
	await vex.open()
	eq(kai.mode, NpcBrain.Mode.LOCAL_LLM, "Kai uses the model")
	eq(vex.mode, NpcBrain.Mode.LOCAL_LLM, "Vex uses the shared model")
	check(kai._chat != vex._chat, "separate chats (own system prompt and memory)")
