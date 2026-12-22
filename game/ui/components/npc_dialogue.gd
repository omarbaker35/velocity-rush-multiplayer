class_name NpcDialogue
extends CanvasLayer
## Chat window for a talking NPC: streamed reply, text input, a badge that says whether the answer
## comes from the local NobodyWho model or from the scripted fallback. Esc (or walking away) closes it.
## While open it blocks gameplay input so typing letters does not move the racer.

signal closed

const DEMO_QUESTIONS := [
	"Hi! Who are you?",
	"How do I do a Charge Roll?",
	"What is the difference between Bolt and Umbra?",
	"How do I race a friend on LAN?",
]

var brain: NpcBrain
var persona: Dictionary
var auto_demo := false

var _log: RichTextLabel
var _field: LineEdit
var _send: Button
var _badge: Label
var _lines: Array[Dictionary] = [] # {who, text}
var _streaming := ""
var _closing := false

func _ready() -> void:
	layer = 30
	InputFrame.blocked = true
	var accent: Color = Palette.CYAN if StringName(persona.get("theme", &"shores")) == &"abyss" else Palette.GOLD
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)
	var spacer_col := VBoxContainer.new()
	spacer_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.add_child(spacer_col)
	spacer_col.add_child(UiKit.spacer(false))
	var panel := UiKit.panel(accent, 0.94)
	panel.custom_minimum_size = Vector2(760, 250)
	spacer_col.add_child(panel)
	var bottom := Control.new()
	bottom.custom_minimum_size = Vector2(0, 28)
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer_col.add_child(bottom)

	var col := UiKit.vbox(8)
	panel.add_child(col)
	var head := UiKit.hbox(12)
	col.add_child(head)
	head.add_child(UiKit.label(str(persona.get("name", "NPC")).to_upper(), 26, accent, true))
	head.add_child(UiKit.label(str(persona.get("title", "")), 16, Palette.TEXT_DIM))
	head.add_child(UiKit.spacer())
	_badge = UiKit.label("Loading local AI model…", 14, Palette.WARNING)
	head.add_child(_badge)

	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.fit_content = false
	_log.custom_minimum_size = Vector2(0, 120)
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.add_theme_font_size_override("normal_font_size", 18)
	_log.add_theme_font_size_override("bold_font_size", 18)
	col.add_child(_log)

	var row := UiKit.hbox(8)
	col.add_child(row)
	_field = LineEdit.new()
	_field.placeholder_text = "Ask %s something…  (Enter to send, Esc to close)" % str(persona.get("name", "the NPC"))
	_field.max_length = NpcBrain.MAX_INPUT_CHARS
	_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_field.text_submitted.connect(_on_submit)
	row.add_child(_field)
	_send = UiKit.small_button("SEND")
	_send.pressed.connect(func() -> void: _on_submit(_field.text))
	row.add_child(_send)

	_add_line("npc", str(persona.get("greeting", "Hello!")))
	brain.status_changed.connect(_on_status)
	brain.token.connect(_on_token)
	brain.reply_done.connect(_on_reply_done)
	_on_status(brain.status_text())
	_field.grab_focus()
	UiKit.tween_in(panel, 0.0, Vector2(0, 30))
	_open_brain()
	if auto_demo:
		_run_demo()

func _open_brain() -> void:
	brain.open() # not awaited on purpose: the load must survive this window being closed

func _on_status(text: String) -> void:
	if _badge == null:
		return
	_badge.text = text
	_badge.add_theme_color_override("font_color", Palette.SUCCESS if brain.mode == NpcBrain.Mode.LOCAL_LLM else Palette.WARNING)

func _on_submit(text: String) -> void:
	var line := text.strip_edges()
	if line.is_empty() or brain.busy:
		return
	_field.clear()
	_add_line("you", line)
	_streaming = ""
	_set_busy(true)
	brain.ask(line)

func _on_token(piece: String) -> void:
	_streaming += piece
	_render()

func _on_reply_done(full: String) -> void:
	if _closing:
		return
	_streaming = ""
	_add_line("npc", full if not full.is_empty() else "…(no answer)")
	_set_busy(false)

func _set_busy(b: bool) -> void:
	_send.disabled = b
	_field.editable = not b
	if not b:
		_field.grab_focus()

func _add_line(who: String, text: String) -> void:
	_lines.append({"who": who, "text": text})
	_render()

func _render() -> void:
	if _log == null:
		return
	var npc_name := str(persona.get("name", "NPC"))
	var out := ""
	for l in _lines:
		out += _fmt(l["who"], l["text"], npc_name)
	if not _streaming.is_empty():
		out += _fmt("npc", _streaming + "▌", npc_name)
	_log.text = out

func _fmt(who: String, text: String, npc_name: String) -> String:
	var safe := text.replace("[", "[lb]")
	if who == "you":
		return "[color=#00D9FF][b]You:[/b][/color] %s\n" % safe
	return "[color=#FFD700][b]%s:[/b][/color] %s\n" % [npc_name, safe]

func _input(event: InputEvent) -> void:
	_handle_close(event)

func _handle_close(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()

func close() -> void:
	if _closing:
		return
	_closing = true
	InputFrame.blocked = false
	if brain != null:
		brain.stop()
	closed.emit()
	queue_free()

func _exit_tree() -> void:
	InputFrame.blocked = false

## Scripted conversation for demo recordings (`--npc-demo`): asks a fixed list of questions.
func _run_demo() -> void:
	var tree := get_tree()
	await tree.create_timer(1.2).timeout
	for q in DEMO_QUESTIONS:
		if _closing:
			return
		while brain.busy or brain.mode == NpcBrain.Mode.UNOPENED:
			await tree.process_frame
		for i in q.length():
			if _closing:
				return
			_field.text = q.substr(0, i + 1)
			_field.caret_column = i + 1
			await tree.create_timer(0.04).timeout
		await tree.create_timer(0.4).timeout
		_on_submit(_field.text)
		await tree.create_timer(0.3).timeout
		while brain.busy:
			await tree.process_frame
		await tree.create_timer(2.5).timeout
	await tree.create_timer(1.5).timeout
	close() # demo finished: hand control back so the race continues
