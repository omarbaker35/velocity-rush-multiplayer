
extends Area2D

signal collected

var _taken: bool = false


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

	if body is CharacterBody2D:
		_taken = true
		collected.emit()
		queue_free()
