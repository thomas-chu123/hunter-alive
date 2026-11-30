extends SceneTree

const Vault := preload("res://scripts/scene/temple_vault.gd")
const Campaign := preload("res://scripts/game/campaign.gd")
const Hunter := preload("res://scripts/character/ruin_hunter.gd")
const Floatstone := preload("res://assets/environment/common/props/traversal/floating_slab.gd")
var failures := 0


func check(valid: bool, description: String) -> void:
	print("PASS " if valid else "FAIL ", description)
	if not valid:
		failures += 1


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	change_scene_to_file(Campaign.scene_path({}))
	await scene_changed
	var level := current_scene as Vault
	var hunter := level.hunter
	if "--forest" in OS.get_cmdline_user_args():
		await check_forest(level)
		quit(1 if failures else 0)
		return
	if "--route" in OS.get_cmdline_user_args():
		await check_route(level)
		quit(1 if failures else 0)
		return
	var terrain := level.terrain
	var props := level.get_node("Landscape/Props") as TileMapLayer
	# Check the four ascent shafts and all gaps crossed on the direct route.
	var shafts := [Vector2i(28, 27), Vector2i(98, 15), Vector2i(47, 3), Vector2i(95, -9)]
	var x := 11
	for shaft: Vector2i in shafts:
		check(props.get_cell_source_id(shaft) == 3 and props.get_cell_source_id(shaft + Vector2i.UP * 6) == 3
			and terrain.get_cell_source_id(shaft + Vector2i.UP * 12) < 0, "paired climb through floor at %s" % shaft)
		check(walkable_span(terrain, x, shaft.x, shaft.y), "traversable approach on row %d" % shaft.y)
		x = shaft.x
	check(walkable_span(terrain, x, 118, -21) and level.landscape.portal_open, "top path reaches open stone gate")
	var lizard = level.enemies.filter(func(m): return m.species == "lizard")[0]
	lizard.set_physics_process(false)
	var trap: Node2D
	for tile in level.get_node("Landscape/Traps").get_children(true):
		if tile is Vault.Trap and tile.kind == Vault.Trap.Kind.BOULDER:
			trap = tile
	hunter.position = Vector2(850, 540)
	lizard.position = Vector2(1060, 540)
	level.hare.position = lizard.position + Vector2(13, 0)
	var before: int = lizard.health
	level._update_clash(0.1)
	check(lizard.health < before and level.hare.health < level.hare.max_health, "lizard and hare wound each other in close contact")
	level.hare.position.x = 1440
	level.hare.set_physics_process(false)
	trap._activate()
	var lizard_id: int = lizard.get_instance_id()
	for frame in 65:
		await physics_frame
	check(not instance_from_id(lizard_id) and level._has_drop("lizard"), "rolling boulder defeats lizard and awards its soul")
	hunter.position = Vault.SLUICE
	level._interact()
	check(level.drained and terrain.get_cell_source_id(Vector2i(109, 25)) < 0 and terrain.get_cell_source_id(Vector2i(109, 19)) >= 0,
		"sluice opens lab at ground level and leaves the 160 px climbing ledge intact")
	hunter.position = Vector2(2420, 540)
	level._interact()
	hunter.gear["頭部"] = "sealed_cap"
	hunter.invincible_left = 0
	var health := hunter.health
	hunter.hurt(2500, 1, "poison")
	check(level.obtained_equipment.has("sealed_cap") and hunter.health == health, "research room mask protects against poison")
	hunter.position = Vector2(2350, -182)
	hunter.velocity = Vector2.ZERO
	for frame in 24:
		await physics_frame
	check(level.crack_time > 0 and not level.collapsed, "standing on slab gives advance warning")
	for frame in 110:
		await physics_frame
	check(level.collapsed and hunter.is_on_floor() and absf(hunter.position.y - 60) < 2, "collapse lands inside treasury")
	hunter.position = Vector2(2410, 60)
	level._update_nest()
	var mole: Array = level.enemies.filter(func(m): return m.species == "root_mole")
	check(mole.size() == 1 and mole[0].profile.speed > mole[0].design.motion.speed, "stone hunting awakens a faster disguised nest guardian")
	hunter.position = Vector2(2600, 60)
	level._interact()
	check(not level.obtained_equipment.has("cliff_boots"), "guardian blocks treasure while alive")
	check(mole[0].receive_hit(99, false) == level.Monster.HitResult.BLOCKED, "closed stone shell resists attacks")
	mole[0].state = level.Monster.State.RECOVER
	mole[0].receive_hit(99, false)
	level._interact()
	check(level.obtained_equipment.has("cliff_boots"), "treasury awards cliff boots")
	hunter.position = Vector2(2180, 60)
	level._interact()
	check(not level.passage_open, "wall release inaccessible from main route")
	hunter.position = Vault.RELEASE
	level._interact()
	check(level.passage_open and terrain.get_cell_source_id(Vector2i(110, 2)) < 0, "inside release opens return passage")
	hunter.position = Vector2(2100, 60)
	for frame in 300:
		await physics_frame
	check(level.loose_floor == 15 and terrain.get_cell_source_id(Vector2i(127, 3)) < 0 and terrain.get_cell_source_id(Vector2i(127, 15)) >= 0,
		"treasury collapse leaves a safe lower landing")
	var saved := level._checkpoint_state()
	set_meta(level.CampSave.RESTORE_META, saved)
	reload_current_scene()
	await scene_changed
	level = current_scene as Vault
	check(level.passage_open and level.collapsed and level.drained and level.loose_floor == 15 and level.obtained_equipment.has("cliff_boots"), "checkpoint restores passage, collapse and reward")
	quit(1 if failures else 0)


