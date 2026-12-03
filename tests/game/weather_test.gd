extends SceneTree

const WeatherView := preload("res://scripts/weather/weather_view.gd")
const Campaign := preload("res://scripts/game/campaign.gd")

var failures := 0
var changes := 0


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	failures += int(not ok)


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var weather := root.get_node("WorldWeather")
	weather.weather_changed.connect(func(_state): changes += 1)
	var snapshot = weather.get_current_weather()
	check(snapshot.sun and snapshot.rain == 0.0, "autoload starts sunny")
	var view := WeatherView.new()
	root.add_child(view)
	check(view.sun and view.rain == 0.0, "view reads current weather on ready")
	snapshot.rain = 0.9
	check(weather.current_weather.rain == 0.0, "returned snapshot is independent")
	check(weather.load_stage_rules().get("stages", {}).has("ruins"), "stage rules parse as a dictionary")
	weather.set_weather(0.5, 0.3, 0.2, 0.1, 0.05, false)
	weather._process(1.0)
	check(is_equal_approx(weather.current_weather.rain, 0.25), "transition interpolates")
	check(is_equal_approx(view.rain, 0.25) and not view.sun, "view receives weather changes from the autoload")
	weather._process(0.5)
	check(is_equal_approx(weather.current_weather.rain, 0.375), "transition remains linear across successive frames")
	weather._process(0.5)
	var result = weather.get_current_weather()
	check(result.rain == 0.5 and result.storm == 0.3 and result.wind == 0.2 and result.snow == 0.1 and result.lightning == 0.05 and not result.sun, "all weather fields survive transition completion")
	var completed_changes := changes
	weather._process(1.0)
	check(changes == completed_changes, "completed transition stays idle")
	weather.set_weather_from_stage("non_existent_level")
	check(weather.current_weather.sun and weather.current_weather.rain == 0.0, "unknown stage restores defaults")
	view.free()
	await check_entry_weather(weather)
	await check_campaign_weather(weather)
	quit(int(failures > 0))


