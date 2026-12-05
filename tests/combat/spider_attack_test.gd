extends SceneTree

const Bestiary := preload("res://scripts/character/ruin_bestiary.gd")
const Ruins := preload("res://scripts/scene/ruins.gd")

var failures := 0
var level: Ruins


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	change_scene_to_file("res://scenes/ruins.tscn")
	await scene_changed
	level = current_scene
	level.set_physics_process(false)
	var hunter := level.hunter
	hunter.set_physics_process(false)
	for enemy in level.enemies:
		enemy.set_physics_process(false)
	await physics_frame

	var attack: Dictionary = Bestiary.creatures.spider.attack
	var variants: Array = attack.projectile_variants
	check(attack.mode == "bolt" and variants.size() == 2 and
		variants[0].status_chance == 0.35 and variants[1].status_chance == 0.4,
		"spider has two ranged variants with the configured status chances")
	var poison := attack.merged(variants[0], true)
	var web := attack.merged(variants[1], true)
	check_launched_status_chances(attack)
	var start := Vector2(1000, 200)
	hunter.position = start
	hunter.rest()
	var full := hunter.health
	fire(poison, 1.0)
	check(hunter.health == full - 1 and hunter.poison_ticks == 3, "venom impact deals damage and applies poison")
	for second in range(3):
		for frame in range(59):
			hunter._update_spider_status(1.0 / 60.0)
		check(hunter.health == full - 1 - second, "no early poison tick at second %d" % (second + 1))
		hunter._update_spider_status(1.0 / 60.0)
		check(hunter.health == full - 2 - second, "poison removes 1 HP at second %d" % (second + 1))
	hunter._update_spider_status(1.0)
	check(hunter.poison_ticks == 0 and hunter.health == full - 4, "poison expires after exactly three ticks")

	hunter.rest()
	hunter.invincible_left = 0.0
	fire(web, 0.0)
	check(hunter.health == full - 1 and hunter.web_left == 0.0, "web can hit without rooting")
	hunter.invincible_left = 0.0
	fire(web, 1.0)
	check(hunter.web_left == hunter.WEB_DURATION, "web impact applies a 1.5-second root")
	Input.action_press("hunt_right")
	hunter._physics_process(1.0 / 60.0)
	Input.action_release("hunt_right")
	check(hunter.position.x == start.x and hunter.velocity.x == 0.0, "web suppresses movement input while gravity still applies")
	hunter._update_spider_status(1.5)
	check(hunter.web_left == 0.0, "web expires on its own")
	hunter.invincible_left = 1.0
	fire(web, 1.0)
	check(hunter.web_left == 0.0, "invincibility prevents web application")
	hunter.invincible_left = 0.0
	hunter.gear["頭部"] = "sealed_cap"
	fire(poison, 1.0)
	check(hunter.poison_ticks == 0 and hunter.health == full - 2, "sealed cap blocks venom damage and poison")
	hunter.gear.clear()
	hunter.rest()
	fire(poison, 1.0)
	hunter._update_spider_status(0.5)
	hunter.invincible_left = 0.0
	fire(poison, 1.0)
	var refreshed_health := hunter.health
	hunter._update_spider_status(2.5)
	check(hunter.poison_ticks == 1 and hunter.health == refreshed_health - 2, "venom refreshes the three-second timer without stacking")
	hunter.invincible_left = 0.0
	fire(web, 1.0)
	hunter.rest()
	check(hunter.poison_ticks == 0 and hunter.web_left == 0.0 and hunter.health == full, "rest clears both statuses")
	quit(1 if failures else 0)


func check_launched_status_chances(attack: Dictionary) -> void:
	level._add_monster("spider", 1000, 200)
	var spider: Ruins.Monster = level.enemies.back()
	spider.set_physics_process(false)
	var expected := {
		"poison": [0.35, 0.3875, 0.425, 0.4625, 0.5, 0.5],
		"spider_web": [0.4, 0.425, 0.45, 0.475, 0.5, 0.5],
	}
	for variant: Dictionary in attack.projectile_variants:
		spider.attack = attack.merged({"projectile_variants": [variant]}, true)
		for monster_level in range(1, 7):
			spider.level = monster_level
			spider.strike = float(attack.active) * 0.75
			spider.impact_index = 0
			spider.ai._update_strike()
			var launched := level.arrows.size() == 1
			check(launched and level.arrows[0].hostile == variant.kind and
				is_equal_approx(level.arrows[0].status_chance, expected[variant.kind][monster_level - 1]),
				"%s Lv.%d launches with %.2f%% status chance" % [
					variant.kind, monster_level, expected[variant.kind][monster_level - 1] * 100.0])
			level.arrows.clear()
	level.enemies.erase(spider)
	spider.queue_free()


func fire(attack: Dictionary, chance: float) -> void:
	var shot := attack.merged({"status_chance": chance}, true)
	level._launch_enemy_projectile(level.hunter.position + Vector2(-42, -19), 1.0, shot)
	level._update_arrows(0.12)


func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
	print("%s %s" % ["PASS" if condition else "FAIL", message])
