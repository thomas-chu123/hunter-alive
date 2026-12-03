extends SceneTree

const Balloon := preload("res://scripts/ui/npc_dialogue_balloon.gd")
const Level := preload("res://scripts/scene/ruins.gd")
const Progression := preload("res://scripts/game/ruin_progression.gd")

var failures := 0


func _initialize() -> void:
	run_checks.call_deferred()


func check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
	print("%s %s" % ["PASS" if condition else "FAIL", description])


func choose(ruins: Level, cue: String) -> DialogueLine:
	var greeting := await Level.NPC_DIALOGUE.get_next_dialogue_line(cue, [ruins])
	if greeting == null or greeting.responses.size() != 2:
		check(false, "%s has an action and a leave option" % cue)
		return null
	var result := await Level.NPC_DIALOGUE.get_next_dialogue_line(greeting.responses[0].next_id, [ruins])
	check(result != null and result.text == ruins.npc_feedback, "%s action runs through Dialogue Manager" % cue)
	return result


func talk_at_tile(ruins: Level, cue: String) -> Balloon:
	for cell in ruins.npc_layer.get_used_cells():
		var tile := ruins.npc_layer.get_cell_tile_data(cell)
		if tile.get_custom_data("dialogue_cue") != cue:
			continue
		ruins.hunter.global_position = ruins.npc_layer.to_global(ruins.npc_layer.map_to_local(cell))
		ruins.hunter.velocity = Vector2.ZERO
		for frame in range(3):
			await physics_frame
		var key := InputEventKey.new()
		key.physical_keycode = KEY_E
		key.pressed = true
		Input.parse_input_event(key)
		await physics_frame
		await process_frame
		key = key.duplicate()
		key.pressed = false
		Input.parse_input_event(key)
		var balloon := ruins.npc_balloon as Balloon
		check(is_instance_valid(balloon) and balloon.start_from_cue == cue, "physical E talks to " + cue)
		return balloon
	check(false, "scene has an authored tile for " + cue)
	return null


func open_service(ruins: Level, cue: String) -> void:
	var balloon := await talk_at_tile(ruins, cue)
	if is_instance_valid(balloon) and balloon.dialogue_line != null and balloon.dialogue_line.responses.size() == 2:
		await balloon.next(balloon.dialogue_line.responses[0].next_id)
	await process_frame
	await process_frame
	check(not is_instance_valid(ruins.npc_balloon) and not ruins.hunter.is_physics_processing(),
		cue + " transfers the world lock from dialogue to the service menu")


func check_service_placements() -> void:
	for area in Level.Campaign.IDS:
		var scene: PackedScene = load("res://scenes/%s/%s.tscn" % [area, area])
		var level := scene.instantiate() as Level
		# Use the current route's stage-gate contract for these base maps.
		level.stage = 1
		root.add_child(level)
		var layer := level.npc_layer
		var first_center := layer.to_global(layer.map_to_local(Vector2i.ZERO))
		var diagonal_center := layer.to_global(layer.map_to_local(Vector2i.ONE))
		check(diagonal_center - first_center == Vector2(20, 20), area + " keeps a 20 px NPC grid in the scene")
		var services := {}
		for cell in level.npc_layer.get_used_cells():
			var tile := level.npc_layer.get_cell_tile_data(cell)
			var cue: String = tile.get_custom_data("dialogue_cue")
			if cue not in ["bruno", "finn", "lia"]:
				continue
			level.hunter.global_position = level.npc_layer.to_global(level.npc_layer.map_to_local(cell))
			var terrain := level.landscape.get_node("Terrain") as TileMapLayer
			var ground := terrain.local_to_map(terrain.to_local(level.hunter.global_position + Vector2.DOWN))
			check(terrain.get_cell_source_id(ground) >= 0 and level._near_npc(level._find_door()) == tile,
				"%s %s has walkable ground and wins interaction at its feet" % [area, cue])
			services[cue] = true
		check(services.size() == 3, area + " has all three NPC services")
		level.free()


