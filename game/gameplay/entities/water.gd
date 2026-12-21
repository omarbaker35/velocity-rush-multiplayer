class_name WaterZone
extends Entity
## Shallow water: halves gravity and slows the player while inside.

var size := Vector2(32, 32)

func _ready() -> void:
	add_rect(size, size / 2.0)
	z_index = 5

func touch(player: Player, first: bool) -> void:
	player.in_water = true
	if first and player.is_local and not player.replaying and absf(player.velocity.y) > 200.0:
		Audio.sfx(&"splash")
		if level:
			Fx.burst(level.fx_layer(), Vector2(player.global_position.x, global_position.y), Color("#8FE3FF"), 12, 200.0)

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.55, 0.85, 0.42))
	var pts := PackedVector2Array()
	var t := world_time()
	var x := 0.0
	while x <= size.x:
		pts.append(Vector2(x, sin(x * 0.08 + t * 3.0) * 2.0))
		x += 8.0
	draw_polyline(pts, Color(0.75, 0.95, 1.0, 0.85), 2.0)
