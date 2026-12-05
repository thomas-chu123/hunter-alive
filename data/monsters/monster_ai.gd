extends LimboHSM

# These IDs also form the actor's public state and hit-result interface.
enum State { PATROL, NOTICE, CHASE, WINDUP, STRIKE, RECOVER, RETURN, STAGGER }
enum HitResult { BLOCKED, DAMAGED, DISARMED }

const Hunter := preload("res://scripts/character/ruin_hunter.gd")

const STATES := [&"Patrol", &"Notice", &"Chase", &"Windup", &"Strike", &"Recover", &"Return", &"Stagger"]
const GROUND_TREES: Array[BehaviorTree] = [
	preload("trees/patrol.tres"),
	preload("trees/notice.tres"),
	preload("trees/chase.tres"),
	preload("trees/windup.tres"),
	preload("trees/strike.tres"),
	preload("trees/recover.tres"),
	preload("trees/return.tres"),
	preload("trees/stagger.tres"),
]
const HOVER_PATROL: BehaviorTree = preload("trees/hover_patrol.tres")

var monster: CharacterBody2D
var states: Array[BTState] = []
var active_id: int = State.PATROL
var requested_id: int = State.PATROL
var ticking := false
var airborne := false
var hover_base := Vector2.ZERO
var target_offset := Vector2.ZERO
var target_in_sight := false


func start(actor: CharacterBody2D) -> void:
	monster = actor
	airborne = not monster.hover.is_empty()
	update_mode = LimboHSM.MANUAL
	for id in range(STATES.size()):
		var leaf := BTState.new()
		leaf.name = STATES[id]
		leaf.set_scene_root_hint(monster)
		leaf.behavior_tree = HOVER_PATROL if airborne and id in [
			State.PATROL, State.NOTICE, State.CHASE, State.RETURN,
		] else GROUND_TREES[id]
		add_child(leaf)
		states.append(leaf)
	active_id = requested_id
	initial_state = states[active_id]
	initialize(monster)
	set_active(true)


func current_state() -> int:
	return requested_id


func request_state(id: int) -> void:
	requested_id = id
	if not ticking and not states.is_empty() and active_id != requested_id:
		active_id = requested_id
		change_active_state(states[active_id])


func tick(delta: float) -> void:
	monster.reacquire_left = maxf(monster.reacquire_left - delta, 0.0)
	if airborne:
		_prepare_hover(delta)
	else:
		_prepare_ground(delta)

	# Changing a BTState while its tree is ticking would abort the running task.
	ticking = true
	update(delta)
	ticking = false
	request_state(requested_id)


func _prepare_ground(delta: float) -> void:
	monster.jump_delay = maxf(monster.jump_delay - delta, 0.0)
	monster.velocity.y = minf(monster.velocity.y + float(monster.motion_rules.gravity) * delta,
		float(monster.motion_rules.fall_speed))
	target_offset = monster.target.position - monster.position
	target_in_sight = absf(target_offset.x) <= float(monster.profile.sight) and (
		absf(target_offset.y) <= float(monster.motion_rules.chase_height) and monster._clear_to_target())
	if target_in_sight:
		get_blackboard().set_var(&"last_seen", monster.target.position)
	monster.lost_sight = 0.0 if target_in_sight else monster.lost_sight + delta
	monster.requested_speed = 0.0
	if current_state() in [State.NOTICE, State.CHASE] and (
			(target_in_sight and not _inside_leash(monster.target.position)) or not _inside_leash(monster.position)):
		_begin_return()


func _prepare_hover(delta: float) -> void:
	if monster.windup <= 0.0 and monster.strike <= 0.0:
		monster.hover_patrol_time += delta
	var hover: Dictionary = monster.hover
	hover_base = monster.home + Vector2(
		sin(monster.hover_patrol_time * float(hover.horizontal_rate)) * float(monster.profile.patrol_radius),
		-float(hover.height) + sin(monster.age * float(hover.bob_rate)) * float(hover.bob_height))
	if current_state() != State.STAGGER:
		monster.hover_recoil = move_toward(monster.hover_recoil, 0.0, delta * float(hover.recoil_decay))
		monster.position = hover_base + Vector2(monster.hover_recoil, 0.0)
	target_offset = monster.target.position - monster.position
	target_in_sight = _inside_leash(monster.target.position)


