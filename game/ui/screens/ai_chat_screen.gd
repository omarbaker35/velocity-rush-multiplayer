extends ScreenBase
## ORBIT AI assistant chat. Streams replies from the backend proxy (see AiClient), keeps a local
## history in user://orbit_history.json, offers suggestion chips and a tone toggle.

const HISTORY_PATH := "user://orbit_history.json"
const MAX_STORED := 60
const TONES := [["coach", "COACH", "Tactical, to the point."], ["hype", "HYPE", "Maximum energy."], ["chill", "CHILL", "Relaxed and friendly."]]
const SUGGESTIONS := [
	"How do I pull off a Charge Roll?",
	"Bolt or Umbra — who suits my style?",
	"How is my race score calculated?",
	"Tips for Neon Abyss Act 1?",
	"Where are the secrets in Solar Shores?",
]

var ai: AiClient
var history: Array = []   # {role, content}
var _scroll: ScrollContainer
var _list: VBoxContainer
var _input: LineEdit
var _send: RingButton
var _status: Label
var _typing: TypingDots
var _live_label: RichTextLabel
var _tone_buttons: Dictionary = {}
var _avatar: OrbitAvatar

func _ready() -> void:
	Audio.play_music(&"menu")
	ai = AiClient.new()
	add_child(ai)
	ai.started.connect(_on_started)
	ai.delta.connect(_on_delta)
	ai.finished.connect(_on_finished)
	ai.failed.connect(_on_failed)

	var root := UiKit.vbox(12)
	content.add_child(root)
	var top := UiKit.hbox(16)
	_avatar = OrbitAvatar.new()
	_avatar.custom_minimum_size = Vector2(76, 76)
	top.add_child(_avatar)
	var tcol := UiKit.vbox(0)
	var title := Label.new()
	title.text = "ORBIT AI"
	title.label_settings = Palette.label(44, Palette.CYAN, true, 8)
	tcol.add_child(title)
	_status = UiKit.label("Your racing companion. Ask about moves, levels and strategy.", 17, Palette.TEXT_DIM)
	tcol.add_child(_status)
	top.add_child(tcol)
	top.add_child(UiKit.spacer())
	for t in TONES:
		var b := UiKit.small_button(t[1])
		b.toggle_mode = true
		b.tooltip_text = t[2]
		b.custom_minimum_size.x = 100
		b.pressed.connect(_set_tone.bind(StringName(t[0])))
		top.add_child(b)
		_tone_buttons[StringName(t[0])] = b
	var clear := UiKit.small_button("CLEAR")
	clear.tooltip_text = "Clear the conversation history"
	clear.pressed.connect(_clear_history)
	top.add_child(clear)
	top.add_child(back_button())
	root.add_child(top)

	var panel := UiKit.panel(Palette.CYAN)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(panel)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(_scroll)
	_list = UiKit.vbox(10)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)

	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 8)
	chips.add_theme_constant_override("v_separation", 6)
	for s in SUGGESTIONS:
		var c := UiKit.small_button(s)
		c.add_theme_font_size_override("font_size", 15)
		c.custom_minimum_size = Vector2(0, 36)
		c.pressed.connect(func() -> void: _submit(s))
		chips.add_child(c)
	root.add_child(chips)

	var row := UiKit.hbox(10)
	_input = LineEdit.new()
	_input.placeholder_text = "Ask ORBIT anything about Velocity Rush…"
	_input.max_length = AiClient.MAX_MESSAGE_CHARS
	_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_input.custom_minimum_size.y = 52
	_input.text_submitted.connect(func(t: String) -> void: _submit(t))
	row.add_child(_input)
	_send = RingButton.make("SEND", Palette.CYAN, 170.0, 52.0)
	_send.pressed.connect(func() -> void: _submit(_input.text))
	row.add_child(_send)
	root.add_child(row)

	_set_tone(GameState.ai_personality, false)
	_load_history()
	if history.is_empty():
		_add_bubble("assistant", "Hey racer! I'm **ORBIT**. I know every spring, secret and shortcut in Velocity Rush. What do you want to master today?", false)
	else:
		for m in history:
			_add_bubble(m.role, m.content, false)
	_status.text = "Demo coach ready. No account or email needed."
	_scroll_to_end()
	focus_first(_input)

func on_back() -> void:
	ai.cancel()
	super.on_back()

func _set_tone(tone: StringName, sound := true) -> void:
	if not _tone_buttons.has(tone):
		tone = &"coach"
	GameState.ai_personality = tone
	GameState.save_progress()
	for k in _tone_buttons:
		(_tone_buttons[k] as Button).set_pressed_no_signal(k == tone)
	if sound:
		Audio.sfx(&"ui_select")

