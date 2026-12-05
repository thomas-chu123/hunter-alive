extends CharacterBody2D

signal attacked(origin: Vector2, facing: float, ranged: bool, damage: int, weapon: String)
signal cast(origin: Vector2, direction: float, weapon: String, projectile_count: int)
signal damaged(source_x: float, damage: int, effect: String)
signal defeated

const Progression := preload("res://scripts/game/ruin_progression.gd")
const Armory := preload("res://scripts/game/ruin_armory.gd")
const HunterSprites := preload("res://scripts/character/hunter_sprites.gd")
const ClayArt := preload("res://scripts/character/hunter_clay_art.gd")
const WeaponArt := preload("res://scripts/character/hunter_weapon_art.gd")
const TrapArt := preload("res://scripts/trap/trap_art.gd")
const ClimbableProp := preload("res://assets/environment/props/traversal/climbable_prop.gd")
const Config := preload("res://scripts/game/config_table.gd")
const EnemyEffects := preload("res://scripts/effects/ruin_enemy_effects.gd")
const WEB_DURATION := 1.5
const POISON_TICKS := 3
const AIR_JUMP_EFFECT_DURATION := 0.24
const SPRINT_START_DURATION := 0.18
const CROUCH_WALK_FRAME_DISTANCE := 7.0
const KNIFE_RUN_CYCLE_DISTANCE := 112.0
const KNIFE_SPRINT_CYCLE_DISTANCE := 146.0
static var tuning := Config.read("characters/hunter")
static var RUN_SPEED: float = tuning.run_speed
static var WALK_SPEED: float = tuning.walk_speed
static var CROUCH_SPEED: float = tuning.crouch_speed
static var CLIMB_SPEED: float = tuning.climb_speed
static var KNIFE_DURATION: float = Armory.catalog.items.hunter_knife.period
static var BOW_DURATION: float = Armory.catalog.items.hunter_bow.period
static var ATTACK_BUFFER: float = tuning.attack_buffer
static var BLADE_CHAIN_WINDOW: float = tuning.blade_chain_window
static var SHORT_BLADES: Array = tuning.short_blades
static var LAND_DURATION: float = tuning.land_duration
static var HURT_DURATION: float = tuning.hurt_duration
static var STANDING_HEIGHT: float = tuning.standing_height
static var CROUCH_HEIGHT: float = tuning.crouch_height
static var GLIDE_SPEED: float = tuning.glide_speed
static var GRAVITY: float = tuning.gravity
static var JUMP_SPEED: float = tuning.jump_speed
static var MAX_HEALTH: int = tuning.max_health
static var MAX_MANA: int = tuning.max_mana
static var STAFF_DURATION: float = Armory.catalog.items.ember_staff.period
static var STAFF_DAMAGE: int = Armory.catalog.items.ember_staff.damage
static var STAFF_MANA_COST: int = Armory.catalog.staff_mana_cost
static var MANA_RECOVERY_INTERVAL: float = tuning.mana_recovery_interval
static var WRAPS_KNIFE_DURATION: float = Armory.catalog.items.hunter_wraps.knife_period
static var POLLEN_DURATION: float = tuning.pollen_duration

var health := MAX_HEALTH
var level := 0
var item_ranks: Dictionary = {}
var armor_credit := 0
var mana := MAX_MANA
var mana_recovery_left := MANA_RECOVERY_INTERVAL
var facing := 1.0
var with_bow := false
var with_staff := false
var staff_unlocked := false
var gear: Dictionary = {}
var vest_ready := false
var pollen_left := 0.0
var leech_left := 0.0
var leech_tick := 0.0
var mud_left := 0.0
var poison_ticks := 0
var poison_tick_left := 0.0
var web_left := 0.0
var shallow_water := false
var equipped_weapon := ""
var attack_weapon := "hunter_knife"
var unlocked_weapons: Array[String] = []
const SOUL_SLOT_COUNT := 3
var equipped_souls: Array[String] = []
var knife_level := 0
var bow_level := 0
var stolen_blade := false
var gliding := false
var attack_left := 0.0
var attack_buffer_left := 0.0
var invincible_left := 0.0
var crouching := false
var walking := false
var sprint_requested := false
var sprinting := false
var sprint_start_left := 0.0
var knife_stride_phase := 0.0
var roll_left := 0.0
var roll_cooldown_left := 0.0
var crouch_time := 0.0
var crouch_walk_distance := 0.0
var rise_left := 0.0
var landing_left := 0.0
var hurt_left := 0.0
var electric_hit_left := 0.0
var attack_queued := false
var attack_with_bow := false
var attack_with_staff := false
var attack_duration := KNIFE_DURATION
var blade_step := 0
var blade_chain_left := 0.0
var blade_chain_weapon := ""
var blade_recoil := 0.0
var collider: CollisionShape2D
var animation_time := 0.0
var wall_holding := false
var prop_climbing := false
var climbing_rope: ClimbableProp
var at_climb_top := false
var climb_jump_lock := false
var jump_grace := 0.0
var air_jump_available := true
var air_jump_effect_left := 0.0
var air_jump_origin := Vector2.ZERO
var door_action := false
var door_action_progress := 0.0
var door_action_opening := true


