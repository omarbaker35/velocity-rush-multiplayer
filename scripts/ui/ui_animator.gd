## UIAnimator - small reusable Tween helpers for arcade-style UI motion.
## All functions are static: UIAnimator.pop(my_label)
##
## Note: Containers control the position/size of their children, so for nodes
## inside a Container we animate `modulate` and `scale` (not position).
class_name UIAnimator
extends RefCounted


## Fade a node in from transparent.
static func fade_in(node: CanvasItem, duration: float = 0.25, delay: float = 0.0) -> Tween:
	node.modulate.a = 0.0
	node.show()
	var tween := node.create_tween()
	tween.tween_property(node, "modulate:a", 1.0, duration).set_delay(delay)
	return tween


## Fade a node out, then hide it.
static func fade_out(node: CanvasItem, duration: float = 0.2) -> Tween:
	var tween := node.create_tween()
	tween.tween_property(node, "modulate:a", 0.0, duration)
	tween.tween_callback(node.hide)
	return tween


## Slide + fade in a Control that is NOT inside a container (anchored panels).
static func slide_in(control: Control, from_offset: Vector2 = Vector2(0, 60), duration: float = 0.45, delay: float = 0.0) -> Tween:
	var target := control.position
	control.position = target + from_offset
	control.modulate.a = 0.0
	var tween := control.create_tween().set_parallel(true)
	tween.tween_property(control, "position", target, duration).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(control, "modulate:a", 1.0, duration * 0.6).set_delay(delay)
	return tween


## Children appear one after another (scale + fade). Safe inside containers.
static func stagger_in(nodes: Array, step: float = 0.06, start_delay: float = 0.1) -> void:
	var delay := start_delay
	for node in nodes:
		if node is Control and node.visible:
			var control := node as Control
			control.pivot_offset = control.size / 2.0
			control.modulate.a = 0.0
			control.scale = Vector2(0.85, 0.85)
			var tween := control.create_tween().set_parallel(true)
			tween.tween_property(control, "modulate:a", 1.0, 0.25).set_delay(delay)
			tween.tween_property(control, "scale", Vector2.ONE, 0.35).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			delay += step


## Quick "punch" scale - good for counters (rings, position) changing.
static func pop(control: Control, strength: float = 1.25, duration: float = 0.25) -> Tween:
	control.pivot_offset = control.size / 2.0
	var tween := control.create_tween()
	tween.tween_property(control, "scale", Vector2(strength, strength), duration * 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(control, "scale", Vector2.ONE, duration * 0.65).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return tween


## Horizontal shake - used for errors (wrong IP, failed connection...).
static func shake(control: Control, intensity: float = 10.0, duration: float = 0.35) -> Tween:
	var start_x := control.position.x
	var tween := control.create_tween()
	var steps := 6
	for i in steps:
		var direction := 1.0 if i % 2 == 0 else -1.0
		var amount := intensity * (1.0 - float(i) / steps)
		tween.tween_property(control, "position:x", start_x + amount * direction, duration / steps)
	tween.tween_property(control, "position:x", start_x, duration / steps)
	return tween


## Endless gentle pulse (for "waiting..." labels or important buttons). Kill the returned tween to stop it.
static func pulse_loop(control: Control, min_alpha: float = 0.45, period: float = 1.0) -> Tween:
	var tween := control.create_tween().set_loops()
	tween.tween_property(control, "modulate:a", min_alpha, period / 2.0).set_trans(Tween.TRANS_SINE)
	tween.tween_property(control, "modulate:a", 1.0, period / 2.0).set_trans(Tween.TRANS_SINE)
	return tween


## Flash a CanvasItem with a colour (e.g. red when losing a life).
static func flash(node: CanvasItem, color: Color = Color(1.6, 0.6, 0.6), duration: float = 0.35) -> Tween:
	var tween := node.create_tween()
	tween.tween_property(node, "modulate", color, duration * 0.3)
	tween.tween_property(node, "modulate", Color.WHITE, duration * 0.7)
	return tween