func run_checks() -> void:
	var scene: PackedScene = load("res://scenes/entry/entry.tscn")
	var ruins := scene.instantiate() as Level
	root.add_child(ruins)
	current_scene = ruins
	var layer := ruins.npc_layer
	var terrain: TileMapLayer = ruins.get_node("Landscape/Terrain")
	for cell in layer.get_used_cells():
		var tile := layer.get_cell_tile_data(cell)
		var cue: String = tile.get_custom_data("dialogue_cue")
		var feet := layer.to_global(layer.map_to_local(cell))
		var ground := terrain.local_to_map(terrain.to_local(feet + Vector2.DOWN))
		check(terrain.get_cell_source_id(ground) != -1 and layer.nearest_to(feet) == tile,
			"%s tile has ground and is selected at its feet" % cue)
	var atlas := layer.tile_set.get_source(0) as TileSetAtlasSource
	var cues := {}
	var sprite_sheet := atlas.texture.get_image()
	check(atlas.texture_region_size == Vector2i(320, 320) and sprite_sheet.get_size() == Vector2i(1600, 2880),
		"NPC TileSet uses a four-times-resolution animation atlas")
	for index in atlas.get_tiles_count():
		var coords := atlas.get_tile_id(index)
		var tile := atlas.get_tile_data(coords, 0)
		var region := atlas.get_tile_texture_region(coords)
		var sprite_bottom := sprite_sheet.get_region(region).get_used_rect().end.y
		var feet_offset := sprite_bottom - region.size.y / 2.0 - tile.texture_origin.y
		var cue: String = tile.get_custom_data("dialogue_cue")
		cues[cue] = true
		check(is_zero_approx(feet_offset), "%s sprite feet align with the interaction point" % cue)
		var greeting := await Level.NPC_DIALOGUE.get_next_dialogue_line(cue, [ruins])
		var display_name: String = tile.get_custom_data("npc_name")
		var npc_name := display_name.get_slice("｜", 0)
		var missing_glyph := false
		for character in npc_name:
			if not layer.name_font.has_char(character.unicode_at(0)):
				missing_glyph = true
				break
		check(greeting != null and greeting.character == npc_name and not npc_name.is_empty()
			and not greeting.text.is_empty() and not missing_glyph,
			"%s has a renderable nameplate that matches its dialogue speaker" % cue)
	check(cues.size() == 15 and atlas.get_tiles_count() == 15, "TileSet contains 15 unique NPCs")
	var palette := Level.NpcTileMap.new()
	palette.tile_set = layer.tile_set
	palette.scale = layer.scale
	root.add_child(palette)
	var pattern_cues := {}
	for index in palette.tile_set.get_patterns_count():
		var pattern := palette.tile_set.get_pattern(index)
		var cell := Vector2i(index, 0)
		palette.set_pattern(cell, pattern)
		var tile := palette.get_cell_tile_data(cell)
		check(pattern.get_used_cells() == [Vector2i.ZERO] and tile != null
			and pattern.resource_name == tile.get_custom_data("npc_name"),
			"NPC pattern %d stamps its named tile" % (index + 1))
		if tile != null:
			pattern_cues[tile.get_custom_data("dialogue_cue")] = pattern
	check(pattern_cues.size() == cues.size() and cues.keys().all(func(cue): return pattern_cues.has(cue)),
		"NPC patterns cover the complete roster")
	var first_tile := palette.get_cell_tile_data(Vector2i.ZERO)
	var first_feet := palette.to_global(palette.map_to_local(Vector2i.ZERO))
	check(palette.nearest_to(first_feet + Vector2.LEFT * 47.0) == first_tile
		and palette.nearest_to(first_feet + Vector2.LEFT * 48.0) == null,
		"NPC layer scale preserves the 48 px interaction cutoff")
	palette.free()
	check(layer.nearest_to(Vector2(-200, 540)) == null, "out-of-range interaction rejected")

	# Exercise the overlap even when the authored Lia tile is moved elsewhere.
	var door_test_cell := Vector2i(25, 27)
	layer.set_pattern(door_test_cell, pattern_cues["lia"])
	var lia_by_door := layer.to_global(layer.map_to_local(door_test_cell))
	var props := ruins.landscape.get_node("Props") as TileMapLayer
	var door_cell := props.local_to_map(props.to_local(lia_by_door + Vector2(40, 0)))
	props.set_cell(door_cell, 6, Vector2i.ZERO, 1)
	props.update_internals()
	ruins.hunter.global_position = lia_by_door
	var door := ruins._find_door()
	check(door != null, "Lia and the wooden door have overlapping interaction ranges")
	if door != null:
		ruins.hunter.global_position = door.global_position
		check(ruins._near_npc(ruins._find_door()) == null, "standing at the wooden door still selects the door")

	ruins.hunter.global_position = lia_by_door
	ruins.hunter.velocity = Vector2.ZERO
	await process_frame
	await process_frame
	check("莉亞" in ruins.prompt_label.text, "the interaction prompt names Lia beside the door")
	var interact_key := InputEventKey.new()
	interact_key.physical_keycode = KEY_E
	interact_key.pressed = true
	Input.parse_input_event(interact_key)
	await physics_frame
	await process_frame
	interact_key.pressed = false
	Input.parse_input_event(interact_key)
	var balloon := ruins.npc_balloon as Balloon
	check(is_instance_valid(balloon) and not ruins.hunter.is_physics_processing(), "physical E opens one balloon and locks gameplay")
	if is_instance_valid(balloon):
		check(not balloon.balloon.get_children().any(func(child: Node) -> bool: return child is Button),
			"NPC dialogue UI has no example banner")
		check(balloon.dialogue_line != null and balloon.dialogue_line.character == "莉亞", "the balloon displays Lia’s conversation")
		ruins._interact()
		check(ruins.npc_balloon == balloon, "repeat interaction keeps the same balloon")
		if balloon.dialogue_line != null and balloon.dialogue_line.responses.size() == 2:
			await balloon.next(balloon.dialogue_line.responses[1].next_id)
		await process_frame
	check(not is_instance_valid(ruins.npc_balloon) and ruins.hunter.is_physics_processing(), "leaving the dialogue unlocks gameplay")

	await open_service(ruins, "bruno")
	check(ruins.workshop_menu.visible and not ruins.camp_menu.visible and not ruins.shop_menu.visible
		and ruins.owned_equipment.has("linen_hood") and ruins.owned_equipment.has("hunter_wraps"),
		"Bruno opens the workshop and grants both starter armor pieces")
	ruins.workshop_leave.pressed.emit()
	await open_service(ruins, "bruno")
	check(ruins.inventory.size() == 4, "Bruno grants each starter armor piece once")
	ruins.workshop_leave.pressed.emit()

	var stock := ruins.inventory.size()
	var original_inventory := ruins.inventory.duplicate()
	while ruins.inventory.size() < Progression.bag_capacity(ruins.hunter.level):
		ruins.inventory.append({"uid": -1, "item": Level.NPC_GIFT, "rank": 1})
	await choose(ruins, "martha")
	check(not ruins.npc_gift_claimed, "full bag preserves the gift")
	ruins.inventory = original_inventory

	await choose(ruins, "martha")
	await choose(ruins, "martha")
	check(ruins.inventory.size() == stock + 1 and ruins._first_item(Level.NPC_GIFT) > 0, "gift adds exactly one item")
	ruins.soul_balance = 0
	await open_service(ruins, "finn")
	check(ruins.shop_menu.visible and not ruins.camp_menu.visible and not ruins.workshop_menu.visible,
		"Finn opens his buy and sell menu")
	var offers := ruins.shop_offers.duplicate()
	check(offers.size() == Level.SHOP_STOCK_SIZE and ruins.shop_buy_items.item_count == offers.size()
		and Array(offers).all(func(id): return Level.Equipment.catalog_ids().has(id) and offers.count(id) == 1)
		and ruins._shop_rank() == 1 and ruins.shop_buy_items.get_item_text(0).begins_with("+1 "),
		"Finn stocks five catalog items at +1 for a Lv.0 hunter")
	ruins.shop_buy.pressed.emit()
	check(ruins.shop_buy.disabled and ruins.inventory.size() == stock + 1 and ruins.shop_offers == offers,
		"insufficient funds preserves the bag and stock")
	ruins.shop_leave.pressed.emit()

	ruins.soul_balance = 8
	for index in range(Progression.bag_capacity(ruins.hunter.level) - ruins.inventory.size()):
		ruins._grant_equipment(Level.NPC_GIFT, 1, true)
	await open_service(ruins, "finn")
	ruins.shop_buy.pressed.emit()
	check(ruins.shop_buy.disabled and ruins.soul_balance == 8 and ruins.shop_offers == offers,
		"a full bag preserves payment and stock")
	ruins.shop_leave.pressed.emit()
	while ruins.inventory.size() > stock + 1:
		ruins._remove_inventory_item(int(ruins.inventory.back().uid))
	ruins.soul_balance = 0

	await choose(ruins, "ed")
	check(ruins.soul_balance == 0, "turn-in requires the letter")
	await choose(ruins, "pip")
	await choose(ruins, "pip")
	ruins._update_hud()
	check(ruins.letter_quest == Level.LetterQuest.CARRYING and "皮普" in ruins.status_flags.text, "acceptance puts the letter objective in the HUD")
	var active_checkpoint := ruins._checkpoint_state().duplicate(true)
	ruins.letter_quest = Level.LetterQuest.AVAILABLE
	ruins._restore_camp(active_checkpoint)
	check(ruins.letter_quest == Level.LetterQuest.CARRYING, "an active quest survives checkpoint restore")
	await choose(ruins, "ed")
	await choose(ruins, "ed")
	ruins._update_hud()
	check(ruins.letter_quest == Level.LetterQuest.DELIVERED and ruins.soul_balance == Level.LETTER_REWARD and "皮普" not in ruins.status_flags.text,
		"turn-in consumes the letter, clears the objective and pays once")
	await open_service(ruins, "finn")
	var previous_count := ruins.inventory.size()
	var purchased_uid := ruins.next_item_uid
	var purchased_id: String = ruins.shop_buy_items.get_item_metadata(0)
	ruins.shop_buy.pressed.emit()
	check(ruins.inventory.size() == previous_count + 1 and ruins.soul_balance == 0
		and ruins._inventory_item(purchased_uid).item == purchased_id
		and ruins._inventory_item(purchased_uid).rank == 1 and not ruins.shop_offers.has(purchased_id),
		"purchase spends eight souls and removes exactly one offer")
	var selling := ruins.shop_sell_items
	var found_purchase := false
	for index in selling.item_count:
		var uid: int = selling.get_item_metadata(index)
		check(not ruins._is_equipped(ruins._inventory_item(uid)), "Finn omits equipped item instances")
		if uid == purchased_uid:
			selling.select(index)
			found_purchase = true
	if found_purchase:
		ruins.shop_sell.pressed.emit()
	check(found_purchase and ruins.soul_balance == 2 and ruins._inventory_item(purchased_uid).is_empty()
		and ruins.inventory.size() == previous_count, "sale pays two souls and removes the selected copy")
	ruins.shop_leave.pressed.emit()
	var traded_checkpoint := ruins._checkpoint_state().duplicate(true)
	ruins.shop_offers.clear()
	ruins._restore_camp(traded_checkpoint)
	check(ruins.shop_offers.size() == offers.size() - 1 and not ruins.shop_offers.has(purchased_id),
		"remaining stock survives checkpoint restore")

	ruins.hunter.health = 1
	ruins.hunter.mana = 0
	var greeting := await Level.NPC_DIALOGUE.get_next_dialogue_line("lia", [ruins])
	check("3 枚魂幣" in greeting.responses[0].text, "Lia quotes the Lv.0 fee in dialogue")
	await choose(ruins, "lia")
	check(ruins.hunter.health == 1 and ruins.soul_balance == 2, "insufficient funds prevents healing")
	ruins.soul_balance = 12
	await choose(ruins, "lia")
	check(ruins.hunter.health == ruins.hunter.max_health() and ruins.hunter.mana == 0
		and ruins.soul_balance == 9, "Lv.0 full HP recovery costs three souls and preserves mana")
	await choose(ruins, "lia")
	check(ruins.soul_balance == 9, "Lia charges nothing at full health")
	ruins.hunter.level = 2
	ruins.hunter.health = 1
	await choose(ruins, "lia")
	check(ruins.hunter.health == ruins.hunter.max_health() and ruins.soul_balance == 0,
		"Lv.2 full HP recovery costs nine souls")
	await open_service(ruins, "finn")
	check(ruins._shop_rank() == 2 and ruins.shop_level == 2 and ruins.shop_offers.size() == offers.size()
		and ruins.shop_buy_items.get_item_text(0).begins_with("+2 "), "at Lv.2 Finn refreshes his stock at +2")
	ruins.shop_leave.pressed.emit()
	ruins.hunter.level = Progression.MAX_LEVEL
	await open_service(ruins, "finn")
	check(ruins._shop_rank() == Progression.MAX_RANK, "stock rank is capped at +5")
	ruins.shop_leave.pressed.emit()
	var saved := ruins._checkpoint_state().duplicate(true)
	ruins._restore_camp({})
	check(not ruins.npc_gift_claimed and ruins.letter_quest == Level.LetterQuest.AVAILABLE, "legacy checkpoints default to unclaimed gift and available quest")
	ruins._restore_camp(saved)
	check(ruins.npc_gift_claimed and ruins.letter_quest == Level.LetterQuest.DELIVERED, "gift and completed quest survive checkpoint restore")
	check_service_placements()
	print("NPC checks finished with %d failures" % failures)
	quit(1 if failures else 0)
