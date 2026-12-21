class_name Entity
extends Area2D
## Base for touchable level objects. Players query overlapping entities every tick and call
## `touch()`; this keeps interactions inside the deterministic simulation step (replay-safe).

## Owning Level (provides world_time, theme and network hooks).
var level: Node
## Stable id for network synchronisation (assigned by LevelBuilder; -1 = not synced).
var entity_id: int = -1

func _init() -> void:
	collision_layer = Player.LAYER_ENTITIES
	collision_mask = 0
	monitoring = false
	monitorable = true

func _notification(what: int) -> void:
	# Runs for every subclass even when it overrides _ready() without calling super.
	if what == NOTIFICATION_READY:
		OffscreenCull.attach(self, Rect2(-256, -448, 512, 576))

func add_rect(size: Vector2, offset: Vector2 = Vector2.ZERO) -> CollisionShape2D:
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = size
	cs.shape = r
	cs.position = offset
	add_child(cs)
	return cs

func add_circle(radius: float, offset: Vector2 = Vector2.ZERO) -> CollisionShape2D:
	var cs := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = radius
	cs.shape = c
	cs.position = offset
	add_child(cs)
	return cs

## Called by Player each tick while overlapping. `first` is true on the first tick of contact.
func touch(_player: Player, _first: bool) -> void:
	pass

func world_time() -> float:
	return level.world_time if level else 0.0

func theme_color(key: String, fallback: Color) -> Color:
	if level and level.has_method("theme_color"):
		return level.theme_color(key, fallback)
	return fallback
