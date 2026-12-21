class_name Spring
extends Entity
## Launches the player along `direction`. Yellow = standard, red = strong.

var direction := Vector2.UP
var strength := 900.0
var _squash := 0.0

func _ready() -> void:
	add_rect(Vector2(30, 18), Vector2(0, -9))
	rotation = direction.angle() + PI / 2.0

func touch(player: Player, first: bool) -> void:
	if not first or player.dead:
		return
	var v := direction * strength
	if direction.y == 0.0:
		v.y = player.velocity.y if not player.is_on_floor() else 0.0
		player.launch(v, 0.35)
	else:
		v.x = player.velocity.x if direction.x == 0.0 else v.x
		player.launch(v, 0.15 if direction.x != 0.0 else 0.0)
	_squash = 1.0
	if player.is_local and not player.replaying:
		Audio.sfx(&"spring")

func _process(delta: float) -> void:
	if _squash > 0.0:
		_squash = maxf(_squash - delta * 4.0, 0.0)
		queue_redraw()

func _draw() -> void:
	var strong := strength > 1100.0
	var top := Color("#E52535") if strong else Color("#FFD700")
	var ext := 6.0 + 10.0 * _squash
	draw_rect(Rect2(-14, -6, 28, 6), Color("#3A4256"))
	for i in 3:
		var y := -6.0 - (i + 1) * ext / 3.0
		draw_line(Vector2(-10, y + ext / 6.0), Vector2(10, y), Color("#C8CED8"), 3.0)
	draw_rect(Rect2(-16, -12 - ext, 32, 7), top)
	draw_rect(Rect2(-16, -12 - ext, 32, 2), top.lightened(0.5))
