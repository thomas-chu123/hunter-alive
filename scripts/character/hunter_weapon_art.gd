extends RefCounted

const HunterAnimation := preload("res://scripts/character/hunter_animation.gd")
const Equipment := preload("res://scripts/game/ruin_equipment.gd")
const FORWARD_RAISE := preload("res://assets/characters/hunter/_source/forward_raise.png")
const CELL := 443.0

# Grip and tip in the inventory illustration's 443-pixel reference space,
# followed by the held length from grip to tip and the resting angle.
const WEAPONS := {
	"hunter_knife": [Vector2(138, 309), Vector2(365, 63), 18.0, 1.02],
	"hunter_bow": [Vector2(195, 196), Vector2(380, 58), 25.0, -1.47],
	"root_blade": [Vector2(108, 328), Vector2(402, 33), 40.0, -0.75],
	"fang_dagger": [Vector2(300, 137), Vector2(120, 387), 20.0, 1.02],
	"sluice_spear": [Vector2(137, 319), Vector2(405, 30), 78.0, -0.97],
	"tide_hammer": [Vector2(152, 305), Vector2(290, 139), 39.0, -1.14],
	"thorn_bow": [Vector2(221, 199), Vector2(348, 34), 25.0, -1.09],
	"scribe_staff": [Vector2(179, 277), Vector2(358, 32), 44.0, -1.03],
	"gate_halberd": [Vector2(164, 295), Vector2(370, 20), 57.0, -1.01],
}
const RELEASE := {
	"sluice_spear": 0.36, "tide_hammer": 0.56, "root_blade": 0.42,
	"gate_halberd": 0.50, "scribe_staff": 0.52,
}
const BOW_TOP := Vector2(346, 94)
const BOW_BOTTOM := Vector2(166, 383)
const HUNTER_BOW_STRING_AXIS := Vector2(287, -315)
const DEFAULT_RELEASE := 0.26
const MELEE_GROUND := 175.0
# Right arm cut from the bent-elbow windup frame. The artwork is facing right.
const RIGHT_SHOULDER := Vector2(229, 71)
const ARM_REST := [Vector2(213, 94), Vector2(216, 112)]
const ARM_RAISED := [Vector2(194, 46), Vector2(200, 12)]
const ARM_FORWARD := [Vector2(265, 74), Vector2(306, 79)]
const ARM_FOLLOW := [Vector2(263, 92), Vector2(287, 108)]
const SLEEVE := [Vector2(199, 60), Vector2(194, 74), Vector2(179, 74), Vector2(151, 69),
	Vector2(152, 56), Vector2(165, 55), Vector2(175, 57), Vector2(185, 56)]
const BRACER := [Vector2(150, 64), Vector2(152, 44), Vector2(159, 39), Vector2(171, 45),
	Vector2(167, 52), Vector2(165, 63), Vector2(160, 68)]
const FIST := [Vector2(156, 44), Vector2(154, 39), Vector2(157, 35), Vector2(161, 33),
	Vector2(169, 32), Vector2(173, 38), Vector2(173, 43), Vector2(168, 47)]
const MELEE_SWINGS := {
	"hunter_knife": [0.24, Color("#f3dca3")],
	"fang_dagger": [0.46, Color("#deb67c")],
	"root_blade": [-0.19, Color("#cfaa70")],
	"sluice_spear": [-0.04, Color("#b3dfd8")],
	"tide_hammer": [0.84, Color("#ecc791")],
	"gate_halberd": [0.09, Color("#f2d396")],
}

