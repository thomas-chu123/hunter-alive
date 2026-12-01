extends SceneTree

const Monster := preload("res://scripts/character/ruin_monster.gd")
const Bestiary := preload("res://scripts/character/ruin_bestiary.gd")

var failures := 0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var target := CharacterBody2D.new()
	root.add_child(target)
	var previous: Monster
	for species: String in Bestiary.creatures:
		var monster := Monster.new()
		monster.configure(species, Vector2.ZERO, target)
		root.add_child(monster)
		monster.set_physics_process(false)
		var initial := monster.ai.get_active_state() as BTState
		var expected_tree := "patrol" if monster.hover.is_empty() else "hover_patrol"
		check(initial != null and initial.name == &"Patrol" and initial.get_bt_instance() != null
			and initial.behavior_tree.resource_path.ends_with("/%s.tres" % expected_tree),
			"%s initializes its LimboAI patrol tree" % species)

		monster._begin_windup(0.05)
		var windup := monster.ai.get_active_state() as BTState
		check(windup != null and windup.name == &"Windup", "%s enters native Windup" % species)
		monster.ai.tick(0.10)
		check(monster.state == Monster.State.STRIKE and monster.ai.get_active_state().name == &"Strike"
			and is_equal_approx(monster.strike, float(monster.attack.active)),
			"%s transitions once at the end of the tree tick" % species)

		if previous != null:
			check(not monster.perception.has_var(&"test_marker"), "%s has an independent blackboard" % species)
			previous.free()
		monster.perception.set_var(&"test_marker", species)
		previous = monster
	if previous != null:
		previous.free()
	target.free()
	quit(1 if failures else 0)


func check(condition: bool, message: String) -> void:
	if condition:
		print("PASS ", message)
	else:
		failures += 1
		push_error("FAIL " + message)
