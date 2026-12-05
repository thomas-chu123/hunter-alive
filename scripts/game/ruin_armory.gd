extends RefCounted

const Config := preload("res://scripts/game/config_table.gd")
static var catalog := Config.read("equipment/equipment")
static var WEAPONS: Dictionary = catalog.weapons
static var WEAR: Dictionary = catalog.armor


static func scribe_ice_count(rank: int) -> int:
	var counts: Array = WEAPONS.scribe_staff.ice_counts
	return int(counts[clampi(rank - 1, 0, counts.size() - 1)])


static func scribe_freeze_chance(rank: int) -> float:
	var chances: Array = WEAPONS.scribe_staff.freeze_chances
	return float(chances[clampi(rank - 1, 0, chances.size() - 1)])
