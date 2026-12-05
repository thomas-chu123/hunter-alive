extends CharacterBody2D

signal felled(monster: Node2D)
signal disarmed(monster: Node2D)
signal launched(origin: Vector2, direction: float, attack: Dictionary)
signal phase_changed

const MonsterAI := preload("res://data/monsters/monster_ai.gd")
const Bestiary := preload("res://scripts/character/ruin_bestiary.gd")
const Art := preload("res://scripts/character/ruin_sprite_art.gd")
const EnemyAudio := preload("res://scripts/sound/ruin_enemy_audio.gd")
const Effects := preload("res://scripts/effects/ruin_enemy_effects.gd")
const HIT_FLASH := preload("res://scripts/effects/ruin_hit_flash.gdshader")
const State = MonsterAI.State
enum AttackPose { IDLE = -1, ANTICIPATION, RELEASE, RECOVERY }
const HitResult = MonsterAI.HitResult

var tier: int
var species: String
var target: CharacterBody2D
var home := Vector2.ZERO
var health := 0
var max_health := 0
var boss_scale := 1.0
var visual_scale := 1.0
var level := 1
var soul_reward: Array
var attack_kind := ""
var attack: Dictionary
var design: Dictionary
var combat: Dictionary
var appearance: Dictionary
var sprites: Dictionary
var motion_rules: Dictionary = Bestiary.rules.motion
var combat_rules: Dictionary = Bestiary.rules.combat
var hover: Dictionary
var body_size: Vector2
var animation: Dictionary
var sound: Dictionary
var step_voice: AudioStreamPlayer2D
var attack_voice: AudioStreamPlayer2D
var step_progress := 0.0
var step_pitch := 0.96
var target_mark := Vector2.ZERO
var ground_mark_valid := false
var impact_index := 0
var armed := false
var facing := -1.0
var age := 0.0
var flash := 0.0
var blade_flash_left := 0.0
var frozen_left := 0.0
var actor_art: Node2D
var flash_material: ShaderMaterial
var recovery := 0.0
var windup := 0.0
var strike := 0.0
var can_hit := false
var profile: Dictionary
var ai := MonsterAI.new()
var state: MonsterAI.State:
	get:
		return ai.current_state() as MonsterAI.State
	set(value):
		ai.request_state(value)
var jump_delay := 0.0
var perception: Blackboard:
	get:
		return ai.get_blackboard()
var hover_patrol_time := 0.0
var lost_sight := 0.0
var blocked_time := 0.0
var notice_left := 0.0
var reacquire_left := 0.0
var barrier_dir := 0.0
var barrier_x := 0.0
var patrol_center := 0.0
var requested_speed := 0.0
var gait_distance := 0.0
var gait_phase := 0.0
var visual_turn := -1.0
var gait_weight := 0.0
var windup_duration := 0.0
var recovery_duration := 0.0
var recoil := 0.0
var hit_reaction: Dictionary
var hit_left := 0.0
var hit_direction := 0.0
var hover_recoil := 0.0
var stagger_left := 0.0
var stagger_direction := 0.0
var stagger_speed := 0.0
var patrol_dir := -1.0
var walking := false
var second_phase := false
var foot_dust: Array[Dictionary] = []
var bob_y := 0.0
var stretch_y := 1.0
var stretch_x := 1.0
var sprint_lean := 0.0


func _init() -> void:
	ai.name = &"MonsterAI"
	add_child(ai)


func configure(kind: String, at: Vector2, hunter: CharacterBody2D, spawn_tier: int = 0, scale_override: Variant = null) -> void:
	species = kind
	position = at
	home = at
	patrol_center = at.x
	target = hunter
	design = Bestiary.creatures[species]
	visual_scale = _positive_scale(design.get("scale"), 1.0)
	visual_scale = _positive_scale(scale_override, visual_scale)
	combat = design.get("combat", {})
	appearance = design.art
	sprites = Art.load_poses(appearance)
	body_size = Bestiary.vector(appearance.get("body_size", Bestiary.rules.art.body_size))
	animation = design.get("animation", {})
	sound = design.sound
	hit_reaction = design.hit_reaction
	tier = spawn_tier if not Bestiary.tier_profile(spawn_tier).is_empty() else int(Bestiary.rules.tiers.default_tier)
	var steps := tier - 1
	max_health = int(design.health) + steps * int(Bestiary.rules.tiers.health_per_step)
	level = int(design.level) + steps * int(Bestiary.rules.tiers.level_per_step)
	soul_reward = design.soul_reward
	motion_rules = Bestiary.rules.motion.merged(design.get("motion_rules", {}), true)
	profile = design.motion
	hover = profile.get("hover", {})
	attack = design.attack
	attack_kind = attack.kind
	health = max_health
	armed = combat.get("starts_armed", false)


