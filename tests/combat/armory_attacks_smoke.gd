extends SceneTree

const Ruins := preload("res://scripts/scene/ruins.gd")
const Equipment := preload("res://scripts/game/ruin_equipment.gd")
const Armory := preload("res://scripts/game/ruin_armory.gd")
const Monster := preload("res://scripts/character/ruin_monster.gd")
const HunterSprites := preload("res://scripts/character/hunter_sprites.gd")
const ORDER := ["sluice_spear", "tide_hammer", "gate_halberd", "root_blade", "fang_dagger",
	"thorn_bow", "scribe_staff", "ember_staff", "hunter_bow", "hunter_knife"]

var level: Ruins
var failed := false
var releases := 0
var audio_signatures := {}


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	change_scene_to_file("res://scenes/ruins.tscn")
	await scene_changed
	level = current_scene
	var hunter := level.hunter
	for enemy in level.enemies:
		enemy.queue_free()
	level.enemies.clear()
	level.notice_left = 0.0
	var args := OS.get_cmdline_user_args()
	if "--scribe-ice" in args:
		await check_scribe_ice()
		quit(1 if failed else 0)
		return
	if "--attack-footing" in args:
		await check_attack_footing()
		quit(1 if failed else 0)
		return
	if "--opening-bow" in args or "--thorn-bow" in args:
		await check_bow_movement("thorn_bow" if "--thorn-bow" in args else "hunter_bow")
		quit(1 if failed else 0)
		return
	level.camera.zoom = Vector2.ONE * 2.35
	level.camera.position.y = -81.0
	level.camera.position_smoothing_enabled = false
	hunter.position = Vector2(1255.0, 539.0)
	root.get_node("GameMusic").play_region(-1)
	AudioServer.set_bus_volume_db(0, 0.0)
	hunter.attacked.connect(_on_attack)
	hunter.cast.connect(_on_cast)
	for weapon in Armory.WEAPONS:
		level._grant_equipment(weapon)
	level._grant_equipment("ember_staff")
	await frames(62)

	for weapon in ORDER:
		await key(KEY_I)
		await frames(3)
		if hunter.selected_weapon() != weapon:
			var index := level.gear_ids.find(weapon)
			level.gear_list.select(index)
			level.gear_list.item_selected.emit(index)
			await key(KEY_E)
		check(hunter.selected_weapon() == weapon, "equipped through inventory: " + weapon)
		check(level.gear_portrait_pose.is_visible_in_tree() == (weapon != "hunter_knife"), "portrait matches weapon: " + weapon)
		var base_size := level.gear_portrait_base.get_size()
		var portrait_size := level.gear_portrait.size
		var base_height := minf(portrait_size.y, base_size.y * portrait_size.x / base_size.x)
		var pose_height := base_size.y / HunterSprites.KNIFE_DENSITY * level.gear_portrait_pose.scale.y
		check(is_equal_approx(pose_height, base_height)
			and is_equal_approx(level.gear_portrait_pose.position.y, (portrait_size.y + base_height) * 0.5),
			"portrait keeps the original body size and foot position: " + weapon)
		await frames(22 if weapon == "sluice_spear" else 8)
		await key(KEY_I)
		await frames(9)
		var before := releases
		await key(KEY_J)
		await frames(ceili(hunter.weapon_period(weapon) * 60.0) + 11)
		check(releases == before + 1, "one release: " + weapon)
		if weapon == "scribe_staff":
			await frames(24)
		check(hunter.attack_left == 0.0, "returns to held pose: " + weapon)
	check(audio_signatures.size() == ORDER.size(), "all ten weapons have distinct release samples")

	hunter.select_weapon("sluice_spear")
	level._add_monster("lizard", hunter.position.x + 108.0)
	var target := level.enemies.back() as Monster
	target.set_physics_process(false)
	target.health = 12
	await key(KEY_J)
	await frames(36)
	check(target.health == 12 - hunter.weapon_damage("sluice_spear"), "spear damages an enemy beyond short-knife reach")
	await frames(12)
	quit(1 if failed else 0)