# ------------------------------------------------------------------ conversation

func _submit(text: String) -> void:
	text = text.strip_edges()
	if text.is_empty() or ai.busy():
		return
	_input.text = ""
	history.append({"role": "user", "content": text.left(AiClient.MAX_MESSAGE_CHARS)})
	_add_bubble("user", text, true)
	await ai.send(history, String(GameState.ai_personality))

func _on_started() -> void:
	_send.disabled = true
	_avatar.thinking = true
	_status.text = "ORBIT is thinking…"
	_typing = TypingDots.new()
	_list.add_child(_wrap_row(_typing, false))
	_scroll_to_end()

func _on_delta(t: String) -> void:
	if _live_label == null:
		_remove_typing()
		_live_label = _add_bubble("assistant", "", true)
	_live_label.set_meta("raw", str(_live_label.get_meta("raw", "")) + t)
	_live_label.text = _format(str(_live_label.get_meta("raw")))
	_fit_width(_live_label)
	_scroll_to_end()

func _on_finished(full: String, meta: Dictionary) -> void:
	_remove_typing()
	if _live_label == null:
		_live_label = _add_bubble("assistant", full, true)
	history.append({"role": "assistant", "content": full})
	_save_history()
	_live_label = null
	_send.disabled = false
	_avatar.thinking = false
	var note := "Answer from cache · " if meta.get("cached", false) else ""
	if meta.get("demo", false):
		note = "Demo coach · "
	if meta.has("remaining"):
		note += "%d messages left today" % int(meta["remaining"])
	_status.text = (note + "Ask another question!") if note != "" else "Ask another question!"
	if meta.get("truncated", false):
		_status.text = "The reply was cut short."
	Audio.sfx(&"ui_move", 0.0, -4.0)

func _on_failed(msg: String) -> void:
	_remove_typing()
	if _live_label and is_instance_valid(_live_label):
		# A reply that failed mid-stream is incomplete; don't leave it looking like a real answer.
		var row := _live_label.get_parent().get_parent().get_parent()
		if row:
			row.queue_free()
	_live_label = null
	# Drop the unanswered question so a retry doesn't send it twice.
	if not history.is_empty() and history[-1].role == "user":
		history.pop_back()
	_add_bubble("system", msg, true)
	_send.disabled = false
	_avatar.thinking = false
	_status.text = "Something went wrong — you can try again."
	Audio.sfx(&"ui_denied")

func _remove_typing() -> void:
	if _typing and is_instance_valid(_typing):
		_typing.get_parent().queue_free()
	_typing = null

# ------------------------------------------------------------------ bubbles

func _add_bubble(role: String, text: String, animate: bool) -> RichTextLabel:
	var accent := Palette.CYAN if role == "assistant" else (Palette.GOLD if role == "user" else Palette.RED)
	var bubble := PanelContainer.new()
	var sb := UiTheme.box(Palette.NAVY_LIGHT if role != "user" else Color(Palette.GOLD_DARK, 0.35), Color(accent, 0.6), 2, 16)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	bubble.add_theme_stylebox_override("panel", sb)
	var rtl := RichTextLabel.new()
	rtl.bbcode_enabled = true
	rtl.fit_content = true
	rtl.scroll_active = false
	rtl.selection_enabled = true
	rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rtl.add_theme_font_override("normal_font", Palette.body_font())
	rtl.add_theme_font_override("bold_font", Palette.body_bold())
	rtl.add_theme_font_size_override("normal_font_size", 19)
	rtl.add_theme_font_size_override("bold_font_size", 19)
	rtl.add_theme_color_override("default_color", Palette.WHITE if role != "system" else Palette.RED.lightened(0.4))
	rtl.set_meta("raw", text)
	rtl.text = _format(text)
	_fit_width(rtl)
	bubble.add_child(rtl)
	var row := _wrap_row(bubble, role == "user")
	_list.add_child(row)
	if animate:
		UiKit.tween_in(row, 0.0, Vector2(0, 12))
	_scroll_to_end()
	return rtl