func _positive_scale(value: Variant, fallback: float) -> float:
	if (value is float or value is int) and is_finite(float(value)) and float(value) > 0.0:
		return float(value)
	return fallback


func promote_to_boss(size_multiplier: float, level_bonus: int, health_multiplier: float) -> void:
	boss_scale = size_multiplier
	level += level_bonus
	max_health = ceili(max_health * health_multiplier)
	health = max_health
	# Preserve the shield transition at the same fraction of the expanded health pool.
	var phase: Dictionary = combat.get("phase", {})
	if phase.has("hp"):
		combat = combat.duplicate(true)
		combat.phase.hp = ceili(float(phase.hp) * health_multiplier)


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	var shape := RectangleShape2D.new()
	# Keep the movement collider near the feet; combat uses the full sprite hitbox.
	shape.size = Vector2(float(profile.collider_width), float(profile.collider_height)) * boss_scale
	var feet := CollisionShape2D.new()
	feet.shape = shape
	feet.position.y = -shape.size.y / 2.0
	add_child(feet)
	actor_art = Node2D.new()
	actor_art.scale = Vector2.ONE * (boss_scale * visual_scale)
	actor_art.show_behind_parent = true
	actor_art.draw.connect(_draw_actor)
	var outline: Variant = Bestiary.tier_profile(tier).outline
	if outline == null:
		add_child(actor_art)
	else:
		var group := CanvasGroup.new()
		group.name = "TierOutline"
		group.show_behind_parent = true
		var width: float = Bestiary.rules.tiers.outline_width_px
		group.fit_margin = width + 1.0
		group.clear_margin = width + 1.0
		var outline_material := ShaderMaterial.new()
		outline_material.shader = preload("res://scripts/effects/monster_outline.gdshader")
		outline_material.set_shader_parameter("outline_color", Color(str(outline)))
		outline_material.set_shader_parameter("width_px", width)
		group.material = outline_material
		add_child(group)
		actor_art.show_behind_parent = false
		group.add_child(actor_art)
	flash_material = ShaderMaterial.new()
	flash_material.shader = HIT_FLASH
	step_voice = EnemyAudio.voice(float(sound.get("step_gain_db", EnemyAudio.mix.step_gain_db)))
	attack_voice = EnemyAudio.voice(EnemyAudio.mix.attack_gain_db)
	add_child(step_voice)
	add_child(attack_voice)
	ai.start(self)


func _exit_tree() -> void:
	if is_instance_valid(step_voice):
		step_voice.stop()
	if is_instance_valid(attack_voice):
		attack_voice.stop()


func freeze_for(seconds: float) -> void:
	if health <= 0 or seconds <= 0.0:
		return
	if frozen_left <= 0.0:
		step_voice.stop()
		attack_voice.stop()
	frozen_left = maxf(frozen_left, seconds)
	actor_art.queue_redraw()
	queue_redraw()


func _physics_process(delta: float) -> void:
	if health <= 0:
		return
	flash = maxf(flash - delta, 0)
	if blade_flash_left > 0.0:
		blade_flash_left = maxf(blade_flash_left - delta, 0.0)
		if blade_flash_left == 0.0:
			actor_art.material = null
	if frozen_left > 0.0:
		frozen_left = maxf(frozen_left - delta, 0.0)
		actor_art.queue_redraw()
		queue_redraw()
		return
	age += delta
	actor_art.queue_redraw()
	hit_left = maxf(hit_left - delta, 0.0)
	recoil = move_toward(recoil, 0.0, delta * 38.0)
	if not hover.is_empty():
		var previous_x := position.x
		ai.tick(delta)
		if state != State.STAGGER and _attack_pose() == AttackPose.IDLE:
			var travel_x := position.x - previous_x
			if absf(travel_x) > delta * 12.0:
				facing = signf(travel_x)
			_step_sound(delta, float(sound.flap_period))
		_update_motion_art(delta, 0.0)
		queue_redraw()
		return
	ai.tick(delta)

	for idx in range(foot_dust.size() - 1, -1, -1):
		foot_dust[idx].age += delta
		foot_dust[idx].offset += foot_dust[idx].vel * delta
		if foot_dust[idx].age >= foot_dust[idx].duration:
			foot_dust.remove_at(idx)

	var travel := ai.move_on_ground(delta)
	_update_motion_art(delta, travel)
	if walking:
		_step_sound(travel, float(sound.spacing))
	ai.after_ground_move(delta, travel)
	queue_redraw()


