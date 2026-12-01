extends Control

const BOLT_TRAVEL := 0.16
const BOLT_DURATION := 0.38

var sun := false
var storm := 0.0
var wind := 0.0
var rain := 0.0
var snow := 0.0
var bolt := PackedVector2Array()
var bolt_age := BOLT_DURATION
var lightning := 0.0
var elapsed := 0.0

func _ready() -> void:
	var weather := get_node("/root/WorldWeather")
	weather.weather_changed.connect(_on_weather_changed)
	_on_weather_changed(weather.get_current_weather())

func _draw() -> void:
	if size.x <= 0 or size.y <= 0:
		return
	if sun:
		var center := size * Vector2(0.86, 0.16)
		for ring in range(6, 0, -1):
			draw_circle(center, 10.0 + ring * 6.0, Color(1.0, 0.79, 0.42, 0.045), true, -1.0, true)
		draw_circle(center, 13.0, Color(1.0, 0.90, 0.66, 0.86), true, -1.0, true)
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.09, 0.14, 0.20, rain * 0.18 + storm * 0.16))
	var drift := wind * 170.0 + storm * 240.0
	for i in int(32 * storm):
		var gust := Vector2(
			fposmod(i * 227.71 + elapsed * (220.0 + drift), size.x),
			fposmod(i * 71.43 + elapsed * 36.0, size.y))
		draw_line(gust, gust + Vector2(48, 8), Color(0.72, 0.77, 0.82, 0.28), 2.0)
	for kind in 3:
		var intensity: float = [wind, rain, snow][kind]
		var count := int(minf(650, size.x * size.y / 1600) * intensity)
		for i in count:
			var speed: float = [32, 475, 58][kind]
			var x := fposmod(i * 173.37 + elapsed * drift + sin(i + elapsed) * (9 if kind == 2 else 0), size.x)
			var y := fposmod(i * 117.91 + elapsed * speed * (0.8 + fmod(i * 0.13, 0.4)), size.y)
			var point := Vector2(x, y)
			if kind == 2:
				draw_circle(point, 1.4, Color(0.92, 0.96, 1, 0.84))
			elif kind == 1:
				draw_line(point, point + Vector2(drift / 34.0, 12), Color(0.68, 0.83, 1, 0.60))
			else:
				draw_line(point, point + Vector2(10, 2), Color(0.87, 0.92, 1, 0.15))
	if bolt_age < BOLT_DURATION:
		_draw_lightning()

func _process(delta):
	elapsed += delta
	bolt_age += delta
	if bolt_age >= BOLT_DURATION:
		bolt_age = 0.0
		_generate_lightning()

func _generate_lightning() -> void:
	# 生成閃電
	bolt = PackedVector2Array()
	for i in 10:
		var point := Vector2(randf(), randf())
		bolt.append(point)

func _draw_lightning() -> void:
	var fade := 1.0 - clampf((bolt_age - BOLT_TRAVEL) / (BOLT_DURATION - BOLT_TRAVEL), 0.0, 1.0)
	if bolt_age >= BOLT_TRAVEL:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.89, 0.94, 1, lerpf(0.20, 0.44, lightning) * fade))
	var reached := clampf(bolt_age / BOLT_TRAVEL, 0.0, 1.0) * (bolt.size() - 1)
	for i in range(ceili(reached)):
		var start := bolt[i] * size
		var tip := bolt[i].lerp(bolt[i + 1], minf(reached - i, 1.0)) * size
		var width := lerpf(1.5, 3.5, lightning)
		draw_line(start, tip, Color(0.56, 0.73, 1.0, 0.65 * fade), width * 3.0, true)
		draw_line(start, tip, Color(0.94, 0.97, 1.0, fade), width, true)

func _on_weather_changed(weather_data):
	# 接收天氣變更事件
	sun = weather_data.sun
	storm = weather_data.storm
	wind = weather_data.wind
	rain = weather_data.rain
	snow = weather_data.snow
	lightning = weather_data.lightning
	queue_redraw()
