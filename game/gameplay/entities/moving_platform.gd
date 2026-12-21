class_name MovingPlatform
extends StaticBody2D
## Solid platform following a ping-pong path. Position is a pure function of world time (advanced
## by Level.update_world each simulation tick) so server, clients and replays agree exactly.
## Riders are carried explicitly by Player.simulate() using `last_delta`.

var level: Node
var origin := Vector2.ZERO
var travel := Vector2(160, 0)
var period := 4.0
var width := 96.0
var last_delta := Vector2.ZERO

func _ready() -> void:
	collision_layer = Player.LAYER_WORLD
	collision_mask = 0
	origin = position
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(width, 16)
	cs.shape = r
	cs.position = Vector2(width / 2.0, 8)
	cs.one_way_collision = true
	add_child(cs)

func update(t: float) -> void:
	var k := (1.0 - cos(t * TAU / period)) * 0.5
	var p := origin + travel * k
	last_delta = p - position
	position = p
	# Push to the physics server now (transform notifications are otherwise deferred to frame end),
	# so collisions in this very tick — and in multi-tick replays — see the new position.
	PhysicsServer2D.body_set_state(get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, global_transform)

func _draw() -> void:
	var c: Color = level.theme_color("platform", Color("#8A93A6")) if level else Color("#8A93A6")
	draw_rect(Rect2(0, 0, width, 16), c.darkened(0.3))
	draw_rect(Rect2(0, 0, width, 5), c)
	draw_rect(Rect2(4, 8, width - 8, 3), Color("#FFD700"))