func move_on_ground(delta: float) -> float:
	var before: Vector2 = monster.position
	var stride_pulse: float = 1.0 + cos(monster.gait_phase * TAU) * 0.10 * monster.gait_weight
	monster.velocity.x = move_toward(monster.velocity.x, monster.requested_speed * stride_pulse,
		float(monster.profile.acceleration) * delta)
	var budget := float(monster.profile.leash)
	# Include the last movement step when stopping at the territory edge.
	monster.velocity.x = clampf(monster.velocity.x,
		minf(0.0, (monster.home.x - budget - monster.position.x) / delta),
		maxf(0.0, (monster.home.x + budget - monster.position.x) / delta))
	monster.move_and_slide()
	return absf(monster.position.x - before.x)


func after_ground_move(delta: float, travel: float) -> void:
	if current_state() in [State.CHASE, State.RETURN]:
		_check_progress(delta, travel)
	if current_state() == State.STRIKE and monster.can_hit:
		_try_hit()
	if monster.position.y > monster.home.y + float(monster.motion_rules.fall_reset_depth):
		monster.position = monster.home
		monster.velocity = Vector2.ZERO
		monster.patrol_center = monster.home.x
		request_state(State.PATROL)
		monster.strike = 0.0
		monster.windup = 0.0
		monster.recovery = 0.0
		monster.stagger_left = 0.0
		monster.can_hit = false


func notice_target(_delta: float) -> bool:
	if not target_in_sight or not _can_engage():
		return false
	request_state(State.NOTICE)
	monster.notice_left = float(monster.motion_rules.notice_time)
	if absf(target_offset.x) > 8.0:
		monster.facing = signf(target_offset.x)
	return true


func patrol(_delta: float) -> void:
	_patrol()


func wait_for_notice(delta: float) -> void:
	monster.notice_left -= delta
	if monster.notice_left <= 0.0:
		request_state(State.CHASE)


func abandon_lost_target(_delta: float) -> bool:
	if monster.lost_sight <= float(monster.motion_rules.lost_sight_time):
		return false
	_begin_return()
	return true


func chase_visible_target(_delta: float) -> bool:
	if not target_in_sight:
		return false
	_chase(target_offset)
	return true


func investigate_last_seen(_delta: float) -> void:
	var last_seen: Vector2 = get_blackboard().get_var(&"last_seen", monster.position)
	var remaining: Vector2 = last_seen - monster.position
	if absf(remaining.x) > 8.0:
		_navigate(signf(remaining.x), float(monster.profile.speed), remaining.y < -35.0)
	else:
		_begin_return()


func wind_up(delta: float) -> void:
	monster.windup = maxf(0.0, monster.windup - delta)
	if monster.windup <= 0.0:
		_start_strike()


func strike_target(delta: float) -> void:
	monster.strike = maxf(0.0, monster.strike - delta)
	_update_strike()
	if airborne and monster.can_hit:
		_try_hit()
	if monster.strike <= 0.0:
		_start_recovery(float(monster.attack.recovery))


func recover(delta: float) -> void:
	monster.recovery = maxf(0.0, monster.recovery - delta)
	if monster.recovery > 0.0:
		return
	if airborne:
		request_state(State.PATROL)
	elif monster.is_on_floor():
		if _inside_leash(monster.target.position) and monster.lost_sight <= float(monster.motion_rules.lost_sight_time):
			request_state(State.CHASE)
		else:
			_begin_return()


func return_home(_delta: float) -> void:
	_return_home()


func stagger(delta: float) -> void:
	_update_stagger(delta, target_in_sight)
	if airborne:
		monster.position = hover_base + Vector2(monster.hover_recoil, 0.0)


