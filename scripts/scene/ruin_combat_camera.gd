extends Node2D

const Hunter := preload("res://scripts/character/ruin_hunter.gd")
const Monster := preload("res://scripts/character/ruin_monster.gd")

const EXPLORE_PRIORITY := 10
const COMBAT_PRIORITY := 20
const ENTER_DELAY := 0.25
const EXIT_DELAY := 1.3
const PUSH_IN_TIME := 0.30
const PULL_BACK_TIME := 0.60
const MELEE_ZOOM := 1.10
const LIGHT_HIT_ZOOM := 0.09
const HEAVY_HIT_ZOOM := 0.19
const DEFEAT_ZOOM := 0.32
const WIDE_DEFEAT_ZOOM := 0.17
const WIDE_ZOOM := 1.0
const IMPACT_IN_TIME := 0.07
const IMPACT_OUT_TIME := 0.26
const ENTER_DISTANCE := 200.0
const EXIT_DISTANCE := 275.0
const THREAT_DISTANCE := 420.0
const VERTICAL_DISTANCE := 120.0
const GIANT_SCALE := 1.5
const TARGET_BIAS := 0.25
const MAX_BIAS := 96.0

var camera := Camera2D.new()
var host := PhantomCameraHost.new()
var explore := PhantomCamera2D.new()
var combat := PhantomCamera2D.new()

var _hunter: Hunter
var _offset: Vector2
var _limits: Vector4i
var _target: Monster
var _engaged := false
var _keep_wide := false
var _enter_elapsed := 0.0
var _quiet_elapsed := 0.0
var _base_zoom := MELEE_ZOOM
var _impact_zoom := 0.0
var _impact_tween: Tween
var _defeat_pulse := false


func setup(hunter: Hunter, limits: Vector4i, vertical_offset: float, smoothing_speed: float) -> void:
	_hunter = hunter
	_offset = Vector2(0.0, vertical_offset)
	_limits = limits
	camera.name = "Camera2D"
	camera.position = to_local(hunter.global_position + _offset)
	_apply_limits()
	camera.add_child(host)
	add_child(camera)
	_configure_shot(explore, "Explore", EXPLORE_PRIORITY, PULL_BACK_TIME, smoothing_speed)
	_configure_shot(combat, "Combat", 0, PUSH_IN_TIME, smoothing_speed)
	combat.zoom = Vector2.ONE * MELEE_ZOOM
	camera.make_current()
	explore.teleport_position()


func _configure_shot(shot: PhantomCamera2D, shot_name: String, priority: int, transition_time: float, smoothing_speed: float) -> void:
	shot.name = shot_name
	if shot.priority != priority:
		shot.priority = priority
	shot.follow_mode = PhantomCamera2D.FollowMode.SIMPLE
	shot.follow_target = _hunter
	shot.follow_offset = _offset
	shot.follow_damping = smoothing_speed > 0.0
	shot.follow_damping_value = Vector2.ONE * (2.0 / maxf(smoothing_speed, 0.001))
	shot.tween_on_load = false
	shot.tween_resource = PhantomCameraTween.new()
	shot.set_tween_duration(transition_time)
	shot.set_tween_transition(Tween.TRANS_SINE)
	shot.set_tween_ease(Tween.EASE_IN_OUT)
	shot.limit_left = _limits.x
	shot.limit_top = _limits.y
	shot.limit_right = _limits.z
	shot.limit_bottom = _limits.w
	# The Host resets 2D limits at the start of a blend. Both shots use the same limits.
	shot.is_tweening.connect(_apply_limits)
	add_child(shot)


func _apply_limits() -> void:
	if Vector4i(camera.limit_left, camera.limit_top, camera.limit_right, camera.limit_bottom) != _limits:
		camera.limit_left = _limits.x
		camera.limit_top = _limits.y
		camera.limit_right = _limits.z
		camera.limit_bottom = _limits.w


