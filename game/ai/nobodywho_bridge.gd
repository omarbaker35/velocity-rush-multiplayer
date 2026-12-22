extends RefCounted
## Every call into the NobodyWho GDExtension lives in this one file.
##
## NobodyWho adds native classes (NobodyWhoModel, NobodyWhoChat, ...). If the addon libraries are not
## installed (headless CI, the dedicated game server, a fresh clone before scripts/setup_nobodywho.sh),
## a script that mentions those classes cannot even compile. So nothing else in the game references
## them: NpcBrain checks ClassDB.class_exists("NobodyWhoChat") and only then load()s this script.
##
## API: NobodyWho for Godot 14.x (https://docs.nobodywho.ooo/godot). Every async call must be awaited
## immediately and resolves to null on failure.

static func configure() -> void:
	NobodyWho.set_log_level("WARN")

## Loads a GGUF model from a filesystem path. Resolves to null on failure.
static func load_model(path: String) -> Variant:
	return await NobodyWhoModel.create(path, {})

## One chat per NPC (own system prompt + own memory) on top of the shared model.
static func create_chat(model: Variant, system_prompt: String) -> Variant:
	# Greedy sampling: a small model stays on the facts in the prompt instead of improvising.
	return await NobodyWhoChat.create(model, {
		"system_prompt": system_prompt,
		"sampler": NobodyWhoSamplerPresets.greedy(),
	})

## Streams a reply token by token; `on_token` gets each fragment. Returns the full text ("" on failure).
static func ask(chat: Variant, text: String, on_token: Callable) -> String:
	var stream = await chat.ask(text)
	if stream == null:
		return ""
	var full := ""
	while true:
		var tok = await stream.next_token()
		if tok == null:
			break
		var piece := str(tok)
		full += piece
		on_token.call(piece)
	return full

static func stop(chat: Variant) -> void:
	if chat != null:
		chat.stop_generation()

static func reset(chat: Variant) -> void:
	if chat != null:
		chat.reset_history()
