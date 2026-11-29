extends Node

const View := preload("res://scripts/weather/weather_view.gd")
const Config := preload("res://scripts/game/config_table.gd")
const EFFECTS := ["rain", "storm", "ligthning", "windy", "snow"]
const SOUNDS := ["rain", "wind", "thunder", "wind", "wind"]
const PITCH := [1.0, 0.68, 1.0, 1.2, 1.65]

var rng := RandomNumberGenerator.new()
var scene: Node
var views: Array[Control] = []
var players: Array[AudioStreamPlayer] = []
var levels: Array[float] = []
var indoor := false
var bolt := PackedVector2Array()
var bolt_age := View.BOLT_DURATION
var thunder_in := -1.0
var strike_in := 0.0


func _ready() -> void:
	for i in EFFECTS.size():
		var player := AudioStreamPlayer.new()
		var stream := load("res://assets/audio/weather/%s.wav" % SOUNDS[i]).duplicate() as AudioStreamWAV
		if EFFECTS[i] != "ligthning":
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
		player.stream = stream
		player.pitch_scale = PITCH[i]
		add_child(player)
		players.append(player)
		levels.append(0.0)


func intensity(value: Variant) -> float:
	if value is int or value is float:
		if value == 1 or value == 2 or value == 3:
			return float(value) / 3.0
	return 0.0


func make_view(host: Node) -> void:
	var view := View.new()
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.clip_contents = true
	host.add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	views.append(view)


func bind_scene(current: Node) -> void:
	scene = current
	views.clear()
	levels.fill(0.0)
	bolt.clear()
	bolt_age = View.BOLT_DURATION
	thunder_in = -1.0
	indoor = false
	for player in players:
		player.stop()
	if not scene or not scene.has_meta("weather_environment"):
		return

	indoor = scene.get_meta("weather_environment") == "indoor"
	var scene_id := scene.scene_file_path.get_file().get_basename()
	var rules: Dictionary = Config.read("campaign/stage_rules").stages.get(scene_id, {})
	var enabled: bool = rules.get("weather_enable") == 1
	if enabled:
		for i in EFFECTS.size():
			levels[i] = intensity(rules.get(EFFECTS[i]))
			players[i].volume_db = linear_to_db(maxf(0.0001, levels[i] * (0.10 if indoor else 0.36)))
			if levels[i] > 0 and EFFECTS[i] != "ligthning":
				players[i].play()
		strike_in = strike_interval()

	if enabled and indoor:
		for window in get_tree().get_nodes_in_group("weather_windows"):
			if window is Control and scene.is_ancestor_of(window):
				make_view(window)
	if views.is_empty():
		var layer := CanvasLayer.new()
		layer.layer = 1
		scene.add_child(layer)
		make_view(layer)
	if not enabled:
		views[0].sun = true
		var sunlight := DirectionalLight2D.new()
		sunlight.name = "Sunlight"
		sunlight.rotation_degrees = 55
		sunlight.energy = 0.28
		sunlight.color = Color(1.0, 0.89, 0.68)
		scene.add_child(sunlight)


func strike_interval() -> float:
	return rng.randf_range(8.0, 15.0) / maxf(levels[2], 1.0 / 3.0)


func _process(delta: float) -> void:
	var current := get_tree().current_scene
	if current != scene or (current == null and not views.is_empty()):
		bind_scene(current)
	if views.is_empty():
		return
	bolt_age = minf(bolt_age + delta, View.BOLT_DURATION)
	if levels[2] > 0:
		if thunder_in >= 0:
			thunder_in -= delta
			if thunder_in < 0:
				players[2].play()
		strike_in -= delta
		if strike_in <= 0:
			bolt.clear()
			var x := rng.randf_range(0.24, 0.76)
			bolt.append(Vector2(x, 0.0))
			for i in range(1, 10):
				x = clampf(x + rng.randf_range(-0.085, 0.085), 0.12, 0.88)
				bolt.append(Vector2(x, i / 10.0))
			bolt_age = 0.0
			thunder_in = View.BOLT_TRAVEL + rng.randf_range(0.4, 1.4)
			strike_in = strike_interval()
	for view in views:
		if view.sun:
			continue
		view.rain = levels[0]
		view.storm = levels[1]
		view.wind = levels[3]
		view.snow = levels[4]
		view.bolt = bolt
		view.bolt_age = bolt_age
		view.lightning = levels[2]
		view.elapsed += delta
		view.queue_redraw()
