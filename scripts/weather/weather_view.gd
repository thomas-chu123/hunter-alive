extends Control

const BOLT_TRAVEL := 0.16
const BOLT_DURATION := 0.38
const RAIN_SOUND := preload("res://assets/audio/weather/rain.wav")
const WIND_SOUND := preload("res://assets/audio/weather/wind.wav")
const THUNDER_SOUND := preload("res://assets/audio/weather/thunder.wav")

var sun := false
var storm := 0.0
var wind := 0.0
var rain := 0.0
var snow := 0.0
var bolt := PackedVector2Array()
var bolt_age := BOLT_DURATION
var lightning := 0.0
var elapsed := 0.0
var _rng := RandomNumberGenerator.new()
var _strike_in := 0.0
var _thunder_in := -1.0
var _rain_player: AudioStreamPlayer
var _wind_player: AudioStreamPlayer
var _thunder_player: AudioStreamPlayer

func _ready() -> void:
	_rain_player = _make_player(RAIN_SOUND, true)
	_wind_player = _make_player(WIND_SOUND, true)
	_thunder_player = _make_player(THUNDER_SOUND, false)
	var weather := get_node("/root/WorldWeather")
	weather.weather_changed.connect(_on_weather_changed)
	_on_weather_changed(weather.get_current_weather())

func _draw() -> void:
	if size.x <= 0 or size.y <= 0:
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

func _process(delta: float) -> void:
	elapsed += delta
	if lightning > 0.0:
		bolt_age = minf(bolt_age + delta, BOLT_DURATION)
		if _thunder_in >= 0.0:
			_thunder_in -= delta
			if _thunder_in <= 0.0:
				_thunder_in = -1.0
				_thunder_player.play()
		_strike_in -= delta
		if _strike_in <= 0.0:
			_generate_lightning()
	queue_redraw()

func _generate_lightning() -> void:
	var x := _rng.randf_range(0.24, 0.76)
	bolt.clear()
	bolt.append(Vector2(x, 0.0))
	for i in range(1, 10):
		x = clampf(x + _rng.randf_range(-0.085, 0.085), 0.12, 0.88)
		bolt.append(Vector2(x, i / 10.0))
	bolt_age = 0.0
	_thunder_in = BOLT_TRAVEL + _rng.randf_range(0.4, 1.4)
	_schedule_strike()

func _schedule_strike() -> void:
	_strike_in = _rng.randf_range(8.0, 15.0) / maxf(lightning, 1.0 / 3.0)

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

func _on_weather_changed(weather_data) -> void:
	var previous_lightning := lightning
	sun = weather_data.sun
	storm = weather_data.storm
	wind = weather_data.wind
	rain = weather_data.rain
	snow = weather_data.snow
	lightning = weather_data.lightning
	_update_loop(_rain_player, rain)
	_update_loop(_wind_player, maxf(wind, storm))
	if lightning > 0.0:
		_thunder_player.volume_db = linear_to_db(lightning * 0.36)
		if previous_lightning <= 0.0:
			_schedule_strike()
	elif previous_lightning > 0.0:
		bolt.clear()
		bolt_age = BOLT_DURATION
		_thunder_in = -1.0
		_thunder_player.stop()
	set_process(rain > 0.0 or wind > 0.0 or storm > 0.0 or snow > 0.0 or lightning > 0.0)
	queue_redraw()

func _make_player(sound: AudioStreamWAV, loop: bool) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	if loop:
		var stream := sound.duplicate() as AudioStreamWAV
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
		player.stream = stream
	else:
		player.stream = sound
	add_child(player)
	return player

func _update_loop(player: AudioStreamPlayer, intensity: float) -> void:
	if intensity <= 0.0:
		if player.playing:
			player.stop()
		return
	player.volume_db = linear_to_db(intensity * 0.36)
	if not player.playing:
		player.play()