func _move(speed: float, launch: bool = false) -> void:
	requested_speed = speed
	if absf(speed) > 1:
		facing = signf(speed)
	if launch:
		velocity.x = speed


func _update_motion_art(delta: float, travel: float) -> void:
	walking = state != State.STAGGER and travel > 0.15 and is_on_floor()
	gait_weight = move_toward(gait_weight, 1.0 if walking else 0.0, delta * 8.0)
	if walking:
		gait_distance += travel
		gait_phase = fposmod(gait_phase + travel / _gait_stride(), 1.0)
	var turning_rate := 21.0 if state in [State.WINDUP, State.STRIKE] else 13.0
	visual_turn = move_toward(visual_turn, facing, turning_rate * delta)


func _sprite_facing() -> float:
	var s := signf(visual_turn)
	if s == 0.0:
		s = facing
	var mag := clampf(pow(absf(visual_turn), 0.72), 0.08, 1.0)
	return s * mag


func _locomotion_cell() -> Vector2i:
	var count := Art.ACTION_COLUMNS
	var turn := 1.0 - absf(visual_turn)
	if turn > 0.08:
		return Vector2i(mini(floori(turn * count), count - 1), Art.Locomotion.TURN)
	if not hover.is_empty():
		var flap := age * float(appearance.flap_rate) / TAU
		var dashing := absf(cos(hover_patrol_time * float(hover.horizontal_rate))) > 0.72
		return Vector2i(floori(flap * count) % count, Art.Locomotion.RUN if dashing else Art.Locomotion.WALK)
	if not walking:
		if not is_on_floor() and absf(velocity.x) > 20.0:
			return Vector2i(2, Art.Locomotion.RUN)
		return Vector2i(floori(age * 3.0) % count, Art.Locomotion.IDLE)

	var frame := floori(gait_phase * count)
	return Vector2i(frame, Art.Locomotion.RUN if _running_gait() else Art.Locomotion.WALK)


func _running_gait() -> bool:
	var desired := absf(requested_speed)
	return state in [State.CHASE, State.RETURN] and desired > float(motion_rules.patrol_speed) and absf(velocity.x) > minf(52.0, desired * 0.7)


func _gait_stride() -> float:
	var stride := float(animation.get("stride", 68.0))
	var running := sprites.has("action") and _running_gait()
	return stride * 1.24 if running else stride


func _clear_to_target() -> bool:
	return _terrain_ray(Vector2(0, -29), target.position - position - Vector2(0, 24)).is_empty()


func _terrain_ray(from: Vector2, to: Vector2) -> Dictionary:
	var query := PhysicsRayQueryParameters2D.create(global_position + from, global_position + to, 1)
	return get_world_2d().direct_space_state.intersect_ray(query)


func _attack_value(key: String) -> Variant:
	return ai._attack_value(key)


func _begin_windup(duration: float = -1.0) -> void:
	ai._begin_windup(duration)


func _strike_progress() -> float:
	return 1.0 - strike / float(attack.active)


func _step_sound(distance: float, interval: float) -> void:
	step_progress += distance
	if step_progress < interval:
		return
	step_progress = fposmod(step_progress, interval)
	if is_on_floor() and gait_weight > 0.2:
		_spawn_footstep_dust()
	if position.distance_to(target.position) < EnemyAudio.AUDIBLE_DISTANCE:
		step_pitch = 2.0 - step_pitch
		EnemyAudio.play(step_voice, EnemyAudio.STEPS[sound.step], step_pitch)


