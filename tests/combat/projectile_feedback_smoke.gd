extends SceneTree

const Ruins := preload("res://scripts/scene/ruins.gd")

var level: Ruins
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	change_scene_to_file("res://scenes/ruins.tscn")
	await scene_changed
	level = current_scene
	for enemy in level.enemies:
		enemy.queue_free()
	level.enemies.clear()
	level.hunter.position = Vector2(1120, 539)
	level.camera.zoom = Vector2.ONE * 2.6
	level.camera.position.y = -94
	level.camera.position_smoothing_enabled = false
	level._grant_equipment("ember_staff")
	level.hunter.select_weapon("ember_staff")
	if "--ember-sustain" in OS.get_cmdline_user_args():
		await check_sustained_casting()
		quit(1 if failures else 0)
		return
	level._add_monster("lizard", 1250)
	var target = level.enemies.back()
	target.set_physics_process(false)
	await frames(34)

	var health: int = target.health
	var mana := level.hunter.mana
	await attack()
	var start: Vector2 = level.arrows.front().at
	await frames(1)
	var next: Vector2 = level.arrows.front().at
	check(next.x > start.x and next.y == start.y and level.hunter.mana == mana - 1, "rightward fireball keeps its release height and spends one mana")
	await frames(7)
	check(target.health == health - 3 and level.hit_effects.explosions.size() == 1
		and level.hit_effects.fire_voice.playing, "enemy impact applies damage and triggers one explosion with sound")
	await frames(48)

	var wall := StaticBody2D.new()
	wall.position = Vector2(1010, 484)
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(12, 60)
	collider.shape = shape
	wall.add_child(collider)
	var marker := Polygon2D.new()
	marker.polygon = PackedVector2Array([Vector2(-6, -30), Vector2(6, -30), Vector2(6, 30), Vector2(-6, 30)])
	marker.color = Color("#786657")
	wall.add_child(marker)
	level.add_child(wall)
	level.hunter.facing = -1.0
	await attack()
	var left: Vector2 = level.arrows.front().at
	await frames(1)
	var later: Vector2 = level.arrows.front().at
	check(later.x < left.x and later.y == left.y, "leftward fireball also travels horizontally")
	await frames(7)
	check(level.arrows.is_empty() and level.hit_effects.explosions.size() == 1
		and level.hit_effects.fire_voice.playing, "terrain removes the fireball and triggers one audible explosion")
	await frames(48)

	wall.position.x = level.hunter.position.x - 33.0
	await frames(3)
	await attack()
	await frames(2)
	check(level.arrows.is_empty() and level.hit_effects.explosions.size() == 1,
		"a wall between the caster and staff tip still blocks the fireball")
	await frames(48)
	level.hunter.facing = 1.0
	level.hunter.select_weapon("hunter_bow")
	await frames(36)
	check(not level.hit_effects.bow_voice.playing, "equipping a bow does not play the release sound")
	await attack()
	check(level.arrows.size() == 1 and level.hit_effects.bow_voice.playing, "bow plays a release sound as the arrow appears")
	await frames(48)
	level.hit_effects.clear()
	if DisplayServer.get_name() == "headless":
		OS.delay_msec(250)
	else:
		root.get_node("GameMusic").play_region(-1)
		await frames(64)
	quit(1 if failures else 0)


func check_sustained_casting() -> void:
	var hunter := level.hunter
	hunter.position = Vector2(1260, 539)
	level.notice_left = 0.0
	var casts: Array[float] = []
	hunter.cast.connect(func(_origin: Vector2, direction: float, weapon: String, _projectile_count: int) -> void:
		if weapon == "ember_staff":
			casts.append(direction))
	await frames(30)
	Input.action_press("hunt_attack")
	var casts_at_depletion := -1
	for tick in range(440):
		await physics_frame
		if hunter.mana == 0 and casts_at_depletion < 0:
			casts_at_depletion = casts.size()
			print("Mana reached zero at frame %d after %d casts" % [Engine.get_process_frames(), casts_at_depletion])
		if tick == 365:
			hunter.facing = -1.0
	Input.action_release("hunt_attack")
	check(casts_at_depletion >= 0 and casts.size() > casts_at_depletion and casts.size() >= 10,
		"held attack casts %d fireballs and resumes after mana reaches zero" % casts.size())
	check(casts.has(1.0) and casts.has(-1.0), "fireballs release from the staff in both directions")
	await frames(250)
	check(hunter.mana == hunter.MAX_MANA, "mana returns to full without a campfire")


func attack() -> void:
	Input.action_press("hunt_attack")
	for index in range(30):
		await process_frame
		if not level.arrows.is_empty():
			break
	Input.action_release("hunt_attack")


func frames(count: int) -> void:
	for index in range(count):
		await process_frame


func check(passed: bool, message: String) -> void:
	print("%.2fs %s %s" % [Engine.get_process_frames() / 60.0, "PASS" if passed else "FAIL", message])
	if not passed:
		failures += 1