func update_combat(delta: float, enemies: Array[Monster], projectile_nearby: bool) -> void:
	var nearest: Monster
	var nearest_distance := INF
	var target_near := false
	var threats := 0
	var wide := projectile_nearby
	for enemy in enemies:
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or enemy.health <= 0:
			continue
		if enemy.state not in [Monster.State.CHASE, Monster.State.WINDUP, Monster.State.STRIKE, Monster.State.RECOVER, Monster.State.STAGGER]:
			continue
		var separation := enemy.global_position - _hunter.global_position
		var distance := absf(separation.x)
		if absf(separation.y) > VERTICAL_DISTANCE or distance > THREAT_DISTANCE:
			continue
		threats += 1
		wide = wide or _needs_wide_shot(enemy)
		if enemy == _target and distance <= EXIT_DISTANCE:
			target_near = true
		if distance < nearest_distance:
			nearest = enemy
			nearest_distance = distance

	if not target_near:
		var target_range := EXIT_DISTANCE if _engaged else ENTER_DISTANCE
		_target = nearest if nearest_distance <= target_range else null
	var has_threat := is_instance_valid(_target) or wide
	var movement_needs_space := not _hunter.is_on_floor() or _hunter.roll_left > 0.0 or _hunter.prop_climbing or _hunter.wall_holding
	if not _engaged:
		_keep_wide = wide or threats > 1
		if _keep_wide and not _defeat_pulse and _impact_tween != null:
			_cancel_impact()
		_enter_elapsed = _enter_elapsed + delta if has_threat and not movement_needs_space else 0.0
		if _enter_elapsed >= ENTER_DELAY:
			_enter_combat(wide or threats > 1)
		return

	_quiet_elapsed = 0.0 if has_threat else _quiet_elapsed + delta
	if _quiet_elapsed >= EXIT_DELAY and not movement_needs_space and not _defeat_pulse:
		_leave_combat()
		return

	if has_threat:
		# Widen immediately for new threats. Hold the composition during evasive movement.
		if wide or threats > 1:
			_keep_wide = true
		elif not movement_needs_space:
			_keep_wide = false
		if _keep_wide and not _defeat_pulse and _impact_tween != null:
			_cancel_impact()
		if _keep_wide:
			combat.follow_offset = _offset
		elif not movement_needs_space:
			_update_target_bias()
	_base_zoom = move_toward(_base_zoom, WIDE_ZOOM if _keep_wide else MELEE_ZOOM, delta * 0.45)
	_update_zoom()


func _needs_wide_shot(enemy: Monster) -> bool:
	return enemy.boss_scale * enemy.visual_scale >= GIANT_SCALE or enemy._attack_value("mode") != "melee"


func _update_target_bias() -> void:
	var bias := 0.0
	if is_instance_valid(_target):
		bias = clampf((_target.global_position.x - _hunter.global_position.x) * TARGET_BIAS, -MAX_BIAS, MAX_BIAS)
	combat.follow_offset = _offset + Vector2(bias, 0.0)


func _enter_combat(wide: bool) -> void:
	_engaged = true
	_keep_wide = wide
	_base_zoom = WIDE_ZOOM if wide else MELEE_ZOOM
	combat.follow_offset = _offset
	if not wide:
		_update_target_bias()
	_update_zoom()
	combat.priority = COMBAT_PRIORITY


func _leave_combat() -> void:
	_engaged = false
	_keep_wide = false
	_enter_elapsed = 0.0
	_quiet_elapsed = 0.0
	_target = null
	if combat.priority != 0:
		combat.priority = 0
	_cancel_impact()


func punctuate_hit(enemy: Monster, heavy: bool) -> void:
	if _keep_wide or _needs_wide_shot(enemy) or _defeat_pulse or (_impact_tween != null and not heavy):
		return
	var separation := enemy.global_position - _hunter.global_position
	if absf(separation.x) > EXIT_DISTANCE or absf(separation.y) > VERTICAL_DISTANCE:
		return
	_start_pulse(HEAVY_HIT_ZOOM if heavy else LIGHT_HIT_ZOOM, 0.03 if heavy else 0.0, IMPACT_OUT_TIME)


func punctuate_defeat(world_point: Vector2) -> void:
	var screen_point := get_viewport().get_canvas_transform() * world_point
	if not get_viewport_rect().has_point(screen_point):
		return
	var distant := absf(world_point.x - _hunter.global_position.x) > EXIT_DISTANCE
	_start_pulse(WIDE_DEFEAT_ZOOM if _keep_wide or distant else DEFEAT_ZOOM, 0.10, 0.37, true)


func _start_pulse(amount: float, hold: float, release: float, defeat := false) -> void:
	if _impact_tween != null:
		_impact_tween.kill()
	_defeat_pulse = defeat
	var peak := maxf(amount, _impact_zoom)
	_impact_tween = create_tween().set_ignore_time_scale(true)
	_impact_tween.tween_method(_set_impact_amount, _impact_zoom, peak, IMPACT_IN_TIME) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_impact_tween.tween_interval(hold)
	_impact_tween.tween_method(_set_impact_amount, peak, 0.0, release) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_impact_tween.tween_callback(_cancel_impact)


func _set_impact_amount(amount: float) -> void:
	_impact_zoom = amount
	_update_zoom()


func _update_zoom() -> void:
	explore.zoom = Vector2.ONE * (WIDE_ZOOM + _impact_zoom)
	combat.zoom = Vector2.ONE * (_base_zoom + _impact_zoom)


func _cancel_impact() -> void:
	if _impact_tween != null:
		_impact_tween.kill()
		_impact_tween = null
	_defeat_pulse = false
	_set_impact_amount(0.0)


func reset_to_explore() -> void:
	# Complete an in-flight blend before snapping to the respawn position.
	explore.set_tween_duration(0.0)
	_leave_combat()
	explore.teleport_position()
	host.process(PULL_BACK_TIME)
	explore.set_tween_duration(PULL_BACK_TIME)
	camera.force_update_scroll()