func _spawn_footstep_dust() -> void:
	for i in range(3):
		var d_dir := -facing + randf_range(-0.35, 0.35)
		foot_dust.append({
			"offset": Vector2(randf_range(-10.0, 10.0), randf_range(-1.0, 2.0)),
			"vel": Vector2(d_dir * randf_range(22.0, 48.0), -randf_range(8.0, 22.0)),
			"radius": randf_range(2.2, 4.0),
			"age": 0.0,
			"duration": randf_range(0.22, 0.35)
		})


func _attack_sound() -> void:
	if position.distance_to(target.position) >= EnemyAudio.AUDIBLE_DISTANCE:
		return
	var key: String = sound.attack if armed else sound.get("unarmed_attack", sound.attack)
	var is_heavy: bool = key == "heavy" or int(attack.get("damage", 1)) >= 2 or attack_kind in ["ram", "slam", "crush", "hammer"] or _attack_value("mode") == "ground"
	EnemyAudio.play_attack(attack_voice, key, is_heavy)


func _start_recovery(seconds: float) -> void:
	ai._start_recovery(seconds)


func _flinch(direction: float) -> void:
	hit_direction = signf(direction)
	hit_left = float(hit_reaction.duration)
	recoil = hit_direction * 3.0


func apply_equipment_push(direction: float, force: float) -> void:
	ai.apply_equipment_push(direction, force)


func body_hitbox() -> Rect2:
	var size := body_size * boss_scale
	return Rect2(position - Vector2(size.x / 2.0, size.y), size)


func arrow_hitbox(arrow_y: float) -> Rect2:
	var upper: Dictionary = combat.get("arrow_upper_body", {})
	if not upper.is_empty() and arrow_y < position.y - float(upper.above) * boss_scale:
		return _configured_hitbox(upper)
	return body_hitbox()


func weapon_hitbox() -> Rect2:
	return _configured_hitbox(combat.get("weapon_hitbox", combat_rules.weapon_hitbox))


func _configured_hitbox(config: Dictionary) -> Rect2:
	var bounds := Bestiary.rectangle(config.rect)
	bounds.position = position + (bounds.position + Vector2(facing * float(config.facing_offset), 0.0)) * boss_scale
	bounds.size *= boss_scale
	return bounds


func receive_hit(damage: int, weapon_hit: bool, projectile: bool = false, source_weapon: String = "", source_direction: float = 0.0) -> MonsterAI.HitResult:
	return ai.receive_hit(damage, weapon_hit, projectile, source_weapon, source_direction)


func flash_blade_hit() -> void:
	flash = 0.0
	blade_flash_left = 0.048
	actor_art.material = flash_material
	actor_art.queue_redraw()


