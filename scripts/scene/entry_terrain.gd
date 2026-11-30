extends TileMapLayer

const WALKWAY_ROW := 27
const NATURAL_SOURCE := 2
const CONSTRUCTED_SOURCE := 5
const WALKWAY_COLLISION := [
	Vector2(-10, -10), Vector2(10, -10), Vector2(10, 10), Vector2(-10, 10),
]


func _use_tile_data_runtime_update(cell: Vector2i) -> bool:
	if cell.y != WALKWAY_ROW:
		return false
	var atlas := get_cell_atlas_coords(cell)
	match get_cell_source_id(cell):
		NATURAL_SOURCE:
			return (atlas.y == 0 and atlas.x >= 0 and atlas.x <= 16) or (atlas.y == 5 and atlas.x >= 0 and atlas.x <= 7)
		CONSTRUCTED_SOURCE:
			return atlas.y == 0 and atlas.x >= 18 and atlas.x <= 25
	return false


func _tile_data_runtime_update(_cell: Vector2i, tile_data: TileData) -> void:
	# Keep the grass, dirt, and bridge surfaces at the same height.
	tile_data.set_collision_polygon_points(0, 0, PackedVector2Array(WALKWAY_COLLISION))