func _init() -> void:
	unlocked_weapons.assign(Armory.catalog.starting_weapons)
	select_weapon(unlocked_weapons[0] if not unlocked_weapons.is_empty() else "unarmed")


func _ready() -> void:
	add_to_group("trap_hunter")
	collision_layer = 0
	collision_mask = 1
	var shape := RectangleShape2D.new()
	shape.size = Vector2(24, STANDING_HEIGHT)
	collider = CollisionShape2D.new()
	collider.shape = shape
	collider.position.y = -STANDING_HEIGHT / 2.0
	add_child(collider)


func _input(event: InputEvent) -> void:
	if is_physics_processing() and health > 0 and not door_action and web_left <= 0.0 and roll_left <= 0.0 and event.is_action_pressed("hunt_attack"):
		attack_buffer_left = ATTACK_BUFFER


func _physics_process(delta: float) -> void:
	if health <= 0:
		return

	_update_spider_status(delta)
	if health <= 0:
		return

	if mana < MAX_MANA:
		mana_recovery_left -= delta
		if mana_recovery_left <= 0.0:
			mana += 1
			mana_recovery_left += MANA_RECOVERY_INTERVAL
	else:
		mana_recovery_left = MANA_RECOVERY_INTERVAL
	attack_left = maxf(attack_left - delta, 0)
	attack_buffer_left = maxf(attack_buffer_left - delta, 0)
	blade_chain_left = maxf(blade_chain_left - delta, 0)
	landing_left = maxf(landing_left - delta, 0)
	rise_left = maxf(rise_left - delta, 0)
	hurt_left = maxf(hurt_left - delta, 0)
	sprint_start_left = maxf(sprint_start_left - delta, 0.0)
	roll_cooldown_left = maxf(roll_cooldown_left - delta, 0)
	air_jump_effect_left = maxf(air_jump_effect_left - delta, 0)
	electric_hit_left = maxf(electric_hit_left - delta, 0)
	pollen_left = maxf(pollen_left - delta, 0)
	mud_left = maxf(mud_left - delta, 0)
	if leech_left > 0.0:
		leech_left = maxf(0, leech_left - delta)
		leech_tick -= delta
		if leech_tick <= 0:
			hurt(position.x - facing, 1, "leech")
			leech_tick = Armory.WEAR.reed_coat.leech_interval if gear.get("身體") == "reed_coat" else tuning.leech_interval
			if health <= 0:
				return
	var direction := Input.get_axis("hunt_left", "hunt_right")
	var wants_sprint := not is_zero_approx(direction) and Input.is_action_pressed("hunt_sprint")
	var new_sprint_request := wants_sprint and not sprint_requested
	sprint_requested = wants_sprint
	if door_action or web_left > 0.0:
		if web_left > 0.0:
			invincible_left = maxf(invincible_left - delta, 0.0)
		crouch_walk_distance = 0.0
		knife_stride_phase = 0.0
		velocity.x = 0.0
		velocity.y = minf(velocity.y + GRAVITY * delta, tuning.fall_speed_limit)
		move_and_slide()
		return
	var grounded := is_on_floor()
	var vertical := Input.get_axis("hunt_climb_up", "hunt_crouch")
	var jumped := Input.is_action_just_pressed("hunt_jump")
	invincible_left = maxf(invincible_left - delta, 0)
	jump_grace = float(tuning.jump_grace_seconds) if grounded else maxf(jump_grace - delta, 0)
	if grounded:
		air_jump_available = true
	if not jumped and grounded and not prop_climbing and hurt_left <= 0.0 and attack_left <= 0.0 \
			and roll_left <= 0.0 and roll_cooldown_left <= 0.0 and Input.is_action_just_pressed("hunt_roll"):
		if not is_zero_approx(direction):
			facing = signf(direction)
		roll_left = float(tuning.roll_duration)
		attack_buffer_left = 0.0
		landing_left = 0.0
		rise_left = 0.0
		blade_recoil = 0.0
		_update_crouch(true)
	if roll_left > 0.0:
		_move_roll(delta)
		return

	var was_prop_climbing := prop_climbing
	if is_zero_approx(vertical):
		climb_jump_lock = false
	if jumped and was_prop_climbing:
		climb_jump_lock = true
	var climb_prop: ClimbableProp
	if not jumped and not climb_jump_lock and hurt_left <= 0.0 and attack_left <= 0.0 and is_zero_approx(direction):
		if was_prop_climbing or not is_zero_approx(vertical):
			climb_prop = _nearby_climb_prop(-1.0 if is_zero_approx(vertical) else vertical)
	_update_crouch(climb_prop == null and grounded and Input.is_action_pressed("hunt_crouch"))
	prop_climbing = climb_prop != null and not crouching
	climbing_rope = climb_prop if prop_climbing and climb_prop.is_in_group("climbing_rope") else null
	crouch_time = crouch_time + delta if crouching else 0.0
	walking = Input.is_action_pressed("hunt_walk")

	wall_holding = (
		not prop_climbing and equipped_souls.has("spider") and Input.is_action_pressed("hunt_soul")
		and direction != 0 and _can_grip_wall(direction)
	)
	if prop_climbing:
		var target_y := move_toward(global_position.y, climb_prop.climb_limit(vertical), CLIMB_SPEED * absf(vertical) * delta)
		var climb_step := target_y - global_position.y
		velocity.y = climb_step / delta if climb_step * vertical > 0.0 else 0.0
	elif wall_holding:
		velocity.y = -float(tuning.wall_climb_speed)
	else:
		velocity.y = minf(velocity.y + GRAVITY * delta, tuning.fall_speed_limit)

	if jumped and not crouching and (jump_grace > 0.0 or wall_holding or was_prop_climbing):
		velocity.y = -JUMP_SPEED
		jump_grace = 0.0
		wall_holding = false
		leech_left = 0.0
	elif jumped and not grounded and not crouching and air_jump_available and hurt_left <= 0.0:
		velocity.y = -float(tuning.air_jump_speed)
		air_jump_available = false
		air_jump_origin = global_position
		air_jump_effect_left = AIR_JUMP_EFFECT_DURATION

	gliding = (
		not prop_climbing and not wall_holding and equipped_souls.has("lizard") and Input.is_action_pressed("hunt_soul")
		and not is_on_floor() and velocity.y > 0
	)
	if gliding:
		velocity.y = minf(velocity.y, float(tuning.glide_max_fall_speed) * (Armory.WEAR.wing_cape.glide_fall_multiplier if gear.get("身體") == "wing_cape" else 1.0))

	var on_ground := grounded and not wall_holding and not prop_climbing and velocity.y >= 0.0
	if direction != 0 and (not on_ground or attack_left <= 0.0):
		facing = signf(direction)
	if Input.is_action_just_pressed("hunt_switch") and not unlocked_weapons.is_empty():
		var slot := unlocked_weapons.find(selected_weapon())
		select_weapon(unlocked_weapons[(slot + 1) % unlocked_weapons.size()])
	if not prop_climbing:
		_start_requested_attack()

	sprinting = wants_sprint and on_ground and not crouching and not walking and hurt_left <= 0.0 and attack_left <= 0.0
	var starting_sprint := sprinting and new_sprint_request
	if starting_sprint:
		sprint_start_left = SPRINT_START_DURATION
	elif not sprinting:
		sprint_start_left = 0.0
	var speed := WALK_SPEED if walking else RUN_SPEED
	if gliding:
		speed = GLIDE_SPEED
	elif crouching:
		speed = CROUCH_SPEED
	elif sprinting:
		speed = float(tuning.sprint_launch_speed if starting_sprint else tuning.sprint_speed)
	if landing_left > 0.0:
		speed *= tuning.landing_speed_multiplier
	if pollen_left > 0 or mud_left > 0:
		speed *= tuning.slowed_speed_multiplier
	var current_force := 0.0
	if shallow_water:
		speed *= Armory.WEAR.eel_greaves.water_speed_multiplier if gear.get("腿部") == "eel_greaves" else 1.0
		current_force = float(tuning.water_current) * (Armory.WEAR.sluice_boots.current_multiplier if gear.get("腿部") == "sluice_boots" else 1.0)
	if prop_climbing:
		var offset := climb_prop.global_position.x - global_position.x
		velocity.x = clampf(offset / delta, -CLIMB_SPEED, CLIMB_SPEED)
	elif on_ground and attack_left > 0.0:
		# Ground attack sprites are planted. Keep impact recoil separate from steering.
		velocity.x = 0.0
	elif starting_sprint:
		velocity.x = direction * speed + current_force
	else:
		velocity.x = move_toward(velocity.x, direction * speed + current_force, float(tuning.acceleration) * delta)
	velocity.x += blade_recoil
	var fall_speed := velocity.y
	move_and_slide()
	var horizontal_travel := absf(get_position_delta().x)
	if crouching and is_on_floor() and attack_left <= 0.0 and hurt_left <= 0.0 and horizontal_travel > 0.01:
		crouch_walk_distance += horizontal_travel
	else:
		crouch_walk_distance = 0.0
	if sprint_start_left > 0.0 and (not is_on_floor() or velocity.x * facing <= 18.0):
		sprint_start_left = 0.0
	at_climb_top = prop_climbing and global_position.y <= climb_prop.climb_limit(-1.0) + 0.01
	if not is_on_wall():
		velocity.x -= blade_recoil
	blade_recoil = move_toward(blade_recoil, 0.0, 1250.0 * delta)
	if is_on_ceiling():
		velocity.y = maxf(velocity.y, 140.0)
	if is_on_floor() and not grounded and fall_speed > 245.0:
		landing_left = LAND_DURATION * (Armory.WEAR.cliff_boots.landing_multiplier if gear.get("腿部") == "cliff_boots" else 1.0)
	if selected_weapon() == "hunter_knife" and on_ground and is_on_floor() and velocity.x * facing > 18.0 \
			and horizontal_travel > 0.01 and not (walking or crouching) \
			and sprint_start_left <= 0.0 and attack_left <= 0.0 and hurt_left <= 0.0 \
			and landing_left <= 0.0 and rise_left <= 0.0:
		var cycle_distance := KNIFE_SPRINT_CYCLE_DISTANCE if sprinting else KNIFE_RUN_CYCLE_DISTANCE
		knife_stride_phase = fposmod(knife_stride_phase + horizontal_travel / cycle_distance, 1.0)
	else:
		knife_stride_phase = 0.0
	animation_time += delta
	_release_attack()
	queue_redraw()