func _draw_actor() -> void:
	var tint := Color(1.23, 1.16, 1.07) if flash > 0 else Color.WHITE
	if frozen_left > 0.0:
		tint = Color("#a4e6ff")
	var pose := _attack_pose()
	var unarmed := not armed and attack.has("unarmed")
	var action_sheet: Texture2D = sprites.get("action_unarmed" if unarmed else "action")
	# Action atlases have painted turns. Keep their combat poses full-width when turning into an attack.
	var motion_facing := facing if action_sheet != null else _sprite_facing()
	var size := body_size
	var rhythm := gait_phase * TAU

	# Procedural Locomotion: Vertical Bobbing & Bounce
	bob_y = -absf(sin(rhythm)) * 5.2 * gait_weight

	# Procedural Locomotion: Squash & Stretch with volume conservation
	var idle_breathe := sin(age * 2.8) * 0.022 * (1.0 - gait_weight * 0.8)
	var walk_squash := cos(rhythm * 2.0) * 0.055 * gait_weight
	var turn_stretch := (1.0 - absf(visual_turn)) * 0.12 if action_sheet == null else 0.0
	stretch_y = 1.0 + idle_breathe + walk_squash + turn_stretch

	# Procedural Locomotion: Velocity-based Forward Lean & Stride Sway
	var max_speed := maxf(float(profile.get("speed", 100.0)), 1.0)
	var speed_ratio := clampf(velocity.x / max_speed, -1.2, 1.2)
	sprint_lean = speed_ratio * 0.11 * gait_weight
	var stride_sway := cos(rhythm) * 0.045 * gait_weight
	var lean := sprint_lean + stride_sway

	var attack_atlas := "attack_unarmed" if unarmed else "attack"
	var transition_atlas := "attack_transition_unarmed" if unarmed else "attack_transition"
	var phase := _transition_frame() if sprites.has(transition_atlas) else -1

	if state == State.NOTICE:
		stretch_y += 0.065 * sin(notice_left / float(motion_rules.notice_time) * PI)
		lean -= 0.06

	var hit := pow(clampf(hit_left / float(hit_reaction.duration), 0.0, 1.0), 1.4)
	var squash := hit * float(hit_reaction.squash)
	var hit_lean := hit_direction * signf(motion_facing) * squash * 0.9

	stretch_y *= (1.0 - squash)
	stretch_x = 1.0 / maxf(stretch_y, 0.55)

	if state == State.STAGGER or (pose == AttackPose.IDLE and hit > 0.0):
		_draw_combat_frame(attack_atlas, AttackPose.RECOVERY, motion_facing, tint, hit_lean)
	elif pose >= 0:
		if strike > 0.0:
			motion_facing = facing
			var swing := sin(_strike_progress() * PI)
			stretch_y = (1.0 + swing * 0.035) * (1.0 - squash)
			stretch_x = 1.0 / maxf(stretch_y, 0.55)
			lean = swing * 0.035
		elif recovery > 0.0:
			lean = 0.05 * clampf(recovery / maxf(recovery_duration, 0.02), 0.0, 1.0)
		lean += hit_direction * signf(motion_facing) * squash * 0.9
		_draw_combat_frame(transition_atlas if phase >= 0 else attack_atlas,
			phase if phase >= 0 else pose, motion_facing, tint, lean)
	elif action_sheet != null:
		var cell := _locomotion_cell()
		var direction := facing if is_zero_approx(visual_turn) else signf(visual_turn)
		Art.draw_locomotion(actor_art, action_sheet, cell, direction, tint, float(appearance.get("y_offset", 0.0)))
	elif gait_weight > 0.24:
		Art.draw_motion_frame(actor_art, sprites.walk, floori(gait_phase * 4.0),
			motion_facing, tint, stretch_y, lean, recoil, bob_y, stretch_x)
	else:
		Art.draw_ground_idle(actor_art, sprites.idle, appearance, motion_facing,
			(1.0 - stretch_y) * size.y, tint, bob_y, stretch_x)


func _draw_combat_frame(atlas: String, frame: int, motion_facing: float, tint: Color, lean: float) -> void:
	Art.draw_motion_frame(actor_art, sprites[atlas], frame, motion_facing, tint,
		stretch_y, lean, recoil, bob_y, stretch_x, Art.combat_frame_layout(appearance))


