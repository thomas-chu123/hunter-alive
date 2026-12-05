extends RefCounted

const Clay := preload("res://scripts/character/hunter_clay_art.gd")
const ROOT := "res://assets/characters/hunter"
const COLUMNS := 4
const ROWS := 4
const KNIFE_ATLAS_PATH := ROOT + "/hunter_knife/atlas.png"
const KNIFE_CELL_SIZE := Vector2i(416, 320)
const KNIFE_ORIGIN := Vector2(208, 300)
const KNIFE_DENSITY := 4.0
const KNIFE_GLIDE_DENSITY := 3.0
const KNIFE_GRID_SIZE := Vector2i(8, 12)
const KNIFE_STRIDE_FRAMES := 8
# First grid cell of each action. Frames run left to right in groups of four.
const KNIFE_LAYOUT := {
	"idle": Vector2i(0, 0),
	"walk": Vector2i(0, 1),
	"run": Vector2i(0, 2),
	"sprint_start": Vector2i(0, 4),
	"sprint": Vector2i(0, 5),
	"crouch_walk": Vector2i(0, 7),
	"jump": Vector2i(0, 8),
	"glide": Vector2i(0, 9),
	"land": Vector2i(0, 10),
	"climb": Vector2i(0, 11),
	"attack": Vector2i(4, 0),
	"attack_crouch": Vector2i(4, 4),
	"reaction": Vector2i(4, 8),
	"roll": Vector2i(4, 10),
}
const ROLL_FRAMES := 6
const SPRINT_START_FRAMES := 4
const MOTION_FRAMES := COLUMNS
const DYNAMIC_ATTACK_FRAMES := COLUMNS * ROWS

static var _knife_texture: Texture2D


static func draw_motion(canvas: Node2D, weapon: String, action: String, frame: int, facing: float, bob: float = 0.0) -> void:
	if weapon != "hunter_knife" and action != "climb":
		Clay.draw_motion(canvas, weapon, action, frame, facing, bob)
		return
	match action:
		"retreat":
			_draw(canvas, "walk", MOTION_FRAMES - 1 - frame, facing, bob)
		"crouch", "hurt":
			_draw(canvas, "reaction", frame + (COLUMNS if action == "hurt" else 0), facing, bob)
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


static func _draw(canvas: Node2D, atlas: String, frame: int, facing: float, bob: float = 0.0) -> void:
	if _knife_texture == null:
		_knife_texture = load(KNIFE_ATLAS_PATH) as Texture2D
	var first_cell: Vector2i = KNIFE_LAYOUT[atlas]
	var density := KNIFE_GLIDE_DENSITY if atlas == "glide" else KNIFE_DENSITY
	var cell := Vector2i(frame % COLUMNS, floori(float(frame) / COLUMNS))
	var region := Rect2(Vector2((first_cell + cell) * KNIFE_CELL_SIZE), Vector2(KNIFE_CELL_SIZE))
	canvas.draw_set_transform(Vector2(0.0, bob), 0.0, Vector2(facing, 1.0))
	canvas.draw_texture_rect_region(_knife_texture, Rect2(-KNIFE_ORIGIN / density, region.size / density), region)
	canvas.draw_set_transform(Vector2.ZERO)
