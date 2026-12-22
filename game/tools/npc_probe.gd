extends SceneTree
## Debug probe: godot --headless --path game --script res://tools/npc_probe.gd -- --npc-model=...
func _initialize() -> void:
	print("class_exists NobodyWhoModel=", ClassDB.class_exists("NobodyWhoModel"), " Chat=", ClassDB.class_exists("NobodyWhoChat"))
	var path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--npc-model="):
			path = a.substr(12)
	print("model=", path, " exists=", FileAccess.file_exists(path))
	var script := load("res://ai/nobodywho_bridge.gd") as GDScript
	print("bridge loaded=", script != null)
	script.configure()
	var t0 := Time.get_ticks_msec()
	print("loading…")
	var model = await script.load_model(path)
	print("model=", model, " in ", Time.get_ticks_msec() - t0, " ms")
	if model == null:
		quit(1)
		return
	var chat = await script.create_chat(model, "You are Kai, a friendly beach scout in a racing game. Answer in one short sentence.")
	print("chat=", chat)
	var t1 := Time.get_ticks_msec()
	var full = await script.ask(chat, "Who are you?", func(p: String) -> void: printraw(p))
	print("\nFULL=", full, " in ", Time.get_ticks_msec() - t1, " ms")
	quit(0)
