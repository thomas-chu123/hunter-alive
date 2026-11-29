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
var target_weather: WeatherData = WeatherData.new()
var transition_time: float = 0.0
var elapsed_transition: float = 0.0

# 參考對應的視覺組件
var weather_view: Control = null

func _ready():
	# 初始化為晴天
	set_default_weather()

func set_default_weather():
	# 重設為預設天氣狀態
	transition_time = 0.0
	elapsed_transition = 0.0
	current_weather = default_weather.copy()
	target_weather = default_weather.copy()

	# 通知天氣變化
	emit_signal("weather_changed", current_weather)

func set_weather(rain: float = 0.0, storm: float = 0.0, wind: float = 0.0, snow: float = 0.0, lightning: float = 0.0, sun: bool = true):
	# 開始天氣過渡
	target_weather = WeatherData.new(rain, storm, wind, snow, lightning, sun)
	transition_time = 2.0
	elapsed_transition = 0.0

func set_weather_from_stage(stage_name: String):
	# 嘗試從關卡規則中加載天氣數據
	var stage_rules = load_stage_rules()

	if stage_rules.has("stages") and stage_rules.stages.has(stage_name):
		# 從關卡規則中獲得天氣設置
		var stage_data = stage_rules.stages[stage_name]

		if stage_data.has("weather_enable") and stage_data.weather_enable > 0:
			# 設定關卡天氣參數
			var rain = stage_data.get("rain", 0.0)
			var storm = stage_data.get("storm", 0.0)
			var wind = stage_data.get("windy", 0.0)  # 風力
			var snow = stage_data.get("snow", 0.0)
			var lightning = stage_data.get("ligthning", 0.0)  # 潮濕
			var sun = !stage_data.get("inside", 0)  # 室內不影響日光

			# 給出警告以避免潛在的誤拼
			if "ligthning" in stage_data:
				push_warning("Found deprecated 'ligthning' in stage rules, please use 'lightning'")

			# 如果天氣設置啟用，設定天氣
			set_weather(rain, storm, wind, snow, lightning, sun)
		else:
			# 若天氣未啟用，恢復預設天氣
			set_default_weather()
	else:
		# 關卡不存在，恢復預設天氣
		set_default_weather()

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
				var current_val = current_weather.get(prop)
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
