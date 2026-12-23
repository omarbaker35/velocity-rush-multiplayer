extends TestCase
## UI checks: theme, every screen instantiates without errors, and no screen contains a dead button
## (a button whose `pressed`/`toggled` signals have no handler beyond the built-in click sound).

const MENU_SCREENS := {
	&"main_menu": {},
	&"character_select": {},
	&"level_select": {},
	&"settings": {},
	&"profile": {},
	&"lobby": {},
	&"ai_chat": {},
	&"results": {},
}

var _saved_session := {}

func before_each() -> void:
	# Screens must work signed-out and offline; never touch the developer's real session here.
	_saved_session = {"refresh": Api.refresh_token, "access": Api.access_token, "user": Api.user}
	Api.refresh_token = ""
	Api.access_token = ""
	Api.user = {}

func after_each() -> void:
	Api.refresh_token = _saved_session.refresh
	Api.access_token = _saved_session.access
	Api.user = _saved_session.user

func test_theme_builds() -> void:
	var t := UiTheme.get_theme()
	check(t.has_stylebox("normal", "Button"), "button style")
	check(t.has_icon("grabber", "HSlider"), "ring grabber icon")

func test_every_screen_builds_without_dead_buttons() -> void:
	var baseline := await _baselines()
	for id in MENU_SCREENS:
		var params: Dictionary = MENU_SCREENS[id]
		if id == &"results":
			GameState.last_results = {"mode": "solo", "levelId": "shores_1", "players": [
				{"name": "You", "characterId": "bolt", "placement": 1, "timeMs": 31000, "rings": 40, "score": 9000, "finished": true, "isLocal": true}],
				"local": {"name": "You", "characterId": "bolt", "placement": 1, "timeMs": 31000, "rings": 40, "score": 9000, "finished": true, "isLocal": true},
				"grade": "A", "newBest": true, "unlocked": []}
		var screen := await _mount(Router.SCREENS[id], params)
		check(screen != null, "%s instantiates" % id)
		if screen == null:
			continue
		var buttons := _buttons(screen)
		check(buttons.size() > 0, "%s has buttons" % id)
		for b in buttons:
			check(_handlers(b) > _baseline_for(b, baseline), "%s: button '%s' (%s) has no action" % [id, _label(b), b.get_path()])
		screen.queue_free()
		await get_tree().process_frame

func test_main_menu_has_all_eight_entries() -> void:
	var screen := await _mount(Router.SCREENS[&"main_menu"], {})
	var labels: Array = _buttons(screen).map(func(b: BaseButton) -> String: return _label(b))
	for want in ["PLAY", "MULTIPLAYER", "CHARACTER SELECT", "LEVEL SELECT", "AI ASSISTANT", "PROFILE", "SETTINGS", "EXIT"]:
		check(labels.has(want), "main menu entry %s present (got %s)" % [want, labels])
	screen.queue_free()

func test_game_screen_pause_menu_buttons_live() -> void:
	var baseline := await _baselines()
	var screen := await _mount(Router.SCREENS[&"game"], {"mode": "solo", "level": &"shores_1"})
	for i in 5:
		await get_tree().process_frame
	var buttons := _buttons(screen)
	check(buttons.size() >= 3, "pause menu buttons exist")
	for b in buttons:
		check(_handlers(b) > _baseline_for(b, baseline), "game: button '%s' has no action" % _label(b))
	screen.queue_free()
	get_tree().paused = false
	await get_tree().process_frame

func test_chat_formatting_escapes_bbcode() -> void:
	var script: GDScript = load(Router.SCREENS[&"ai_chat"])
	var out: String = script._format("[url=x]hi[/url] **bold**\n- item")
	check(not out.contains("[url"), "model output cannot inject BBCode: %s" % out)
	check(out.contains("[b]bold[/b]"), "bold applied")
	check(out.contains("●"), "bullet applied")

func test_ai_context_is_whitelisted() -> void:
	var ctx := AiClient.game_context()
	for k in ctx:
		check(k in ["character", "level", "playerLevel", "unlocked", "best", "races", "language"], "unexpected context key %s" % k)
	check(not JSON.stringify(ctx).contains(Api.refresh_token) or Api.refresh_token.is_empty(), "no tokens in context")

