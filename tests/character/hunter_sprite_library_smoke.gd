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
	checked += 1
	var path := Sprites.KNIFE_ATLAS_PATH
	if not ResourceLoader.exists(path, "Texture2D"):
		fail("Missing knife atlas %s" % path)
		return
	var image: Image = (load(path) as Texture2D).get_image()
	var size := Sprites.KNIFE_CELL_SIZE
	var anchor := Sprites.KNIFE_ORIGIN
	if image.get_size() != size * Sprites.KNIFE_GRID_SIZE:
		fail("Knife atlas does not match its uniform grid")
		return
	var used_sections: Array[Rect2i] = []
	var counts := {
		"idle": 4, "walk": 4, "jump": 4, "glide": 4, "land": 4, "climb": 4,
		"reaction": 8, "crouch_walk": 4,
		"run": Sprites.KNIFE_STRIDE_FRAMES, "sprint": Sprites.KNIFE_STRIDE_FRAMES,
		"sprint_start": Sprites.SPRINT_START_FRAMES, "roll": Sprites.ROLL_FRAMES,
		"attack": 16, "attack_crouch": 16,
	}
	var aligned_actions := ["idle", "walk", "reaction", "crouch_walk", "roll", "attack", "attack_crouch"]
	if floori(Art.release_point("hunter_knife", false) * Sprites.DYNAMIC_ATTACK_FRAMES) != 6:
		fail("Knife damage should release on the seventh frame of the slash")
	for action: String in counts:
		var first_cell: Vector2i = Sprites.KNIFE_LAYOUT[action]
		var start := first_cell * size
		var rows := ceili(float(counts[action]) / Sprites.COLUMNS)
		var section := Rect2i(start, size * Vector2i(Sprites.COLUMNS, rows))
		if not Rect2i(Vector2i.ZERO, image.get_size()).encloses(section):
			fail("Knife %s section exceeds its atlas" % action)
			continue
		for previous in used_sections:
			if previous.intersects(section):
				fail("Knife %s section overlaps another action" % action)
		used_sections.append(section)
		var unique := {}
		var padding := Rect2i(Vector2i.ONE, size - Vector2i(2, 2))
		for frame in range(rows * Sprites.COLUMNS):
			var cell := Vector2i(frame % Sprites.COLUMNS, floori(float(frame) / Sprites.COLUMNS))
			var pose := image.get_region(Rect2i(start + cell * size, size))
			var bounds := pose.get_used_rect()
			if frame >= counts[action]:
				if bounds.has_area():
					fail("Knife %s contains pixels in unused frame %d" % [action, frame])
				continue
			if not bounds.has_area() or not padding.encloses(bounds):
				fail("Knife %s frame %d is empty or clipped" % [action, frame])
			if action in aligned_actions and absf(bounds.end.y - anchor.y) > 4.0:
				fail("Knife %s frame %d has an inconsistent ground anchor" % [action, frame])
			if action in ["run", "sprint", "sprint_start"] and (bounds.end.y > anchor.y or anchor.y - bounds.end.y > 24.0):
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
	var texture := load(clay.ATLAS_PATH) as Texture2D
	if texture == null:
		fail("Missing shared clay atlas")
		return
	var image := texture.get_image()
	var counts := {"roll": Sprites.ROLL_FRAMES}
	var padding := Rect2i(Vector2i.ONE, clay.CELL - Vector2i(2, 2))
	if image.get_size() != clay.CELL * clay.GRID:
		fail("Shared clay atlas does not match its uniform grid")
		return
	var used_sections: Array[Rect2i] = []
	for action: String in clay.LAYOUT:
		var frames: int = counts.get(action, clay.COLUMNS)
		var first: Vector2i = clay.LAYOUT[action]
		var rows := ceili(float(frames) / clay.COLUMNS)
		var section := Rect2i(first * clay.CELL, Vector2i(clay.COLUMNS, rows) * clay.CELL)
		if not Rect2i(Vector2i.ZERO, image.get_size()).encloses(section):
			fail("Shared clay %s section exceeds the atlas" % action)
			continue
		for prior in used_sections:
			if section.intersects(prior):
				fail("Shared clay %s section overlaps another action" % action)
		used_sections.append(section)
		var unique := {}
		for frame in frames:
			var pose := image.get_region(Rect2i(clay.frame_region(action, frame)))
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
	checked += 1
	print("Shared clay atlas checked across all %d sections" % clay.LAYOUT.size())


func fail(message: String) -> void:
	failures += 1
	print("FAIL %s" % message)
