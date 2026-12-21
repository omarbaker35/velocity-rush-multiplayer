class_name BoostPad
extends Entity
## Floor accelerator: sets ground speed to at least `speed` in `dir`.

var dir := 1
var speed := 1150.0

func _ready() -> void:
	add_rect(Vector2(40, 16), Vector2(0, -8))

func touch(player: Player, first: bool) -> void:
	if not first or player.dead or not player.is_on_floor():
		return
	var s := maxf(speed, absf(player.ground_speed))
	player.launch(Vector2(dir * s, 0.0), 0.25)
	if player.is_local and not player.replaying:
		Audio.sfx(&"boost_pad")

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	var t := fmod(world_time() * 3.0, 1.0)
	draw_rect(Rect2(-20, -6, 40, 6), Color("#1B2233"))
	var c := theme_color("accent", Color("#00D9FF"))
	for i in 3:
		var x := (-14.0 + i * 12.0 + t * 12.0) * dir
		var a := 0.4 + 0.6 * float(i) / 2.0
		var pts := PackedVector2Array([Vector2(x - 5 * dir, -14), Vector2(x + 3 * dir, -9), Vector2(x - 5 * dir, -4)])
		draw_polyline(pts, Color(c, a), 3.0)
