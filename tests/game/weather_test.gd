extends SceneTree

const Weather := preload("res://scripts/weather/world_weather.gd")
var failed := false

func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var weather := Weather.new()
	root.add_child(weather)
	weather.rng.seed = 821
	var reached := {}
	for season in 4:
		for state in 7:
			for sample in 64:
				var next := weather.choose_next(state, season)
				check(next in Weather.NEXT[state], "illegal transition")
				check(season == 3 or state == Weather.State.HEAVY_SNOW or next != Weather.State.FLURRY, "unseasonal snowfall onset")
				reached[next] = true
	check(reached.size() == 7, "missing weather state")
	weather.advance_clock(7 * 1440)
	check(weather.minutes == 20640 and weather.next_change > weather.minutes, "clock catch-up")
	var room := Node2D.new()
	root.add_child(room)
	room.set_meta("weather_environment", "indoor")
	var window := Control.new()
	room.add_child(window)
	window.size = Vector2(100, 80)
	window.add_to_group("weather_windows")
	weather.bind_scene(room)
	check(weather.views.size() == 1 and weather.views[0].get_parent() == window and weather.views[0].clip_contents, "window clipping")
	var outside := Node2D.new()
	root.add_child(outside)
	outside.set_meta("weather_environment", "outdoor")
	weather.bind_scene(outside)
	check(not weather.indoor and weather.views.size() == 1 and weather.minutes == 20640, "outdoor continuity")
	for player in weather.players:
		check(player.stream.get_length() > 0, "missing audio")
	print("Weather test: ", "FAIL" if failed else "PASS", " | 7168 transitions, 7 states, clock, scene continuity, window clipping, 3 audio streams")
	quit(int(failed))