func _draw() -> void:
	# Draw footstep dust puffs on ground
	for dust: Dictionary in foot_dust:
		var d_prog: float = dust.age / dust.duration
		var d_fade := pow(1.0 - d_prog, 1.6)
		var d_pos: Vector2 = dust.offset
		var d_r: float = dust.radius * (1.0 + d_prog * 0.6)
		draw_circle(d_pos, d_r, Color(0.82, 0.76, 0.68, d_fade * 0.40))

	var size := body_size
	if armed and appearance.has("shield_aura"):
		var aura: Dictionary = appearance.shield_aura
		var color: Array = aura.color
		draw_arc(Bestiary.vector(aura.center) * boss_scale, float(aura.radius) * boss_scale, 0, TAU, 48,
			Color(color[0], color[1], color[2], color[3]), 3, true)
	if frozen_left > 0.0:
		_draw_ice_shell()
	else:
		_draw_attack_effect(size)
	if boss_scale == 1.0 and (absf(target.position.x - position.x) < 310.0 or health < max_health):
		var caption := "Lv.%d  %d/%d" % [level, health, max_health]
		var typeface := ThemeDB.fallback_font
		var caption_width := typeface.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var label_at := Vector2(-caption_width * 0.5, -size.y - 26.0)
		draw_string_outline(typeface, label_at, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color("#142522"))
		draw_string(typeface, label_at, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#ecd9a8"))
		var bar := Rect2(-27, -size.y - 22, 54, 4)
		draw_rect(bar, Color("#172c2a"))
		bar.size.x *= float(health) / max_health
		draw_rect(bar, Color("#d2a06c"))


func _draw_ice_shell() -> void:
	var size := body_size * boss_scale
	var points := PackedVector2Array([Vector2(-0.52, -0.05), Vector2(-0.61, -0.68), Vector2(-0.38, -1.02),
		Vector2(0.31, -1.10), Vector2(0.58, -0.79), Vector2(0.60, -0.22), Vector2(0.34, 0.04)])
	for index in range(points.size()):
		points[index] *= size
	draw_colored_polygon(points, Color("#72d7f275"))
	draw_colored_polygon(PackedVector2Array([points[0], points[1], points[2], Vector2(-0.20, -0.58) * size]),
		Color("#d8fbff99"))
	draw_colored_polygon(PackedVector2Array([points[3], points[4], points[5], Vector2(0.28, -0.66) * size]),
		Color("#b5f2ff99"))
	points.append(points[0])
	draw_polyline(points, Color("#d8faff"), 1.6, true)


func _transition_frame() -> int:
	if windup > 0 and windup_duration > 0 and windup / windup_duration > float(combat_rules.transition_windup_ratio):
		return 0
	if strike > 0.0:
		var progress := _strike_progress()
		if progress >= float(combat_rules.transition_release_start) and progress < float(combat_rules.double_windup_at):
			return 1
		if int(attack.get("hits", 1)) == 1 and progress >= float(combat_rules.double_windup_at):
			return 1
		if int(attack.get("hits", 1)) == 2 and progress >= float(combat_rules.double_recovery_at):
			return 1
	return -1


func _attack_pose() -> AttackPose:
	if windup > 0:
		return AttackPose.ANTICIPATION
	if strike > 0:
		var progress := _strike_progress()
		if _between_double_hits(progress):
			return AttackPose.ANTICIPATION
		return AttackPose.RELEASE
	return AttackPose.RECOVERY if recovery > 0 else AttackPose.IDLE


func _between_double_hits(progress: float) -> bool:
	return int(attack.get("hits", 1)) == 2 and progress >= float(combat_rules.double_windup_at) and (
		progress < float(combat_rules.strike_moments[1]))


func _draw_attack_effect(size: Vector2) -> void:
	var mode: String = _attack_value("mode")
	var element: String = attack.element
	var key: String = sound.attack if armed else sound.get("unarmed_attack", sound.attack)
	var is_heavy: bool = key == "heavy" or int(attack.get("damage", 1)) >= 2 or attack_kind in ["ram", "slam", "crush", "hammer"] or mode == "ground"
	var progress := _strike_progress() if strike > 0.0 else 0.0
	var charge := 1.0 - windup / windup_duration if windup > 0.0 else 1.0
	if mode == "ground" and ground_mark_valid and (windup > 0 or strike > 0):
		var released := strike > 0.0 and impact_index > 0
		Effects.ground(self, target_mark - position, float(_attack_value("extent")), element,
			released, _release_vfx_progress(progress) if released else charge)
	elif windup > 0.0 or (strike > 0.0 and _between_double_hits(progress)):
		var point := Vector2(facing * size.x * 0.28, -size.y * 0.67)
		if mode == "bolt":
			point = Vector2(facing * float(attack.outlet[0]), float(attack.outlet[1]))
		elif armed:
			point = weapon_hitbox().get_center() - position
		if windup <= 0.0:
			charge = inverse_lerp(float(combat_rules.double_windup_at), float(combat_rules.strike_moments[1]), progress)
		Effects.charge(self, point, element, charge, is_heavy or mode == "bolt")
	elif strike > 0 and impact_index > 0:
		var release := _release_vfx_progress(progress)
		if mode == "melee":
			var reach := ai._attack_area().size.x + 12.0
			Effects.sweep(self, size.y * 0.46, reach, facing, element, release, is_heavy, attack_kind)
		elif mode == "pollen":
			Effects.pollen(self, float(attack.extent), release)


func _release_vfx_progress(progress: float) -> float:
	var start := float(combat_rules.strike_moments[impact_index - 1])
	var end := float(combat_rules.double_windup_at) if impact_index == 1 and int(attack.get("hits", 1)) == 2 else 1.0
	return clampf(inverse_lerp(start, end, progress), 0.0, 1.0)