func check_entry_weather(weather: Node) -> void:
	var stage: Dictionary = weather.load_stage_rules().stages.entry
	stage.merge({
		"weather_enable": 1, "rain_percent": 65, "storm_percent": 25,
		"windy_percent": 40, "snow_percent": 20, "ligthning_percent": 100,
	}, true)
	var loaded := change_scene_to_file("res://scenes/entry.tscn")
	check(loaded == OK, "entry scene loads with weather resources")
	if loaded != OK:
		return
	await scene_changed
	var view := current_scene.get_node_or_null("Weather/WeatherView") as WeatherView
	check(view != null, "entry instantiates its own weather view")
	if view == null:
		return
	var sun := current_scene.get_node("Sunlight") as DirectionalLight2D
	check(view.sun and sun.energy > 0.0 and is_equal_approx(view.rain, 0.65)
		and is_equal_approx(view.storm, 0.25) and is_equal_approx(view.wind, 0.4)
		and is_equal_approx(view.snow, 0.2) and view.is_processing(),
		"entry supplies layered weather to the active view while sunlight stays on")
	check(view.size.is_equal_approx(root.get_visible_rect().size)
		and view.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"entry weather covers the viewport and lets UI input through")

	var rain := view._rain_player
	var wind := view._wind_player
	var thunder := view._thunder_player
	check(rain.playing and wind.playing and not thunder.playing
		and (rain.stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD
		and (wind.stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD
		and (thunder.stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_DISABLED
		and rain.volume_db > wind.volume_db,
		"rain and wind loop at independent levels while thunder waits for lightning")

	view._process(view._strike_in)
	check(view.bolt.size() == 10 and view.bolt[0].y == 0.0 and is_equal_approx(view.bolt[9].y, 0.9)
		and view.bolt_age == 0.0 and not thunder.playing,
		"lightning starts at the top before the thunder plays")
	view._process(WeatherView.BOLT_TRAVEL)
	check(view.bolt_age >= WeatherView.BOLT_TRAVEL and not thunder.playing,
		"lightning reaches the bottom of the bolt before thunder")
	view._process(view._thunder_in + 0.01)
	check(thunder.playing and view._thunder_in < 0.0, "thunder plays once after the delay")

	view._process(view._strike_in)
	check(view._thunder_in > 0.0, "next bolt queues another thunder")
	stage.weather_enable = 0
	weather.set_weather_from_stage("entry", true)
	check(not view.is_processing() and view.bolt.is_empty() and view._thunder_in < 0.0
		and not rain.playing and not wind.playing and not thunder.playing and sun.energy > 0.0,
		"disabling weather clears the bolt, pending thunder, and active sounds while keeping sunlight")
	stage.weather_enable = 1
	weather.set_weather_from_stage("entry", true)
	view._process(view._strike_in)
	check(rain.playing and wind.playing and view._thunder_in > 0.0,
		"re-enabling weather before leaving restarts the loops and strike schedule")
	unload_current_scene()
	await process_frame
	check(not is_instance_valid(view) and not is_instance_valid(rain)
		and not is_instance_valid(wind) and not is_instance_valid(thunder),
		"leaving entry frees the weather view, playing loops, and queued thunder together")


func check_campaign_weather(weather: Node) -> void:
	for path: String in Campaign.SCENES:
		var name := path.get_file().get_basename()
		var rules: Dictionary = weather.load_stage_rules().stages[name]
		var inside: bool = rules.inside == 1
		var packed := load(path) as PackedScene
		check(packed != null, "%s loads" % name)
		if packed == null:
			continue
		var scene := packed.instantiate()
		var view := scene.get_node_or_null("Weather/WeatherView") as WeatherView
		var sun := scene.get_node_or_null("Sunlight") as DirectionalLight2D
		check(view != null and sun != null and sun.enabled == not inside,
			"%s authors WeatherView and the appropriate Sunlight state" % name)
		if view == null or sun == null:
			scene.free()
			continue
		var clear_energy := sun.energy
		scene.free()

		weather.set_weather(1.0, 1.0, 1.0, 1.0, 1.0)
		weather._process(2.0)
		change_scene_to_packed(packed)
		await scene_changed
		view = current_scene.get_node("Weather/WeatherView") as WeatherView
		sun = current_scene.get_node("Sunlight") as DirectionalLight2D
		var weather_layer := current_scene.get_node("Weather") as CanvasLayer
		var hud := current_scene.health_hearts.get_canvas_layer_node() as CanvasLayer
		var floor_mask := current_scene.get_node_or_null("FloorVisibility") as CanvasLayer
		check(view.size.is_equal_approx(root.get_visible_rect().size)
			and view.mouse_filter == Control.MOUSE_FILTER_IGNORE and weather_layer.layer < hud.layer
			and (not inside or (floor_mask != null and weather_layer.layer < floor_mask.layer
				and floor_mask.layer < hud.layer)),
			"%s draws full-screen weather beneath the HUD and any floor mask" % name)

		var expected_rain := float(rules.rain_percent) / 100.0 if rules.weather_enable == 1 else 0.0
		check(is_equal_approx(view.rain, expected_rain) and view.is_processing() == (expected_rain > 0.0)
			and is_zero_approx(view.storm) and is_zero_approx(view.lightning)
			and view.sun == not inside and sun.enabled == not inside,
			"%s applies its own weather and sunlight on scene change" % name)
		var was_enabled: int = rules.weather_enable
		var previous_rain: int = rules.rain_percent
		rules.weather_enable = 1
		rules.rain_percent = 65
		weather.set_weather_from_stage(name, true)
		check(is_equal_approx(view.rain, 0.65) and view.is_processing()
			and (not sun.enabled if inside else sun.energy < clear_energy),
			"%s responds to configured rain while honoring its indoor or outdoor lighting" % name)
		rules.weather_enable = was_enabled
		rules.rain_percent = previous_rain
		weather.set_weather_from_stage(name, true)
