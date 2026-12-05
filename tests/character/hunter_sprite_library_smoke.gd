extends SceneTree

const Armory := preload("res://scripts/game/ruin_armory.gd")
const Equipment := preload("res://scripts/game/ruin_equipment.gd")
const Sprites := preload("res://scripts/character/hunter_sprites.gd")
const Art := preload("res://scripts/character/hunter_weapon_art.gd")

var checked := 0
var failures := 0


func _initialize() -> void:
	check_knife_atlas()
	check_clay_atlas()
	check_weapon_sources()
	print("%d active sheets checked, %d failures" % [checked, failures])
	quit(1 if failures else 0)


func check_weapon_sources() -> void:
	var weapons: Array = Equipment.STARTING_WEAPONS + ["ember_staff"] + Armory.WEAPONS.keys()
	for weapon: String in weapons:
		if not Art.WEAPONS.has(weapon):
			fail("No weapon rendering data for %s" % weapon)
		if Equipment.icon(weapon) == null:
			fail("No equipment texture for %s" % weapon)
		if weapon != "hunter_knife" and weapon not in Sprites.Clay.BOWS:
			var release := Art.release_point(weapon, false)
			if Sprites.Clay.attack_frame(weapon, release) != 2:
				fail("%s does not reach its shared strike pose at release" % weapon)
	print("%d equipped weapons checked" % weapons.size())


func check_knife_atlas() -> void:
	var size := Sprites.KNIFE_CELL_SIZE
	var anchor := Sprites.KNIFE_ORIGIN
	var counts := {
		"idle": 4, "walk": 4, "jump": 4, "glide": 4, "land": 4, "climb": 4,
		"crouch": 4, "hurt": 4, "crouch_walk": 4,
		"run": Sprites.KNIFE_STRIDE_FRAMES, "sprint": Sprites.KNIFE_STRIDE_FRAMES,
		"sprint_start": Sprites.SPRINT_START_FRAMES, "roll": Sprites.ROLL_FRAMES,
		"attack": 16, "attack_crouch": 16,
	}
	var aligned_actions := ["idle", "walk", "crouch", "hurt", "crouch_walk", "roll", "attack", "attack_crouch"]
	if floori(Art.release_point("hunter_knife", false) * Sprites.DYNAMIC_ATTACK_FRAMES) != 6:
		fail("Knife damage should release on the seventh frame of the slash")
	for action: String in counts:
		var rows := ceili(float(counts[action]) / Sprites.COLUMNS)
		var image := check_sheet(Sprites.KNIFE_SHEET_DIRECTORY, action, counts[action], size)
		if image == null:
			continue
		var unique := {}
		var padding := Rect2i(Vector2i.ONE, size - Vector2i(2, 2))
		for frame in range(rows * Sprites.COLUMNS):
			var cell := Vector2i(frame % Sprites.COLUMNS, floori(float(frame) / Sprites.COLUMNS))
			var pose := image.get_region(Rect2i(cell * size, size))
			var bounds := pose.get_used_rect()
			if frame >= counts[action]:
				if bounds.has_area():
					fail("Knife %s contains pixels in unused frame %d" % [action, frame])
				continue
			if not bounds.has_area() or not padding.encloses(bounds):
				fail("Knife %s frame %d is empty or clipped" % [action, frame])
			if action in aligned_actions and absf(bounds.end.y - anchor.y) > 4.0:
				fail("Knife %s frame %d has an inconsistent ground anchor" % [action, frame])
			if action in ["run", "sprint", "sprint_start"] and (bounds.end.y > anchor.y + 2.0 or anchor.y - bounds.end.y > 24.0):
				fail("Knife %s frame %d floats too far from the ground or sinks into it" % [action, frame])
			if action == "glide" and not has_glide_membrane(pose, bounds):
				fail("Knife glide frame %d is missing its turquoise wing membrane" % [frame + 1])
			unique[hash(pose.get_data())] = true
		if unique.size() != counts[action]:
			fail("Knife %s contains repeated poses" % action)
	print("Knife atlas checked across all %d sections" % counts.size())


func has_glide_membrane(pose: Image, bounds: Rect2i) -> bool:
	var teal_pixels := 0
	for y in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			var color := pose.get_pixel(x, y)
			if color.a >= 0.6 and minf(color.g, color.b) - color.r >= 0.10:
				teal_pixels += 1
				if teal_pixels >= 700:
					return true
	return false


func check_clay_atlas() -> void:
	var clay := Sprites.Clay
	var counts := {
		"idle": 4, "walk": 4, "run": 4, "sprint": 4, "jump": 4, "land": 4,
		"crouch_walk": 4, "crouch": 4, "hurt": 4, "sprint_start": 4,
		"roll": Sprites.ROLL_FRAMES, "rope": 4, "glide": 4, "slash": 4, "heavy": 4,
		"bow": 4, "cast": 4,
	}
	var padding := Rect2i(Vector2i.ONE, clay.CELL - Vector2i(2, 2))
	for action: String in counts:
		var frames: int = counts[action]
		var image := check_sheet(clay.SHEET_DIRECTORY, action, frames, clay.CELL)
		if image == null:
			continue
		var unique := {}
		for frame in frames:
			var pose := image.get_region(Rect2i(clay.frame_region(frame)))
			var bounds := pose.get_used_rect()
			if not bounds.has_area() or not padding.encloses(bounds):
				fail("Shared clay %s frame %d is empty or clipped" % [action, frame + 1])
				continue
			unique[hash(pose.get_data())] = true
			if action == "glide" and not has_glide_membrane(pose, bounds):
				fail("Shared clay glide frame %d is missing its wing membrane" % (frame + 1))
			elif action == "rope":
				var contacts: Array = clay.hands.rope[frame]
				for contact: Array in contacts:
					var point := Vector2i(int(contact[0]), int(contact[1]))
					if absf(point.x - clay.ORIGIN.x) > 2.0 or pose.get_pixelv(point).a < 0.6:
						fail("Rope frame %d does not grip the rope centerline" % (frame + 1))
			elif clay.hands.has(action):
				var point := Vector2i((clay.hand_at(action, frame) * clay.density_for(action) + clay.ORIGIN).round())
				if not bounds.has_point(point) or pose.get_pixelv(point).a < 0.6:
					fail("Shared clay %s frame %d weapon grip is outside its pose" % [action, frame + 1])
		if unique.size() != frames:
			fail("Shared clay %s contains repeated poses" % action)
	print("Shared clay action sheets checked across all %d actions" % counts.size())


func check_sheet(directory: String, action: String, frames: int, cell: Vector2i) -> Image:
	var path := directory + action + ".png"
	if not ResourceLoader.exists(path, "Texture2D"):
		fail("Missing action sheet %s" % path)
		return null
	var image := (load(path) as Texture2D).get_image()
	if image.get_size() != cell * Vector2i(4, ceili(float(frames) / 4.0)):
		fail("Action sheet %s has the wrong size for %d frames" % [path, frames])
		return null
	checked += 1
	return image


func fail(message: String) -> void:
	failures += 1
	print("FAIL %s" % message)
