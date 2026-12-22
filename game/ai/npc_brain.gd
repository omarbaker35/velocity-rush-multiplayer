class_name NpcBrain
extends RefCounted
## The "brain" of a talking NPC. Runs a local LLM through NobodyWho (offline, no server, no API key)
## and falls back to scripted answers when the addon or the model file is not installed, so the NPC
## always works.
##
##   var brain := NpcBrain.new(NpcBrain.persona_for(&"shores", "Solar Shores"))
##   brain.token.connect(...); brain.reply_done.connect(...)
##   await brain.open()            # loads the model the first time (a few seconds)
##   await brain.ask("How do I Charge Roll?")
##
## The model is loaded once and shared by every NPC; each NPC has its own NobodyWhoChat (own system
## prompt and conversation memory).

signal status_changed(text: String)
signal token(text: String)
signal reply_done(full_text: String)

enum Mode { UNOPENED, LOCAL_LLM, SCRIPTED }

const BRIDGE_PATH := "res://ai/nobodywho_bridge.gd"
const MODEL_FILE_HINT := "qwen2.5-1.5b-instruct-q4_k_m.gguf"
const MAX_INPUT_CHARS := 300

static var _bridge: Variant = null
static var _model: Variant = null
static var _loading := false
static var _load_failed := false

var persona: Dictionary
var mode := Mode.UNOPENED
var busy := false
var _chat: Variant = null
var _cancel := false

func _init(p_persona: Dictionary = {}) -> void:
	persona = p_persona

# ------------------------------------------------------------------ discovery

## True when the native addon is loaded AND a model file can be found.
static func local_llm_possible() -> bool:
	return ClassDB.class_exists("NobodyWhoChat") and not find_model().is_empty()

## Looks for a .gguf model: --npc-model=path, $VELOCITY_RUSH_NPC_MODEL, then a `models/` folder
## next to the game (or its .app), in user:// and in the project checkout.
static func find_model() -> String:
	var arg := str(GameConfig.get_arg("npc-model", ""))
	if not arg.is_empty() and FileAccess.file_exists(arg):
		return arg
	var env := OS.get_environment("VELOCITY_RUSH_NPC_MODEL")
	if not env.is_empty() and FileAccess.file_exists(env):
		return env
	var exe_dir := OS.get_executable_path().get_base_dir()
	var dirs: Array[String] = [
		exe_dir.path_join("models"),
		exe_dir.path_join("../Resources/models").simplify_path(),
		exe_dir.path_join("../../../models").simplify_path(), # next to Velocity Rush.app
		OS.get_user_data_dir().path_join("models"),
		ProjectSettings.globalize_path("res://").path_join("../models").simplify_path(),
	]
	for d in dirs:
		var found := _first_gguf(d)
		if not found.is_empty():
			return found
	return ""

static func _first_gguf(dir_path: String) -> String:
	var d := DirAccess.open(dir_path)
	if d == null:
		return ""
	var files := d.get_files()
	files.sort()
	for f in files:
		if f.to_lower().ends_with(".gguf"):
			return dir_path.path_join(f)
	return ""

# ------------------------------------------------------------------ personas

static func persona_for(theme: StringName, level_name: String) -> Dictionary:
	var abyss := theme == &"abyss"
	var npc_name := "Vex" if abyss else "Kai"
	var role := "a neon mechanic who tunes racers' gear in the Neon Abyss" if abyss else "a friendly beach scout who watches the Solar Shores track"
	var style := "dry, witty and a little mysterious" if abyss else "warm, upbeat and encouraging"
	var prompt := """You are %s, %s, a non-player character in the 2D racing game "Velocity Rush". Your personality is %s. The player is a racer currently on the level "%s". Stay in character. Reply in 1 to 3 short sentences, in the same language the player writes in. Never invent features that are not listed below; if you do not know, say so and suggest asking another way.

Answer ONLY from the facts below. Quote the exact steps when asked how to do a move.

GAME FACTS
- Goal: race to the finish, collect golden rings, avoid spikes, lasers and robots. Checkpoints respawn you. Rings are score and protect you (you drop them when hit).
- Controls: A/D or arrow keys move, Space jumps (hold for height), Down crouches and rolls, Shift uses the ability, Esc pauses, E talks to characters like you.
- Bolt (blue speedster): Overdrive Boost (hold Shift to burn energy for speed) and the Charge Roll. Umbra (dark rival): Rift Dash in 8 directions, higher top speed, better air control. Only Bolt can Charge Roll.
- HOW TO CHARGE ROLL (Bolt only): 1) stand still on the ground, 2) hold Down, 3) tap Jump several times to rev up, 4) release Down to launch at high speed.
- Slopes add and steal speed, rolling keeps speed, springs and boost pads launch you, secret walls look solid but you can walk through them.
- Levels: Solar Shores (sunny beach, 2 acts) and Neon Abyss (neon cave with lasers, 2 acts).
- Multiplayer: 2 to 6 players. Host a LAN room (Multiplayer > LAN / LOCAL > Host Game), friends join with the address and 4-letter room code, or open a second window on the same computer. The server decides what really happens, so cheating does not work.
- You are a local AI running fully offline on the player's computer through the NobodyWho engine.""" % [npc_name, role, style, level_name]
	return {
		"id": "vex" if abyss else "kai",
		"name": npc_name,
		"title": "Neon mechanic" if abyss else "Beach scout",
		"theme": theme,
		"system_prompt": prompt,
		"greeting": ("Psst, racer. Vex here. Ask me about the Abyss, the lasers, or how to survive them." if abyss
			else "Hey racer! Kai here. Ask me anything: controls, Bolt and Umbra, secrets, or LAN races!"),
	}

