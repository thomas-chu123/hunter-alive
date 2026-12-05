extends SceneTree

const Ruins := preload("res://scripts/scene/ruins.gd")
const Monster := preload("res://scripts/character/ruin_monster.gd")
const CombatCamera := preload("res://scripts/scene/ruin_combat_camera.gd")

var level: Ruins
var rig: CombatCamera
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	change_scene_to_file("res://scenes/ruins.tscn")
	await scene_changed
	level = current_scene
	rig = level.combat_camera
	for enemy in level.enemies:
		enemy.queue_free()
	level.enemies.clear()
	level.hunter.position = Vector2(1255.0, 539.0)
	await wait(0.35)
	check(level.hunter.is_on_floor(), "hunter settles on the level floor")
	level.hunter.set_physics_process(false)
	check(rig.host.get_active_pcam() == rig.explore and zoom_is(1.0), "level opens on the exploration camera")
	var limits := Vector4i(level.camera.limit_left, level.camera.limit_top, level.camera.limit_right, level.camera.limit_bottom)
	var enemy := threat("spider", 84.0)
	enemy.state = Monster.State.PATROL
	await wait(0.31)
	check(rig.host.get_active_pcam() == rig.explore, "nearby patrol holds exploration framing")

	enemy.state = Monster.State.CHASE
	await wait(0.12)
	check(rig.host.get_active_pcam() == rig.explore, "brief chase stays below the entry threshold")
	await wait(0.25)
	check(rig.host.get_active_pcam() == rig.combat and level.camera.zoom.x > 1.0
		and level.camera.zoom.x < 1.10, "host blends toward combat zoom")
	check(Vector4i(level.camera.limit_left, level.camera.limit_top, level.camera.limit_right,
		level.camera.limit_bottom) == limits, "camera limits survive the blend")
	await wait(0.3)
	check(zoom_is(1.10) and is_equal_approx(rig.combat.follow_offset.x, 21.0), "melee zoom biases toward the threat")

	level._hit_monster(enemy, 1, false, enemy.position, 1.0, false, "hunter_knife", 1)
	var peak := await sample_zoom(0.12)
	check(peak > 1.18 and peak <= 1.191, "ordinary confirmed hit visibly punches in")
	level._hit_monster(enemy, 1, false, enemy.position, 1.0, false, "hunter_knife", 3)
	peak = await sample_zoom(0.14)
	check(peak > 1.28 and peak <= 1.291, "third confirmed hit overrides the light pulse during hitstop")
	await wait(0.28)
	check(zoom_is(1.10) and level.camera.offset == Vector2.ZERO, "temporary zoom and shake recover")

	var shield := threat("shield_heron", 100.0)
	shield.state = Monster.State.PATROL
	level._hit_monster(shield, 1, false, shield.position, -shield.facing, false, "hunter_knife", 3)
	await wait(0.11)
	check(shield.health == shield.max_health and zoom_is(1.10), "blocked finisher does not punch in")
	enemy.state = Monster.State.PATROL
	shield.windup = 0.5
	level._hit_monster(shield, 1, true, shield.position, -shield.facing, false, "hunter_knife", 1)
	peak = await sample_zoom(0.12)
	check(not shield.armed and peak > 1.28, "successful disarm punches in on a non-finisher")
	level.enemies.erase(shield)
	shield.queue_free()
	enemy.state = Monster.State.CHASE
	await wait(0.25)

	level.hunter.roll_left = 0.1
	enemy.position.x = level.hunter.position.x + 310.0
	await wait(0.32)
	check(zoom_is(1.10) and is_equal_approx(rig.combat.follow_offset.x, 21.0), "backward evasion holds the shot")
	level.hunter.roll_left = 0.0
	enemy.position.x = level.hunter.position.x + 84.0
	await wait(0.10)

	var second := threat("spider", -90.0)
	await wait(0.30)
	check(zoom_is(1.0) and is_zero_approx(rig.combat.follow_offset.x), "two threats restore the wide shot")
	level.enemies.erase(second)
	second.queue_free()
	enemy.visual_scale = 1.6
	await wait(0.30)
	check(zoom_is(1.0), "giant enemies keep the wide shot")
	enemy.visual_scale = 1.0
	var ranged := threat("lizard", 300.0)
	var ranged_attack := ranged.attack
	await wait(0.30)
	check(zoom_is(1.0), "active ranged threat keeps the wide shot")
	level.enemies.erase(ranged)
	ranged.queue_free()
	await wait(0.30)
	check(zoom_is(1.10), "single melee threat restores the close shot")

	level._launch_enemy_projectile(level.hunter.position + Vector2(340, -40), -1.0, ranged_attack)
	await wait(0.30)
	check(zoom_is(1.0), "nearby hostile projectile widens the shot after its source is gone")
	level.arrows.clear()
	await wait(0.30)

	enemy.state = Monster.State.RETURN
	await wait(0.75)
	check(zoom_is(1.10), "quiet period holds combat framing")
	await wait(1.30)
	check(rig.host.get_active_pcam() == rig.explore and zoom_is(1.0), "sustained disengagement restores exploration")

	# A ranged lethal hit can land before the combat shot is active.
	var clip := level.hit_effects.defeat_voice.stream as AudioStreamWAV
	check(clip != null and clip.stereo and clip.mix_rate == 44100 and clip.format == AudioStreamWAV.FORMAT_16_BITS
		and is_equal_approx(clip.get_length(), 1.0), "ElevenLabs defeat clip loads in stereo")
	var center := enemy.body_hitbox().get_center()
	var enemy_count_before := level.enemies.size()
	level._hit_monster(enemy, enemy.health, false, center, 1.0, true, "hunter_bow")
	var burst_count := 0
	for spark: Dictionary in level.hit_effects.sparks:
		if spark.point.is_equal_approx(center) and spark.rays.size() == 24:
			burst_count += 1
	check(burst_count == 1 and enemy.is_queued_for_deletion() and level.enemies.size() == enemy_count_before - 1,
		"lethal hit removes the monster and bursts once from its body center")
	check(level.hit_effects.defeat_voice.playing, "lethal hit starts the defeat audio player")
	peak = await sample_zoom(0.20)
	check(rig.host.get_active_pcam() == rig.explore and peak > 1.31 and peak <= 1.321,
		"defeat punches in before the combat camera engages")
	await wait(0.70)
	check(zoom_is(1.0) and level.hit_effects.sparks.is_empty()
		and level.hit_effects.shockwaves.is_empty() and level.hit_effects.starbursts.is_empty(),
		"death burst expires and the zoom recovers")

	enemy = threat("spider", 84.0)
	await wait(0.65)
	level._hit_monster(enemy, enemy.health, false, enemy.position, 1.0, false, "hunter_knife", 3)
	peak = await sample_zoom(0.18)
	check(rig.host.get_active_pcam() == rig.combat and peak > 1.41 and peak <= 1.421,
		"lethal finisher reaches the stronger combat defeat zoom")
	level._retry()
	check(not rig._defeat_pulse and level.hit_effects.sparks.is_empty()
		and not level.hit_effects.defeat_voice.playing,
		"retry clears defeat feedback")
	var half_view := root.get_visible_rect().size * 0.5
	var camera_target := level.hunter.global_position + rig.explore.follow_offset
	var expected := camera_target.clamp(Vector2(limits.x, limits.y) + half_view,
		Vector2(limits.z, limits.w) - half_view)
	check(rig.host.get_active_pcam() == rig.explore and zoom_is(1.0)
		and level.camera.get_screen_center_position().is_equal_approx(expected),
		"retry snaps exploration zoom and camera position to camp")
	quit(1 if failures else 0)


func threat(species: String, offset: float) -> Monster:
	level._add_monster(species, level.hunter.position.x + offset, level.hunter.position.y)
	var enemy := level.enemies.back() as Monster
	enemy.set_physics_process(false)
	enemy.state = Monster.State.CHASE
	return enemy


func wait(seconds: float) -> Signal:
	return create_timer(seconds, true, false, true).timeout


func sample_zoom(seconds: float) -> float:
	var timer := create_timer(seconds, true, false, true)
	var peak := level.camera.zoom.x
	while timer.time_left > 0.0:
		await process_frame
		peak = maxf(peak, level.camera.zoom.x)
	return peak


func zoom_is(expected: float) -> bool:
	return absf(level.camera.zoom.x - expected) < 0.006


func check(passed: bool, message: String) -> void:
	print("%s %s" % ["PASS" if passed else "FAIL", message])
	if not passed:
		print("  hunter=%s camera=%s zoom=%s active=%s" % [level.hunter.global_position,
			level.camera.global_position, level.camera.zoom, rig.host.get_active_pcam()])
	failures += int(not passed)
