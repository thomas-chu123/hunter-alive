extends SceneTree

const Campaign := preload("res://scripts/game/campaign.gd")
const Entry := preload("res://scripts/scene/entry_level.gd")
const Save := preload("res://scripts/game/camp_save.gd")
const Level := preload("res://scripts/scene/ruins.gd")
const Vault := preload("res://scripts/scene/temple_vault.gd")

var failures := 0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	check(Campaign.scene_path({"region": 2}) == Campaign.SCENES[Campaign.Region.COURT],
		"older saves without a stage resume at their region entrance")
	check(Campaign.scene_path({"region": -1, "stage": 99}) == Campaign.SCENES[Campaign.Region.TEMPLE],
		"invalid checkpoint location falls back to the ruins")
	change_scene_to_file(Campaign.TITLE_SCENE)
	await scene_changed
	if not check(Save.read().is_empty(), "test profile starts without a checkpoint"):
		quit(1)
		return
	current_scene._new_game()
	await scene_changed
	var entry := current_scene as Entry
	if not check(entry != null and entry.scene_file_path == Campaign.ENTRY_SCENE,
			"New Game opens the forest entry"):
		quit(1)
		return
	check(Campaign.scene_path(Save.read().state) == Campaign.ENTRY_SCENE,
		"a new checkpoint resumes at the forest entry")
	var entry_exit := entry.landscape.portals[0] as Level.Door
	if not check(entry_exit != null and entry_exit.scene_exit, "forest entry has an interactive exit"):
		quit(1)
		return
	entry.materials = 3
	move_to_exit(entry)
	entry.hunter.global_position += Vector2(-34, 0)
	entry._interact()
	if not check(entry_exit.motion != null, "forest entry exit plays the door animation"):
		quit(1)
		return
	await entry_exit.motion.finished
	if not await wait_for_region(Campaign.Region.TEMPLE):
		quit(1)
		return
	var level := current_scene as Level
	check(level is Vault and level.materials == 3, "forest entry leads to the vault and carries progress")
	check(Campaign.scene_path(Save.read().state) == Campaign.SCENES[Campaign.Region.TEMPLE],
		"clearing the entry saves the vault as the Continue destination")
	check(level.has_node("Landscape/NPC"), "the standalone forest retains its NPC layer")
	var background_props: TileMapLayer = level.get_node("Landscape/BackgroundProps")
	var wide_cave := Vector2i(121, 27)
	var cave := Vector2i(126, 3)
	check(background_props.get_cell_source_id(wide_cave) == 0
		and background_props.get_cell_alternative_tile(wide_cave) == 21
		and background_props.get_cell_source_id(cave) == 0
		and background_props.get_cell_alternative_tile(cave) == 20,
		"both forest cave entrances are painted in BackgroundProps")
	check(not level.has_node("Landscape/Caves")
		and not level.has_node("Landscape/OverlookDetails")
		and not level.has_node("Landscape/ForestEdges"),
		"the forest omits the retired scene nodes")
	var exit := level.landscape.portals[0] as Level.Door
	if not check(exit != null and exit.scene_exit, "forest exit is an interactive door"):
		quit(1)
		return
	level.hunter.global_position = exit.global_position + Vector2(-34, -8)
	level.hunter.velocity = Vector2.ZERO
	for frame in range(12):
		await physics_frame
	check(level.hunter.is_on_floor() and exit.can_reach(level.hunter),
		"the hunter can stand within reach of the upper ruins exit")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_E
	key.pressed = true
	Input.parse_input_event(key)
	for frame in range(3):
		await physics_frame
	key = key.duplicate() as InputEventKey
	key.pressed = false
	Input.parse_input_event(key)
	if not check(exit.motion != null, "forest exit plays the door animation"):
		quit(1)
		return
	await exit.motion.finished
	var interact := InputEventAction.new()
	interact.action = &"hunt_interact"
	interact.pressed = true
	if not await wait_for_region(Campaign.Region.CORRIDOR):
		quit(1)
		return
	level = current_scene as Level
	check(level.materials == 3 and level.hunter.is_physics_processing() and not level.completed,
		"one press enters the playable corridor with the hunter's progress")
	var gate := level.landscape.light_gates[0]
	var barrier: CollisionShape2D = gate.get_node("Collision")
	check(not barrier.disabled, "arrival keeps the corridor gate locked")

	var checkpoint: Dictionary = Save.read().get("state", {})
	check(checkpoint.get("stage") == 0 and checkpoint.get("region") == Campaign.Region.CORRIDOR,
		"ruins exit saves the corridor entrance")
	checkpoint["stage"] = 4
	checkpoint["materials"] = 17
	if not check(Save.write(checkpoint) == OK, "write a checkpoint from a removed numbered stage"):
		quit(1)
		return
	change_scene_to_file(Campaign.TITLE_SCENE)
	await scene_changed
	current_scene._continue()
	if not await wait_for_region(Campaign.Region.CORRIDOR):
		quit(1)
		return
	level = current_scene as Level
	move_to_exit(level)
	check(level.materials == 17, "Continue preserves progress when opening the region entrance")
	level._interact()
	check(not level.transitioning and level.notice_label.text == "先取得潮火提燈，才能照出出口。",
		"corridor exit stays locked without the lantern")
	gate = level.landscape.light_gates[0]
	barrier = gate.get_node("Collision")
	level.hunter.position = Vector2(1125, 539)
	level._drop("lantern", level.hunter.position.x)
	for frame in range(40):
		await physics_frame
	check(level.lantern_found and barrier.disabled and not gate.get_node("Bar").visible,
		"collecting the lantern opens the corridor's physical gate")
	level.hunter.global_position = level.landscape.portals[0].global_position + Vector2(-45, -4)
	level.hunter.velocity = Vector2.ZERO
	level.hunter.set_physics_process(true)
	for frame in range(12):
		await physics_frame
	check(level.hunter.is_on_floor() and level._near_legacy_exit() and level._near_equipment_chest() != null,
		"the hunter can stand within reach of both the corridor exit and the unopened chest")
	key = InputEventKey.new()
	key.physical_keycode = KEY_E
	key.pressed = true
	Input.parse_input_event(key)
	await physics_frame
	await physics_frame
	key = key.duplicate() as InputEventKey
	key.pressed = false
	Input.parse_input_event(key)
	if not await wait_for_region(Campaign.Region.VOLCANO):
		quit(1)
		return
	level = current_scene as Level
	check(level.materials == 17 and level.lantern_found and level.hunter.is_physics_processing(),
		"the hunter arrives in the playable caldera with corridor progress")
	checkpoint = Save.read().get("state", {})
	check(checkpoint.get("region") == Campaign.Region.VOLCANO and checkpoint.get("stage") == 0,
		"corridor exit saves the caldera entrance")
	change_scene_to_file(Campaign.TITLE_SCENE)
	await scene_changed
	current_scene._continue()
	if not await wait_for_region(Campaign.Region.VOLCANO):
		quit(1)
		return

	level = current_scene as Level
	if not check(level.landscape.portals.size() == 1 and level.landscape.portal_open,
			"the caldera arch is open"):
		quit(1)
		return
	level.hunter.global_position = level.landscape.portals[0].global_position + Vector2(34, -4)
	level.hunter.velocity = Vector2.ZERO
	for frame in range(12):
		await physics_frame
	level._update_hud()
	check(level.hunter.is_on_floor() and level._near_legacy_exit()
		and level.prompt_label.text == "E　前往埋碑內庭", "standing by the caldera arch shows the destination")
	key = InputEventKey.new()
	key.physical_keycode = KEY_E
	key.pressed = true
	Input.parse_input_event(key)
	await physics_frame
	await physics_frame
	key = key.duplicate() as InputEventKey
	key.pressed = false
	Input.parse_input_event(key)
	if not await wait_for_region(Campaign.Region.COURT):
		quit(1)
		return
	level = current_scene as Level
	check(level.materials == 17 and level.lantern_found and level.hunter.is_physics_processing(),
		"the hunter arrives in the playable court with caldera progress")
	checkpoint = Save.read().get("state", {})
	check(checkpoint.get("region") == Campaign.Region.COURT and checkpoint.get("stage") == 0,
		"the caldera exit saves the court entrance")
	change_scene_to_file(Campaign.TITLE_SCENE)
	await scene_changed
	current_scene._continue()
	if not await wait_for_region(Campaign.Region.COURT):
		quit(1)
		return
	level = current_scene as Level
	move_to_exit(level)
	level._interact()
	check(not level.completed, "court altar stays locked without the keeper defeat")
	level.keeper_felled = true
	level._interact()
	check(level.completed and level.end_screen.visible, "keeper defeat ends the demo")
	check(Save.read().get("state", {}).get("keeper_felled", false), "demo completion persists")
	root.push_input(interact, true)
	for frame in range(30):
		await process_frame
		if is_instance_valid(current_scene) and current_scene.scene_file_path == Campaign.TITLE_SCENE:
			break
	check(is_instance_valid(current_scene) and current_scene.scene_file_path == Campaign.TITLE_SCENE,
		"the ending returns to the title screen")
	quit(int(failures > 0))


func move_to_exit(level: Level) -> void:
	level.hunter.set_physics_process(false)
	level.hunter.global_position = level.landscape.portals[0].global_position


func wait_for_region(region: int) -> bool:
	for frame in range(30):
		await process_frame
		var level := current_scene as Level
		if is_instance_valid(level) and level.region == region:
			return check(level.stage == int(region == Campaign.Region.TEMPLE) and level.scene_file_path == Campaign.SCENES[region],
				"entered " + Campaign.IDS[region])
	return check(false, "entered " + Campaign.IDS[region])


func check(condition: bool, description: String) -> bool:
	if not condition:
		failures += 1
	print("%s %s" % ["PASS" if condition else "FAIL", description])
	return condition