# Grip pixels and knife outlines in the movement frames.
const MOTION_GRIPS := {
	"jump": [Vector2(266, 132), Vector2(275, 85), Vector2(275, 73), Vector2(276, 88)],
	"land": [Vector2(267, 88), Vector2(266, 120), Vector2(266, 100), Vector2(259, 89)],
	"glide": [Vector2(277, 69), Vector2(285, 74), Vector2(285, 80), Vector2(268, 91)],
	"hurt": [Vector2(260, 80), Vector2(244, 89), Vector2(254, 108), Vector2(253, 93)],
	"crouch": [Vector2(266, 94), Vector2(266, 117), Vector2(275, 149), Vector2(267, 95)],
	"crouch_walk": [Vector2(276, 105), Vector2(270, 118), Vector2(277, 107), Vector2(276, 91)],
}
const MOTION_KNIVES := {
	"jump": [
		[Vector2(270, 122), Vector2(305, 109), Vector2(300, 124), Vector2(271, 139)],
		[Vector2(276, 75), Vector2(311, 56), Vector2(294, 88), Vector2(280, 91)],
		[Vector2(278, 64), Vector2(313, 48), Vector2(300, 73), Vector2(281, 80)],
		[Vector2(278, 78), Vector2(314, 64), Vector2(302, 88), Vector2(281, 93)],
	],
	"land": [
		[Vector2(271, 79), Vector2(311, 67), Vector2(298, 89), Vector2(275, 94)],
		[Vector2(271, 110), Vector2(309, 100), Vector2(294, 122), Vector2(274, 127)],
		[Vector2(270, 91), Vector2(304, 78), Vector2(292, 100), Vector2(273, 107)],
		[Vector2(263, 80), Vector2(297, 67), Vector2(290, 89), Vector2(266, 96)],
	],
	"glide": [
		[Vector2(280, 60), Vector2(313, 45), Vector2(304, 64), Vector2(282, 75)],
		[Vector2(289, 67), Vector2(323, 55), Vector2(313, 74), Vector2(291, 82)],
		[Vector2(287, 72), Vector2(320, 58), Vector2(311, 77), Vector2(291, 86)],
		[Vector2(272, 83), Vector2(302, 70), Vector2(294, 89), Vector2(274, 97)],
	],
	"hurt": [
		[Vector2(264, 74), Vector2(292, 57), Vector2(285, 77), Vector2(266, 86)],
		[Vector2(248, 83), Vector2(279, 72), Vector2(272, 91), Vector2(249, 95)],
		[Vector2(258, 101), Vector2(290, 93), Vector2(282, 107), Vector2(259, 114)],
		[Vector2(257, 87), Vector2(295, 85), Vector2(287, 96), Vector2(258, 100)],
	],
	"crouch": [
		[Vector2(271, 86), Vector2(304, 75), Vector2(294, 95), Vector2(273, 101)],
		[Vector2(270, 108), Vector2(307, 98), Vector2(295, 118), Vector2(273, 124)],
		[],
		[Vector2(272, 87), Vector2(303, 78), Vector2(295, 96), Vector2(274, 102)],
	],
	"crouch_walk": [[], [], [], []],
}
const MOTION_ANGLE := {
	"jump": [0.4, 0.22, 0.12, 0.27],
	"land": [0.27, 0.48, 0.36, 0.16],
	"glide": [0.18, 0.12, 0.12, 0.24],
	"hurt": [-0.40, -0.25, 0.36, 0.16],
	"crouch": [0.35, 0.62, 0.95, 0.35],
	"crouch_walk": [0.62, 0.66, 0.62, 0.57],
}

static var clean_bodies := {}
static var motion_bodies := {}
static var weapon_textures := {}


static func release_point(weapon: String, bow: bool) -> float:
	return float(HunterAnimation.BOW_RELEASE_FRAME) / HunterAnimation.FRAME_COUNT if bow else float(RELEASE.get(weapon, DEFAULT_RELEASE))


static func draw_held(canvas: Node2D, weapon: String, action: String, frame: int, facing: float, bob: float = 0.0) -> void:
	if MOTION_GRIPS.has(action):
		draw_held_motion(canvas, weapon, action, frame, facing)
		return
	var angle: float = WEAPONS[weapon][3]
	if action == "walk" or action == "run":
		var texture: Texture2D = HunterAnimation.FRAMES[action]
		var grip: Vector2 = HunterAnimation.STRIDE_GRIPS[action][frame]
		var at := _local(grip, texture.get_height())
		_draw_weapon(canvas, weapon, at, angle + (0.32 if action == "run" else 0.14), facing)
		HunterAnimation.draw_stride_body(canvas, action, frame, facing)
		return
	if weapon == "hunter_bow":
		HunterAnimation.draw_frame(canvas, "bow_attack", 0, facing, bob)
	elif weapon == "thorn_bow" and action == "idle":
		_draw_bow(canvas, 0, facing, bob)
	else:
		_draw_idle_weapon(canvas, weapon, angle, facing, bob)


