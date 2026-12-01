extends RefCounted

enum Region { TEMPLE, CORRIDOR, COURT, VOLCANO }

const INTRO_STAGE := -1
const Config := preload("res://scripts/game/config_table.gd")
static var settings := Config.read("campaign/campaign")
static var scene_routes := Config.read("campaign/stage_change")
static var ENTRY_SCENE: String = scene_routes.entry
static var TITLE_SCENE: String = scene_routes.title
static var TRAP_COURSE_SCENE: String = scene_routes.trap_course
static var BOSS_STAGE: int = settings.boss_stage
static var regions: Array = settings.regions
static var IDS := regions.map(func(region: Dictionary) -> String: return region.id)
static var SCENES := IDS.map(func(id: String) -> String: return scene_routes.regions[id].entry)
static var NAMES := regions.map(func(region: Dictionary) -> String: return region.name)


static func scene_path(checkpoint: Dictionary) -> String:
	var region: Variant = checkpoint.get("region", Region.TEMPLE)
	if not region is int or region < 0 or region >= IDS.size():
		region = Region.TEMPLE
	if region == Region.TEMPLE and checkpoint.get("stage") == INTRO_STAGE:
		return ENTRY_SCENE
	return SCENES[region]
