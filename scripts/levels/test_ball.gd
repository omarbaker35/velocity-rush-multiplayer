
class_name TestBall
extends RigidBody2D

signal hazard_touched(info: Dictionary)

const RADIUS := 10.0
const NORMAL_COLOR := Color("3FE0FF")
const HAZARD_COLOR := Color("FF4B4B")
const BOOST_COLOR := Color("FFC93C")

var _color: Color = NORMAL_COLOR


func _ready() -> void:
	collision_layer = 2          # "players" layer (proposal)
	collision_mask = TileQuery.WORLD_COLLISION_LAYER_BIT
	var phys_material := PhysicsMaterial.new()
	phys_material.bounce = 0.35
	phys_material.friction = 0.6
	physics_material_override = phys_material
	continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	contact_monitor = true
	max_contacts_reported = 4
	body_shape_entered.connect(_on_solid_contact)

	var circle := CircleShape2D.new()
	circle.radius = RADIUS
	var shape := CollisionShape2D.new()
	shape.shape = circle
	add_child(shape)

	var hazard_sensor := Area2D.new()
	hazard_sensor.collision_layer = 0
	hazard_sensor.collision_mask = TileQuery.HAZARD_COLLISION_LAYER_BIT
	var sensor_shape := CollisionShape2D.new()
	sensor_shape.shape = circle
	hazard_sensor.add_child(sensor_shape)
	add_child(hazard_sensor)
	hazard_sensor.body_shape_entered.connect(_on_hazard_entered)


func _physics_process(_delta: float) -> void:
	if global_position.y > 2000.0:
		queue_free()


func _on_hazard_entered(body_rid: RID, body: Node, _body_shape: int, _local_shape: int) -> void:
	if body is TileMapLayer:
		var info := TileQuery.get_tile_info_for_body_rid(body, body_rid)
		if info.get(TileQuery.IS_HAZARD, false):
			_color = HAZARD_COLOR
			queue_redraw()
			print("[TileTest] Hazard touched: ", info)
			hazard_touched.emit(info)


func _on_solid_contact(body_rid: RID, body: Node, _body_shape: int, _local_shape: int) -> void:
	if body is TileMapLayer:
		var info := TileQuery.get_tile_info_for_body_rid(body, body_rid)
		if info.get(TileQuery.SURFACE_TYPE, "") == "boost" and _color != HAZARD_COLOR:
			_color = BOOST_COLOR
			queue_redraw()
			apply_central_impulse(Vector2(350.0 * float(info.get(TileQuery.SPEED_MULTIPLIER, 1.0)), -80.0))


func _draw() -> void:
	draw_circle(Vector2.ZERO, RADIUS + 2.0, Color("0B1030"))
	draw_circle(Vector2.ZERO, RADIUS, _color)
	draw_circle(Vector2(-3, -3), RADIUS * 0.3, Color(1, 1, 1, 0.7))