func _move_roll(delta: float) -> void:
	crouch_walk_distance = 0.0
	knife_stride_phase = 0.0
	sprinting = false
	sprint_start_left = 0.0
	gliding = false
	wall_holding = false
	at_climb_top = false
	crouch_time += delta
	velocity.x = facing * lerpf(RUN_SPEED, float(tuning.roll_speed), roll_left / float(tuning.roll_duration))
	velocity.y = minf(velocity.y + GRAVITY * delta, tuning.fall_speed_limit)
	move_and_slide()
	if roll_left <= delta or not is_on_floor() or is_on_wall():
		cancel_roll()
	else:
		roll_left -= delta
	queue_redraw()


func cancel_roll() -> void:
	if roll_left <= 0.0:
		return
	roll_left = 0.0
	roll_cooldown_left = float(tuning.roll_cooldown)
	velocity.x = clampf(velocity.x, -RUN_SPEED, RUN_SPEED)


func _nearby_climb_prop(direction: float) -> ClimbableProp:
	var query := PhysicsPointQueryParameters2D.new()
	query.position = global_position
	query.collision_mask = ClimbableProp.DETECTION_LAYER
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var best: ClimbableProp = null
	for hit in get_world_2d().direct_space_state.intersect_point(query):
		var candidate := hit.collider as ClimbableProp
		if candidate == null:
			continue
		if best == null:
			best = candidate
			continue
		var candidate_distance := absf(candidate.global_position.x - global_position.x)
		var best_distance := absf(best.global_position.x - global_position.x)
		# When two stacked segments overlap, pick the one that extends farther along the climb.
		var extends_climb := (candidate.climb_limit(direction) - best.climb_limit(direction)) * direction > 0.0
		if candidate_distance < best_distance or (is_equal_approx(candidate_distance, best_distance) and extends_climb):
			best = candidate
	return best