func hover_attack(_delta: float) -> bool:
	if not target_in_sight or absf(target_offset.x) >= float(_attack_value("trigger_range")) or (
			absf(target_offset.y) >= float(monster.hover.attack_height)) or not monster._clear_to_target():
		return false
	if absf(target_offset.x) > 8.0:
		monster.facing = signf(target_offset.x)
	_begin_windup()
	return true


func _inside_leash(point: Vector2) -> bool:
	return absf(point.x - monster.home.x) <= float(monster.profile.leash) and absf(point.y - monster.home.y) <= float(monster.motion_rules.chase_height)


func _can_engage() -> bool:
	if monster.reacquire_left > 0.0 or not _inside_leash(monster.target.position):
		return false
	if monster.barrier_dir != 0.0 and (monster.target.position.x - monster.barrier_x) * monster.barrier_dir > 0.0:
		return false
	monster.barrier_dir = 0.0
	return true


func _patrol() -> void:
	if not monster.is_on_floor():
		return
	var radius := float(monster.profile.patrol_radius)
	if (monster.position.x - monster.patrol_center) * monster.patrol_dir >= radius or not _can_walk(monster.patrol_dir):
		monster.patrol_dir = -monster.patrol_dir
	if (monster.position.x - monster.patrol_center) * monster.patrol_dir < radius and _can_walk(monster.patrol_dir):
		monster._move(monster.patrol_dir * float(monster.motion_rules.patrol_speed))


func _chase(offset: Vector2) -> void:
	if absf(offset.x) > 8.0:
		monster.facing = signf(offset.x)
	var reach := float(_attack_value("trigger_range"))
	var height: float = monster.motion_rules.bolt_attack_height if _attack_value("mode") == "bolt" else monster.motion_rules.melee_attack_height
	if monster.is_on_floor() and absf(offset.x) <= reach and absf(offset.y) <= height:
		_begin_windup()
	else:
		_navigate(monster.facing, float(monster.profile.speed), offset.y < -35.0 and absf(offset.x) < 175.0)


func _begin_return() -> void:
	request_state(State.RETURN)
	monster.blocked_time = 0.0
	monster.reacquire_left = float(monster.motion_rules.reacquire_delay)
	monster._move(0)


func _return_home() -> void:
	var offset: Vector2 = monster.home - monster.position
	if absf(offset.x) < 17.0 and absf(offset.y) < 30.0 and monster.is_on_floor():
		_resume_patrol(monster.home.x)
		return
	var direction: float = signf(offset.x) if absf(offset.x) > 9.0 else monster.patrol_dir
	_navigate(direction, float(monster.profile.speed) * float(monster.motion_rules.return_speed_multiplier), offset.y < -35.0,
		offset.y > 35.0)


func _resume_patrol(center: float) -> void:
	var max_offset := float(monster.profile.leash) - float(monster.profile.patrol_radius) - 8.0
	monster.patrol_center = clampf(center, monster.home.x - max_offset, monster.home.x + max_offset)
	request_state(State.PATROL)
	monster.reacquire_left = float(monster.motion_rules.reacquire_delay)
	monster._move(0)


func _check_progress(delta: float, travel: float) -> void:
	if not monster.is_on_floor() or travel >= 0.32:
		monster.blocked_time = 0.0
		return
	monster.blocked_time += delta
	if monster.blocked_time < float(monster.motion_rules.blocked_time):
		return
	if current_state() == State.RETURN:
		# A terrain change can close the route back; patrol the reachable floor.
		_resume_patrol(monster.position.x)
	else:
		monster.barrier_dir = monster.facing
		monster.barrier_x = monster.position.x + monster.barrier_dir * (float(monster.profile.collider_width) * 0.5 + 21.0)
		_begin_return()


func _navigate(direction: float, speed: float, climb: bool, descend: bool = false) -> void:
	if not monster.is_on_floor():
		monster._move(direction * speed)
		return
	var walkable := _can_walk(direction)
	if (not walkable or climb) and monster.jump_delay <= 0.0 and float(monster.profile.jump) > 0.0:
		monster.jump_delay = float(monster.motion_rules.jump_retry_delay)
		if _find_landing(direction, speed, climb and walkable):
			monster.velocity.y = -float(monster.profile.jump)
			monster.jump_delay = float(monster.motion_rules.jump_cooldown)
			monster._move(direction * speed, true)
			return
	if walkable or (descend and _can_drop(direction)):
		monster._move(direction * speed)


