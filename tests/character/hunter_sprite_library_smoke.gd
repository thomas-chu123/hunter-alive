extends SceneTree

const Armory := preload("res://scripts/game/ruin_armory.gd")
const Equipment := preload("res://scripts/game/ruin_equipment.gd")
const Sprites := preload("res://scripts/character/hunter_sprites.gd")
const Art := preload("res://scripts/character/hunter_weapon_art.gd")
const HunterAnimation := preload("res://scripts/character/hunter_animation.gd")

var checked := 0
var failures := 0


func _initialize() -> void:
	check_melee_pose()
	check_strip("roll", Sprites.ROLL_SHEET, Sprites.ROLL_SIZE, Sprites.ROLL_ORIGIN, Sprites.ROLL_FRAMES)
	check_strip("sprint launch", Sprites.SPRINT_START_SHEET, Sprites.SPRINT_START_SIZE,
		Sprites.SPRINT_START_ORIGIN, Sprites.SPRINT_START_FRAMES)
	var crouch_walk: Texture2D = HunterAnimation.FRAMES["crouch_walk"]
	var crouch_cell := Vector2i(HunterAnimation.FRAME_WIDTH, HunterAnimation.FRAMES["crouch"].get_height())
	check_strip("crouch walk", crouch_walk, crouch_cell,
		Vector2(crouch_cell.x * 0.5, 165), HunterAnimation.FRAME_COUNT)
	var weapons: Array = Equipment.STARTING_WEAPONS + ["ember_staff"] + Armory.WEAPONS.keys()
	for weapon: String in weapons:
		var count := Sprites.attack_frames(weapon)
		for atlas: String in Sprites.MOTION_ATLASES:
			var actions: Array = Sprites.MOTION_ATLASES[atlas].duplicate()
			if atlas == "reaction" and count == Sprites.MOTION_FRAMES:
				actions.append("attack")
			check_sheet(weapon, atlas, Sprites.MOTION_SIZE, actions, Sprites.MOTION_FRAMES)
		if count == Sprites.MOTION_FRAMES:
			print("%s sprite set checked" % weapon)
			continue
		var attacks := {}
		for crouching in [false, true]:
			for step in range(1, 4 if weapon == "fang_dagger" else 2):
				var action := Sprites.attack_action(weapon, crouching, step)
				attacks[action] = true
		for action: String in attacks:
			check_sheet(weapon, action, Sprites.ATTACK_SIZE, [action], count)
		print("%s sprite set checked" % weapon)
	print("%d sheets checked, %d failures" % [checked, failures])
	quit(1 if failures else 0)


func check_strip(name: String, texture: Texture2D, cell: Vector2i, origin: Vector2, count: int) -> void:
	checked += 1
	var image := texture.get_image()
	if image.get_size() != Vector2i(cell.x * count, cell.y):
		fail("%s sheet must contain %d equal cells" % [name, count])
		return
	var prior_failures := failures
	var unique := {}
	var padding := Rect2i(Vector2i.ONE, cell - Vector2i(2, 2))
	for frame in count:
		var pose := image.get_region(Rect2i(Vector2i(frame * cell.x, 0), cell))
		var bounds := pose.get_used_rect()
		if not bounds.has_area() or not padding.encloses(bounds):
			fail("%s frame %d is empty or clipped" % [name, frame])
		if absf(bounds.end.y - origin.y) > 4.0:
			fail("%s frame %d does not align with the ground anchor" % [name, frame])
		unique[hash(pose.get_data())] = true
	if unique.size() != count:
		fail("%s sheet contains duplicated poses" % name)
	if failures == prior_failures:
		print("PASS %d distinct %s frames share a ground anchor" % [count, name])


func check_melee_pose() -> void:
	for weapon: String in Art.MELEE_SWINGS:
		var release := Art.release_point(weapon, false)
		var ready_angle: float = Art.WEAPONS[weapon][3]
		var strike_angle: float = Art.MELEE_SWINGS[weapon][0]
		var ready := Art.melee_pose(0.0, release, ready_angle, strike_angle)
		var raised := Art.melee_pose(release * 0.50, release, ready_angle, strike_angle)
		var strike := Art.melee_pose(release, release, ready_angle, strike_angle)
		var recovered := Art.melee_pose(1.0, release, ready_angle, strike_angle)
		var elbow: Vector2 = raised[0]
		var grip: Vector2 = raised[1]
		if grip.y >= 20.0 or grip.y >= elbow.y or elbow.x >= Art.RIGHT_SHOULDER.x:
			fail("%s does not wind up with the right elbow bent and the grip overhead" % weapon)
		elif strike[1].x <= Art.RIGHT_SHOULDER.x or not is_equal_approx(strike[2], strike_angle):
			fail("%s does not swing the grip forward at release" % weapon)
		elif not recovered[0].is_equal_approx(ready[0]) or not recovered[1].is_equal_approx(ready[1]) \
				or not is_equal_approx(recovered[2], ready[2]):
			fail("%s does not return the grip to its ready position" % weapon)
		else:
			print("PASS %s right-hand windup, release and recovery" % weapon)


func check_sheet(weapon: String, atlas: String, cell_size: Vector2i, actions: Array, frames: int) -> void:
	checked += 1
	var path := "%s/%s/%s.png" % [Sprites.ROOT, weapon, atlas]
	if not ResourceLoader.exists(path, "Texture2D"):
		fail("Missing sheet %s" % path)
		return
	var texture := load(path) as Texture2D
	var image := texture.get_image()
	var required_size := cell_size * Vector2i(Sprites.COLUMNS, Sprites.ROWS)
	if image.get_size() != required_size:
		fail("Wrong size for %s" % path)
		return
	var padding := Rect2i(Vector2i.ONE, cell_size - Vector2i(2, 2))
	for frame in range(Sprites.COLUMNS * Sprites.ROWS):
		var cell := Vector2i(frame % Sprites.COLUMNS, floori(float(frame) / Sprites.COLUMNS))
		var pose := image.get_region(Rect2i(cell * cell_size, cell_size))
		var bounds := pose.get_used_rect()
		if frame >= actions.size() * frames:
			if bounds.has_area():
				fail("Unused cell is not empty: %s frame %d" % [path, frame])
		elif not bounds.has_area() or not padding.encloses(bounds):
			fail("Empty frame or missing transparent margin: %s frame %d" % [path, frame])
	for index in range(actions.size()):
		var unique := {}
		for offset in range(frames):
			var frame := index * frames + offset
			var cell := Vector2i(frame % Sprites.COLUMNS, floori(float(frame) / Sprites.COLUMNS))
			unique[hash(image.get_region(Rect2i(cell * cell_size, cell_size)).get_data())] = true
		if actions[index] != "idle" and unique.size() < 2:
			fail("No change in pose: %s %s" % [path, actions[index]])


func fail(message: String) -> void:
	failures += 1
	print("FAIL %s" % message)
