extends SceneTree

const Hunter := preload("res://scripts/character/ruin_hunter.gd")

var failures := 0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var arguments := OS.get_cmdline_user_args()
	if not arguments.is_empty() and not ProjectSettings.load_resource_pack(arguments[0]):
		printerr("FAIL: could not load export pack: ", arguments[0])
		quit(1)
		return
	var entry := (load("res://scenes/entry.tscn") as PackedScene).instantiate()
	var landscape := entry.get_node("Landscape")
	# Exercise the authored terrain and scene tiles without loading campaign state.
	entry.remove_child(landscape)
	landscape.owner = null
	root.add_child(landscape)
	entry.free()
	var terrain: TileMapLayer = landscape.get_node("Terrain")
	await physics_frame
	await physics_frame
	var spawn_tile := terrain.get_cell_tile_data(Vector2i(11, 27))
	check(spawn_tile != null and spawn_tile.get_collision_polygons_count(0) > 0,
		"spawn tile retains its authored collision polygon")

	var maples: TileMapLayer = landscape.get_node("BackgroundProps")
	var maple_cell := Vector2i(26, 27)
	var terrain_cell := terrain.local_to_map(terrain.to_local(maples.to_global(maples.map_to_local(maple_cell))))
	check(maples.get_cell_source_id(maple_cell) == 2 and maples.get_cell_alternative_tile(maple_cell) == 4
		and terrain.get_cell_atlas_coords(terrain_cell) == Vector2i(11, 0)
		and terrain.get_cell_source_id(terrain_cell) == 2, "Maple (26, 27) and painted dirt %s use separate tile layers" % terrain_cell)

	var space := terrain.get_world_2d().direct_space_state
	var gap_x := -1
	for x in range(0, 3320):
		var from := Vector2(x + 0.5, 510)
		var query := PhysicsRayQueryParameters2D.create(from, from + Vector2(0, 70), 1)
		var hit := space.intersect_ray(query)
		if hit.get("collider") != terrain or not is_equal_approx(hit.position.y, 540.0):
			gap_x = x
			break
	check(gap_x == -1, "continuous terrain from x=0 to x=3319 at y=540 (gap x=%d)" % gap_x)

	var hunter := Hunter.new()
	hunter.position = Vector2(220, 526)
	root.add_child(hunter)
	for frame in 60:
		await physics_frame
	check(hunter.is_on_floor() and absf(hunter.position.y - 540.0) < 0.2,
		"hunter lands and stays at the spawn at %s" % hunter.position)
	Input.action_press("hunt_right")
	var touched_terrain_wall := false
	var fell := false
	for frame in 800:
		await physics_frame
		if hunter.is_on_wall():
			var contact := hunter.get_last_slide_collision()
			if contact != null and contact.get_collider() == terrain:
				touched_terrain_wall = true
		if hunter.position.y > 545.0:
			fell = true
		if hunter.position.x >= 3159.0:
			break
	Input.action_release("hunt_right")
	check(not touched_terrain_wall and not fell and hunter.position.x >= 3159.0,
		"walked from spawn to exit door at %s" % hunter.position)

	hunter.position = Vector2(3190, 530)
	hunter.velocity = Vector2.ZERO
	Input.action_press("hunt_right")
	for frame in 65:
		await physics_frame
	Input.action_release("hunt_right")
	check(hunter.is_on_floor() and hunter.is_on_wall() and hunter.position.x >= 3307.0,
		"floor behind the door supports the hunter up to the end wall at %s" % hunter.position)
	hunter.free()
	landscape.free()
	await process_frame
	quit(0 if failures == 0 else 1)


func check(passed: bool, message: String) -> void:
	if passed:
		print("PASS: ", message)
	else:
		failures += 1
		printerr("FAIL: ", message)
