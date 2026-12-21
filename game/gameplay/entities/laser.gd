class_name Laser
extends Entity
## Timed vertical laser gate. Cycle is driven by world time so every machine agrees on its phase.

var height := 96.0
var period := 2.4
var on_fraction := 0.5
var phase := 0.0

func _ready() -> void:
	add_rect(Vector2(10, height), Vector2(0, -height / 2.0))

func is_active() -> bool:
	return fmod(world_time() + phase, period) < period * on_fraction

func touch(player: Player, _first: bool) -> void:
	if is_active() and not player.dead:
		player.take_hit(global_position + Vector2(0, -height / 2.0))

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	var red := Color("#E52535")
	draw_rect(Rect2(-8, -height - 8, 16, 8), Color("#2A2F3E"))
	draw_rect(Rect2(-8, 0, 16, 6), Color("#2A2F3E"))
	var t := fmod(world_time() + phase, period)
	if is_active():
		var flicker := 0.8 + 0.2 * sin(world_time() * 40.0)
		draw_rect(Rect2(-5, -height, 10, height), Color(red, 0.35 * flicker))
		draw_rect(Rect2(-2, -height, 4, height), Color(1, 0.7, 0.7, flicker))
	elif t > period - 0.4:
		draw_rect(Rect2(-1, -height, 2, height), Color(red, 0.5))
