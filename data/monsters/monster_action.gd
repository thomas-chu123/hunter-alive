@tool
extends BTAction

@export var action: StringName


func _generate_name() -> String:
	return String(action).capitalize()


func _tick(delta: float) -> Status:
	var result: Variant = agent.ai.call(action, delta)
	return FAILURE if result == false else SUCCESS
