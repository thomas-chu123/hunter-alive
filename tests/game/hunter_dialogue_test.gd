extends SceneTree

const Ruins := preload("res://scripts/scene/ruins.gd")
const Balloon := preload("res://scripts/ui/npc_dialogue_balloon.gd")

var failures := 0


func _initialize() -> void:
	run_checks.call_deferred()


func check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
	print("%s %s" % ["PASS" if condition else "FAIL", description])


func load_ruins(path: String) -> Ruins:
	var ruins := (load(path) as PackedScene).instantiate() as Ruins
	root.add_child(ruins)
	current_scene = ruins
	return ruins


func wait_for_physics() -> void:
	for frame in range(24):
		await physics_frame


func check_dialogue(ruins: Ruins, cue: String, expected_lines: int) -> void:
	await wait_for_physics()
	var balloon := ruins.npc_balloon as Balloon
	check(ruins.heard_hunter_thoughts.has(cue) and is_instance_valid(balloon),
		"%s opens from its scene marker" % cue)
	if not is_instance_valid(balloon):
		return

	check(not ruins.hunter.is_physics_processing(), "%s locks hunter movement" % cue)
	var line := await Ruins.HUNTER_DIALOGUE.get_next_dialogue_line(cue)
	var line_count := 0
	while line != null and line_count < expected_lines:
		check(balloon.dialogue_line != null and balloon.dialogue_line.id == line.id
			and line.character == "獵人" and not line.text.is_empty() and line.responses.is_empty(),
			"%s shows hunter thought %d" % [cue, line_count + 1])
		line_count += 1
		var next_id := line.next_id
		line = await Ruins.HUNTER_DIALOGUE.get_next_dialogue_line(next_id)
		await balloon.next(next_id)
	check(line_count == expected_lines and line == null, "%s reaches its ending" % cue)
	await wait_for_physics()
	check(not is_instance_valid(ruins.npc_balloon) and ruins.hunter.is_physics_processing(),
		"%s restores movement and plays once when staying in range" % cue)


func run_checks() -> void:
	var ruins := load_ruins("res://scenes/ruins/ruins.tscn")
	await check_dialogue(ruins, "awakening", 4)
	var layer := ruins.get_node("HunterThoughts") as TileMapLayer
	check(not layer.visible and layer.get_child_count() == 0, "painted triggers are invisible and have no child nodes")
	check(ruins.hunter_thoughts == {Vector2(950, 540): "awakening", Vector2(1100, 540): "stone_passage",
		Vector2(2040, 340): "temple_overlook"}, "painted cells preserve all original trigger positions")
	for i in layer.tile_set.get_patterns_count():
		var pattern := layer.tile_set.get_pattern(i)
		layer.set_pattern(Vector2i(-1, -1), pattern)
		check(Ruins.HUNTER_DIALOGUE.cues.has(layer.get_cell_tile_data(Vector2i(-1, -1)).get_custom_data("dialogue_cue")),
			"%s palette pattern paints a valid dialogue tile" % pattern.resource_name)
	for point in ruins.hunter_thoughts:
		var cue := ruins.hunter_thoughts[point]
		if cue == "awakening":
			continue
		ruins.hunter.global_position = point + Vector2.UP * 8
		ruins.hunter.velocity = Vector2.ZERO
		await check_dialogue(ruins, cue, 2)
	ruins.free()

	set_meta(Ruins.CampSave.RESTORE_META, {})
	ruins = load_ruins("res://scenes/ruins/ruins.tscn")
	await wait_for_physics()
	check(not is_instance_valid(ruins.npc_balloon) and ruins.heard_hunter_thoughts.has("awakening"),
		"loading a camp skips the introductory dialogue")
	ruins.free()

	ruins = load_ruins("res://scenes/ruins/ruins_1.tscn")
	var village_point := Vector2(50, 540)
	check(ruins.hunter_thoughts.get(village_point) == "awakening", "ruins_1 loads the painted tile beside the villager")
	ruins.hunter.global_position = village_point + Vector2.UP * 8
	await check_dialogue(ruins, "awakening", 4)
	ruins.free()

	ruins = load_ruins("res://scenes/ruins/ruins_2.tscn")
	check(ruins.hunter_thoughts.is_empty(), "unpainted stage starts without entry triggers")
	ruins.free()
	print("Hunter dialogue failures: %d" % failures)
	quit(failures)
