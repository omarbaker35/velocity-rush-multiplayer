class_name Enemy
extends Entity
## Badnik-style robot. Motion is a pure function of world time (no sync needed); only the destroyed
## flag travels over the network.

enum Kind { CRAWLER, FLYER }

var kind: Kind = Kind.CRAWLER
var origin := Vector2.ZERO
var range_px := 96.0
var period := 3.0
var destroyed := false

func _ready() -> void:
	origin = position
	add_rect(Vector2(30, 26), Vector2(0, -13))

func update(t: float) -> void:
	if destroyed:
		return
	match kind:
		Kind.CRAWLER:
			position.x = origin.x + _tri(t / period) * range_px
		Kind.FLYER:
			position = origin + Vector2(sin(t * TAU / period) * range_px, sin(t * TAU / period * 2.0) * 18.0)
	if is_inside_tree():
		PhysicsServer2D.area_set_transform(get_rid(), global_transform)
	queue_redraw()

static func _tri(x: float) -> float:
	var f := fmod(x, 1.0)
	return (f * 4.0 - 1.0) if f < 0.5 else (3.0 - f * 4.0)

func touch(player: Player, first: bool) -> void:
	if destroyed or player.dead or player.replaying:
		return
	var stomp := player.velocity.y > 50.0 and player.global_position.y < global_position.y - 6.0
	if player.is_attacking() or stomp:
		player.bounce_off_enemy()
		if player.authority:
			player.register_enemy_kill()
			if level:
				level.on_enemy_destroyed(self, player)
		destroy(player.is_local)
	else:
		player.take_hit(global_position)

func destroy(with_fx: bool) -> void:
	if destroyed:
		return
	destroyed = true
	visible = false
	set_deferred("monitorable", false)
	if with_fx and level:
		Fx.burst(level.fx_layer(), global_position + Vector2(0, -14), Color("#FF9A3C"), 18, 260.0)
		Fx.shockwave(level.fx_layer(), global_position + Vector2(0, -14), Color.WHITE, 40.0)
		Audio.sfx(&"enemy_pop")
		Events.camera_shake.emit(4.0, 0.15)

func restore() -> void:
	destroyed = false
	visible = true
	set_deferred("monitorable", true)

func _draw() -> void:
	var body := theme_color("enemy", Color("#E5502A"))
	var t := world_time()
	var face := 1.0
	if kind == Kind.CRAWLER:
		face = 1.0 if fmod(t / period, 1.0) < 0.5 else -1.0
		draw_rect(Rect2(-15, -22, 30, 16), body)
		draw_rect(Rect2(-15, -22, 30, 4), body.lightened(0.35))
		for i in 3:
			var wx := -10.0 + i * 10.0
			draw_circle(Vector2(wx, -4), 5.0, Color("#262B38"))
			draw_circle(Vector2(wx, -4), 2.0, Color("#8A93A6"))
		draw_circle(Vector2(8 * face, -16), 4.0, Color.WHITE)
		draw_circle(Vector2(9 * face, -16), 2.0, Color("#101522"))
	else:
		var flap := sin(t * 30.0) * 6.0
		draw_colored_polygon(PackedVector2Array([Vector2(-4, -16), Vector2(-20, -24 - flap), Vector2(-8, -10)]), Color("#C8CED8"))
		draw_colored_polygon(PackedVector2Array([Vector2(4, -16), Vector2(20, -24 - flap), Vector2(8, -10)]), Color("#C8CED8"))
		draw_circle(Vector2(0, -14), 11.0, body)
		draw_circle(Vector2(0, -16), 5.0, Color.WHITE)
		draw_circle(Vector2(0, -16), 2.5, Color("#101522"))