func _wrap_row(node: Control, right: bool) -> HBoxContainer:
	var row := UiKit.hbox(10)
	if right:
		row.add_child(UiKit.spacer())
	else:
		var dot := RingEmblem.new()
		dot.custom_minimum_size = Vector2(30, 30)
		dot.rim_color = Palette.CYAN
		dot.spin_speed = 0.4
		row.add_child(dot)
	node.size_flags_horizontal = Control.SIZE_SHRINK_END if right else Control.SIZE_SHRINK_BEGIN
	node.custom_minimum_size.x = 0
	# Long messages wrap at ~70% of the chat width.
	var holder := MarginContainer.new()
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.add_child(node)
	row.add_child(holder)
	if not right:
		row.add_child(UiKit.spacer())
		row.get_child(row.get_child_count() - 1).size_flags_stretch_ratio = 0.01
	return row

## Bubbles hug short messages and wrap long ones at ~68% of the chat width.
func _fit_width(rtl: RichTextLabel) -> void:
	var font := Palette.body_bold()
	var widest := 0.0
	for line in str(rtl.get_meta("raw", "")).split("\n"):
		widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x)
	var max_w := maxf(320.0, (_scroll.size.x if _scroll.size.x > 0.0 else 1100.0) * 0.68)
	rtl.custom_minimum_size.x = clampf(widest + 12.0, 40.0, max_w)

## Minimal, safe markdown → BBCode: escapes BBCode in model output, then applies **bold** and bullets.
static func _format(text: String) -> String:
	var t := text.replace("[", "[lb]")
	var bold := RegEx.create_from_string("\\*\\*(.+?)\\*\\*")
	t = bold.sub(t, "[b]$1[/b]", true)
	var lines := t.split("\n")
	for i in lines.size():
		var l := lines[i]
		if l.begins_with("- ") or l.begins_with("* "):
			lines[i] = "  [color=#FFD700]●[/color] " + l.substr(2)
	return "\n".join(lines)

func _scroll_to_end() -> void:
	await get_tree().process_frame
	if is_instance_valid(_scroll):
		_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)

# ------------------------------------------------------------------ persistence

func _load_history() -> void:
	var f := FileAccess.open(HISTORY_PATH, FileAccess.READ)
	if f == null:
		return
	var data: Variant = JsonUtil.parse(f.get_as_text())
	if data is Array:
		for m in data:
			if m is Dictionary and str(m.get("role", "")) in ["user", "assistant"]:
				history.append({"role": str(m.role), "content": str(m.get("content", ""))})

func _save_history() -> void:
	while history.size() > MAX_STORED:
		history.pop_front()
	var f := FileAccess.open(HISTORY_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(history))

func _clear_history() -> void:
	ai.cancel()
	history.clear()
	_save_history()
	for c in _list.get_children():
		c.queue_free()
	_live_label = null
	_typing = null
	_send.disabled = false
	_avatar.thinking = false
	_add_bubble("assistant", "Fresh start! What should we work on?", true)


## Animated ORBIT avatar: a cyan ring with an orbiting spark and a pulsing core.
class OrbitAvatar extends Control:
	var thinking := false
	var _t := 0.0
	func _process(delta: float) -> void:
		_t += delta * (2.4 if thinking else 1.0) * Settings.motion_scale()
		queue_redraw()
	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 4.0
		draw_circle(c, r + 3.0, Color(Palette.CYAN, 0.12 + (0.1 * sin(_t * 3.0) if thinking else 0.0)))
		draw_arc(c, r, 0, TAU, 64, Palette.CYAN, 5.0, true)
		draw_arc(c, r - 6.0, _t, _t + PI * 0.9, 32, Color(Palette.GOLD, 0.9), 3.0, true)
		var core := 0.32 + 0.05 * sin(_t * 4.0)
		draw_circle(c, r * core, Palette.NAVY_LIFT)
		draw_circle(c, r * core * 0.55, Palette.CYAN.lightened(0.3))
		var spark := c + Vector2(cos(_t * 1.6), sin(_t * 1.6)) * (r - 1.0)
		draw_circle(spark, 5.0, Palette.WHITE)


## Three bouncing dots shown while waiting for the first token.
class TypingDots extends Control:
	var _t := 0.0
	func _init() -> void:
		custom_minimum_size = Vector2(84, 40)
	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()
	func _draw() -> void:
		draw_style_box(UiTheme.box(Palette.NAVY_LIGHT, Color(Palette.CYAN, 0.6), 2, 16), Rect2(Vector2.ZERO, size))
		for i in 3:
			var y := size.y * 0.5 - maxf(0.0, sin(_t * 7.0 - i * 0.9)) * 6.0 * Settings.motion_scale()
			draw_circle(Vector2(24 + i * 18, y), 5.0, Palette.CYAN.lerp(Palette.WHITE, 0.3 * i))