static func draw_held_motion(canvas: Node2D, weapon: String, action: String, frame: int, facing: float) -> void:
	var texture: Texture2D = HunterAnimation.FRAMES[action]
	var key := "%s_%d" % [action, frame]
	if not motion_bodies.has(key):
		var image := texture.get_image().get_region(Rect2i(frame * HunterAnimation.FRAME_WIDTH, 0,
			HunterAnimation.FRAME_WIDTH, texture.get_height()))
		# The knife overlaps the painted wing in the two spread-wing frames.
		var sample_offset := Vector2i(0, 13) if action == "glide" and frame in [1, 2] else Vector2i.ZERO
		var knife: Array = MOTION_KNIVES[action][frame]
		if not knife.is_empty():
			_mask(image, knife, sample_offset)
		motion_bodies[key] = ImageTexture.create_from_image(image)
	var body: Texture2D = motion_bodies[key]
	var size := body.get_size() * HunterAnimation.SCALE
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2(facing, 1.0))
	canvas.draw_texture_rect(body, Rect2(-size.x * 0.5, -size.y, size.x, size.y), false)
	canvas.draw_set_transform(Vector2.ZERO)

	var grip_pixel: Vector2 = MOTION_GRIPS[action][frame]
	var grip := _local(grip_pixel, texture.get_height())
	var swing: float = MOTION_ANGLE[action][frame]
	if weapon == "ember_staff":
		HunterAnimation.draw_ember_staff(canvas, grip, swing, facing)
	else:
		var angle: float = WEAPONS[weapon][3]
		_draw_weapon(canvas, weapon, grip, angle + swing, facing)
	# Draw the fist over the grip while keeping the bow in front of the wings.
	var hand := Rect2(grip_pixel - Vector2(6, 6), Vector2(12, 12))
	var area := Rect2(_local(hand.position, body.get_height()), hand.size * HunterAnimation.SCALE)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2(facing, 1.0))
	canvas.draw_texture_rect_region(body, area, hand)
	canvas.draw_set_transform(Vector2.ZERO)


static func draw_attack(canvas: Node2D, weapon: String, progress: float, facing: float, crouching: bool, step: int) -> void:
	if weapon == "hunter_bow":
		var frame := clampi(floori(progress * HunterAnimation.FRAME_COUNT), 0, HunterAnimation.FRAME_COUNT - 1)
		HunterAnimation.draw_frame(canvas, "bow_attack", frame, facing)
		return
	if weapon == "thorn_bow":
		_draw_bow(canvas, 0 if progress < 0.19 else (2 if progress < release_point(weapon, true) else 3), facing)
		return
	if MELEE_SWINGS.has(weapon):
		_draw_melee_swing(canvas, weapon, progress, facing, step)
		return

	var release := release_point(weapon, false)
	var follow := progress - release
	var recovery := smoothstep(0.13, 1.0 - release, follow)
	var pose := "raise" if progress > 0.16 and follow < 0.0 else ("thrust" if follow >= 0.0 and follow < 0.2 else "brace")
	var angle := _forward_windup(progress / release, -1.03, -1.47, -0.18) if follow < 0.0 else lerpf(-0.18, -1.03, recovery)
	var bob := 8.0 if crouching else 0.0
	_draw_pose(canvas, weapon, pose, angle, facing, bob)
	var tip := _tip(pose, weapon, angle, facing, bob)
	var charge := sin(progress * PI)
	canvas.draw_circle(tip, 4.0 + charge * 9.0, Color(0.36, 0.78, 1.0, charge * 0.23), true, -1, true)
	canvas.draw_arc(tip, 5.0 + charge * 7.0, progress * TAU, progress * TAU + PI * 1.45, 16,
		Color(0.60, 0.88, 1.0, charge * 0.75), 1.0, true)


static func _forward_windup(phase: float, ready: float, raised: float, strike: float) -> float:
	var lift := lerpf(ready, raised, smoothstep(0.0, 0.60, phase))
	return lerpf(lift, strike, smoothstep(0.60, 1.0, phase))


