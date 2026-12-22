class_name NpcGuide
extends Node2D
## A friendly NPC standing near the start of a level. Walk up to it and press E (Talk / Interact) to
## chat: answers come from a local LLM running through NobodyWho, or scripted answers when the model
## is not installed. Purely local and cosmetic: the NPC has no collision and never touches the
## deterministic race simulation, so it is safe in multiplayer (each window talks to its own NPC).

const TALK_RADIUS := 120.0

var level: Level
var persona: Dictionary
var brain: NpcBrain
var _dialogue: NpcDialogue
var _near := false
var _t := 0.0
var _wave := 0.0
var _auto_demo := false
var demo_done := false ## --npc-demo: the scripted conversation has finished
var _radius := TALK_RADIUS

func _ready() -> void:
	z_index = 5
	_auto_demo = GameConfig.has_flag("npc-demo")
	if _auto_demo:
		_radius = 320.0
	set_process(true)

func _process(delta: float) -> void:
	_t += delta
	_wave = maxf(_wave - delta, 0.0)
	var p := level.local_player if level else null
	var was_near := _near
	_near = p != null and is_instance_valid(p) and not p.dead and p.global_position.distance_to(global_position) < _radius
	if _near and not was_near:
		_wave = 1.2
	if _near and (_dialogue == null) and (Input.is_action_just_pressed(&"interact") or (_auto_demo and not demo_done)):
		open_dialogue()
	if _dialogue != null and not _near and not _auto_demo:
		close_dialogue()
	queue_redraw()

func open_dialogue() -> void:
	if _dialogue != null:
		return
	if brain == null:
		brain = NpcBrain.new(persona)
	_dialogue = NpcDialogue.new()
	_dialogue.brain = brain
	_dialogue.persona = persona
	_dialogue.auto_demo = _auto_demo
	_dialogue.closed.connect(func() -> void:
		_dialogue = null
		demo_done = true)
	level.add_child(_dialogue)

func close_dialogue() -> void:
	if _dialogue != null:
		_dialogue.close()

func is_talking() -> bool:
	return _dialogue != null

func _exit_tree() -> void:
	if _dialogue != null and is_instance_valid(_dialogue):
		_dialogue.close()

# ------------------------------------------------------------------ drawing (original art)

func _draw() -> void:
	var abyss := StringName(persona.get("theme", &"shores")) == &"abyss"
	var body := Color("#1F8BFF") if not abyss else Color("#7A2BFF")
	var trim := Color("#FFD700") if not abyss else Color("#00D9FF")
	var dark := Color("#101522")
	var bob := sin(_t * 2.4) * 2.0
	var talking := _dialogue != null
	# ground shadow
	draw_set_transform(Vector2(0, -2), 0.0, Vector2(1.0, 0.25))
	draw_circle(Vector2.ZERO, 22.0, Color(0, 0, 0, 0.35))
	draw_set_transform(Vector2.ZERO)
	# legs
	draw_rect(Rect2(-12, -22, 8, 22), dark)
	draw_rect(Rect2(4, -22, 8, 22), dark)
	draw_rect(Rect2(-14, -4, 12, 4), trim)
	draw_rect(Rect2(2, -4, 12, 4), trim)
	# torso
	var top := -62.0 + bob
	draw_rect(Rect2(-18, top, 36, 42), body)
	draw_rect(Rect2(-18, top, 36, 6), trim)
	draw_rect(Rect2(-6, top + 16, 12, 12), dark)
	draw_circle(Vector2(0, top + 22), 3.5, trim)
	# arm (waves when you arrive)
	var wave := sin(_t * 14.0) * 0.6 if _wave > 0.0 else 0.0
	draw_set_transform(Vector2(18, top + 8), -1.0 - wave, Vector2.ONE)
	draw_rect(Rect2(0, -4, 22, 8), body)
	draw_rect(Rect2(20, -5, 6, 10), trim)
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(-26, top + 6, 8, 24), body)
	# head with visor
	var head := top - 30.0
	draw_rect(Rect2(-16, head, 32, 28), body.lightened(0.12))
	draw_rect(Rect2(-12, head + 8, 24, 11), dark)
	var blink := 0.2 if fmod(_t, 3.2) < 0.12 else 1.0
	draw_rect(Rect2(-8, head + 10, 5, 7 * blink), trim)
	draw_rect(Rect2(3, head + 10, 5, 7 * blink), trim)
	# antenna
	draw_rect(Rect2(-1.5, head - 12, 3, 12), dark)
	draw_circle(Vector2(0, head - 14), 4.0 + sin(_t * 5.0) * (1.4 if talking else 0.6), trim)
	# prompt
	if _near and not talking:
		var font := Palette.display_font()
		var text := "E  TALK"
		var size := 18
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var pos := Vector2(-w * 0.5, head - 40.0 - absf(sin(_t * 3.0)) * 4.0)
		draw_rect(Rect2(pos.x - 10, pos.y - 20, w + 20, 30), Color(Palette.NAVY, 0.92))
		draw_rect(Rect2(pos.x - 10, pos.y - 20, w + 20, 30), trim, false, 2.0)
		draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Palette.WHITE)
	elif not _near:
		var font2 := Palette.body_bold()
		var label := String(persona.get("name", ""))
		var lw := font2.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		draw_string(font2, Vector2(-lw * 0.5, head - 22.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(trim, 0.9))
