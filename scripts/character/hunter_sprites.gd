extends RefCounted

const Clay := preload("res://scripts/character/hunter_clay_art.gd")
const ROOT := "res://assets/characters/hunter"
const COLUMNS := 4
const ROWS := 4
const KNIFE_SHEET_DIRECTORY := ROOT + "/hunter_knife/"
const KNIFE_CELL_SIZE := Vector2i(416, 320)
const KNIFE_ORIGIN := Vector2(208, 300)
const KNIFE_DENSITY := 4.0
const KNIFE_GLIDE_DENSITY := 3.0
const KNIFE_STRIDE_FRAMES := 8
const ROLL_FRAMES := 6
const SPRINT_START_FRAMES := 4
const MOTION_FRAMES := COLUMNS
const DYNAMIC_ATTACK_FRAMES := COLUMNS * ROWS

static var _knife_textures: Dictionary[String, Texture2D]


static func draw_motion(canvas: Node2D, weapon: String, action: String, frame: int, facing: float, bob: float = 0.0) -> void:
	if weapon != "hunter_knife" and action != "climb":
		Clay.draw_motion(canvas, weapon, action, frame, facing, bob)
		return
	match action:
		"retreat":
			_draw(canvas, "walk", MOTION_FRAMES - 1 - frame, facing, bob)
		_:
			_draw(canvas, action, frame, facing, bob)


static func draw_roll(canvas: Node2D, progress: float, facing: float, weapon: String) -> void:
	var frame := clampi(floori(progress * ROLL_FRAMES), 0, ROLL_FRAMES - 1)
	if weapon == "hunter_knife":
		_draw(canvas, "roll", frame, facing)
	else:
		Clay.draw_motion(canvas, "unarmed", "roll", frame, facing)


static func draw_sprint_start(canvas: Node2D, progress: float, facing: float, weapon: String) -> void:
	var frame := clampi(floori(progress * SPRINT_START_FRAMES), 0, SPRINT_START_FRAMES - 1)
	if weapon == "hunter_knife":
		_draw(canvas, "sprint_start", frame, facing)
	else:
		Clay.draw_motion(canvas, weapon, "sprint_start", frame, facing)


static func draw_attack(canvas: Node2D, weapon: String, progress: float, facing: float,
		crouching: bool, step: int) -> void:
	if weapon != "hunter_knife":
		Clay.draw_attack(canvas, weapon, progress, facing, crouching, step)
		return
	var frame := clampi(floori(progress * DYNAMIC_ATTACK_FRAMES), 0, DYNAMIC_ATTACK_FRAMES - 1)
	_draw(canvas, "attack_crouch" if crouching else "attack", frame, facing)


static func knife_texture(action: String) -> Texture2D:
	if not _knife_textures.has(action):
		_knife_textures[action] = load(KNIFE_SHEET_DIRECTORY + action + ".png") as Texture2D
	return _knife_textures[action]


static func _draw(canvas: Node2D, action: String, frame: int, facing: float, bob: float = 0.0) -> void:
	var density := KNIFE_GLIDE_DENSITY if action == "glide" else KNIFE_DENSITY
	var cell := Vector2i(frame % COLUMNS, floori(float(frame) / COLUMNS))
	var region := Rect2(Vector2(cell * KNIFE_CELL_SIZE), Vector2(KNIFE_CELL_SIZE))
	canvas.draw_set_transform(Vector2(0.0, bob), 0.0, Vector2(facing, 1.0))
	canvas.draw_texture_rect_region(knife_texture(action), Rect2(-KNIFE_ORIGIN / density, region.size / density), region)
	canvas.draw_set_transform(Vector2.ZERO)
