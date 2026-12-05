extends SceneTree

const Hunter := preload("res://scripts/character/ruin_hunter.gd")
const FLOOR_Y := 200.0

var failures := 0
var hunter: Hunter


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	add_solid(Vector2(0, FLOOR_Y + 10.0), Vector2(1200, 20))
	add_solid(Vector2(350, 150), Vector2(20, 100))
	add_solid(Vector2(-330, FLOOR_Y - 41.0), Vector2(80, 16))
	hunter = Hunter.new()
	root.add_child(hunter)
	await check_sprint()
	await check_crouch_walk()
	await check_roll()
	await check_jumps()
	await check_wing_soul()
	print("Hunter movement: %d failures" % failures)
	quit(1 if failures else 0)


func check_sprint() -> void:
	await reset_at(0.0)
	Input.action_press("hunt_right")
	await frames(14)
	check(is_equal_approx(hunter.velocity.x, Hunter.RUN_SPEED), "direction alone reaches normal run speed")
	var previous_phase := hunter.knife_stride_phase
	await frames(1)
	check(is_equal_approx(hunter.knife_stride_phase,
		fposmod(previous_phase + absf(hunter.get_position_delta().x) / Hunter.KNIFE_RUN_CYCLE_DISTANCE, 1.0)),
		"knife run cycle advances by ground distance")
	key(KEY_X, true)
	await frames(1)
	check(hunter.sprint_start_left > 0.0 and is_equal_approx(hunter.velocity.x, float(Hunter.tuning.sprint_launch_speed)),
		"first sprint tick applies launch speed and starts the burst")
	check(is_zero_approx(hunter.knife_stride_phase), "sprint launch starts the knife stride from its first contact")
	await frames(15)
	check(hunter.sprinting and is_equal_approx(hunter.velocity.x, float(Hunter.tuning.sprint_speed)),
		"holding X settles to the configured sprint speed")
	check(hunter.sprint_start_left == 0.0, "holding X does not replay the burst")
	previous_phase = hunter.knife_stride_phase
	await frames(1)
	check(is_equal_approx(hunter.knife_stride_phase,
		fposmod(previous_phase + absf(hunter.get_position_delta().x) / Hunter.KNIFE_SPRINT_CYCLE_DISTANCE, 1.0)),
		"knife sprint cycle advances by its longer ground stride")
	Input.action_press("hunt_walk")
	await frames(14)
	check(not hunter.sprinting and is_equal_approx(hunter.velocity.x, Hunter.WALK_SPEED),
		"walk input takes priority over sprint")
	Input.action_release("hunt_walk")
	key(KEY_X, false)
	await frames(12)
	check(not hunter.sprinting and is_equal_approx(hunter.velocity.x, Hunter.RUN_SPEED),
		"releasing X restores normal run speed")
	Input.action_release("hunt_right")

	await reset_at(0.0)
	key(KEY_X, true)
	await frames(3)
	check(hunter.sprint_start_left == 0.0, "holding X while stationary does not start a burst")
	Input.action_press("hunt_left")
	await frames(1)
	check(hunter.sprint_start_left > 0.0 and hunter.facing == -1.0 and hunter.velocity.x < -Hunter.RUN_SPEED,
		"direction input with X held can launch left")
	await jump()
	check(not hunter.sprinting and hunter.sprint_start_left == 0.0, "jump ends the grounded sprint burst")
	await frames(55)
	check(hunter.is_on_floor() and hunter.sprinting and hunter.sprint_start_left == 0.0,
		"landing with X held resumes sprint without replaying the burst")
	Input.action_release("hunt_left")
	key(KEY_X, false)

	await reset_at(325.0)
	Input.action_press("hunt_right")
	key(KEY_X, true)
	await frames(3)
	check(hunter.is_on_wall() and hunter.position.x < 330.0 and hunter.sprint_start_left == 0.0,
		"solid wall stops the launch and its burst")
	Input.action_release("hunt_right")
	key(KEY_X, false)


func check_crouch_walk() -> void:
	var starting_weapon := hunter.selected_weapon()
	hunter.unlocked_weapons.append_array(["sluice_spear", "unarmed"])
	for direction in [1.0, -1.0]:
		await reset_at(0.0)
		hunter.select_weapon("sluice_spear" if direction > 0.0 else "unarmed")
		var action := "hunt_right" if direction > 0.0 else "hunt_left"
		Input.action_press("hunt_crouch")
		await frames(8)
		check(hunter.crouching and hunter._crouch_walk_frame() == -1, "stationary crouch has no stride")
		Input.action_press(action)
		var poses := {}
		var wrapped := false
		var previous := -1
		for tick in range(36):
			await frames(1)
			var pose := hunter._crouch_walk_frame()
			if pose >= 0:
				poses[pose] = true
				wrapped = wrapped or (previous == 3 and pose == 0)
			previous = pose
		check(hunter.facing == direction and is_equal_approx(hunter.velocity.x, direction * Hunter.CROUCH_SPEED),
			"crouch walking preserves speed and faces the movement direction (%+.0f)" % direction)
		check(poses.size() == 4 and wrapped, "crouch walking loops all four poses (%+.0f)" % direction)
		Input.action_release(action)
		await frames(6)
		check(hunter.crouching and hunter._crouch_walk_frame() == -1, "releasing direction returns to stationary crouch")
		Input.action_release("hunt_crouch")
		await frames(2)
		check(not hunter.crouching and hunter.rise_left > 0.0, "releasing crouch plays the stand-up transition")

	await reset_at(325.0)
	Input.action_press("hunt_crouch")
	Input.action_press("hunt_right")
	await frames(20)
	check(hunter.crouching and hunter.is_on_wall() and hunter._crouch_walk_frame() == -1,
		"holding direction against a wall does not cycle the crouch walk")
	Input.action_release("hunt_right")
	Input.action_release("hunt_crouch")
	hunter.select_weapon(starting_weapon)


