class_name TilesetFactory
extends RefCounted
## Builds a themed TileSet at runtime: procedurally painted atlas + collision polygons.
## Atlas column layout (row 0):
##   0 FILL, 1 TOP, 2 SLOPE_UP (/), 3 SLOPE_DOWN (\), 4 ONE_WAY, 5 SECRET (no collision), 6 FILL_ALT

const TILE := 32
const FILL := Vector2i(0, 0)
const TOP := Vector2i(1, 0)
const SLOPE_UP := Vector2i(2, 0)
const SLOPE_DOWN := Vector2i(3, 0)
const ONE_WAY := Vector2i(4, 0)
const SECRET := Vector2i(5, 0)
const FILL_ALT := Vector2i(6, 0)
const COLUMNS := 7

const THEMES := {
	&"shores": {
		"fill_a": Color("#B8743A"), "fill_b": Color("#9A5A2A"), "speck": Color("#E0A060"),
		"top": Color("#3FC34A"), "top_light": Color("#9CF06A"), "top_dark": Color("#21892E"),
		"edge": Color("#FFF2B0"), "oneway": Color("#D9A35B"),
	},
	&"abyss": {
		"fill_a": Color("#1C1F2B"), "fill_b": Color("#15171F"), "speck": Color("#3A3F52"),
		"top": Color("#E52535"), "top_light": Color("#FF8A94"), "top_dark": Color("#7A0F1A"),
		"edge": Color("#00D9FF"), "oneway": Color("#5B6275"),
	},
}

## Custom data layers every tile carries (read with TileData.get_custom_data).
const DATA_IS_HAZARD := "is_hazard"
const DATA_SURFACE := "surface_type"
const DATA_SPEED := "speed_multiplier"
const DATA_DAMAGE := "damage"
## Terrain set 0 ("Ground", Match Sides): which sides of a tile connect to other ground tiles.
const TERRAIN_SET := 0
const TERRAIN_GROUND := 0
const SURFACES := {
	0: "ground", 1: "grass", 2: "slope", 3: "slope", 4: "one_way", 5: "secret", 6: "ground",
}

static var _cache: Dictionary = {}

static func build(theme: StringName) -> TileSet:
	if _cache.has(theme):
		return _cache[theme]
	var pal: Dictionary = THEMES.get(theme, THEMES[&"shores"])
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE, TILE)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(0, Player.LAYER_WORLD)
	ts.set_physics_layer_collision_mask(0, 0)
	_add_custom_data_layers(ts)
	ts.add_terrain_set()
	ts.set_terrain_set_mode(TERRAIN_SET, TileSet.TERRAIN_MODE_MATCH_SIDES)
	ts.add_terrain(TERRAIN_SET)
	ts.set_terrain_name(TERRAIN_SET, TERRAIN_GROUND, "Ground")
	ts.set_terrain_color(TERRAIN_SET, TERRAIN_GROUND, pal["top"])
	var src := TileSetAtlasSource.new()
	src.texture = ImageTexture.create_from_image(_paint_atlas(theme, pal))
	src.texture_region_size = Vector2i(TILE, TILE)
	ts.add_source(src, 0)
	for i in COLUMNS:
		src.create_tile(Vector2i(i, 0))
	var h := TILE / 2.0
	_poly(src, FILL, [Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)])
	_poly(src, FILL_ALT, [Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)])
	_poly(src, TOP, [Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)])
	_poly(src, SLOPE_UP, [Vector2(-h, h), Vector2(h, -h), Vector2(h, h)])
	_poly(src, SLOPE_DOWN, [Vector2(-h, -h), Vector2(h, h), Vector2(-h, h)])
	_poly(src, ONE_WAY, [Vector2(-h, -h), Vector2(h, -h), Vector2(h, -h + 10), Vector2(-h, -h + 10)], true)
	_setup_tile_data(src)
	_cache[theme] = ts
	return ts

static func _add_custom_data_layers(ts: TileSet) -> void:
	var layers := [
		[DATA_IS_HAZARD, TYPE_BOOL], [DATA_SURFACE, TYPE_STRING],
		[DATA_SPEED, TYPE_FLOAT], [DATA_DAMAGE, TYPE_INT],
	]
	for i in layers.size():
		ts.add_custom_data_layer()
		ts.set_custom_data_layer_name(i, layers[i][0])
		ts.set_custom_data_layer_type(i, layers[i][1])

