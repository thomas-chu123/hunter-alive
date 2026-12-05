extends RefCounted

const Art := preload("res://scripts/character/hunter_weapon_art.gd")
const Config := preload("res://scripts/game/config_table.gd")
const ATLAS_PATH := "res://assets/characters/hunter/clay_body.png"
const CELL := Vector2i(416, 320)
const ORIGIN := Vector2(208, 300)
const GRID := Vector2i(8, 10)
const COLUMNS := 4
const DENSITY := 4.0
const GLIDE_DENSITY := 3.0
const CROUCH_ATTACK_HEIGHT := 0.8

# Each action starts at the indicated grid cell. Four consecutive frames occupy one row.
const LAYOUT := {
	"idle": Vector2i(0, 0), "walk": Vector2i(0, 1),
	"run": Vector2i(0, 2), "sprint": Vector2i(0, 3),
	"jump": Vector2i(0, 4), "land": Vector2i(0, 5),
	"crouch_walk": Vector2i(0, 6), "crouch": Vector2i(0, 7),
	"hurt": Vector2i(0, 8), "sprint_start": Vector2i(0, 9),
	"roll": Vector2i(4, 0), "rope": Vector2i(4, 2), "glide": Vector2i(4, 3),
	"slash": Vector2i(4, 4), "heavy": Vector2i(4, 5),
	"bow": Vector2i(4, 6), "cast": Vector2i(4, 7),
}
const HEAVY_WEAPONS := ["sluice_spear", "tide_hammer", "gate_halberd"]
const BOWS := ["hunter_bow", "thorn_bow"]
const STAVES := ["ember_staff", "scribe_staff"]
const SLASH_ANGLES := [0.84, -1.28, 0.35, 0.66]
const HEAVY_ANGLES := [-0.9, -1.36, 0.12, -0.64]
const CAST_ANGLES := [-1.36, -1.62, -0.54, -1.04]
const REST_ANGLES := {"sluice_spear": -0.72, "tide_hammer": -0.58, "gate_halberd": -0.72,
	"scribe_staff": -0.80}

static var atlas: Texture2D
static var hands := Config.read("characters/hunter_clay_hands")


static func draw_motion(canvas: Node2D, weapon: String, action: String, frame: int, facing: float,
		bob: float = 0.0) -> void:
	if action == "retreat":
		action = "walk"
		frame = COLUMNS - 1 - frame
	if action == "sprint_start" and frame == 0:
		weapon = "unarmed"
	var angle := float(REST_ANGLES.get(weapon, Art.WEAPONS.get(weapon, [0, 0, 0, 0])[3]))
	draw_pose(canvas, weapon, action, frame, facing, angle, Vector2(0.0, bob))


static func draw_rope(canvas: Node2D, frame: int, facing: float, rope_x: float) -> void:
	draw_pose(canvas, "unarmed", "rope", frame, facing, 0.0, Vector2(rope_x, 0.0))


static func draw_attack(canvas: Node2D, weapon: String, progress: float, facing: float,
		crouching: bool, step: int) -> void:
	var height := CROUCH_ATTACK_HEIGHT if crouching else 1.0
	if weapon in BOWS:
		var bow_frame := 0 if progress < 0.19 else (1 if progress < Art.release_point(weapon, true) else (2 if progress < 0.86 else 3))
		draw_pose(canvas, weapon, "bow", bow_frame, facing, -PI * 0.5, Vector2.ZERO, bow_frame == 1, height)
		return
	var frame := attack_frame(weapon, progress)
	var action := "cast" if weapon in STAVES else ("heavy" if weapon in HEAVY_WEAPONS else "slash")
	var angles := CAST_ANGLES if action == "cast" else (HEAVY_ANGLES if action == "heavy" else SLASH_ANGLES)
	var angle: float = angles[frame]
	if frame == 2 and Art.STRIKE_ANGLES.has(weapon):
		angle = float(Art.STRIKE_ANGLES[weapon])
		if weapon == "fang_dagger":
			angle = [angle, -0.59, 0.0][clampi(step - 1, 0, 2)]
	draw_pose(canvas, weapon, action, frame, facing, angle, Vector2.ZERO, false, height)


static func cast_tip(weapon: String, progress: float, facing: float, crouching: bool) -> Vector2:
	var frame := attack_frame(weapon, progress)
	var grip := hand_at("cast", frame) * Vector2(1.0, CROUCH_ATTACK_HEIGHT if crouching else 1.0)
	var angle: float = CAST_ANGLES[frame]
	var tip := Vector2.from_angle(angle) * float(Art.WEAPONS[weapon][2])
	return (grip + tip) * Vector2(facing, 1.0)


static func attack_frame(weapon: String, progress: float) -> int:
	var release := Art.release_point(weapon, false)
	if progress < release * 0.4:
		return 0
	if progress < release:
		return 1
	return 2 if progress < lerpf(release, 1.0, 0.4) else 3


static func frame_region(action: String, frame: int) -> Rect2:
	var first: Vector2i = LAYOUT[action]
	var cell := Vector2i(frame % COLUMNS, floori(float(frame) / COLUMNS))
	return Rect2(Vector2((first + cell) * CELL), Vector2(CELL))


static func hand_at(action: String, frame: int) -> Vector2:
	var positions: Array = hands[action]
	return (Config.vector(positions[frame]) - ORIGIN) / density_for(action)


static func density_for(action: String) -> float:
	return GLIDE_DENSITY if action == "glide" else DENSITY


static func draw_pose(canvas: Node2D, weapon: String, action: String, frame: int, facing: float,
		angle: float, offset: Vector2, drawn: bool = false, height: float = 1.0) -> void:
	if atlas == null:
		atlas = load(ATLAS_PATH) as Texture2D
	var region := frame_region(action, frame)
	var density := density_for(action)
	var body := Rect2(-ORIGIN / density, region.size / density)
	var draw_scale := Vector2(facing, height)
	canvas.draw_set_transform(offset, 0.0, draw_scale)
	canvas.draw_texture_rect_region(atlas, body, region)
	canvas.draw_set_transform(Vector2.ZERO)
	if weapon == "unarmed" or not hands.has(action):
		return
	var grip := hand_at(action, frame)
	var local_scale := Vector2(1.0, height)
	var local_offset := offset * Vector2(facing, 1.0)
	var nock := hand_at("bow_draw", frame) * local_scale + local_offset if drawn else Vector2.INF
	if action == "heavy" and frame != 2:
		angle = ((hand_at("heavy_support", frame) - grip) * local_scale).angle()
	Art.draw_equipped_weapon(canvas, weapon, grip * local_scale + local_offset, angle, facing, nock)
	canvas.draw_set_transform(offset, 0.0, draw_scale)
	_draw_hand(canvas, region, body.position, grip, density)
	if action == "heavy":
		_draw_hand(canvas, region, body.position, hand_at("heavy_support", frame), density)
	elif drawn:
		_draw_hand(canvas, region, body.position, hand_at("bow_draw", frame), density)
	canvas.draw_set_transform(Vector2.ZERO)


static func _draw_hand(canvas: Node2D, region: Rect2, origin: Vector2, grip: Vector2, density: float) -> void:
	var hand := Rect2((grip * density + ORIGIN).round() - Vector2(11, 11), Vector2(22, 22))
	canvas.draw_texture_rect_region(atlas, Rect2(origin + hand.position / density, hand.size / density),
		Rect2(region.position + hand.position, hand.size))
