class_name Goal
extends Entity
## Finish line. Only the authoritative simulation can finish a player.

func _ready() -> void:
	add_rect(Vector2(40, 600), Vector2(0, -300))

func touch(player: Player, _first: bool) -> void:
	if player.has_finished or player.dead or player.replaying or not player.authority:
		return
	if level:
		level.on_player_reached_goal(player)

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(-4, -160, 8, 160), Color("#E8ECF4"))
	var sq := 10.0
	for row in 5:
		for col in 6:
			var c := Color.WHITE if (row + col) % 2 == 0 else Color("#101522")
			draw_rect(Rect2(4 + col * sq, -160 + row * sq + sin(world_time() * 3.0 + col * 0.6) * 2.0, sq, sq), c)
	var ring_r := 26.0 + sin(world_time() * 2.0) * 2.0
	draw_arc(Vector2(0, -190), ring_r, 0, TAU, 40, Color("#FFD700"), 6.0, true)
	draw_arc(Vector2(0, -190), ring_r - 3, PI * 1.1, PI * 1.6, 12, Color("#FFF6B0"), 2.0, true)