func check_scribe_ice() -> void:
	var hunter := level.hunter
	hunter.respawn(Vector2(1255, 539))
	level._grant_equipment("scribe_staff")
	hunter.select_weapon("scribe_staff")
	await frames(8)
	var origin := hunter.position + Vector2(40, -115)
	var counts := [1, 1, 2, 2, 3]
	var chances := [0.15, 0.20, 0.25, 0.30, 0.35]
	for rank in range(1, 6):
		hunter.item_ranks["scribe_staff"] = rank
		await fire_scribe_ice(4)
		var count: int = counts[rank - 1]
		check(hunter.mana == 4 - count and level.arrows.size() == count and level.arrows.all(func(ice):
			return ice.ice and is_equal_approx(ice.freeze_chance, chances[rank - 1])),
			"rank %d spends %d mana for %d ice chunks at %d%% freeze per hit" % [
				rank, count, count, roundi(chances[rank - 1] * 100.0)])
		level.arrows.clear()
	for mana in [3, 2, 1, 0]:
		await fire_scribe_ice(mana)
		check(hunter.mana == 0 and level.arrows.size() == mana and (mana > 0 or hunter.attack_left == 0.0),
			"rank 5 with %d mana launches exactly %d ice chunks" % [mana, mana])
		level.arrows.clear()
	hunter.item_ranks["scribe_staff"] = 1

	level._add_monster("lizard", origin.x + 170, origin.y + 100)
	var target := level.enemies.back() as Monster
	target.set_physics_process(false)
	target.health = 20
	var wall := StaticBody2D.new()
	wall.position = origin + Vector2(80, 0)
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(16, 220)
	collider.shape = shape
	wall.add_child(collider)
	level.add_child(wall)
	await frames(2)
	level._cast(origin, 1.0, "scribe_staff", 1)
	level.arrows.front().freeze_chance = 1.0
	await frames(28)
	check(target.health == 20 and target.frozen_left == 0.0 and level.arrows.is_empty(),
		"terrain stops ice and shields the enemy")
	wall.queue_free()
	await frames(2)

	level._cast(origin, 1.0, "scribe_staff", 1)
	var ice: Dictionary = level.arrows.front()
	ice.freeze_chance = 1.0
	await frames(12)
	check(ice.heading.y > 0.1 and ice.target_id == target.get_instance_id(),
		"ice turns toward an enemy below the initial trajectory")
	await frames(25)
	check(target.health == 20 - hunter.weapon_damage("scribe_staff") and is_equal_approx(target.frozen_left, 1.5),
		"homing hit deals damage and applies the configured freeze")
	var position_before := target.position
	var age_before := target.age
	target.set_physics_process(true)
	await frames(45)
	check(target.frozen_left > 0.0 and target.position == position_before and target.age == age_before,
		"frozen enemy suspends movement and AI")
	await frames(50)
	check(target.frozen_left == 0.0 and target.age > age_before,
		"enemy AI resumes after thawing")


func fire_scribe_ice(mana: int) -> void:
	level.hunter.respawn(Vector2(1255, 539))
	await frames(4)
	level.hunter.mana = mana
	level.hunter.mana_recovery_left = level.hunter.MANA_RECOVERY_INTERVAL
	Input.action_press("hunt_attack")
	await frames(1)
	Input.action_release("hunt_attack")
	await frames(35)


func check_attack_footing() -> void:
	var hunter := level.hunter
	level._grant_equipment("root_blade")
	level._grant_equipment("ember_staff")
	for weapon in ["root_blade", "hunter_bow", "ember_staff", "hunter_knife"]:
		hunter.respawn(Vector2(1255.0, 539.0))
		hunter.select_weapon(weapon)
		Input.action_press("hunt_right")
		await frames(10)
		check(hunter.is_on_floor() and hunter.velocity.x > 0.0, "running before attack: " + weapon)
		var planted_x := hunter.position.x
		Input.action_press("hunt_attack")
		await frames(1)
		Input.action_release("hunt_attack")
		check(hunter.attack_left > 0.0 and is_equal_approx(hunter.position.x, planted_x),
			"plants immediately when attacking: " + weapon)
		Input.action_release("hunt_right")
		Input.action_press("hunt_left")
		var duration_frames := ceili(hunter.attack_duration * Engine.physics_ticks_per_second)
		await frames(duration_frames - 2)
		check(hunter.attack_left > 0.0 and is_equal_approx(hunter.position.x, planted_x) and hunter.facing > 0.0,
			"keeps footing and direction through the swing: " + weapon)
		await frames(6)
		Input.action_release("hunt_left")
		check(hunter.attack_left <= 0.0 and hunter.position.x < planted_x and hunter.facing < 0.0,
			"resumes steering after the swing: " + weapon)

	hunter.respawn(Vector2(1255.0, 539.0))
	await frames(4)
	var jump_origin := hunter.position
	Input.action_press("hunt_right")
	Input.action_press("hunt_jump")
	Input.action_press("hunt_attack")
	await frames(4)
	Input.action_release("hunt_right")
	Input.action_release("hunt_jump")
	Input.action_release("hunt_attack")
	check(hunter.attack_left > 0.0 and not hunter.is_on_floor() and hunter.position.x > jump_origin.x
		and hunter.position.y < jump_origin.y, "can steer during an airborne attack")


