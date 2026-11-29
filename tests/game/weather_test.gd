extends SceneTree

const Weather := preload("res://scripts/weather/world_weather.gd")
var failures := 0


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	failures += int(not ok)


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var weather := root.get_node("WorldWeather") as Weather
	var stages: Dictionary = Weather.Config.read("campaign/stage_rules").stages
	var rules_complete := true
	for id in stages:
		var rules: Dictionary = stages[id]
		rules_complete = rules_complete and rules.get("inside") in [0.0, 1.0] and rules.has("weather_enable") and float(rules.weather_enable) in [0.0, 1.0]
		for effect in Weather.EFFECTS:
			rules_complete = rules_complete and rules.has(effect) and float(rules[effect]) in [0.0, 1.0, 2.0, 3.0]
	check(stages.size() == 26 and rules_complete, "26 scenes declare valid weather settings")
	check(weather.intensity(1) < weather.intensity(2) and weather.intensity(2) < weather.intensity(3)
		and weather.intensity(0) == 0 and weather.intensity(4) == 0
		and weather.intensity(1.5) == 0 and weather.intensity("3") == 0,
		"intensity accepts only numeric levels 1–3")

	stages.ruins_1.merge({"weather_enable": 1, "rain": 1, "storm": 2, "ligthning": 3, "windy": 2, "snow": 3}, true)
	change_scene_to_file("res://scenes/ruins/ruins_1.tscn")
	await scene_changed
	await process_frame
	await process_frame
	check(current_scene.has_node("Sunlight") and not current_scene.has_node("FloorVisibility"), "outdoor storm retains sunlight and open visibility")
	var outdoor := weather.views[0]
	check(outdoor.rain == 1.0 / 3.0 and outdoor.storm == 2.0 / 3.0 and outdoor.wind == 2.0 / 3.0
		and outdoor.snow == 1.0 and not outdoor.sun, "outdoor scene combines independent effect intensities")
	check(weather.players[0].playing and weather.players[1].playing and weather.players[3].playing
		and weather.players[4].playing and not weather.players[2].playing, "four ambient audio layers play together")
	var audio_ready := true
	for player in weather.players:
		audio_ready = audio_ready and player.stream.get_length() > 0
	check(audio_ready, "all five effects have audio streams")
	weather.strike_in = 0.0
	weather._process(0.01)
	var descends: bool = outdoor.bolt.size() == 10 and outdoor.bolt[0].y == 0.0
	for i in range(1, outdoor.bolt.size()):
		descends = descends and outdoor.bolt[i].y > outdoor.bolt[i - 1].y
	check(descends and is_equal_approx(outdoor.bolt[-1].y, 0.9)
		and outdoor.bolt_age == 0.0, "lightning starts at the top and traces a descending path")
	weather._process(Weather.View.BOLT_TRAVEL / 2.0)
	check(outdoor.bolt_age > 0.0 and outdoor.bolt_age < Weather.View.BOLT_TRAVEL
		and not weather.players[2].playing, "bolt extends before thunder")
	weather._process(Weather.View.BOLT_TRAVEL)
	check(outdoor.bolt_age >= Weather.View.BOLT_TRAVEL and outdoor.bolt_age < Weather.View.BOLT_DURATION
		and weather.thunder_in > 0, "bolt reaches its endpoint and flashes before delayed thunder")
	weather._process(weather.thunder_in + 0.01)
	check(weather.players[2].playing, "scheduled thunder starts playback")
	weather._process(3600)
	check(weather.levels == [1.0 / 3.0, 2.0 / 3.0, 1.0, 2.0 / 3.0, 1.0], "elapsed time preserves scene levels")

	stages.flooded_corridor.merge({"weather_enable": 1, "snow": 1}, true)
	change_scene_to_file("res://scenes/flooded_corridor/flooded_corridor.tscn")
	await scene_changed
	await process_frame
	await process_frame
	check(weather.views.size() == 1 and weather.views[0].get_parent().is_in_group("weather_windows")
		and weather.views[0].clip_contents and weather.views[0].snow == 1.0 / 3.0,
		"indoor snowfall is clipped to its exterior window")
	check(weather.bolt.is_empty() and weather.thunder_in < 0 and not weather.players[2].playing and not weather.players[0].playing
		and weather.players[4].playing, "scene change resets previous weather and audio")

	check(not current_scene.has_node("Sunlight"), "indoor scene uses local emitters")
	stages.ruins.rain = 3
	change_scene_to_file("res://scenes/ruins/ruins.tscn")
	await scene_changed
	await process_frame
	await process_frame
	var sunlight := current_scene.get_node_or_null("Sunlight") as DirectionalLight2D
	check(weather.views[0].sun and sunlight != null and sunlight.transform.y.x < 0
		and sunlight.transform.y.y > 0, "disabled weather shows sun and casts light down-left")
	var muted := true
	for player in weather.players:
		muted = muted and not player.playing
	check(muted and weather.levels == [0.0, 0.0, 0.0, 0.0, 0.0], "disabled weather ignores configured rain and mutes all layers")
	unload_current_scene()
	await process_frame
	await process_frame
	quit(int(failures > 0))