func _can_walk(direction: float) -> bool:
	var half_width := float(monster.profile.collider_width) * 0.5
	var ahead := Vector2(direction * 13.0, 0.0)
	if monster.test_move(monster.global_transform, ahead):
		return false
	var step := direction * (half_width + 16.0)
	return not monster._terrain_ray(Vector2(step, -8.0), Vector2(step, 23.0)).is_empty()


func _can_drop(direction: float) -> bool:
	if float(monster.profile.jump) <= 0.0 or monster.test_move(monster.global_transform, Vector2(direction * 16.0, 0)):
		return false
	var step := direction * (float(monster.profile.collider_width) * 0.5 + 12.0)
	return not monster._terrain_ray(Vector2(step, -8.0), Vector2(step, 84.0)).is_empty()


func _find_landing(direction: float, speed: float, higher_only: bool) -> bool:
	var jump := float(monster.profile.jump)
	var landing := KinematicCollision2D.new()
	var origin: Transform2D = monster.global_transform
	var previous := Vector2.ZERO
	var vx := direction * speed
	var lowest := 44.0
	var step_count := ceili((2.0 * jump / float(monster.motion_rules.gravity) + 0.12) / float(monster.motion_rules.landing_probe_step))
	for index in range(1, step_count + 1):
		var time := index * float(monster.motion_rules.landing_probe_step)
		var next := Vector2(vx * time, (float(monster.motion_rules.gravity) * 0.5 * time - jump) * time)
		if absf(monster.position.x + next.x - monster.home.x) > float(monster.profile.leash) or next.y > lowest:
			return false
		if monster.test_move(origin.translated(previous), next - previous, landing):
			var endpoint: Vector2 = previous + landing.get_travel()
			var distance := absf(endpoint.x)
			return next.y > previous.y and landing.get_normal().y < -0.7 and distance > 37.0 and (
				not higher_only or endpoint.y < -20.0)
		previous = next
	return false


func _attack_value(key: String) -> Variant:
	var value: Variant = monster.attack[key]
	if not monster.armed and monster.attack.has("unarmed"):
		value = monster.attack.unarmed.get(key, value)
	if key == "trigger_range" or key == "extent":
		return float(value) * monster.boss_scale
	return value


func _begin_windup(duration: float = -1.0) -> void:
	request_state(State.WINDUP)
	monster.windup_duration = float(_attack_value("windup")) if duration < 0 else duration
	monster.windup = monster.windup_duration
	monster.ground_mark_valid = false
	if _attack_value("mode") == "ground":
		var mark_x: float = monster.target.position.x if monster.attack.get("target_mark", false) else monster.position.x
		var ground: Dictionary = monster._terrain_ray(Vector2(mark_x - monster.position.x, -62), Vector2(mark_x - monster.position.x, 90))
		monster.ground_mark_valid = not ground.is_empty()
		if monster.ground_mark_valid:
			monster.target_mark = ground.position
	monster._move(0)


func _start_strike() -> void:
	request_state(State.STRIKE)
	monster.strike = float(monster.attack.active)
	monster.can_hit = false
	monster.impact_index = 0
	monster._move(0)