static func _draw_melee_swing(canvas: Node2D, weapon: String, progress: float, facing: float, step: int) -> void:
	var release := release_point(weapon, false)
	var angle: float = MELEE_SWINGS[weapon][0]
	if weapon == "fang_dagger":
		angle = [angle, -0.59, 0.0][clampi(step - 1, 0, 2)]
	var pose := melee_pose(progress, release, float(WEAPONS[weapon][3]), angle)
	var elbow := _local(pose[0], MELEE_GROUND)
	var grip := _local(pose[1], MELEE_GROUND)
	var weapon_angle: float = pose[2]
	var shoulder := _local(RIGHT_SHOULDER, MELEE_GROUND)
	_draw_body(canvas, "swing", facing, 0.0)
	_draw_weapon(canvas, weapon, grip, weapon_angle, facing)
	_draw_arm_piece(canvas, SLEEVE, Vector2(190, 65), Vector2(157, 63), shoulder, elbow, facing)
	_draw_arm_piece(canvas, BRACER, Vector2(157, 63), Vector2(166, 41), elbow, grip, facing)
	_draw_arm_piece(canvas, FIST, Vector2(166, 41), Vector2(170, 34), grip,
		grip + Vector2.from_angle(weapon_angle) * 3.1, facing)

	var follow := progress - release
	if follow >= 0.0 and follow < 0.16:
		var tip := grip + Vector2.from_angle(weapon_angle) * float(WEAPONS[weapon][2])
		_draw_strike_trace(canvas, weapon, tip, facing, MELEE_SWINGS[weapon][1], follow / 0.16)


static func melee_pose(progress: float, release: float, ready_angle: float, strike_angle: float) -> Array:
	var phase := progress / release
	var lift := smoothstep(0.0, 0.45, phase)
	var swing := smoothstep(0.56, 1.0, phase)
	var follow := smoothstep(release, release + 0.19, progress)
	var recover := smoothstep(release + 0.19, 1.0, progress)
	var elbow := _arm_joint(0, lift, swing, follow, recover)
	var grip := _arm_joint(1, lift, swing, follow, recover)
	var weapon_lift := smoothstep(0.0, 0.30, phase)
	var weapon_swing := smoothstep(0.71, 1.0, phase)
	var angle := lerpf(lerpf(ready_angle, -2.52, weapon_lift), strike_angle, weapon_swing)
	angle = lerpf(lerpf(angle, strike_angle + 0.50, follow), ready_angle, recover)
	return [elbow, grip, angle]


static func melee_lean(progress: float, release: float) -> float:
	var phase := progress / release
	var pullback := 0.11 * smoothstep(0.0, 0.45, phase)
	var follow := lerpf(-pullback, 0.14, smoothstep(0.56, 1.0, phase))
	return follow * (1.0 - smoothstep(release, 1.0, progress))


static func _arm_joint(joint: int, lift: float, swing: float, follow: float, recover: float) -> Vector2:
	var rest: Vector2 = ARM_REST[joint]
	var raised: Vector2 = ARM_RAISED[joint]
	var point := rest.lerp(raised, lift).lerp(ARM_FORWARD[joint], swing)
	return point.lerp(ARM_FOLLOW[joint], follow).lerp(rest, recover)


static func _draw_arm_piece(canvas: Node2D, outline: Array, source_start: Vector2, source_end: Vector2,
		start: Vector2, end: Vector2, facing: float) -> void:
	var texture: Texture2D = HunterAnimation.FRAMES["knife_attack"]
	var source_axis := source_end - source_start
	var target_axis := end - start
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	for point: Vector2 in outline:
		var offset := (point - source_start).rotated(-source_axis.angle())
		offset.x *= target_axis.length() / source_axis.length()
		offset.y *= HunterAnimation.SCALE
		points.append((start + offset.rotated(target_axis.angle())) * Vector2(facing, 1.0))
		uvs.append(point / texture.get_size())
	canvas.draw_polygon(points, PackedColorArray([Color.WHITE]), uvs, texture)


static func draw_portrait(canvas: Node2D, weapon: String) -> void:
	if weapon in ["sluice_spear", "gate_halberd"]:
		_draw_idle_weapon(canvas, weapon, -1.12, 1.0, 0.0)
	elif weapon == "tide_hammer":
		_draw_pose(canvas, weapon, "idle", WEAPONS[weapon][3], 1.0, 0.0)
	elif WEAPONS.has(weapon) and weapon != "hunter_knife":
		draw_held(canvas, weapon, "idle", 0, 1.0)
	elif weapon == "ember_staff":
		HunterAnimation.draw_ember_pose(canvas, 1.0, 0.0)
	elif weapon == "unarmed":
		_draw_body(canvas, "idle", 1.0, 0.0)
	else:
		HunterAnimation.draw_frame(canvas, "idle", 0, 1.0)