func _start_requested_attack() -> void:
	var wants_attack := attack_buffer_left > 0 or Input.is_action_pressed("hunt_attack")
	if not wants_attack or attack_left > 0 or hurt_left > 0:
		return
	var weapon := selected_weapon()
	var minimum_mana := 1 if weapon == "scribe_staff" else STAFF_MANA_COST
	if with_staff and mana < minimum_mana:
		return
	attack_buffer_left = 0.0
	attack_with_bow = with_bow
	attack_with_staff = with_staff
	attack_weapon = weapon
	attack_duration = weapon_period(attack_weapon)
	attack_left = attack_duration
	attack_queued = true


func _release_attack() -> void:
	var hit_at := attack_duration * (1.0 - WeaponArt.release_point(attack_weapon, attack_with_bow))
	if attack_queued and attack_left <= hit_at:
		attack_queued = false
		if attack_with_staff:
			var projectile_count := 1
			var mana_cost := STAFF_MANA_COST
			if attack_weapon == "scribe_staff":
				projectile_count = mini(mana, Armory.scribe_ice_count(item_rank(attack_weapon)))
				mana_cost = projectile_count
			if mana_cost > mana or projectile_count <= 0:
				return
			mana -= mana_cost
			var progress := 1.0 - attack_left / attack_duration
			var focus := ClayArt.cast_tip(attack_weapon, progress, facing, crouching)
			cast.emit(position + focus, facing, attack_weapon, projectile_count)
		else:
			var damage := weapon_damage(attack_weapon)
			var height := 21.0 if crouching else 30.0
			var origin := WeaponArt.BOW_ORIGIN * Vector2(facing, 1.0) if attack_with_bow else Vector2(facing * 14, -height)
			if attack_weapon in SHORT_BLADES:
				var continues := blade_chain_left > 0 and blade_chain_weapon == attack_weapon
				blade_step = blade_step % 3 + 1 if continues else 1
				blade_chain_left = BLADE_CHAIN_WINDOW
				blade_chain_weapon = attack_weapon
			attacked.emit(position + origin, facing, attack_with_bow, damage, attack_weapon)