## Terrain membership + peering bits (Match Sides) and custom data for every atlas tile.
## Slopes and top tiles are open on the sides that face the air; fills connect on all four sides.
static func _setup_tile_data(src: TileSetAtlasSource) -> void:
	var R := TileSet.CELL_NEIGHBOR_RIGHT_SIDE
	var B := TileSet.CELL_NEIGHBOR_BOTTOM_SIDE
	var L := TileSet.CELL_NEIGHBOR_LEFT_SIDE
	var T := TileSet.CELL_NEIGHBOR_TOP_SIDE
	var connections := {
		0: [R, B, L, T], 1: [R, B, L], 2: [B, R], 3: [B, L], 6: [R, B, L, T],
	}
	for col in COLUMNS:
		var td := src.get_tile_data(Vector2i(col, 0), 0)
		td.set_custom_data(DATA_IS_HAZARD, false)
		td.set_custom_data(DATA_SURFACE, SURFACES[col])
		td.set_custom_data(DATA_SPEED, 1.0)
		td.set_custom_data(DATA_DAMAGE, 0)
		if connections.has(col):
			td.terrain_set = TERRAIN_SET
			td.terrain = TERRAIN_GROUND
			for side in connections[col]:
				td.set_terrain_peering_bit(side, TERRAIN_GROUND)

static func _poly(src: TileSetAtlasSource, coords: Vector2i, pts: Array, one_way := false) -> void:
	var td := src.get_tile_data(coords, 0)
	td.add_collision_polygon(0)
	td.set_collision_polygon_points(0, 0, PackedVector2Array(pts))
	if one_way:
		td.set_collision_polygon_one_way(0, 0, true)

static func _paint_atlas(theme: StringName, pal: Dictionary) -> Image:
	var img := Image.create(TILE * COLUMNS, TILE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(theme)
	for col in [0, 1, 5, 6]:
		_paint_fill(img, col, pal, rng, theme, col == 6)
	_paint_top(img, 1, pal, theme)
	_paint_slope(img, 2, pal, rng, theme, true)
	_paint_slope(img, 3, pal, rng, theme, false)
	_paint_oneway(img, 4, pal, theme)
	return img

static func _fill_color(x: int, y: int, pal: Dictionary, theme: StringName, alt: bool) -> Color:
	if theme == &"abyss":
		var c: Color = pal["fill_a"]
		if x % 16 == 0 or y % 16 == 0:
			c = pal["fill_b"]
		if (x % 16 == 3 and y % 16 == 3) or (x % 16 == 12 and y % 16 == 12):
			c = pal["speck"]
		if alt and y % 16 == 8:
			c = Color("#3A0A10")
		return c
	# Shores: banded sandstone strata with a soft diagonal wave (original look, no checkerboard).
	var band := int(floor((y + sin(x * 0.2) * 2.0) / 8.0))
	var c2: Color = pal["fill_a"] if band % 2 == 0 else pal["fill_b"]
	if alt:
		c2 = c2.darkened(0.08)
	return c2

static func _paint_fill(img: Image, col: int, pal: Dictionary, rng: RandomNumberGenerator, theme: StringName, alt: bool) -> void:
	for y in TILE:
		for x in TILE:
			img.set_pixel(col * TILE + x, y, _fill_color(x, y, pal, theme, alt))
	if theme == &"shores":
		for i in 5:
			var px := rng.randi_range(2, TILE - 4)
			var py := rng.randi_range(2, TILE - 4)
			for dy in 2:
				for dx in 3:
					img.set_pixel(col * TILE + px + dx, py + dy, pal["speck"])

static func _paint_top(img: Image, col: int, pal: Dictionary, theme: StringName) -> void:
	for y in TILE:
		for x in TILE:
			var c := _fill_color(x, y, pal, theme, false)
			if theme == &"shores":
				var blade := 9 + int(2.0 * sin(x * 0.9)) + (2 if x % 5 == 0 else 0)
				if y < 2:
					c = pal["top_light"]
				elif y < blade - 2:
					c = pal["top"]
				elif y < blade:
					c = pal["top_dark"]
			else:
				if y < 2:
					c = pal["edge"]
				elif y < 4:
					c = pal["top_light"]
				elif y < 7:
					c = pal["top"]
				elif y < 8:
					c = pal["top_dark"]
			img.set_pixel(col * TILE + x, y, c)

static func _paint_slope(img: Image, col: int, pal: Dictionary, rng: RandomNumberGenerator, theme: StringName, up: bool) -> void:
	for y in TILE:
		for x in TILE:
			# Surface height at column x (pixels from top) for the diagonal.
			var surf := (TILE - 1 - x) if up else x
			if y < surf:
				continue
			var depth := y - surf
			var c := _fill_color(x, y, pal, theme, false)
			if theme == &"shores":
				if depth < 2: c = pal["top_light"]
				elif depth < 8: c = pal["top"]
				elif depth < 10: c = pal["top_dark"]
			else:
				if depth < 2: c = pal["edge"]
				elif depth < 4: c = pal["top_light"]
				elif depth < 7: c = pal["top"]
			img.set_pixel(col * TILE + x, y, c)

static func _paint_oneway(img: Image, col: int, pal: Dictionary, theme: StringName) -> void:
	var base: Color = pal["oneway"]
	for y in 11:
		for x in TILE:
			var c := base
			if y < 2:
				c = pal["edge"] if theme == &"abyss" else base.lightened(0.35)
			elif y > 8:
				c = base.darkened(0.35)
			elif theme == &"abyss" and x % 6 < 2:
				c = base.darkened(0.5)
			img.set_pixel(col * TILE + x, y, c)