static func _draw_idle_weapon(canvas: Node2D, weapon: String, angle: float, facing: float, bob: float) -> void:
	_draw_body(canvas, "idle", facing, bob)
	_draw_weapon(canvas, weapon, _grip("idle") + Vector2(0, bob), angle, facing)
	_draw_idle_fist(canvas, facing, bob)


static func draw_ember_cast(canvas: Node2D, progress: float, facing: float, crouching: bool) -> void:
	var bob := 8.0 if crouching else 0.0
	if progress >= 0.85:
		HunterAnimation.draw_ember_pose(canvas, facing, bob)
		return
	var pose := _ember_cast_pose(progress)
	var grip := _grip(pose) + Vector2(0, bob)
	HunterAnimation.draw_ember_staff(canvas, grip, _ember_cast_angle(progress), facing)
	_draw_body(canvas, pose, facing, bob)
	var glow := smoothstep(0.03, DEFAULT_RELEASE, progress) * (1.0 - smoothstep(DEFAULT_RELEASE, 0.52, progress))
	if glow > 0.0:
		var tip := ember_cast_tip(progress, facing, crouching)
		canvas.draw_circle(tip, 3.0 + glow * 11.0, Color(1.0, 0.37, 0.08, glow * 0.33), true, -1, true)
		canvas.draw_circle(tip, 2.0 + glow * 2.5, Color(1.0, 0.76, 0.30, glow * 0.77), true, -1, true)


static func ember_cast_tip(progress: float, facing: float, crouching: bool) -> Vector2:
	var grip := _grip(_ember_cast_pose(progress)) + Vector2(0.0, 8.0 if crouching else 0.0)
	return (grip + HunterAnimation.EMBER_GEM_FROM_GRIP.rotated(_ember_cast_angle(progress))) * Vector2(facing, 1.0)


static func _ember_cast_pose(progress: float) -> String:
	if progress < 0.07 or progress >= 0.61:
		return "brace"
	return "raise" if progress < 0.22 else "thrust"


static func _ember_cast_angle(progress: float) -> float:
	if progress < 0.14:
		return lerpf(0.12, -0.87, smoothstep(0.0, 0.14, progress))
	if progress < DEFAULT_RELEASE:
		return lerpf(-0.87, 0.52, smoothstep(0.14, DEFAULT_RELEASE, progress))
	var follow := lerpf(0.52, 1.04, smoothstep(DEFAULT_RELEASE, 0.47, progress))
	return lerpf(follow, 0.12, smoothstep(0.52, 0.85, progress))


static func _tip(pose: String, weapon: String, angle: float, facing: float, bob: float) -> Vector2:
	var reach: float = WEAPONS[weapon][2]
	return (_grip(pose) + Vector2.from_angle(angle) * reach) * Vector2(facing, 1.0) + Vector2(0, bob)


static func _draw_strike_trace(canvas: Node2D, weapon: String, tip: Vector2, facing: float, tint: Color, age: float) -> void:
	var fade := 1.0 - age
	var along := Vector2(facing, 1.0)
	if weapon == "sluice_spear":
		for offset in [-5.0, 1.0, 6.0]:
			var start := tip + Vector2(-43.0 + offset, offset)
			canvas.draw_line(start * along, (tip + Vector2(11.0 * age, offset * 0.22)) * along,
				Color(tint, fade * 0.70), 1.5, true)
	elif weapon == "tide_hammer":
		canvas.draw_arc(tip * along, 5.0 + 23.0 * age, 0, TAU, 24, Color(tint, fade * 0.78), 2.0, true)
		for offset in [-1.0, -0.4, 0.3, 0.92]:
			var ray := Vector2.from_angle(offset - PI * 0.5) * (9.0 + 26.0 * age)
			canvas.draw_line((tip + ray * 0.55) * along, (tip + ray) * along, Color(tint, fade), 1.5, true)
	else:
		var center := Vector2(17.0, -38.0)
		var arc := PackedVector2Array()
		var width := 1.54 if weapon == "gate_halberd" else 1.04
		var radius := maxf(18.0, tip.distance_to(center))
		for index in range(15):
			var theta := -width + float(index) / 14.0 * (width + 0.52)
			arc.append((center + Vector2(cos(theta) * radius, sin(theta) * radius * 0.62)) * along)
		canvas.draw_polyline(arc, Color(tint, fade * 0.83), (4.5 if weapon == "gate_halberd" else 3.0) * fade + 0.4, true)