func _can_grip_wall(direction: float) -> bool:
	if not is_on_wall_only() or get_wall_normal().x * direction >= 0.0:
		return false
	for index in range(get_slide_collision_count()):
		var contact := get_slide_collision(index)
		if contact.get_normal().x * direction < 0.0:
			var surface := contact.get_collider() as Node
			return surface != null and not surface.is_in_group("unclimbable")
	return false


func _update_crouch(requested: bool, force_stand: bool = false) -> void:
	if requested == crouching:
		return
	var height := CROUCH_HEIGHT if requested else STANDING_HEIGHT
	if not requested and not force_stand:
		var clearance := RectangleShape2D.new()
		clearance.size = Vector2(23, STANDING_HEIGHT - CROUCH_HEIGHT)
		var query := PhysicsShapeQueryParameters2D.new()
		query.shape = clearance
		query.transform = Transform2D(0.0, global_position - Vector2(0, (STANDING_HEIGHT + CROUCH_HEIGHT) / 2.0))
		query.collision_mask = collision_mask
		if not get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty():
			return
	var shape := collider.shape as RectangleShape2D
	shape.size.y = height
	collider.position.y = -height / 2.0
	crouching = requested
	crouch_walk_distance = 0.0
	if not requested and not force_stand:
		rise_left = 0.08