func check_roll() -> void:
	await reset_at(0.0)
	hunter.facing = -1.0
	Input.action_press("hunt_right")
	key(KEY_C, true)
	await frames(2)
	Input.action_release("hunt_right")
	check(hunter.roll_left > 0.0 and hunter.crouching and hunter.facing == 1.0 and hunter.velocity.x > Hunter.RUN_SPEED,
		"C starts a low roll in the input direction")
	Input.action_press("hunt_left")
	Input.action_press("hunt_attack")
	await frames(5)
	check(hunter.facing == 1.0 and hunter.velocity.x > 0.0 and hunter.attack_left == 0.0,
		"roll locks direction and prevents attacks until it ends")
	Input.action_release("hunt_left")
	Input.action_release("hunt_attack")
	var health := hunter.health
	hunter.hurt(hunter.position.x - 1.0, 1, "test")
	check(hunter.health == health, "early roll frames evade damage")
	await frames(8)
	check(hunter.roll_left > 0.0, "roll has a recovery period")
	hunter.hurt(hunter.position.x - 1.0, 1, "test")
	check(hunter.health == health - 1 and hunter.roll_left == 0.0, "recovery frames take damage and interrupt the roll")
	await frames(50)
	check(hunter.roll_left == 0.0 and not hunter.crouching, "holding C does not repeat the roll")
	key(KEY_C, false)

	await reset_at(315.0)
	hunter.facing = 1.0
	key(KEY_C, true)
	await frames(8)
	check(hunter.roll_left == 0.0 and hunter.position.x < 330.0 and hunter.roll_cooldown_left > 0.0,
		"roll stops at a solid wall and starts its cooldown")
	key(KEY_C, false)
	await frames(1)
	key(KEY_C, true)
	await frames(2)
	check(hunter.roll_left == 0.0, "cooldown prevents an immediate second roll")
	key(KEY_C, false)

	await reset_at(-420.0)
	hunter.facing = 1.0
	key(KEY_C, true)
	await frames(24)
	key(KEY_C, false)
	check(hunter.position.x > -370.0 and hunter.roll_left == 0.0 and hunter.crouching,
		"roll passes under a low ceiling and stays crouched until there is clearance")
	Input.action_press("hunt_right")
	await frames(65)
	check(not hunter.crouching, "hunter stands once beyond the low ceiling")
	Input.action_release("hunt_right")

	await reset_at(0.0)
	key(KEY_C, true)
	await frames(2)
	hunter.begin_door_action(-1.0, true)
	check(hunter.roll_left == 0.0 and hunter.door_action, "door interaction cancels an active roll")
	key(KEY_C, false)


func check_jumps() -> void:
	await reset_at(0.0)
	await jump()
	check(not hunter.is_on_floor() and hunter.air_jump_available and hunter.velocity.y < -400.0,
		"first Space press jumps from the floor and leaves one air jump")
	await frames(24)
	check(hunter.velocity.y > 0.0, "hunter is falling before the second Space press")
	await jump()
	check(hunter.velocity.y < -400.0 and not hunter.air_jump_available and hunter.air_jump_effect_left > 0.0,
		"second Space press reverses the fall and triggers the air-jump effect")
	var speed := hunter.velocity.y
	await jump()
	check(hunter.velocity.y > speed and not hunter.air_jump_available, "third Space press gives no extra impulse")
	key(KEY_C, true)
	await frames(2)
	key(KEY_C, false)
	check(hunter.roll_left == 0.0, "C cannot start a roll midair")
	await frames(65)
	check(hunter.is_on_floor() and hunter.air_jump_available, "landing replenishes the air jump")

	await reset_at(-590.0)
	Input.action_press("hunt_left")
	for frame in range(20):
		await frames(1)
		if not hunter.is_on_floor():
			break
	check(not hunter.is_on_floor() and hunter.jump_grace > 0.0, "walking off a ledge preserves the ground jump grace period")
	await jump()
	check(hunter.air_jump_available and hunter.velocity.y < -400.0, "grace-period jump leaves the air jump available")
	await jump()
	check(not hunter.air_jump_available, "second jump after a grace-period jump uses the air charge")
	Input.action_release("hunt_left")


func check_wing_soul() -> void:
	await reset_at(0.0)
	await jump()
	Input.action_press("hunt_soul")
	await frames(24)
	check(hunter.velocity.y > 0.0 and not hunter.gliding, "soul input without the wing soul does not start glide")
	hunter.equipped_souls.assign(["spider", "lizard"])
	await frames(2)
	check(hunter.gliding and hunter.velocity.y <= float(Hunter.tuning.glide_max_fall_speed),
		"wing soul starts glide and limits fall speed with Spider Step also equipped")
	Input.action_release("hunt_soul")
	await frames(2)
	check(not hunter.gliding, "releasing the soul input returns to the normal airborne pose")
	hunter.equipped_souls.clear()


func add_solid(center: Vector2, size: Vector2) -> void:
	var body := StaticBody2D.new()
	body.position = center
	var collider := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = size
	collider.shape = box
	body.add_child(collider)
	root.add_child(body)


func reset_at(x: float) -> void:
	hunter.respawn(Vector2(x, FLOOR_Y))
	hunter.invincible_left = 0.0
	await frames(4)


func jump() -> void:
	key(KEY_SPACE, true)
	await frames(2)
	key(KEY_SPACE, false)
	await frames(1)


func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func frames(count: int) -> void:
	for frame in count:
		await physics_frame


func check(condition: bool, message: String) -> void:
	print("%s %s" % ["PASS" if condition else "FAIL", message])
	if not condition:
		failures += 1
