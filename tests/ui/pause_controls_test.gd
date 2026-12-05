extends SceneTree

const Ruins := preload("res://scripts/scene/ruins.gd")

var failed := false


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var ruins := load("res://scenes/ruins.tscn").instantiate() as Ruins
	change_scene_to_node(ruins)
	await scene_changed
	await key(KEY_ESCAPE)
	check(ruins.pause_menu.visible, "Esc opens pause after startup")
	await click(ruins.pause_controls_button)
	check(ruins.pause_controls.is_visible_in_tree() and not ruins.pause_options.is_visible_in_tree()
		and not ruins.hunter.is_physics_processing(), "Controls opens a dedicated page while the game stays paused")
	var controls := ruins.pause_controls_back.get_parent().get_child(1) as Label
	check(controls.text.split("\n", false).size() == 12 and controls.text.contains("Esc"),
		"Controls lists all 12 bindings on separate lines")
	check(ruins.pause_controls.size.y > controls.size.y
		and root.get_visible_rect().encloses(ruins.pause_controls.get_global_rect()),
		"Controls card fits inside the viewport")
	await click(ruins.pause_controls_back)
	check(ruins.pause_options.is_visible_in_tree() and ruins.pause_controls_button.has_focus(),
		"Back restores pause options and focus")
	await click(ruins.pause_controls_button)
	await key(KEY_ESCAPE)
	check(ruins.pause_menu.visible and not ruins.pause_controls.visible
		and not ruins.hunter.is_physics_processing(), "Esc returns from Controls to pause options")
	await key(KEY_ESCAPE)
	check(not ruins.pause_menu.visible, "Esc closes pause after startup")
	quit(int(failed))


func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event, true)
	await process_frame
	event = event.duplicate()
	event.pressed = false
	root.push_input(event, true)
	await process_frame


func click(button: Button) -> void:
	await process_frame
	var point := button.get_global_transform_with_canvas() * (button.size * 0.5)
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion, true)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = point
	event.pressed = true
	root.push_input(event, true)
	await process_frame
	event = event.duplicate()
	event.pressed = false
	root.push_input(event, true)
	await process_frame


func check(condition: bool, message: String) -> void:
	failed = failed or not condition
	print("%s %s" % ["PASS" if condition else "FAIL", message])
