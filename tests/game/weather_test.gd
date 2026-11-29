# 天氣系統測試文件
# 用於驗證天氣系統功能

extends Node

func test_weather_initialization() -> void:
	# 測試天氣系統初始化正常
	var weather_system = WorldWeather.new()

	# 確保天氣系統可以正確建立
	assert_true(weather_system != null, "天氣系統應該能正確建立")

	# 檢查初始天氣狀態
	var initial_weather = weather_system.get_current_weather()
	assert_equal(initial_weather.sun, true, "初始天氣應該是晴天")
	assert_equal(initial_weather.rain, 0.0, "初始降雨量應該是0")
	assert_equal(initial_weather.storm, 0.0, "初始暴風雨強度應該是0")
	print("✓ 天氣系統初始化測試通過")

func test_weather_transition() -> void:
	# 測試天氣過渡功能
	var weather_system = WorldWeather.new()

	# 設定新的天氣
	weather_system.set_weather(0.5, 0.3, 0.2, 0.1, 0.05, false)

	# 檢查是否有過渡
	assert_equal(weather_system.target_weather.rain, 0.5, "目標降雨量應該是0.5")
	assert_equal(weather_system.target_weather.storm, 0.3, "目標暴風雨強度應該是0.3")
	print("✓ 天氣過渡測試通過")

func test_load_stage_rules() -> void:
	# 測試關卡規則加載
	var weather_system = WorldWeather.new()
	var stage_rules = weather_system.load_stage_rules()

	# 檢查是否成功載入
	assert_false(stage_rules.is_empty(), "應該能成功載入關卡規則")
	print("✓ 關卡規則載入測試通過")

func test_weather_from_stage() -> void:
	# 測試從關卡加載天氣
	var weather_system = WorldWeather.new()

	# 假設有一個不存在的關卡
	weather_system.set_weather_from_stage("non_existent_level")

	# 应该恢复预设天气
	var current_weather = weather_system.get_current_weather()
	assert_equal(current_weather.sun, true, "應該恢復為預設天氣(晴天)")
	assert_equal(current_weather.rain, 0.0, "應該恢復為預設天氣(降雨量0)")
	print("✓ 關卡天氣加載測試通過")

# 額外的單元測試方法
func run_all_tests() -> void:
	print("開始執行天氣系統測試...")
	test_weather_initialization()
	test_weather_transition()
	test_load_stage_rules()
	test_weather_from_stage()
	print("所有天氣系統測試完成！")