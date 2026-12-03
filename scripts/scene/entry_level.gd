extends "res://scripts/scene/ruins.gd"

## Suburban forest entrance scene with an animated flowing creek, wooden footbridge,
## woodland flora, and welcoming villager NPCs.

const STREAM_LEFT := 1200.0
const STREAM_RIGHT := 1780.0
const BRIDGE_LEFT := 1200.0
const BRIDGE_RIGHT := 1780.0
const BRIDGE_TOP_Y := 540.0
const WATER_SURFACE_Y := 568.0
const CREEK_BED_Y := 624.0
const ENTRY_SPAWN := Vector2(220.0, 526.0)

var stream_time := 0.0


func _exit_unlocked() -> bool:
	return true


func _use_exit() -> void:
	_queue_region(Campaign.Region.TEMPLE)


func _checkpoint_state() -> Dictionary:
	var state := super()
	state["stage"] = Campaign.INTRO_STAGE
	return state


func _update_hud() -> void:
	super()
	objective_label.text = tr("ENTRY_OBJECTIVE")
	var door := _find_door()
	if door != null and door.scene_exit and _near_npc(door) == null:
		prompt_label.text = tr("ENTRY_EXIT")


func _camp_start() -> Vector2:
	if not landscape.campfires.is_empty():
		return ENTRY_SPAWN
	return ENTRY_SPAWN


func _physics_process(delta: float) -> void:
	super(delta)
	stream_time += delta
	queue_redraw()
	if hunter == null or not hunter.is_physics_processing() or restarting or transitioning or completed:
		return
	hunter.shallow_water = (
		hunter.position.x > STREAM_LEFT + 16.0
		and hunter.position.x < STREAM_RIGHT - 16.0
		and hunter.position.y > WATER_SURFACE_Y
	)


func _draw() -> void:
	super()
	_draw_bridge_supports()
	_draw_flowing_stream()


func _draw_bridge_supports() -> void:
	var post_color := Color("#5b3e28")
	var rail_color := Color("#7d5739")
	var highlight_color := Color("#a17651")
	var rail_top_y := BRIDGE_TOP_Y - 22.0
	var rail_mid_y := BRIDGE_TOP_Y - 11.0
	var post_xs := [1220.0, 1340.0, 1460.0, 1580.0, 1700.0, 1760.0]

	# Wooden pilings descending into the creek bed.
	for x: float in post_xs:
		draw_rect(Rect2(x - 4.0, BRIDGE_TOP_Y + 18.0, 8.0, CREEK_BED_Y - BRIDGE_TOP_Y - 16.0), post_color)
		draw_line(Vector2(x - 2.0, BRIDGE_TOP_Y + 18.0), Vector2(x - 2.0, CREEK_BED_Y), rail_color, 1.5)

	# Bridge handrail posts and horizontal rails above the deck.
	draw_line(Vector2(BRIDGE_LEFT + 10.0, rail_top_y), Vector2(BRIDGE_RIGHT - 10.0, rail_top_y), rail_color, 3.0)
	draw_line(Vector2(BRIDGE_LEFT + 10.0, rail_top_y - 1.0), Vector2(BRIDGE_RIGHT - 10.0, rail_top_y - 1.0), highlight_color, 1.0)
	draw_line(Vector2(BRIDGE_LEFT + 10.0, rail_mid_y), Vector2(BRIDGE_RIGHT - 10.0, rail_mid_y), post_color, 2.0)
	for x: float in post_xs:
		draw_rect(Rect2(x - 3.0, rail_top_y - 4.0, 6.0, 24.0), post_color)
		draw_rect(Rect2(x - 2.0, rail_top_y - 4.0, 2.0, 24.0), highlight_color)


func _draw_flowing_stream() -> void:
	var width := STREAM_RIGHT - STREAM_LEFT
	var depth := CREEK_BED_Y - WATER_SURFACE_Y
	draw_rect(Rect2(STREAM_LEFT, WATER_SURFACE_Y, width, depth), Color(0.16, 0.48, 0.56, 0.62))
	draw_rect(Rect2(STREAM_LEFT, WATER_SURFACE_Y + 16.0, width, depth - 16.0), Color(0.11, 0.34, 0.44, 0.42))

	# Animated sine-wave surface crest.
	var segments := 48
	var surface_points := PackedVector2Array()
	for i in range(segments + 1):
		var t := float(i) / float(segments)
		var x := STREAM_LEFT + t * width
		var wave := sin(stream_time * 3.1 + x * 0.045) * 1.8 + cos(stream_time * 1.9 - x * 0.025) * 1.0
		surface_points.append(Vector2(x, WATER_SURFACE_Y + wave))
	draw_polyline(surface_points, Color("#9ee8f2"), 2.2, true)

	# Continuous flowing current streaks across the stream.
	for lane in range(7):
		var lane_y := WATER_SURFACE_Y + 8.0 + float(lane) * 7.0
		var speed := 42.0 + float(lane % 3) * 16.0
		for streak in range(5):
			var span := width - 36.0
			var offset := fmod(stream_time * speed + float(streak) * (span / 5.0) + float(lane) * 47.0, span)
			var sx := STREAM_LEFT + 10.0 + offset
			var len := 20.0 + float((lane + streak) % 3) * 10.0
			var alpha := 0.25 + 0.15 * sin(stream_time * 2.4 + float(lane + streak))
			draw_line(Vector2(sx, lane_y), Vector2(minf(sx + len, STREAM_RIGHT - 8.0), lane_y), Color(0.84, 0.97, 1.0, alpha), 1.6)

	# Gentle whitewater ripples around the bridge pilings.
	for x: float in [1340.0, 1460.0, 1580.0, 1700.0]:
		var ripple := 5.0 + sin(stream_time * 4.0 + x * 0.1) * 2.0
		draw_line(Vector2(x - ripple, WATER_SURFACE_Y + 2.0), Vector2(x + ripple + 4.0, WATER_SURFACE_Y + 2.0), Color(0.92, 0.99, 1.0, 0.55), 1.8)