func check_bow_movement(weapon: String) -> void:
	var hunter := level.hunter
	level.camera.zoom = Vector2.ONE * 2.45
	level.camera.position.y = -76.0
	level.camera.position_smoothing_enabled = false
	await frames(20)
	if weapon == "thorn_bow":
		level._grant_equipment(weapon)
		await key(KEY_I)
		await frames(3)
		var index := level.gear_ids.find(weapon)
		level.gear_list.select(index)
		level.gear_list.item_selected.emit(index)
		await key(KEY_E)
		await frames(24)
		await key(KEY_I)
	else:
		check(hunter.selected_weapon() == "hunter_knife", "the temple opens with the short knife")
		Input.action_press("hunt_switch")
		await frames(2)
		Input.action_release("hunt_switch")
	check(hunter.selected_weapon() == weapon, "equipped the requested bow: " + weapon)
	await frames(12)

	Input.action_press("hunt_right")
	await frames(21)
	Input.action_release("hunt_right")
	check(hunter.facing > 0.0 and is_equal_approx(hunter.velocity.x, hunter.RUN_SPEED), "runs right with " + weapon)
	Input.action_press("hunt_left")
	await frames(41)
	Input.action_release("hunt_left")
	check(hunter.facing < 0.0 and is_equal_approx(hunter.velocity.x, -hunter.RUN_SPEED), "runs left with " + weapon)
	if weapon == "thorn_bow":
		await check_bow_shot(weapon, -1.0)
	Input.action_press("hunt_walk")
	Input.action_press("hunt_right")
	await frames(36)
	Input.action_release("hunt_right")
	Input.action_release("hunt_walk")
	check(is_equal_approx(hunter.velocity.x, hunter.WALK_SPEED), "uses the slow walk with " + weapon)
	await check_bow_shot(weapon, 1.0)


func check_bow_shot(weapon: String, direction: float) -> void:
	await frames(14)
	print("Shot input frame %d, direction %d" % [Engine.get_process_frames(), int(direction)])
	await key(KEY_J)
	await frames(ceili(level.hunter.weapon_period(weapon) * 60.0 * 0.75) + 2)
	var arrow: Dictionary = {} if level.arrows.is_empty() else level.arrows.back()
	check(arrow.get("weapon") == weapon and arrow.get("direction") == direction
		and arrow.get("pierce") == int(weapon == "thorn_bow"), "arrow shoots forward with " + weapon)
	await frames(13)


func _on_attack(_origin: Vector2, _facing: float, ranged: bool, _damage: int, weapon: String) -> void:
	check(ranged == (weapon in ["hunter_bow", "thorn_bow"]), "ranged routing: " + weapon)
	if ranged:
		check(level.arrows.back().weapon == weapon and level.arrows.back().pierce == int(weapon == "thorn_bow"),
			"arrow keeps its projectile behavior: " + weapon)
	_observe_release(weapon)


func _on_cast(_origin: Vector2, _facing: float, weapon: String, _projectile_count: int) -> void:
	var spawned: bool = not level.arrows.is_empty() and level.arrows.back().spell \
		and level.arrows.back().get("ice", false) == (weapon == "scribe_staff")
	check(spawned, "staff creates its own spell: " + weapon)
	_observe_release(weapon)


func _observe_release(weapon: String) -> void:
	releases += 1
	var effects := level.hit_effects
	var voice: AudioStreamPlayer
	match weapon:
		"hunter_bow": voice = effects.bow_voice
		"hunter_knife": voice = effects.swing_voice
		_: voice = effects.weapon_voices.get(weapon)
	check(is_instance_valid(voice) and voice.stream is AudioStreamWAV, "weapon sample selected: " + weapon)
	if is_instance_valid(voice) and voice.stream is AudioStreamWAV:
		var sample := voice.stream as AudioStreamWAV
		audio_signatures[sample.data.hex_encode().sha256_text()] = true
		if DisplayServer.get_name() != "headless" or OS.has_feature("movie"):
			check(voice.playing, "weapon sample plays: " + weapon)
	print("RELEASE frame=%d weapon=%s label=%s" % [Engine.get_process_frames(), weapon, Equipment.item(weapon)[0]])


func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event)
	await process_frame
	event = event.duplicate()
	event.pressed = false
	root.push_input(event)


func frames(count: int) -> void:
	for index in range(count):
		await physics_frame


func check(condition: bool, message: String) -> void:
	failed = failed or not condition
	print("%s %s" % ["PASS" if condition else "FAIL", message])