func hurt(source_x: float, damage: int = 1, effect: String = "", status_chance: float = 0.0) -> void:
	if invincible_left > 0 or health <= 0:
		return
	if effect != "leech" and roll_left > float(tuning.roll_duration) - float(tuning.roll_invincible_seconds):
		return
	if effect == "poison" and gear.get("頭部") == "sealed_cap":
		return
	if vest_ready and gear.get("身體") in ["moss_vest", "earthen_armor"]:
		vest_ready = false
		invincible_left = float(tuning.blocked_invincibility)
		return
	if effect == "rune" and gear.get("頭部") == "ash_cowl":
		damage = maxi(1, damage - int(Armory.WEAR.ash_cowl.rune_reduction))
	armor_credit += damage * armor_reduction()
	damage = maxi(0, damage - floori(armor_credit / 100.0))
	armor_credit %= 100
	if damage == 0:
		invincible_left = float(tuning.blocked_invincibility)
		return
	health = maxi(0, health - damage)
	cancel_roll()
	sprinting = false
	sprint_start_left = 0.0
	prop_climbing = false
	climbing_rope = null
	at_climb_top = false
	damaged.emit(source_x, damage, effect)
	if health == 0:
		defeated.emit()
		return
	invincible_left = float(tuning.hit_invincibility)
	hurt_left = HURT_DURATION
	if (effect == "shock" and gear.get("頭部") == "copper_helm") or (effect == "shards" and gear.get("腿部") == "cinder_greaves"):
		hurt_left *= Armory.WEAR.copper_helm.hurt_multiplier if effect == "shock" else Armory.WEAR.cinder_greaves.hurt_multiplier
	attack_left = 0.0
	attack_buffer_left = 0.0
	attack_queued = false
	blade_chain_left = 0.0
	blade_recoil = 0.0
	var force := 270.0
	if (effect == "spray" and gear.get("頭部") == "sealed_cap") or (effect == "ram" and gear.get("腿部") == "ram_boots"):
		force *= Armory.WEAR.sealed_cap.knockback_multiplier if effect == "spray" else Armory.WEAR.ram_boots.knockback_multiplier
	if web_left <= 0.0:
		velocity = Vector2(signf(position.x - source_x) * force, -240)
	if status_chance <= 0.0 or randf() >= status_chance:
		return
	match effect:
		"poison":
			poison_tick_left = 1.0
			poison_ticks = POISON_TICKS
		"spider_web":
			web_left = WEB_DURATION
			velocity = Vector2.ZERO
			gliding = false
			wall_holding = false
			jump_grace = 0.0
			queue_redraw()


func _update_spider_status(delta: float) -> void:
	if web_left > 0.0:
		web_left = maxf(0.0, web_left - delta)
		queue_redraw()
	if poison_ticks <= 0:
		return
	poison_tick_left -= delta
	while poison_ticks > 0 and poison_tick_left <= 0.000001:
		poison_ticks -= 1
		poison_tick_left += 1.0
		health -= 1
		damaged.emit(position.x, 1, "poison_tick")
		if health <= 0:
			poison_ticks = 0
			web_left = 0.0
			queue_redraw()
			defeated.emit()
			return


func max_health(loadout: Dictionary = gear) -> int:
	return MAX_HEALTH + level + (int(Armory.catalog.items.linen_hood.bonus_health) if loadout.get("頭部") == "linen_hood" else 0)


func item_rank(id: String) -> int:
	return int(item_ranks.get(id, 1))


func armor_points(loadout: Dictionary = gear, ranks: Dictionary = item_ranks) -> int:
	var points := 0
	for id: String in loadout.values():
		points += int(ranks.get(id, 1))
	return points


func armor_reduction() -> int:
	return Progression.armor_percent(armor_points())


func rest() -> void:
	armor_credit = 0
	health = max_health()
	mana = MAX_MANA
	mana_recovery_left = MANA_RECOVERY_INTERVAL
	vest_ready = gear.get("身體") in ["moss_vest", "earthen_armor"]
	pollen_left = 0.0
	mud_left = 0.0
	leech_left = 0.0
	poison_ticks = 0
	poison_tick_left = 0.0
	web_left = 0.0
	queue_redraw()


func apply_pollen() -> void:
	pollen_left = POLLEN_DURATION * (Armory.catalog.items.scaleveil_hood.pollen_multiplier if gear.get("頭部") == "scaleveil_hood" else 1.0)


func apply_mud() -> void:
	mud_left = float(tuning.mud_duration) * (Armory.WEAR.silt_shell.mud_multiplier if gear.get("身體") == "silt_shell" else 1.0)


func attach_leech() -> void:
	leech_left = float(tuning.leech_duration)
	leech_tick = Armory.WEAR.reed_coat.leech_interval if gear.get("身體") == "reed_coat" else tuning.leech_interval


func weapon_period(id: String, loadout: Dictionary = gear) -> float:
	var duration := KNIFE_DURATION
	if Armory.WEAPONS.has(id):
		duration = Armory.WEAPONS[id].period
	elif id == "hunter_bow":
		duration = BOW_DURATION
	elif id == "ember_staff":
		duration = STAFF_DURATION
	if id in ["hunter_bow", "thorn_bow"] and loadout.get("手部") == "bowstring_gloves":
		duration *= Armory.WEAR.bowstring_gloves.period_multiplier
	if id in ["ember_staff", "scribe_staff"] and loadout.get("手部") == "rune_gloves":
		duration *= Armory.WEAR.rune_gloves.period_multiplier
	if id == "hunter_knife" and loadout.get("手部") == "hunter_wraps":
		duration = WRAPS_KNIFE_DURATION
	return duration


