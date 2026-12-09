
class_name TileQuery
extends RefCounted

## Custom Data Layer names - must match velocity_tileset.tres
const IS_HAZARD := "is_hazard"
const SURFACE_TYPE := "surface_type"
const SPEED_MULTIPLIER := "speed_multiplier"
const DAMAGE := "damage"

## Physics layers of the TileSet (see docs/TILESET_GUIDE.md):
## physics layer 0 -> collision layer 1 ("world", solid ground/platforms)
## physics layer 1 -> collision layer 3 ("hazards", spikes/lava, detect with an Area2D)
const WORLD_COLLISION_LAYER_BIT := 1
const HAZARD_COLLISION_LAYER_BIT := 4


## Returns {} if there is no tile at that position.
static func get_tile_info(layer: TileMapLayer, global_pos: Vector2) -> Dictionary:
	var coords := layer.local_to_map(layer.to_local(global_pos))
	return get_tile_info_at(layer, coords)


static func get_tile_info_at(layer: TileMapLayer, coords: Vector2i) -> Dictionary:
	var data := layer.get_cell_tile_data(coords)
	if data == null:
		return {}
	return {
		"layer": layer.name,
		"coords": coords,
		"atlas_coords": layer.get_cell_atlas_coords(coords),
		IS_HAZARD: data.get_custom_data(IS_HAZARD),
		SURFACE_TYPE: data.get_custom_data(SURFACE_TYPE),
		SPEED_MULTIPLIER: data.get_custom_data(SPEED_MULTIPLIER),
		DAMAGE: data.get_custom_data(DAMAGE),
	}


## Use inside Area2D.body_shape_entered(body_rid, body, ...) when body is a TileMapLayer.
static func get_tile_info_for_body_rid(layer: TileMapLayer, body_rid: RID) -> Dictionary:
	var coords := layer.get_coords_for_body_rid(body_rid)
	return get_tile_info_at(layer, coords)
