class_name Fx
extends RefCounted
## One-shot visual effects. All effects are skipped on headless servers.

static func enabled() -> bool:
	return DisplayServer.get_name() != "headless"

static func burst(parent: Node, pos: Vector2, color: Color, amount: int = 14, speed: float = 220.0, lifetime: float = 0.5, scale: float = 0.35) -> void:
	if not enabled() or parent == null or not parent.is_inside_tree():
		return
	var p := CPUParticles2D.new()
	p.texture = RingArt.soft_dot()
	p.one_shot = true
	p.emitting = false
	p.amount = maxi(1, int(amount * (0.5 if Settings.reduced_motion else 1.0)))
	p.lifetime = lifetime
	p.explosiveness = 1.0
	p.spread = 180.0
	p.direction = Vector2.UP
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector2(0, 300)
	p.scale_amount_min = scale * 0.5
	p.scale_amount_max = scale
	p.color = color
	var ramp := Gradient.new()
	ramp.set_color(0, color)
	ramp.set_color(1, Color(color, 0.0))
	p.color_ramp = ramp
	p.position = pos
	p.z_index = 20
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = mat
	parent.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)

static func ring_pop(parent: Node, pos: Vector2) -> void:
	burst(parent, pos, Color("#FFE45C"), 10, 180.0, 0.35, 0.3)

static func shockwave(parent: Node, pos: Vector2, color: Color, radius: float = 60.0) -> void:
	if not enabled() or parent == null:
		return
	var s := ShockRing.new()
	s.color = color
	s.max_radius = radius
	s.position = pos
	s.z_index = 19
	parent.add_child(s)

class ShockRing extends Node2D:
	var color := Color.WHITE
	var max_radius := 60.0
	var t := 0.0
	func _process(delta: float) -> void:
		t += delta * 3.0
		if t >= 1.0:
			queue_free()
		queue_redraw()
	func _draw() -> void:
		var r := max_radius * ease(t, 0.4)
		draw_arc(Vector2.ZERO, r, 0, TAU, 40, Color(color, 1.0 - t), 4.0 * (1.0 - t) + 1.0, true)
