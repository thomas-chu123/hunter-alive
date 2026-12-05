extends SceneTree

const Ruins := preload("res://scripts/scene/ruins.gd")
const Campaign := Ruins.Campaign
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	failures += int(not ok)


func run() -> void:
	# In-memory overrides last only for this test process.
	Campaign.regions[0].presentation = {"stage_camera_top": -912, "brazier_min_gap": 211.0}
	change_scene_to_file(Campaign.scene_path({}))
	await scene_changed
	var level := current_scene as Ruins
	check(level.camera.limit_top == -912 and level.landscape.brazier_min_gap == 211.0,
		"regional presentation overrides camera and brazier defaults")

	var shot: Dictionary = Ruins.Armory.catalog.projectiles.arrow
	shot.speed = 635
	shot.lifetime = 0.72
	shot.height = 11
	level._attack(level.hunter.position, 1, true, 1, "thorn_bow")
	var arrow: Dictionary = level.arrows.back()
	check(arrow.speed == 635 and arrow.left == 0.72 and arrow.height == 11 and arrow.pierce == 1,
		"bow releases configured projectile with weapon-specific pierce")

	# Exercise the normal projectile update away from terrain and enemies.
	level.arrows.clear()
	var origin := Vector2(500, -1500)
	level._cast(origin, 1, "ember_staff", 1)
	var fireball: Dictionary = level.arrows.back()
	fireball.erase("cast_start")
	level._update_arrows(0.1)
	var fire: Dictionary = Ruins.Armory.catalog.projectiles.ember
	check(is_equal_approx(fireball.at.x, origin.x + float(fire.speed) * 0.1)
		and is_equal_approx(fireball.left, float(fire.lifetime) - 0.1),
		"fireball movement and lifetime follow its own projectile profile")

	var enemy := Ruins.Monster.new()
	Ruins.Bestiary.creatures.spider.motion_rules = {"patrol_speed": 37}
	enemy.configure("spider", Vector2.ZERO, level.hunter)
	check(enemy.motion_rules.patrol_speed == 37 and enemy.motion_rules.gravity == Ruins.Bestiary.rules.motion.gravity
		and Ruins.Bestiary.rules.motion.patrol_speed != 37, "species AI override keeps shared defaults intact")
	enemy.free()

	var wave: Dictionary = Ruins.HitEffects.settings.events.guard[0]
	wave.size = 77
	wave.duration = 0.12
	level.hit_effects.guard_impact(Vector2.ZERO, 1)
	var effect: Dictionary = level.hit_effects.shockwaves.back()
	check(effect.radius == 77 and effect.duration == 0.12 and effect.tint == Ruins.HitEffects.GUARD_TINT,
		"guard event uses configured radius, lifetime and tint")

	Ruins.stage_rules.stages.ruins.ambient_brightness = 1
	change_scene_to_file(Campaign.scene_path({"region": 0, "stage": 0}))
	await scene_changed
	var entry := current_scene as Ruins
	var entry_ambient := entry.get_node("AmbientLight") as CanvasModulate
	var rgb: Array = entry.presentation.ambient_rgb
	var minimum_color := Color.BLACK.lerp(Color(rgb[0], rgb[1], rgb[2]), 1.0 / 33.0)
	check(entry_ambient.color.is_equal_approx(minimum_color)
		and entry.background.self_modulate == entry_ambient.color,
		"indoor ruins ambient brightness 1 applies independently of entry_level")
	Ruins.reward_rules.cache_equipment_by_region.ruins = ["copper_helm", "ram_boots"]
	Ruins.reward_rules.cache_materials = 11
	entry.hunter.global_position = entry.landscape.reliquaries[0].global_position
	var capacity := Ruins.Progression.bag_capacity(entry.hunter.level)
	while entry.inventory.size() < capacity - 1:
		if not entry._grant_equipment("hunter_knife", 1, true):
			break
	var before := entry.materials
	entry._interact()
	check(not entry.landscape.cache_open and entry.materials == before and not entry.obtained_equipment.has("ram_boots"),
		"cache with insufficient space grants nothing and remains available")
	entry._remove_inventory_item(entry.inventory.back().uid)
	entry._interact()
	check(entry.landscape.cache_open and entry.materials == before + 11 and entry.obtained_equipment.has("copper_helm")
		and entry.obtained_equipment.has("ram_boots"), "cache grants configured items and material count together")
	entry._interact()
	check(entry.materials == before + 11, "opened cache cannot grant rewards twice")
	unload_current_scene()
	await process_frame
	await process_frame
	await check_scene_lighting()
	quit(1 if failures else 0)


func check_scene_lighting() -> void:
	var weather := root.get_node("WorldWeather")
	Ruins.stage_rules.stages.entry.merge({"weather_enable": 1, "rain_percent": 65}, true)
	change_scene_to_file("res://scenes/entry.tscn")
	await scene_changed
	var outdoor := current_scene as Ruins
	var sun := outdoor.get_node("Sunlight") as DirectionalLight2D
	var ambient := outdoor.get_node("AmbientLight") as CanvasModulate
	check(is_equal_approx(weather.get_current_weather().rain, 0.65),
		"entry applies configured rain before the first frame")
	weather.set_default_weather()
	var clear := ambient.color
	var clear_sun := sun.energy
	check(is_equal_approx(clear_sun, 0.48) and sun.color.is_equal_approx(Color(1, 0.88, 0.66))
		and sun.shadow_enabled and not outdoor.has_node("FloorVisibility")
		and not outdoor.has_node("Landscape/SunShafts"),
		"clear entry uses the authored warm directional sunlight across the scene")
	weather.set_weather(0.65, 0.95)
	weather._process(1.0)
	var transition := ambient.color
	check(transition.get_luminance() < clear.get_luminance() and sun.energy < clear_sun
		and outdoor.background.self_modulate == transition,
		"weather darkens outdoor ambient, backdrop, and directional sunlight together")
	weather._process(1.0)
	check(ambient.color.get_luminance() < transition.get_luminance() and sun.energy > 0.0,
		"overlapping storm and rain deepen shade while leaving diffuse sunlight")
	weather.set_default_weather()
	weather.set_weather(0.0, 0.0, 0.0, 0.0, 0.0, false)
	weather._process(2.0)
	check(is_zero_approx(sun.energy), "weather without sun turns off entry direct light")
	weather.set_default_weather()
	check(ambient.color == clear and is_equal_approx(sun.energy, clear_sun),
		"clear weather restores outdoor lighting")

	change_scene_to_file(Campaign.SCENES[Campaign.Region.CORRIDOR])
	await scene_changed
	var indoor := current_scene as Ruins
	var indoor_ambient := indoor.get_node("AmbientLight") as CanvasModulate
	var indoor_color := indoor_ambient.color
	var indoor_sun := indoor.get_node("Sunlight") as DirectionalLight2D
	check(indoor.has_node("FloorVisibility") and not indoor_sun.enabled
		and not weather.get_current_weather().sun and weather.get_current_weather().rain == 0.0,
		"indoor entrance enables floor masking and clears the preceding outdoor weather")
	weather.set_weather(1.0, 1.0)
	weather._process(2.0)
	check(indoor_ambient.color == indoor_color and indoor.background.self_modulate == indoor_color,
		"indoor ambient and backdrop stay steady during weather changes")
