class_name Ring
extends Entity
## Collectible golden ring. Authoritative simulations award it; predicting clients hide it at once
## and wait for the server's confirmation.

var collected: bool = false

func _ready() -> void:
	add_circle(14.0)
	if Fx.enabled():
		var glow := Sprite2D.new()
		glow.texture = RingArt.soft_dot()
		glow.modulate = Color(1, 0.85, 0.2, 0.35)
		glow.scale = Vector2(1.4, 1.4)
		add_child(glow)
		var s := Sprite2D.new()
		s.texture = RingArt.texture()
		s.material = RingArt.spin_material()
		s.scale = Vector2(0.6, 0.6)
		add_child(s)

func touch(player: Player, first: bool) -> void:
	if collected or player.dead or player.replaying:
		return
	if player.authority:
		take(player)
		if level:
			level.on_ring_collected(self, player)
	elif player.is_local:
		# Client-side prediction: count + hide immediately; the server snapshot owns the final count.
		player.add_ring()
		hide_collected(true)

func take(player: Player) -> void:
	collected = true
	player.add_ring()
	hide_collected(player.is_local)

func hide_collected(with_fx: bool) -> void:
	if not visible:
		return
	collected = true
	visible = false
	set_deferred("monitorable", false)
	if with_fx and level:
		Fx.ring_pop(level.fx_layer(), global_position)
		Audio.sfx(&"ring")

func restore() -> void:
	collected = false
	visible = true
	set_deferred("monitorable", true)
