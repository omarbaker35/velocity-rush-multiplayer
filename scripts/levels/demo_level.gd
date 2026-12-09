## DemoLevel - showcase of the Velocity Rush TileSet with three TileMapLayer nodes:
##   Ground     -> terrain (grass + stone), slopes, one-way platforms, boost pads
##   Decoration -> flowers, bushes, rocks, palms, signs (no collision)
##   Hazards    -> spikes and lava (hazard physics layer + custom data)
##
## Test tools (only when enable_test_tools is true):
##   Left click   = drop a physics test ball (collision test)
##   C            = show / hide tile collision shapes
##   R            = remove all test balls
##   Arrows, wheel, right-drag = move / zoom the camera
## The label in the corner shows the custom data of the tile under the mouse.
class_name DemoLevel
extends Node2D

const TILE_SIZE := 32
const TILE_SOURCE_ID := 0
const TERRAIN_SET := 0
const TERRAIN_GRASS := 0
const TERRAIN_STONE := 1

## Atlas coordinates of every non-terrain tile, by layout character.
const ATLAS := {
	"a": Vector2i(2, 5), "b": Vector2i(3, 5), "c": Vector2i(4, 5), "d": Vector2i(5, 5),
	"/": Vector2i(0, 5), "\\": Vector2i(1, 5),
	"[": Vector2i(0, 4), "=": Vector2i(1, 4), "]": Vector2i(2, 4), "M": Vector2i(3, 4),
	">": Vector2i(4, 4), "B": Vector2i(5, 4), "-": Vector2i(6, 4), "k": Vector2i(7, 4),
	"^": Vector2i(0, 6), "v": Vector2i(1, 6), "~": Vector2i(2, 6), "L": Vector2i(3, 6),
	"f": Vector2i(0, 7), "y": Vector2i(1, 7), "r": Vector2i(1, 7), "u": Vector2i(2, 7),
	"o": Vector2i(3, 7), "t": Vector2i(4, 7), "s": Vector2i(5, 7), "T": Vector2i(6, 7),
	"C": Vector2i(7, 7), "P": Vector2i(0, 8), "I": Vector2i(1, 8),
}

@export var enable_test_tools: bool = true

@onready var ground: TileMapLayer = $Ground
@onready var decoration: TileMapLayer = $Decoration
@onready var hazards: TileMapLayer = $Hazards
@onready var camera: LevelCamera = $LevelCamera
@onready var _balls: Node2D = $TestBalls
@onready var _info_layer: CanvasLayer = $TestInfo
@onready var _info_label: Label = %TileInfoLabel


func _ready() -> void:
	# The tiles are already painted in DemoLevel.tscn. If the saved tile data could
	# not be loaded (for example a different Godot version), paint from the layout.
	if ground.get_used_cells().is_empty():
		push_warning("DemoLevel: Ground layer is empty - painting from DemoLevelLayout (fallback).")
		rebuild_from_layout()
	_setup_camera_limits()
	_info_layer.visible = enable_test_tools
	set_process(enable_test_tools)
	set_process_unhandled_input(enable_test_tools)


func _setup_camera_limits() -> void:
	var used := ground.get_used_rect()
	camera.limit_left = used.position.x * TILE_SIZE
	camera.limit_top = mini(0, used.position.y * TILE_SIZE)
	camera.limit_right = used.end.x * TILE_SIZE
	camera.limit_bottom = used.end.y * TILE_SIZE


## Size of the level in pixels (used by the race preview camera).
func get_level_rect() -> Rect2:
	var used := ground.get_used_rect()
	return Rect2(Vector2(used.position * TILE_SIZE), Vector2(used.size * TILE_SIZE))


func _process(_delta: float) -> void:
	var mouse := get_global_mouse_position()
	var lines := PackedStringArray()
	lines.append("TILE TEST  |  Click: drop ball   C: collision shapes   R: clear   Arrows/Wheel/Right-drag: camera")
	for layer in [hazards, ground, decoration]:
		var info := TileQuery.get_tile_info(layer, mouse)
		if not info.is_empty():
			lines.append("%s %s  atlas %s  hazard=%s  surface=%s  speed=%.2f  damage=%d" % [
				layer.name, info["coords"], info["atlas_coords"], info[TileQuery.IS_HAZARD],
				info[TileQuery.SURFACE_TYPE], info[TileQuery.SPEED_MULTIPLIER], info[TileQuery.DAMAGE]])
	if lines.size() == 1:
		lines.append("cell %s: empty" % ground.local_to_map(ground.to_local(mouse)))
	_info_label.text = "\n".join(lines)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		if mouse_event.pressed and mouse_event.button_index == MOUSE_BUTTON_LEFT:
			spawn_test_ball(get_global_mouse_position())
	elif event is InputEventKey and event.is_pressed() and not event.is_echo():
		match (event as InputEventKey).keycode:
			KEY_C:
				toggle_collision_debug()
			KEY_R:
				for ball in _balls.get_children():
					ball.queue_free()


func spawn_test_ball(at_position: Vector2) -> void:
	if _balls.get_child_count() > 40:
		_balls.get_child(0).queue_free()
	var ball := TestBall.new()
	ball.position = at_position
	_balls.add_child(ball)


func toggle_collision_debug() -> void:
	var show_mode := TileMapLayer.DEBUG_VISIBILITY_MODE_FORCE_SHOW
	var new_mode := TileMapLayer.DEBUG_VISIBILITY_MODE_DEFAULT if ground.collision_visibility_mode == show_mode else show_mode
	for layer in [ground, hazards]:
		layer.collision_visibility_mode = new_mode


## Paints all three layers from scripts/levels/demo_level_layout.gd.
## Ground terrain uses set_cells_terrain_connect(), so Godot picks the correct
## edge/corner tile from the TileSet's terrain peering bits.
func rebuild_from_layout() -> void:
	ground.clear()
	decoration.clear()
	
	hazards.clear()
	var grass_cells: Array[Vector2i] = []
	var stone_cells: Array[Vector2i] = []
	for y in DemoLevelLayout.GROUND.size():
		var row: String = DemoLevelLayout.GROUND[y]
		for x in row.length():
			var ch := row[x]
			if ch == "G":
				grass_cells.append(Vector2i(x, y))
			elif ch == "S":
				stone_cells.append(Vector2i(x, y))
			elif ATLAS.has(ch):
				ground.set_cell(Vector2i(x, y), TILE_SOURCE_ID, ATLAS[ch])
	ground.set_cells_terrain_connect(grass_cells, TERRAIN_SET, TERRAIN_GRASS)
	ground.set_cells_terrain_connect(stone_cells, TERRAIN_SET, TERRAIN_STONE)
	_paint_simple(decoration, DemoLevelLayout.DECORATION)
	_paint_simple(hazards, DemoLevelLayout.HAZARDS)


func _paint_simple(layer: TileMapLayer, rows: Array[String]) -> void:
	for y in rows.size():
		var row := rows[y]
		for x in row.length():
			var ch := row[x]
			if ATLAS.has(ch):
				layer.set_cell(Vector2i(x, y), TILE_SOURCE_ID, ATLAS[ch])