func _update_strike() -> void:
	var progress: float = monster._strike_progress()
	var moments: Array = monster.combat_rules.strike_moments
	var hit_count := mini(int(monster.attack.get("hits", 1)), moments.size())
	if monster.impact_index < hit_count and progress >= float(moments[monster.impact_index]):
		monster.impact_index += 1
		if _attack_value("mode") == "bolt":
			var outlet := Vector2(monster.facing * float(monster.attack.outlet[0]), float(monster.attack.outlet[1]))
			if monster._terrain_ray(Vector2(0, outlet.y), outlet).is_empty():
				var attack: Dictionary = monster.attack
				var variants: Array = attack.get("projectile_variants", [])
				if not variants.is_empty():
					attack = attack.merged(variants.pick_random(), true)
					if attack.has("status_scaling"):
						var scaling: Dictionary = attack.status_scaling
						var level_progress := inverse_lerp(1.0, float(scaling.max_level), monster.level)
						var progress_to_cap := clampf(level_progress, 0.0, 1.0)
						attack.status_chance = lerpf(float(attack.status_chance), float(scaling.max_chance), progress_to_cap)
				monster.launched.emit(monster.position + outlet, monster.facing, attack)
				monster._attack_sound()
		else:
			monster.can_hit = true
			monster._attack_sound()
	if progress >= float(monster.combat_rules.strike_cutoff) or monster._between_double_hits(progress):
		monster.can_hit = false


func _attack_area() -> Rect2:
	var extent := float(_attack_value("extent"))
	match _attack_value("mode"):
		"ground":
			return Rect2(monster.target_mark + Vector2(-extent, -24), Vector2(2 * extent, 29))
		"pollen":
			return Rect2(monster.position + Vector2(-extent, -10), Vector2(2 * extent, 132))
		_:
			if monster.impact_index == 2:
				extent += float(monster.attack.get("second_hit_extent_bonus", 0.0))
			var height := minf(102 * monster.boss_scale, float(monster.body_hitbox().size.y) + 5)
			var x: float = monster.position.x + (12.0 if monster.facing > 0 else -extent)
			return Rect2(x, monster.position.y - height, extent - 12.0, height + 4.0)


func _try_hit() -> void:
	var mode: String = _attack_value("mode")
	if mode == "ground" and (not monster.ground_mark_valid or not monster.target.is_on_floor()):
		return
	var height := Hunter.CROUCH_HEIGHT if monster.target.crouching else Hunter.STANDING_HEIGHT
	var bounds := Rect2(monster.target.position - Vector2(12, height), Vector2(24, height))
	if not _attack_area().intersects(bounds):
		return
	if mode != "ground" and not monster._clear_to_target():
		return
	if mode == "ground":
		var origin: Vector2 = monster.target_mark - monster.position - Vector2(0, 12)
		if not monster._terrain_ray(origin, monster.target.position - monster.position - Vector2(0, 12)).is_empty():
			return
	monster.can_hit = false
	match monster.attack.get("hit_effect", ""):
		"pollen":
			monster.target.apply_pollen()
		"latch":
			monster.target.attach_leech()
		"mud":
			monster.target.apply_mud()
			monster.target.hurt(monster.target_mark.x, int(monster.attack.damage), monster.attack_kind)
		_:
			var source_x: float = monster.position.x if mode != "ground" else monster.target_mark.x
			monster.target.hurt(source_x, int(monster.attack.damage), monster.attack_kind)


func _start_recovery(seconds: float) -> void:
	request_state(State.RECOVER)
	monster.windup = 0.0
	monster.strike = 0.0
	monster.can_hit = false
	monster.recovery_duration = seconds
	monster.recovery = seconds
	monster._move(0)


func _start_stagger(direction: float) -> void:
	request_state(State.STAGGER)
	monster.windup = 0.0
	monster.strike = 0.0
	monster.can_hit = false
	monster.stagger_left = float(monster.hit_reaction.duration)
	monster.stagger_direction = signf(direction)
	monster.stagger_speed = float(monster.hit_reaction.speed)
	monster.blocked_time = 0.0
	monster.velocity.x = 0.0