static func _draw_pose(canvas: Node2D, weapon: String, pose: String, angle: float, facing: float, bob: float) -> void:
	_draw_weapon(canvas, weapon, _grip(pose) + Vector2(0, bob), angle, facing)
	_draw_body(canvas, pose, facing, bob)


static func _draw_bow(canvas: Node2D, frame: int, facing: float, bob: float = 0.0) -> void:
	var grip := Vector2(259, 107) if frame == 0 else (Vector2(294, 57) if frame == 2 else Vector2(290, 61))
	var angle := -1.05 if frame == 0 else -1.57
	_draw_weapon(canvas, "thorn_bow", _local(grip, 178) + Vector2(0, bob), angle, facing, frame == 2)
	_draw_body(canvas, "bow_%d" % frame, facing, bob)


static func _draw_weapon(canvas: Node2D, weapon: String, at: Vector2, angle: float, facing: float,
		drawn: bool = false) -> void:
	var art: Array = WEAPONS[weapon]
	var grip: Vector2 = art[0]
	var axis: Vector2 = art[1] - grip
	var scale := float(art[2]) / axis.length()
	var rotation := angle - axis.angle()
	var texture := _weapon_texture(weapon)
	var direction := Vector2(facing, 1.0)
	var transform := Transform2D(rotation * facing, direction, 0.0, at * direction)
	if weapon in ["thorn_bow", "hunter_bow"]:
		# Reflect the bow and string about their long axis through the hand.
		var string_axis := HUNTER_BOW_STRING_AXIS if weapon == "hunter_bow" else BOW_TOP - BOW_BOTTOM
		var string_rotation := string_axis.angle() + PI * 0.5
		transform *= Transform2D(string_rotation, Vector2(-1.0, 1.0), 0.0, Vector2.ZERO) * Transform2D(-string_rotation, Vector2.ZERO)
	canvas.draw_set_transform_matrix(transform)
	canvas.draw_texture_rect(texture, Rect2(-grip * scale, Vector2.ONE * CELL * scale), false)
	canvas.draw_set_transform(Vector2.ZERO)
	if weapon == "thorn_bow":
		var top := transform * ((BOW_TOP - grip) * scale)
		var bottom := transform * ((BOW_BOTTOM - grip) * scale)
		var forward := Vector2(facing, 0.0)
		var nock := (top + bottom) * 0.5 - forward * (15.0 if drawn else 0.0)
		canvas.draw_polyline(PackedVector2Array([top, nock, bottom]), Color("#d7c089"), 0.8, true)
		if drawn:
			canvas.draw_line(nock, nock + forward * 38.0, Color("#e2e7af"), 1.05, true)


static func _weapon_texture(weapon: String) -> Texture2D:
	if not weapon_textures.has(weapon):
		var texture := Equipment.icon(weapon)
		if weapon == "thorn_bow":
			var image := texture.get_image()
			_mask(image, [Vector2(343, 93), Vector2(351, 93), Vector2(171, 384), Vector2(161, 382)])
			texture = ImageTexture.create_from_image(image)
		weapon_textures[weapon] = texture
	return weapon_textures[weapon]


static func _grip(pose: String) -> Vector2:
	match pose:
		"raise": return _local(Vector2(295, 50), MELEE_GROUND)
		"thrust": return _local(Vector2(317, 67), MELEE_GROUND)
		"brace": return _local(Vector2(266, 98), 174)
		_: return _local(Vector2(209, 114), 182)


static func _local(point: Vector2, height: float) -> Vector2:
	return (point - Vector2(HunterAnimation.FRAME_WIDTH * 0.5, height)) * HunterAnimation.SCALE