func walkable_span(terrain: TileMapLayer, start: int, finish: int, row: int) -> bool:
	var gap := 0
	var width := terrain.tile_set.tile_size.x
	var jump_span := 2.0 * Hunter.JUMP_SPEED * Hunter.RUN_SPEED / Hunter.GRAVITY
	for x in range(mini(start, finish), maxi(start, finish) + 1):
		var data := terrain.get_cell_tile_data(Vector2i(x, row))
		if data != null and data.get_collision_polygons_count(0) > 0:
			gap = 0
		else:
			gap += width
			if gap + 12 > jump_span:
				return false
	return true


func check_forest(level: Vault) -> void:
	var plants: TileMapLayer = level.get_node("Landscape/BackgroundProps")
	var trees := 0
	var flowers := 0
	var ferns := 0
	var rooted := true
	for cell in plants.get_used_cells_by_id(2):
		var species := plants.get_cell_alternative_tile(cell)
		if species <= 8:
			trees += 1
		elif species == 14:
			ferns += 1
		else:
			flowers += 1
		rooted = rooted and level.terrain.get_cell_tile_data(cell) != null and level.terrain.get_cell_tile_data(cell + Vector2i.UP) == null
	check(rooted and trees > 0 and flowers > 0 and ferns > 0,
		"%d trees, %d flower patches and %d ferns stand on exposed terrain" % [trees, flowers, ferns])
	check(level.rules_for_scene().inside == 0 and not level.has_node("FloorVisibility")
		and level.background.texture.resource_path.ends_with("forest_ancient_ruins.png"), "forest backdrop and canopy are visible from the ground")
	var caves: TileMapLayer = level.get_node("Landscape/Caves")
	caves.update_internals()
	var cave := painted_instance(caves, 0, 21)
	check(cave != null and painted_instance(caves, 0, 20) != null, "both cave variants instantiate from painted background tiles")
	var mask_chest := level.landscape.equipment_chests.filter(func(chest): return chest.equipment_id == "sealed_cap")
	check(cave != null and mask_chest.size() == 1 and cave.global_position.distance_to(mask_chest[0].global_position) < 100.0,
		"sluice cave shelters the equipment chest")
	for monster in level.enemies:
		monster.set_physics_process(false)
	for tile in level.get_node("Landscape/Traps").get_children(true):
		tile.set_physics_process(false)
	var hunter := level.hunter
	for frame in 30:
		await physics_frame
	var props: TileMapLayer = level.get_node("Landscape/Props")
	check(props.get_used_cells_by_id(4, Vector2i.ZERO, 8).size() == 4
		and props.get_used_cells_by_id(4, Vector2i.ZERO, 9).size() == 4, "four lifts and four ferries use the landing palette")
	for tile_id in [10, 11]:
		var step := painted_instance(props, 4, tile_id)
		check(step != null, "stepping stone %d instantiates at its painted origin" % tile_id)
		if step == null:
			return
		var stone := step.get_node("Platform") as Floatstone
		check(stone.position.distance_to(stone.origin) > 0.1, "%s moves under physics" % step.name)
		await jump_to(hunter, stone.global_position.x)
		check(hunter.is_on_floor() and absf(hunter.global_position.y - (stone.global_position.y - 9)) < 2.0,
			"hunter lands on %s" % step.name)
	var copper := level.landscape.equipment_chests.filter(func(chest): return chest.loot_rank == 3)
	check(copper.size() == 1, "floatstone path has a copper chest")
	if copper.size() == 1:
		await jump_to(hunter, copper[0].global_position.x)
		level._interact()
		check(hunter.is_on_floor() and copper[0].opened, "hunter jumps to the flower ledge and opens its chest")


