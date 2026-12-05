extends RefCounted

const Equipment := preload("res://scripts/game/ruin_equipment.gd")
const CELL := 443.0
const EMBER_ICON_SCALE := CELL / 128.0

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
	"ember_staff": [Vector2(54, 75) * EMBER_ICON_SCALE, Vector2(85, 26) * EMBER_ICON_SCALE, 21.1, -1.20],
	"scribe_staff": [Vector2(179, 277), Vector2(358, 32), 44.0, -1.03],
	"gate_halberd": [Vector2(164, 295), Vector2(370, 20), 57.0, -1.01],
}
const RELEASE := {
	"hunter_knife": 6.0 / 16.0,
	"sluice_spear": 0.36, "tide_hammer": 0.56, "root_blade": 0.42,
	"gate_halberd": 0.50, "scribe_staff": 0.52,
}
const BOW_TOP := Vector2(346, 94)
const BOW_BOTTOM := Vector2(166, 383)
const HUNTER_BOW_TOP := Vector2(373, 80)
const HUNTER_BOW_BOTTOM := Vector2(88, 394)
const DEFAULT_RELEASE := 0.26

# Weapon orientation in the shared clay strike pose.
const STRIKE_ANGLES := {
	"fang_dagger": 0.46,
	"root_blade": -0.19,
	"sluice_spear": -0.04,
	"tide_hammer": 0.84,
	"gate_halberd": 0.09,
}
# Original bow projectile offset, in world units.
const BOW_ORIGIN := (Vector2(290, 61) - Vector2(221.5, 178)) * 0.38
const BOW_RELEASE := 0.75

static var weapon_textures := {}


static func release_point(weapon: String, bow: bool) -> float:
	return BOW_RELEASE if bow else float(RELEASE.get(weapon, DEFAULT_RELEASE))


static func draw_equipped_weapon(canvas: Node2D, weapon: String, grip: Vector2, angle: float,
		facing: float, nock: Vector2 = Vector2.INF) -> void:
	if WEAPONS.has(weapon):
		_draw_weapon(canvas, weapon, grip, angle, facing, nock)


static func _draw_weapon(canvas: Node2D, weapon: String, at: Vector2, angle: float, facing: float,
		nock_pose: Vector2) -> void:
	var art: Array = WEAPONS[weapon]
	var grip: Vector2 = art[0]
	var axis: Vector2 = art[1] - grip
	var scale := float(art[2]) / axis.length()
	var rotation := angle - axis.angle()
	var texture := _weapon_texture(weapon)
	var direction := Vector2(facing, 1.0)
	var transform := Transform2D(rotation * facing, direction, 0.0, at * direction)
	var bow := weapon in ["thorn_bow", "hunter_bow"]
	var top_point := HUNTER_BOW_TOP if weapon == "hunter_bow" else BOW_TOP
	var bottom_point := HUNTER_BOW_BOTTOM if weapon == "hunter_bow" else BOW_BOTTOM
	if bow:
		# Reflect the bow and string about their long axis through the hand.
		var string_axis := top_point - bottom_point
		var string_rotation := string_axis.angle() + PI * 0.5
		transform *= Transform2D(string_rotation, Vector2(-1.0, 1.0), 0.0, Vector2.ZERO) * Transform2D(-string_rotation, Vector2.ZERO)
	canvas.draw_set_transform_matrix(transform)
	canvas.draw_texture_rect(texture, Rect2(-grip * scale, Vector2.ONE * CELL * scale), false)
	canvas.draw_set_transform(Vector2.ZERO)
	if bow:
		var top := transform * ((top_point - grip) * scale)
		var bottom := transform * ((bottom_point - grip) * scale)
		var forward := Vector2(facing, 0.0)
		var drawn := nock_pose != Vector2.INF
		var nock := nock_pose * direction if drawn else (top + bottom) * 0.5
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
		elif weapon == "hunter_bow":
			var image := texture.get_image()
			var resize_factor := float(image.get_width()) / CELL
			var outline: Array = []
			for point: Vector2 in [Vector2(368, 79), Vector2(377, 81), Vector2(92, 397), Vector2(84, 393)]:
				outline.append(point * resize_factor)
			_mask(image, outline)
			texture = ImageTexture.create_from_image(image)
		weapon_textures[weapon] = texture
	return weapon_textures[weapon]


static func _mask(image: Image, outline: Array) -> void:
	var polygon := PackedVector2Array(outline)
	var bounds := Rect2(polygon[0], Vector2.ZERO)
	for point in polygon:
		bounds = bounds.expand(point)
	var pixels := Rect2i(bounds).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	for y in range(pixels.position.y, pixels.end.y):
		for x in range(pixels.position.x, pixels.end.x):
			if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), polygon):
				image.set_pixel(x, y, Color.TRANSPARENT)
