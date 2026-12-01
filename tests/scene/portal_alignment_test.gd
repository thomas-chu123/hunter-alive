extends SceneTree

const Campaign := preload("res://scripts/game/campaign.gd")
const EXIT_TILES := [[6, 8], [0, 11], [0, 6]]

var failures := 0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	for region in EXIT_TILES.size():
		check_scene(Campaign.SCENES[region], EXIT_TILES[region][0], EXIT_TILES[region][1])
	await process_frame
	quit(1 if failures else 0)


func check_scene(path: String, source_id: int, tile_id: int) -> void:
	var level := (load(path) as PackedScene).instantiate()
	var terrain := level.get_node("Landscape/Terrain") as TileMapLayer
	var props := level.get_node("Landscape/Props") as TileMapLayer
	var portals := props.get_used_cells_by_id(source_id, Vector2i.ZERO, tile_id)
	check(portals.size() == 1, "%s paints one demo exit" % path)
	for portal_cell in portals:
		var portal_position := terrain.to_local(props.to_global(props.map_to_local(portal_cell)))
		var ground_cell := terrain.local_to_map(portal_position + Vector2(0, 10))
		var distance := 0
		while distance < 10 and terrain.get_cell_tile_data(ground_cell + Vector2i(0, distance)) == null:
			distance += 1
		check(distance == 0 and terrain.get_cell_tile_data(ground_cell + Vector2i.UP) == null,
			"%s exit portal is grounded (cell %s, gap %d px)" % [path, portal_cell, distance * 20])
	level.free()


func check(condition: bool, message: String) -> void:
	print("%s %s" % ["PASS" if condition else "FAIL", message])
	if not condition:
		failures += 1
