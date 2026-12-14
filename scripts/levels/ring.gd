
extends Area2D

signal collected

var _taken: bool = false

@export var multiplayer_ring: bool = false


func _ready() -> void:

	collision_layer = 0
	collision_mask = 2

	var collision := CollisionShape2D.new()
	var circle := CircleShape2D.new()

	circle.radius = 14.0
	collision.shape = circle

	add_child(collision)

	body_entered.connect(_on_body_entered)

	queue_redraw()


func _draw() -> void:

	draw_arc(
		Vector2.ZERO,
		11.0,
		0.0,
		TAU,
		40,
		Color.GOLD,
		5.0,
		true
	)


func _on_body_entered(body: Node2D) -> void:

	if _taken:
		return

	if not body is CharacterBody2D:
		return

	# Multiplayer collection.
	if multiplayer_ring:

		if not multiplayer.is_server():
			return

		if body.get("eliminated") or body.get("race_finished"):
			return

		_taken = true

		body.set(
			"rings",
			int(body.get("rings")) + 1
		)

		print(
			"Player ",
			body.get("peer_id"),
			" collected a ring. Total: ",
			body.get("rings")
		)

		_remove_ring.rpc()

	# Single-player collection.
	else:

		_taken = true

		collected.emit()

		queue_free()


@rpc("authority", "call_local", "reliable")
func _remove_ring() -> void:

	_taken = true

	hide()

	queue_free()