static func _draw_body(canvas: Node2D, pose: String, facing: float, bob: float) -> void:
	var texture: Texture2D = FORWARD_RAISE
	if pose != "raise":
		if not clean_bodies.has(pose):
			clean_bodies[pose] = _make_body(pose)
		texture = clean_bodies[pose]
	var size := texture.get_size() * HunterAnimation.SCALE
	var ground := MELEE_GROUND * HunterAnimation.SCALE if pose in ["raise", "thrust", "swing"] else size.y
	canvas.draw_set_transform(Vector2(0, bob), 0.0, Vector2(facing, 1.0))
	canvas.draw_texture_rect(texture, Rect2(-size.x * 0.5, -ground, size.x, size.y), false)
	canvas.draw_set_transform(Vector2.ZERO)


static func _draw_idle_fist(canvas: Node2D, facing: float, bob: float) -> void:
	var hand := Rect2(203, 107, 13, 13)
	var texture: Texture2D = clean_bodies["idle"]
	var area := Rect2(_local(hand.position, texture.get_height()), hand.size * HunterAnimation.SCALE)
	canvas.draw_set_transform(Vector2(0, bob), 0.0, Vector2(facing, 1.0))
	canvas.draw_texture_rect_region(texture, area, hand)
	canvas.draw_set_transform(Vector2.ZERO)


static func _make_body(pose: String) -> ImageTexture:
	var action := "knife_attack"
	var frame := 0
	match pose:
		"idle": action = "idle"
		"brace": action = "crouch"
		"thrust", "swing": frame = 2
		"bow_0", "bow_2", "bow_3":
			action = "bow_attack"
			frame = int(pose.get_slice("_", 1))
	var texture: Texture2D = HunterAnimation.FRAMES[action]
	var image := texture.get_image().get_region(Rect2i(frame * HunterAnimation.FRAME_WIDTH, 0,
		HunterAnimation.FRAME_WIDTH, texture.get_height()))
	match pose:
		"idle":
			_mask(image, [Vector2(211, 116), Vector2(219, 116), Vector2(233, 137), Vector2(220, 139), Vector2(210, 123)], Vector2i(15, -8))
		"swing":
			# Clear the far-arm thrust and the original slash trail from the body.
			_mask(image, [Vector2(253, 55), Vector2(CELL, 55), Vector2(CELL, 187), Vector2(288, 187),
				Vector2(286, 112), Vector2(255, 103), Vector2(244, 90), Vector2(245, 80), Vector2(249, 70)])
			image.fill_rect(Rect2i(0, int(MELEE_GROUND + 1), int(CELL), 11), Color.TRANSPARENT)
		"thrust":
			_mask(image, [Vector2(324, 0), Vector2(CELL, 0), Vector2(CELL, 124), Vector2(274, 124),
				Vector2(267, 119), Vector2(266, 109), Vector2(260, 102), Vector2(260, 77), Vector2(325, 75)])
			image.fill_rect(Rect2i(0, int(MELEE_GROUND + 1), int(CELL), 11), Color.TRANSPARENT)
		"brace":
			_mask(image, [Vector2(271, 88), Vector2(303, 78), Vector2(307, 85), Vector2(286, 103), Vector2(274, 105), Vector2(273, 100)])
		"bow_0":
			_mask(image, [Vector2(254, 50), Vector2(CELL, 50), Vector2(CELL, 178), Vector2(273, 178), Vector2(252, 116), Vector2(265, 112), Vector2(266, 101), Vector2(255, 99)])
		"bow_2", "bow_3":
			_mask(image, [Vector2(253, 0), Vector2(CELL, 0), Vector2(CELL, 178), Vector2(274, 178), Vector2(245, 121), Vector2(243, 75), Vector2(295, 68), Vector2(300, 55), Vector2(254, 49)])
	return ImageTexture.create_from_image(image)


static func _mask(image: Image, outline: Array, sample_offset: Vector2i = Vector2i.ZERO) -> void:
	var polygon := PackedVector2Array(outline)
	var bounds := Rect2(polygon[0], Vector2.ZERO)
	for point in polygon:
		bounds = bounds.expand(point)
	var pixels := Rect2i(bounds).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	var source: Image = image.duplicate() if sample_offset != Vector2i.ZERO else null
	for y in range(pixels.position.y, pixels.end.y):
		for x in range(pixels.position.x, pixels.end.x):
			if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), polygon):
				var color: Color = Color.TRANSPARENT if source == null else source.get_pixelv(Vector2i(x, y) + sample_offset)
				image.set_pixel(x, y, color)