func test_orbit_demo_answers_without_account() -> void:
	var coach: GDScript = load("res://ai/orbit_demo.gd")
	var charge: String = coach.reply("How do I pull off a Charge Roll?", "coach", {"character": "bolt"})
	check(charge.contains("Charge Roll"), "charge roll answer names the move: %s" % charge)
	check(charge.contains("Bolt"), "charge roll answer names Bolt")
	var arabic: String = coach.reply("كيف أسوي Charge Roll؟", "coach", {})
	check(arabic.contains("Charge Roll") or arabic.contains("الشحن") or arabic.contains("Bolt"), "Arabic demo answer: %s" % arabic)
	var client := AiClient.new()
	add_child(client)
	var got := {"text": ""}
	client.finished.connect(func(full: String, _meta: Dictionary) -> void: got.text = full)
	client.failed.connect(func(msg: String) -> void: got.text = "FAIL:" + msg)
	client.send([{"role": "user", "content": "Bolt or Umbra — who suits my style?"}], "coach")
	for i in 30:
		if not str(got.text).is_empty():
			break
		await get_tree().create_timer(0.05).timeout
	check(str(got.text).contains("Bolt") and str(got.text).contains("Umbra"), "offline ORBIT answered without login: %s" % got.text)
	client.queue_free()

# ------------------------------------------------------------------ helpers

func _mount(path: String, params: Dictionary) -> Node:
	var id: StringName = Router.SCREENS.find_key(path)
	if id == null:
		return null
	var node: Node = Router.make_screen(id) # scene-backed screens load from res://ui/scenes
	if node.has_method("setup"):
		node.setup(params)
	add_child(node)
	for i in 3:
		await get_tree().process_frame
	return node

## Handler counts that a bare, unwired button already has (its click-sound / animation hooks).
func _baselines() -> Dictionary:
	var small := UiKit.small_button("x")
	var ring := RingButton.make("x")
	add_child(small)
	add_child(ring)
	await get_tree().process_frame
	var out := {"small": _handlers(small), "ring": _handlers(ring), "plain": 0}
	small.queue_free()
	ring.queue_free()
	return out

func _baseline_for(b: BaseButton, baseline: Dictionary) -> int:
	if b is RingButton:
		return baseline.ring
	if b.has_meta(&"kit_small"):
		return baseline.small
	return baseline.plain

static func _handlers(b: BaseButton) -> int:
	var n := b.get_signal_connection_list(&"pressed").size() + b.get_signal_connection_list(&"toggled").size()
	if b is OptionButton:
		n += b.get_signal_connection_list(&"item_selected").size()
	return n

## Interactive buttons only; OptionButtons/CheckButtons that are read by a sibling's handler are
## exempt (their value is consumed when e.g. CREATE ROOM is pressed).
func _buttons(root: Node) -> Array:
	var out: Array = []
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is BaseButton and not (n is OptionButton) and not (n is CheckButton) and not (n is CheckBox) and not n.has_meta("passive"):
			out.append(n)
		stack.append_array(n.get_children())
	return out

static func _label(b: BaseButton) -> String:
	if b is Button:
		return (b as Button).text
	return b.name

func test_number_formatting() -> void:
	eq(UiKit.num(1000.0), "1,000")
	eq(UiKit.num(1234567), "1,234,567")
	eq(UiKit.num(-16.0), "-16")
	eq(UiKit.num(0.0), "0")
	eq(UiKit.num(2.5), "2.5")
	eq(UiKit.num("2026-12-16"), "2026-12-16")

func test_main_menu_labels_have_translations() -> void:
	for key in ["PLAY", "MULTIPLAYER", "CHARACTER SELECT", "LEVEL SELECT", "AI ASSISTANT", "PROFILE", "SETTINGS", "EXIT"]:
		check(I18n.STRINGS.has(key), "missing es/fr translation for main menu entry %s" % key)

func test_credits_include_engine_and_font_licenses() -> void:
	var t: String = load("res://ui/screens/settings_screen.gd").credits_text()
	check(t.contains("Godot Engine contributors"), "Godot MIT license present")
	check(t.contains("SIL OPEN FONT LICENSE"), "OFL font license present")
	check(t.contains("ENet"), "third-party engine notices present")
