extends SceneTree

const WeatherView := preload("res://scripts/weather/weather_view.gd")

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
	quit(int(failures > 0))
