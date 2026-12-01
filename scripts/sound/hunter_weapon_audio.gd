extends RefCounted

const Config := preload("res://scripts/game/config_table.gd")
static var settings := Config.read("audio/sound")
static var WEAPON_CLIPS := Config.resources(settings.weapon_clips)
static var HUNTER_CLIPS := Config.resources(settings.hunter_clips)
