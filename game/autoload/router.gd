extends Node
## Screen navigation with an animated golden-ring iris transition, toasts and an optional FPS overlay.
## Screens are script classes (Control or Node) that may implement `setup(params: Dictionary)`.

const SCREENS := {
	&"boot": "res://ui/screens/boot_screen.gd",
	&"main_menu": "res://ui/screens/main_menu.gd",
	&"character_select": "res://ui/screens/character_select.gd",
	&"level_select": "res://ui/screens/level_select.gd",
	&"game": "res://ui/screens/game_screen.gd",
	&"results": "res://ui/screens/results_screen.gd",
	&"settings": "res://ui/screens/settings_screen.gd",
	&"profile": "res://ui/screens/profile_screen.gd",
	&"lobby": "res://ui/screens/lobby_screen.gd",
	&"ai_chat": "res://ui/screens/ai_chat_screen.gd",
}

var current: Node
var current_name: StringName = &""
var history: Array[StringName] = []
var _host: Node
var _overlay: IrisOverlay
var _toast_box: VBoxContainer
var _fps: Label
var _busy := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Merge the golden-ring theme into the engine default theme so it reaches every Control,
	# including those under plain Nodes / CanvasLayers (window themes don't propagate through those).
	ThemeDB.get_default_theme().merge_with(UiTheme.get_theme())
	get_tree().root.theme = UiTheme.get_theme()
	_host = Node.new()
	_host.name = "Screens"
	add_child(_host)
	var top := CanvasLayer.new()
	top.layer = 100
	add_child(top)
	_overlay = IrisOverlay.new()
	top.add_child(_overlay)
	_toast_box = VBoxContainer.new()
	_toast_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_toast_box.position = Vector2(-420, 20)
	_toast_box.custom_minimum_size = Vector2(400, 0)
	_toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_box.add_theme_constant_override("separation", 8)
	top.add_child(_toast_box)
	_fps = Label.new()
	_fps.position = Vector2(8, 4)
	_fps.label_settings = Palette.label(14, Palette.SUCCESS, false, 4, false)
	top.add_child(_fps)
	Events.toast.connect(toast)

func _process(_delta: float) -> void:
	_fps.visible = Settings.show_fps
	if _fps.visible:
		_fps.text = "%d FPS  %.1f ms" % [Engine.get_frames_per_second(), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0]

## Navigate to a screen. `push` keeps the current one in history for back().
func goto(screen: StringName, params: Dictionary = {}, push := true) -> void:
	if _busy:
		return
	if not SCREENS.has(screen):
		push_error("Router: unknown screen %s" % screen)
		return
	_busy = true
	if current != null:
		await _overlay.close()
		if push and current_name != &"":
			history.append(current_name)
		current.queue_free()
		current = null
	get_tree().paused = false
	var node: Node = make_screen(screen)
	node.name = String(screen).to_pascal_case()
	if node.has_method("setup"):
		node.setup(params)
	current = node
	current_name = screen
	_host.add_child(node)
	if history.size() > 16:
		history = history.slice(history.size() - 16)
	await _overlay.open()
	_busy = false

## Screens that have a scene file in res://ui/scenes/ are loaded from it (so they open in the Godot
## editor); the others are built by their script.
static func make_screen(screen: StringName) -> Node:
	var scene_path := "res://ui/scenes/%s.tscn" % screen
	if ResourceLoader.exists(scene_path):
		return (load(scene_path) as PackedScene).instantiate()
	return (load(SCREENS[screen]) as GDScript).new()

func back(fallback: StringName = &"main_menu") -> void:
	var target: StringName = history.pop_back() if not history.is_empty() else fallback
	while target == &"game" or target == &"results" or target == &"boot":
		target = history.pop_back() if not history.is_empty() else fallback
	goto(target, {}, false)

func toast(message: String, kind: StringName = &"info") -> void:
	var p := PanelContainer.new()
	var accent: Color = {&"info": Palette.CYAN, &"success": Palette.SUCCESS, &"error": Palette.RED, &"gold": Palette.GOLD}.get(kind, Palette.CYAN)
	p.add_theme_stylebox_override("panel", UiTheme.box(Color(Palette.NAVY, 0.96), accent, 2, 10, 10))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := UiKit.hbox(10)
	var e := RingEmblem.new()
	e.custom_minimum_size = Vector2(28, 28)
	e.rim_color = accent
	row.add_child(e)
	var l := UiKit.wrap_label(message, 17, Palette.WHITE)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	p.add_child(row)
	_toast_box.add_child(p)
	p.modulate.a = 0.0
	var tw := p.create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.2)
	tw.tween_interval(3.2)
	tw.tween_property(p, "modulate:a", 0.0, 0.4)
	tw.tween_callback(p.queue_free)


## Full-screen iris: navy fill with a circular window rimmed by a golden ring.
class IrisOverlay extends Control:
	var radius := 1.0 # 0 = closed, 1 = fully open
	var _t := 0.0

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mat := ShaderMaterial.new()
		var sh := Shader.new()
		sh.code = """
shader_type canvas_item;
uniform float radius = 1.0;
uniform vec2 aspect = vec2(1.777, 1.0);
void fragment() {
	vec2 p = (UV - 0.5) * aspect;
	float maxr = length(aspect * 0.5) + 0.05;
	float r = radius * maxr;
	float d = length(p);
	float inside = smoothstep(r - 0.004, r + 0.004, d);
	vec3 navy = vec3(0.063, 0.082, 0.133);
	float ring = smoothstep(0.03, 0.0, abs(d - r - 0.018)) * step(0.001, radius) * step(radius, 0.999);
	vec3 gold = mix(vec3(0.66, 0.42, 0.0), vec3(1.0, 0.85, 0.2), 0.5 + 0.5 * sin(atan(p.y, p.x) * 3.0 + TIME * 4.0));
	vec3 col = mix(navy, gold, ring);
	COLOR = vec4(col, max(inside, ring));
}
"""
		mat.shader = sh
		material = mat
		resized.connect(func() -> void: mat.set_shader_parameter("aspect", Vector2(size.x / maxf(size.y, 1.0), 1.0)))
		visible = false

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)

	func _set_r(v: float) -> void:
		radius = v
		(material as ShaderMaterial).set_shader_parameter("radius", v)

	func close() -> void:
		visible = true
		mouse_filter = Control.MOUSE_FILTER_STOP
		Audio.sfx(&"whoosh", 0.05, -3.0)
		var tw := create_tween()
		tw.tween_method(_set_r, 1.0, 0.0, 0.28 if not Settings.reduced_motion else 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		await tw.finished

	func open() -> void:
		var tw := create_tween()
		tw.tween_method(_set_r, 0.0, 1.0, 0.35 if not Settings.reduced_motion else 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		await tw.finished
		visible = false
		mouse_filter = Control.MOUSE_FILTER_IGNORE
