extends Node

const View := preload("res://scripts/weather/weather_view.gd")
enum State { CLEAR, BREEZE, GALE, DRIZZLE, DOWNPOUR, FLURRY, HEAVY_SNOW }
# Each row lists the next possible states. Heavy precipitation always eases first.
const NEXT := [[1], [0,2,3,5], [1,3,5], [1,4], [3], [1,6], [5]]
# Wind, rain and snow intensity by state.
const LEVEL := [Vector3.ZERO, Vector3(.24,0,0), Vector3(1,0,0), Vector3(.18,.32,0),
	Vector3(.75,1,0), Vector3(.15,0,.3), Vector3(.66,0,1)]
const SEASON_DAYS := 7
const MINUTES_PER_SECOND := 2.0
var minutes := 480.0
var next_change := 510.0
var state := State.CLEAR
var rng := RandomNumberGenerator.new()
var levels := Vector3.ZERO
var scene: Node
var views: Array[Control] = []
var players: Array[AudioStreamPlayer] = []
var indoor := false
var flash := 0.0
var thunder_in := -1.0
var strike_in := 10.0

func _ready() -> void:
	rng.randomize()
	for sound in ["wind", "rain", "thunder"]:
		var player := AudioStreamPlayer.new()
		var stream := load("res://assets/audio/weather/%s.wav" % sound) as AudioStreamWAV
		if sound != "thunder":
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
		player.stream = stream
		player.volume_db = -80
		add_child(player)
		players.append(player)

func choose_next(current: int, season: int) -> int:
	var choices: Array = NEXT[current].duplicate()
	if season != 3 and current != State.HEAVY_SNOW:
		choices.erase(State.FLURRY)
	if season == 3 and State.FLURRY in choices:
		choices.append_array([State.FLURRY, State.FLURRY])
	if season == 0 and State.DRIZZLE in choices:
		choices.append(State.DRIZZLE)
	return choices[rng.randi_range(0, choices.size()-1)]

func advance_clock(delta: float) -> void:
	minutes += delta * MINUTES_PER_SECOND
	while minutes >= next_change:
		var season := floori(next_change / (1440 * SEASON_DAYS)) % 4
		state = choose_next(state, season)
		next_change += rng.randi_range(25, 90)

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
	for player in players:
		player.stop()
	if not scene or not scene.has_meta("weather_environment"):
		return
	indoor = scene.get_meta("weather_environment") == "indoor"
	if indoor:
		for window in get_tree().get_nodes_in_group("weather_windows"):
			if window is Control and scene.is_ancestor_of(window):
				make_view(window)
	else:
		var layer := CanvasLayer.new()
		layer.layer = 1
		scene.add_child(layer)
		make_view(layer)

func _process(delta: float) -> void:
	var current := get_tree().current_scene
	if current != scene or (current == null and not views.is_empty()):
		bind_scene(current)
	if not current or not current.has_meta("weather_environment"):
		return
	advance_clock(delta)
	levels = levels.move_toward(LEVEL[state], delta * .3)
	flash = move_toward(flash, 0, delta * 1.6)
	if state == State.DOWNPOUR:
		strike_in -= delta
		if strike_in <= 0:
			flash = .44
			thunder_in = rng.randf_range(.4, 1.8)
			strike_in = rng.randf_range(8, 23)
	if thunder_in >= 0:
		thunder_in -= delta
		if thunder_in < 0:
			players[2].volume_db = -15 if indoor else -4
			players[2].play()
	for i in 2:
		var gain := levels[i] * (.15 if indoor else .65)
		players[i].volume_db = linear_to_db(maxf(.0001, gain))
		if gain > .001 and not players[i].playing:
			players[i].play()
		elif gain <= .001 and players[i].playing:
			players[i].stop()
	for view in views:
		view.wind = levels.x
		view.rain = levels.y
		view.snow = levels.z
		view.flash = flash
		view.elapsed += delta
		view.queue_redraw()
