extends SceneTree

const Ruins := preload("res://scripts/scene/ruins.gd")

var failed := false


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	change_scene_to_file("res://scenes/ruins.tscn")
	await scene_changed
	var level: Ruins = current_scene
	check(not InputMap.has_action("hunt_equip"), "F equip action was removed")
	level._set_gear_open(true)
	await process_frame
	await process_frame
	check(level.soul_slot_buttons.size() == 3, "three soul slots appear in gear")
	var armor_box := level.gear_slot_images["身體"].get_parent() as Control
	var soul_gap := level.soul_slot_buttons[0].get_global_rect().position.x - armor_box.get_global_rect().end.x
	check(soul_gap >= 32.0, "soul column has extra spacing to the right of armor")
	for button in level.soul_slot_buttons:
		var frame := button.get_theme_stylebox("disabled") as StyleBoxFlat
		check(button.visible and button.icon == null and button.text.is_empty()
			and button.size.x == button.size.y and frame != null and frame.border_width_left > 0,
			"empty soul slot is a visible square frame without a number")
	level._set_gear_open(false)
	var legacy := level._checkpoint_state().duplicate(true)
	legacy.erase("soul_slots")
	legacy["souls"] = ["spider", "lizard"]
	legacy["equipped_soul"] = "lizard"
	level._restore_camp(legacy)
	check(level._first_item("spider") > 0 and level._first_item("hunter_knife") > 0
		and level.hunter.equipped_souls == ["lizard"],
		"legacy checkpoint restores both items and the active soul")

	level._set_gear_open(true)
	select_item(level, "spider")
	press_e(level)
	check(level.hunter.equipped_souls == ["lizard", "spider"]
		and level.soul_slot_buttons[0].icon != null and level.soul_slot_buttons[1].icon != null,
		"E equips a second soul and both icons appear")
	check(not level.gear_armor.visible and level.destroy_item.disabled, "soul details omit armor and protect the item")

	for id in ["test_third_soul", "test_fourth_soul"]:
		Ruins.Bestiary.creatures[id] = {"soul": Ruins.Bestiary.soul("lizard")}
		check(level._grant_equipment(id), "added fixture " + id)
	level._refresh_gear(level._first_item("test_third_soul"))
	press_e(level)
	select_item(level, "test_fourth_soul")
	check(level.gear_apply.disabled, "a fourth soul is blocked when all slots are full")
	press_e(level)
	level._apply_gear()
	check(level.hunter.equipped_souls == ["lizard", "spider", "test_third_soul"],
		"the equip operation enforces the three-item limit")

	level.soul_slot_buttons[1].pressed.emit()
	press_e(level)
	check(level.soul_slots[1] == 0 and level.soul_slot_buttons[1].icon == null
		and level._first_item("spider") > 0, "selecting a slot and pressing E unequips it into the bag")
	var checkpoint := level._checkpoint_state()
	var saved_slots: Array = checkpoint.soul_slots.duplicate()
	level.soul_slots.fill(0)
	level._restore_camp(checkpoint.duplicate(true))
	level._refresh_gear(0)
	check(level.soul_slots == saved_slots and level.hunter.equipped_souls == ["lizard", "test_third_soul"]
		and level.soul_slot_buttons[1].icon == null and level.soul_slot_buttons[2].icon != null,
		"checkpoint round trip preserves equipped souls and empty slot positions")
	quit(1 if failed else 0)


func select_item(level: Ruins, id: String) -> void:
	var index := level.gear_uids.find(level._first_item(id))
	level.gear_list.select(index)
	level._show_gear(index)


func press_e(level: Ruins) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_E
	event.pressed = true
	level._input(event)


func check(condition: bool, message: String) -> void:
	print("%s %s" % ["PASS" if condition else "FAIL", message])
	failed = failed or not condition
