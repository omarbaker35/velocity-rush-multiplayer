class_name Spikes
extends Entity
## Static hazard. Damages on contact unless the player is invulnerable.

func _ready() -> void:
	add_rect(Vector2(28, 14), Vector2(0, -7))

func touch(player: Player, _first: bool) -> void:
	if not player.dead:
		player.take_hit(global_position)

func _draw() -> void:
	var base := theme_color("metal", Color("#C8CED8"))
	for i in 4:
		var x := -16.0 + i * 8.0
		draw_colored_polygon(PackedVector2Array([Vector2(x, 0), Vector2(x + 4, -16), Vector2(x + 8, 0)]), base)
		draw_line(Vector2(x + 4, -16), Vector2(x + 8, 0), base.darkened(0.4), 1.0)