func weapon_damage(id: String, rank: int = 0) -> int:
	# Existing wood weapons keep their old damage curve; higher quality adds one per tier.
	var bonus := (item_rank(id) if rank <= 0 else rank) - 1
	if Armory.WEAPONS.has(id):
		return int(Armory.WEAPONS[id].damage) + bonus + (0 if id == "scribe_staff" else (bow_level if id == "thorn_bow" else knife_level))
	match id:
		"unarmed":
			return 1
		"hunter_bow":
			return int(Armory.catalog.items.hunter_bow.damage) + bow_level + bonus
		"ember_staff":
			return STAFF_DAMAGE + bonus
		_:
			return int(Armory.catalog.items.hunter_knife.damage) + knife_level + bonus


func select_weapon(id: String) -> void:
	if not unlocked_weapons.has(id):
		id = unlocked_weapons[0] if not unlocked_weapons.is_empty() else "unarmed"
	if selected_weapon() != id:
		blade_chain_left = 0.0
	equipped_weapon = id if Armory.WEAPONS.has(id) or id == "unarmed" else ""
	with_staff = id in ["ember_staff", "scribe_staff"]
	with_bow = id in ["hunter_bow", "thorn_bow"]


func selected_weapon() -> String:
	if not equipped_weapon.is_empty():
		return equipped_weapon
	if with_staff:
		return "ember_staff"
	return "hunter_bow" if with_bow else "hunter_knife"


func respawn(at: Vector2) -> void:
	end_door_action()
	knife_stride_phase = 0.0
	position = at
	_update_crouch(false, true)
	landing_left = 0.0
	rise_left = 0.0
	hurt_left = 0.0
	electric_hit_left = 0.0
	attack_left = 0.0
	attack_buffer_left = 0.0
	attack_queued = false
	blade_chain_left = 0.0
	blade_recoil = 0.0
	velocity = Vector2.ZERO
	rest()
	invincible_left = float(tuning.hit_invincibility)
	jump_grace = 0.0
	air_jump_available = true
	air_jump_effect_left = 0.0
	roll_left = 0.0
	roll_cooldown_left = 0.0
	sprint_requested = false
	sprinting = false
	sprint_start_left = 0.0
	gliding = false
	wall_holding = false
	prop_climbing = false
	climbing_rope = null
	at_climb_top = false
	climb_jump_lock = false


func show_electric_hit() -> void:
	electric_hit_left = 0.34
	queue_redraw()


func begin_door_action(direction: float, opening: bool) -> void:
	cancel_roll()
	sprinting = false
	sprint_start_left = 0.0
	air_jump_effect_left = 0.0
	if not is_zero_approx(direction):
		facing = direction
	door_action = true
	door_action_opening = opening
	attack_buffer_left = 0.0
	set_door_action_progress(0.0)


func set_door_action_progress(progress: float) -> void:
	door_action_progress = progress
	queue_redraw()


func end_door_action() -> void:
	door_action = false
	queue_redraw()


func _draw() -> void:
	if air_jump_effect_left > 0.0:
		var progress := 1.0 - air_jump_effect_left / AIR_JUMP_EFFECT_DURATION
		var center := to_local(air_jump_origin) + Vector2(0.0, progress * 8.0)
		var width := lerpf(7.0, 28.0, progress)
		var color := Color(0.88, 0.94, 0.82, 0.6 * (1.0 - progress))
		draw_polyline(PackedVector2Array([center + Vector2(-width, -4.0), center + Vector2(-width * 0.5, 0.0),
			center + Vector2(width * 0.5, 0.0), center + Vector2(width, -4.0)]), color, 2.0, true)
	_draw_hunter()
	if web_left > 0.0:
		var height := CROUCH_HEIGHT if crouching else STANDING_HEIGHT
		var center := Vector2(0, -height * 0.5)
		var size := Vector2(21, height * 0.54)
		var alpha := minf(1.0, web_left * 10.0)
		EnemyEffects.draw_web(self, center, size, alpha)
	if electric_hit_left > 0.0:
		var frame := TrapArt.Frame.ARC if int(electric_hit_left * 30.0) % 2 == 0 else TrapArt.Frame.ARC_ALT
		TrapArt.paint(self, frame, collider.position, Vector2(49, 65),
			Color(1, 1, 1, clampf(electric_hit_left * 8.0, 0.0, 1.0)))