## Persistent helper node that owns the (several seconds long) model load.
class ModelLoader extends Node:
	signal done(model: Variant)

	func run(bridge: GDScript, path: String) -> void:
		bridge.configure()
		var m = await bridge.load_model(path)
		done.emit(m)

# ------------------------------------------------------------------ lifecycle

func status_text() -> String:
	match mode:
		Mode.LOCAL_LLM:
			return "LOCAL AI · NobodyWho"
		Mode.SCRIPTED:
			return "SCRIPTED · local model not installed"
	return "…"

## Prepares the chat. First call loads the model (can take several seconds); later calls are instant.
func open() -> void:
	if mode != Mode.UNOPENED:
		return
	status_changed.emit("Loading local AI model…")
	if await _ensure_model():
		_chat = await _bridge.create_chat(_model, str(persona.get("system_prompt", "")))
	mode = Mode.LOCAL_LLM if _chat != null else Mode.SCRIPTED
	status_changed.emit(status_text())

func _ensure_model() -> bool:
	if _model != null:
		return true
	if _load_failed or not local_llm_possible():
		return false
	var tree := Engine.get_main_loop() as SceneTree
	while _loading:
		await tree.process_frame
	if _model != null:
		return true
	_loading = true
	var script := load(BRIDGE_PATH) as GDScript
	if script != null:
		_bridge = script
		# Load from a node that outlives any dialogue: if the player closes the window while the model
		# is still loading, the load must not be abandoned (it would never finish).
		var loader := ModelLoader.new()
		tree.root.add_child(loader)
		loader.run(script, find_model())
		_model = await loader.done
		loader.queue_free()
	_loading = false
	if _model == null:
		_load_failed = true
		push_warning("NpcBrain: could not load the local model; using scripted answers")
		return false
	return true

## Sends the player's line and streams the reply through `token`, then `reply_done`.
func ask(text: String) -> void:
	var line := text.strip_edges().left(MAX_INPUT_CHARS)
	if line.is_empty() or busy:
		return
	busy = true
	_cancel = false
	if mode == Mode.UNOPENED:
		await open()
	var full := ""
	if mode == Mode.LOCAL_LLM:
		full = await _bridge.ask(_chat, line, func(piece: String) -> void:
			if not _cancel:
				token.emit(piece))
	else:
		full = await _scripted(line)
	busy = false
	reply_done.emit(full.strip_edges())

## Aborts the reply in progress (the player closed the dialogue).
func stop() -> void:
	_cancel = true
	if mode == Mode.LOCAL_LLM and busy:
		_bridge.stop(_chat)

func reset_memory() -> void:
	if mode == Mode.LOCAL_LLM:
		_bridge.reset(_chat)

# ------------------------------------------------------------------ scripted fallback

func _scripted(line: String) -> String:
	var raw := OrbitDemo.reply(line, "friendly", {})
	var plain := raw.replace("**", "").replace("`", "")
	var out := PackedStringArray()
	for l in plain.split("\n"):
		var t := l.strip_edges()
		if t.begins_with("- "):
			t = t.substr(2)
		if not t.is_empty():
			out.append(t)
	var text := " ".join(out)
	var tree := Engine.get_main_loop() as SceneTree
	for word in text.split(" "):
		if _cancel:
			break
		token.emit(word + " ")
		await tree.create_timer(0.025).timeout
	return text