func painted_instance(layer: TileMapLayer, source_id: int, tile_id: int) -> Node2D:
	var cells := layer.get_used_cells_by_id(source_id, Vector2i.ZERO, tile_id)
	if cells.size() != 1:
		return null
	var source := layer.tile_set.get_source(source_id) as TileSetScenesCollectionSource
	var packed := source.get_scene_tile_scene(tile_id)
	for child in layer.get_children(true):
		if child is Node2D and child.position == layer.map_to_local(cells[0]) and child.scene_file_path == packed.resource_path:
			return child
	return null


func jump_to(hunter: Hunter, target_x: float) -> void:
	Input.action_press("hunt_jump")
	Input.action_press("hunt_right")
	await physics_frame
	await physics_frame
	Input.action_release("hunt_jump")
	for frame in 90:
		if hunter.position.x >= target_x - 3.0:
			Input.action_release("hunt_right")
		if hunter.is_on_floor():
			break
		await physics_frame
	Input.action_release("hunt_right")


func check_route(level: Vault) -> void:
	var hunter := level.hunter
	var terrain := level.terrain
	var targets: Array[Vector2] = [Vector2(560, 540), Vector2(1960, 300),
		Vector2(940, 60), Vector2(1900, -180), Vector2(2328, -420)]
	# Isolate traversal; enemy AI and trap timing are covered separately.
	for enemy in level.enemies:
		enemy.set_physics_process(false)
	for tile in level.get_node("Landscape/Traps").get_children(true):
		tile.set_physics_process(false)
	for target: Vector2 in targets:
		var dir := signf(target.x - hunter.position.x)
		var move := "hunt_right" if dir > 0 else "hunt_left"
		Input.action_press(move)
		for i in 1150:
			if absf(hunter.position.x - target.x) < 12:
				break
			if hunter.position.y > target.y + 40:
				break
			var forward := terrain.local_to_map(Vector2(hunter.position.x + dir * 22, target.y + 2))
			if hunter.is_on_floor() and (terrain.get_cell_source_id(forward) < 0 or hunter.is_on_wall()):
				Input.action_press("hunt_jump")
			await physics_frame
			Input.action_release("hunt_jump")
		Input.action_release(move)
		print("walk ", target, " reached ", hunter.position)
		if absf(hunter.position.x - target.x) > 15 or hunter.position.y > target.y + 40:
			check(false, "failed to reach waypoint %s" % target)
			return
		if target == targets.back():
			var exit_door := level.landscape.portals[0] as Vault.Door
			check(exit_door.can_reach(hunter), "continuous traversal from camp to interactable exit")
			return
		Input.action_press("hunt_climb_up")
		for i in 230:
			await physics_frame
			if hunter.position.y <= target.y - 245:
				break
		Input.action_release("hunt_climb_up")
		print("climb ", hunter.position)
		if hunter.position.y > target.y - 239:
			check(false, "failed to reach waypoint %s" % target)
			return
		Input.action_press("hunt_jump")
		await physics_frame
		await physics_frame
		Input.action_release("hunt_jump")