func _draw_hunter() -> void:
	if roll_left <= 0.0 and invincible_left > 0 and hurt_left <= 0 and int(invincible_left * 16) % 2 == 0:
		return

	var weapon := selected_weapon()
	if door_action and hurt_left <= 0.0:
		_draw_door_action(weapon)
		return
	if roll_left > 0.0:
		HunterSprites.draw_roll(self, 1.0 - roll_left / float(tuning.roll_duration), facing, weapon)
		return
	if (wall_holding or (prop_climbing and not at_climb_top)) and hurt_left <= 0.0:
		var climb_frame := int(animation_time * 12.0) % HunterSprites.MOTION_FRAMES
		if prop_climbing and is_zero_approx(velocity.y):
			climb_frame = 0
		if prop_climbing and is_instance_valid(climbing_rope):
			ClayArt.draw_rope(self, climb_frame, facing, to_local(climbing_rope.global_position).x)
		else:
			HunterSprites.draw_motion(self, weapon, "climb", climb_frame, facing)
		return

	if attack_left > 0.0 and hurt_left <= 0.0:
		var step := blade_step
		if attack_queued and attack_weapon == "fang_dagger":
			step = blade_step % 3 + 1 if blade_chain_left > 0.0 and blade_chain_weapon == attack_weapon else 1
		HunterSprites.draw_attack(self, attack_weapon, 1.0 - attack_left / attack_duration, facing, crouching, step)
		return

	if sprint_start_left > 0.0:
		HunterSprites.draw_sprint_start(self, 1.0 - sprint_start_left / SPRINT_START_DURATION, facing, weapon)
		return

	var action := "idle"
	var frame := int(animation_time * 5) % HunterSprites.MOTION_FRAMES
	if hurt_left > 0:
		action = "hurt"
		frame = _timed_frame(hurt_left, HURT_DURATION)
	elif gliding:
		action = "glide"
		frame = int(animation_time * 9) % HunterSprites.MOTION_FRAMES
	elif not is_on_floor() and not at_climb_top:
		action = "jump"
		if velocity.y < -385:
			frame = 0
		elif velocity.y < -85:
			frame = 1
		elif velocity.y < 135:
			frame = 2
		else:
			frame = 3
	elif crouching:
		frame = _crouch_walk_frame()
		if frame >= 0:
			action = "crouch_walk"
		else:
			action = "crouch"
			frame = 0 if crouch_time < 0.08 else 1
	elif rise_left > 0:
		action = "crouch"
		frame = 3
	elif landing_left > 0:
		action = "land"
		frame = _timed_frame(landing_left, LAND_DURATION)
	elif absf(velocity.x) > 18.0:
		if velocity.x * facing < 0.0:
			action = "retreat"
			frame = int(animation_time * 9) % HunterSprites.MOTION_FRAMES
		elif weapon == "hunter_knife" and not walking:
			action = "sprint" if sprinting else "run"
			frame = floori(knife_stride_phase * HunterSprites.KNIFE_STRIDE_FRAMES)
		else:
			action = "walk" if walking else ("sprint" if sprinting else "run")
			var stride_rate := 9 if walking else (21 if sprinting else 14)
			frame = int(animation_time * stride_rate) % HunterSprites.MOTION_FRAMES
	HunterSprites.draw_motion(self, weapon, action, frame, facing)


func _crouch_walk_frame() -> int:
	if crouch_walk_distance <= 0.0:
		return -1
	return int(crouch_walk_distance / CROUCH_WALK_FRAME_DISTANCE) % HunterSprites.MOTION_FRAMES


func _draw_door_action(weapon: String) -> void:
	var reach := sin(door_action_progress * PI)
	var effort := sin(door_action_progress * TAU) * 3.0
	var lean := (effort if door_action_opening else -effort) * reach
	HunterSprites.draw_motion(self, weapon, "idle", 0, facing, -reach)
	var shoulder := Vector2(6.0 * facing, -35.0)
	var elbow := Vector2((12.0 + lean) * facing, -29.0 - reach * 4.0)
	var hand := Vector2((14.0 + 18.0 * reach + lean) * facing, -25.0 - reach * 13.0)
	draw_polyline(PackedVector2Array([shoulder, elbow, hand]), Color("#282621"), 7.0, true)
	draw_polyline(PackedVector2Array([shoulder, elbow, hand]), Color("#807057"), 4.0, true)
	draw_circle(hand, 3.0, Color("#b69a79"), true)


func _timed_frame(remaining: float, duration: float) -> int:
	return clampi(int((1.0 - remaining / duration) * HunterSprites.MOTION_FRAMES), 0, HunterSprites.MOTION_FRAMES - 1)
