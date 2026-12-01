extends SceneTree

const Ruins := preload("res://scripts/scene/ruins.gd")
const Save := preload("res://scripts/game/camp_save.gd")

var failures := 0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	change_scene_to_file("res://scenes/ruins/ruins.tscn")
	await scene_changed
	var level: Ruins = current_scene
	level.hunter.global_position = level.landscape.campfires[0].global_position
	await frames(24)
	Input.action_press("hunt_interact")
	await frames(2)
	Input.action_release("hunt_interact")
	check(level.camp_menu.visible and not level.workshop_menu.visible and not level.shop_menu.visible
		and not level.owned_equipment.has("linen_hood"), "camp only opens its rest and save controls")
	level.hunter.health = 1
	level.materials = 1
	var camp_buttons := level.camp_menu.find_children("*", "Button", true, false)
	check(camp_buttons.size() == 2 and camp_buttons.has(level.camp_rest)
		and camp_buttons.has(level.camp_leave), "camp has one save action and one return action")
	check(level.camp_rest.has_focus(), "opening camp focuses Rest and Save")
	await enter()
	check(level.hunter.health == level.hunter.max_health() and level.camp_menu.visible,
		"Rest and Save restores health and keeps the camp open")
	check(Save.read().get("state", {}).get("materials", 0) == 1
		and level.camp_stock.text.contains("已保存營火進度"), "Rest and Save writes and confirms the checkpoint")
	level.camp_leave.grab_focus()
	await enter()
	check(not level.camp_menu.visible and level.hunter.is_physics_processing(), "return button resumes exploration")
	level._set_workshop_open(true)
	var growth := level.workshop_level_up.get_parent()
	var smithy := level.workshop_knife.get_parent()
	check(growth != smithy and growth != level.camp_rest.get_parent() and smithy == level.workshop_bow.get_parent()
		and smithy == level.forge_fang.get_parent() and smithy != level.workshop_items.get_parent(),
		"character growth, weapon modification and equipment ranks have distinct sections")
	var divider := level.camp_menu.find_child("CampDivider", true, false) as TextureRect
	check(divider.texture == preload("res://assets/ui/camp/ember_divider.png")
		and level.camp_rest.icon == preload("res://assets/ui/camp/hearth.png")
		and level.workshop_level_up.icon == preload("res://assets/ui/camp/growth.png"), "camp uses its own divider and two illustrated symbols")
	for button: Button in [level.camp_rest, level.workshop_level_up, level.workshop_knife, level.workshop_rank_up, level.camp_leave]:
		check(button.get_theme_stylebox("normal") is StyleBoxTexture, "raised button artwork on " + button.text)
	level._grant_equipment("ember_staff")
	level.soul_balance = 26
	level.materials = 4
	level._update_workshop()
	await frames(36)

	var inventory := level.workshop_items
	var item_index := inventory.item_count - 1
	check(inventory.get_item_icon(item_index) != null, "workshop displays ranked equipment artwork")
	if DisplayServer.get_name() == "headless":
		inventory.select(item_index)
		inventory.item_selected.emit(item_index)
	else:
		var pointer := InputEventMouseButton.new()
		pointer.position = inventory.get_global_transform_with_canvas() * inventory.get_item_rect(item_index, false).get_center()
		pointer.button_index = MOUSE_BUTTON_LEFT
		pointer.pressed = true
		root.push_input(pointer, true)
		pointer = pointer.duplicate()
		pointer.pressed = false
		root.push_input(pointer, true)
	check(level.workshop_selection.text == "+1 餘火魔法杖"
		and inventory.get_item_text(item_index) == "+1 餘火魔法杖"
		and inventory.get_item_tooltip(item_index) == "+1 餘火魔法杖"
		and level.workshop_rank_up.text == "+1 → +2　花費 10 魂", "workshop uses numeric ranks for the tile, tooltip and upgrade action")
	await frames(44)
	level.workshop_rank_up.grab_focus()
	await enter()
	check(level.workshop_selection.text == "+2 餘火魔法杖" and level.soul_balance == 16,
		"upgrading the selected tile refreshes its rank and soul cost")
	await frames(45)
	for rank in range(3, 6):
		level._grant_equipment("ember_staff", rank, true)
	level._update_workshop()
	for rank in range(3, 6):
		check(inventory.get_item_text(item_index + rank - 2) == "+%d 餘火魔法杖" % rank,
			"workshop shows the numeric name for rank %d" % rank)
	inventory.select(inventory.item_count - 1)
	inventory.item_selected.emit(inventory.item_count - 1)
	check(level.workshop_rank_up.disabled and level.workshop_rank_up.text == "已達 +5", "max rank uses numeric text")
	await frames(40)
	var base_level := level.hunter.level
	var base_weapon := level.hunter.knife_level
	level.workshop_level_up.grab_focus()
	await enter()
	check(level.hunter.level == base_level + 1 and level.hunter.knife_level == base_weapon
		and level.soul_balance == 6 and level.materials == 4, "growth spends souls and raises only character level")
	level.workshop_knife.grab_focus()
	await enter()
	check(level.hunter.knife_level == base_weapon + 1 and level.hunter.level == base_level + 1
		and level.materials == 2 and level.soul_balance == 6, "weapon modification spends materials independently")
	level.workshop_leave.grab_focus()
	await enter()
	check(not level.workshop_menu.visible and level.hunter.is_physics_processing(), "leaving the workshop resumes exploration")

	level.hunter.select_weapon("ember_staff")
	level.camera.zoom = Vector2.ONE * 2.45
	level.camera.position.y = -89
	level.camera.position_smoothing_enabled = false
	await frames(65)
	Input.action_press("hunt_attack")
	for frame in range(60):
		await physics_frame
		if not level.arrows.is_empty():
			break
	Input.action_release("hunt_attack")
	check(not level.arrows.is_empty(), "redrawn staff still releases a projectile")
	await frames(43)
	level.hit_effects.clear()
	if DisplayServer.get_name() != "headless":
		for enemy in level.enemies:
			enemy.queue_free()
		root.get_node("GameMusic").play_region(-1)
		await frames(76)
	quit(1 if failures else 0)


func enter() -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_ENTER
	key.pressed = true
	root.push_input(key)
	await process_frame
	key = key.duplicate()
	key.pressed = false
	root.push_input(key)


func frames(count: int) -> void:
	for index in range(count):
		await process_frame


func check(condition: bool, message: String) -> void:
	print("%.2fs %s %s" % [Engine.get_process_frames() / 60.0, "PASS" if condition else "FAIL", message])
	if not condition:
		failures += 1
