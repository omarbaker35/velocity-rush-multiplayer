class_name Checkpoint
extends Entity
## Respawn point. Restores health. Activates per player.

var index := 0
var _active_local := false
var _spin := 0.0

func _ready() -> void:
	add_rect(Vector2(24, 96), Vector2(0, -48))

func touch(player: Player, first: bool) -> void:
	if player.dead or player.replaying:
		return
	if index > player.checkpoint_index:
		player.reach_checkpoint(index, global_position + Vector2(0, -2))
		if player.is_local and not _active_local:
			_active_local = true
			_spin = 1.0
			Audio.sfx(&"checkpoint")
			if level:
				Fx.burst(level.fx_layer(), global_position + Vector2(0, -80), Color("#00D9FF"), 16)

func _process(delta: float) -> void:
	_spin = maxf(_spin - delta, 0.0)
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(-3, -80, 6, 80), Color("#8A93A6"))
	draw_rect(Rect2(-8, -4, 16, 4), Color("#3A4256"))
	var c := Color("#00D9FF") if _active_local else Color("#E52535")
	var sx := absf(cos(world_time() * 2.0 + _spin * 12.0))
	draw_set_transform(Vector2(0, -88), 0.0, Vector2(maxf(sx, 0.15), 1.0))
	draw_circle(Vector2.ZERO, 11.0, c)
	draw_arc(Vector2.ZERO, 11.0, 0, TAU, 24, Color("#FFD700"), 3.0, true)
	draw_set_transform(Vector2.ZERO)
