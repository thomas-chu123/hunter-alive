extends Node

# 天氣系統主控制器
# 負責管理天氣數據的變化與應用

const Config := preload("res://scripts/game/config_table.gd")

signal weather_changed(weather_data)

# 天氣數據結構
class WeatherData:
	var rain: float = 0.0
	var storm: float = 0.0
	var wind: float = 0.0
	var snow: float = 0.0
	var lightning: float = 0.0
	var sun: bool = true

	# 初始化天氣数据
	func _init(r: float = 0.0, s: float = 0.0, w: float = 0.0, sn: float = 0.0, l: float = 0.0, su: bool = true):
		rain = r
		storm = s
		wind = w
		snow = sn
		lightning = l
		sun = su

	func copy() -> WeatherData:
		return WeatherData.new(rain, storm, wind, snow, lightning, sun)

# 目前的天氣狀態
var current_weather: WeatherData = WeatherData.new()
# 預設天氣值
var default_weather: WeatherData = WeatherData.new()

# 跟蹤天氣變化
var _transition_start: WeatherData = WeatherData.new()
var target_weather: WeatherData = WeatherData.new()
var transition_time: float = 0.0
var elapsed_transition: float = 0.0

# 參考對應的視覺組件
var weather_view: Control = null

func _ready():
	# 初始化為晴天
	set_default_weather()

func set_default_weather():
	_apply_immediately(default_weather.copy())


func _apply_immediately(weather: WeatherData) -> void:
	transition_time = 0.0
	elapsed_transition = 0.0
	current_weather = weather
	target_weather = weather.copy()
	weather_changed.emit(current_weather)


func set_weather(rain: float = 0.0, storm: float = 0.0, wind: float = 0.0, snow: float = 0.0, lightning: float = 0.0, sun: bool = true):
	_transition_start = current_weather.copy()
	target_weather = WeatherData.new(rain, storm, wind, snow, lightning, sun)
	transition_time = 2.0
	elapsed_transition = 0.0


func set_weather_from_stage(stage_name: String, immediate: bool = false) -> void:
	var stage: Dictionary = load_stage_rules().get("stages", {}).get(stage_name, {})
	if stage.is_empty():
		set_default_weather()
		return

	var sun := int(stage.get("inside", 0)) == 0
	if stage.get("weather_enable", 0) <= 0:
		var clear := default_weather.copy()
		clear.sun = sun
		_apply_immediately(clear)
		return

	var rain: float = float(stage.get("rain_percent", 0)) / 100.0
	var storm: float = float(stage.get("storm_percent", 0)) / 100.0
	var wind: float = float(stage.get("windy_percent", 0)) / 100.0
	var snow: float = float(stage.get("snow_percent", 0)) / 100.0
	var lightning: float = float(stage.get("ligthning_percent", 0)) / 100.0
	if immediate:
		_apply_immediately(WeatherData.new(rain, storm, wind, snow, lightning, sun))
	else:
		set_weather(rain, storm, wind, snow, lightning, sun)


func load_stage_rules() -> Dictionary:
	return Config.read("campaign/stage_rules")

func _process(delta):
	# 更新天氣過渡
	if transition_time > 0.0:
		elapsed_transition += delta

		if elapsed_transition >= transition_time:
			# 過渡完成
			transition_time = 0.0
			current_weather = target_weather.copy()
			emit_signal("weather_changed", current_weather)
		else:
			# 插值過渡
			var ratio = elapsed_transition / transition_time

			# 線性插值所有天氣參數
			for prop in ["rain", "storm", "wind", "snow", "lightning"]:
				var current_val = _transition_start.get(prop)
				var target_val = target_weather.get(prop)
				current_weather.set(prop, lerp(current_val, target_val, ratio))

			# 預處理太陽狀態
			if target_weather.sun != current_weather.sun:
				current_weather.sun = target_weather.sun

			# 通知天氣變更
			emit_signal("weather_changed", current_weather)

func get_current_weather() -> WeatherData:
	return current_weather.copy()

func set_weather_view(view: Control) -> void:
	weather_view = view