func _update_stagger(delta: float, target_in_sight: bool) -> void:
	monster.stagger_left = maxf(monster.stagger_left - delta, 0.0)
	if monster.stagger_left <= 0.0:
		monster.velocity.x = 0.0
		if monster.recovery > 0.0:
			request_state(State.RECOVER)
		elif target_in_sight and _inside_leash(monster.target.position):
			request_state(State.CHASE)
		else:
			_begin_return()
		return
	var resistance := float(monster.hit_reaction.speed) * 0.65 / float(monster.hit_reaction.duration)
	monster.stagger_speed = move_toward(monster.stagger_speed, 0.0, resistance * delta)
	if not monster.hover.is_empty():
		var motion := Vector2(monster.stagger_speed * monster.stagger_direction * delta, 0.0)
		if not monster.test_move(monster.global_transform, motion):
			monster.hover_recoil = clampf(monster.hover_recoil + motion.x, -float(monster.hover.recoil_limit), float(monster.hover.recoil_limit))
		return
	if monster.is_on_floor() and not _can_walk(monster.stagger_direction):
		monster.stagger_speed = 0.0
	monster.requested_speed = monster.stagger_speed * monster.stagger_direction
	monster.velocity.x = monster.requested_speed


func receive_hit(damage: int, weapon_hit: bool, projectile: bool = false, source_weapon: String = "", source_direction: float = 0.0) -> HitResult:
	if monster.health <= 0:
		return HitResult.BLOCKED
	monster.flash = 0.15
	var direction: float = source_direction
	if is_zero_approx(direction):
		direction = signf(monster.position.x - monster.target.position.x)
		if is_zero_approx(direction):
			direction = -monster.facing

	if weapon_hit and monster.armed and monster.windup > 0:
		if monster.combat.get("disarm_projectile_only", false) and not projectile:
			return HitResult.BLOCKED
		monster.armed = false
		_start_recovery(float(monster.combat_rules.disarm_recovery))
		monster._flinch(direction)
		monster.disarmed.emit(monster)
		return HitResult.DISARMED
	var guard: String = monster.combat.get("guard", "")
	if guard == "closed" and monster.recovery <= 0.0 and current_state() != State.RECOVER:
		var breaker: Dictionary = monster.combat.get("guard_break", {})
		if not breaker.is_empty() and source_weapon == breaker.weapon:
			_start_recovery(float(breaker.recovery))
		else:
			return HitResult.BLOCKED
	if monster.armed and (guard == "seal" or (guard == "front_shield" and source_direction * monster.facing < 0)):
		return HitResult.BLOCKED

	var before: int = monster.health
	var phase: Dictionary = monster.combat.get("phase", {})
	var threshold: float = phase.get("hp", monster.max_health * float(phase.get("health_fraction", 0.0)))
	var enters_phase: bool = not phase.is_empty() and not monster.second_phase and monster.health - damage <= threshold
	var raises_shield: bool = enters_phase and phase.get("raise_shield", false)
	monster.health = maxi(int(threshold) if raises_shield else 0, monster.health - damage)
	if monster.health >= before and not raises_shield:
		return HitResult.BLOCKED
	if monster.health == 0:
		monster.felled.emit(monster)
		monster.queue_free()
		return HitResult.DAMAGED
	monster._flinch(direction)

	# Phase changes and configured interruptions take priority over general stagger.
	if enters_phase:
		monster.second_phase = true
		if raises_shield:
			monster.armed = true
			_start_recovery(float(phase.recovery))
		else:
			_begin_windup(float(phase.windup))
		monster.phase_changed.emit()
	elif monster.windup > 0 and _interrupts_windup(projectile, source_direction):
		_start_recovery(float(monster.combat.get("windup_interrupt_recovery", monster.attack.recovery)))
	elif not projectile and current_state() not in [State.STRIKE, State.STAGGER] and (
			monster.windup <= 0.0 or monster.hit_reaction.interrupt_windup):
		_start_stagger(direction)
	return HitResult.DAMAGED


func _interrupts_windup(projectile: bool, source_direction: float) -> bool:
	match monster.combat.get("windup_interrupt", ""):
		"any": return true
		"projectile": return projectile
		"rear": return source_direction * monster.facing > 0
	return false


func apply_equipment_push(direction: float, force: float) -> void:
	if current_state() == State.STAGGER and direction * monster.stagger_direction > 0.0:
		monster.stagger_speed = maxf(monster.stagger_speed, float(monster.hit_reaction.speed) + force)
	else:
		monster.velocity.x += direction * force
