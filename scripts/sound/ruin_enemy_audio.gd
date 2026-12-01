extends RefCounted

const Config := preload("res://scripts/game/config_table.gd")
static var settings := Config.read("audio/sound")
static var mix: Dictionary = settings.monster_voice
static var STEPS := Config.resources(settings.monster_steps)
static var ATTACKS := Config.resources(settings.monster_attacks)
static var AUDIBLE_DISTANCE: float = mix.distance

static var heavy_slam_stream: AudioStream = load(settings.monster_heavy_clip)


static func voice(gain: float) -> AudioStreamPlayer2D:
	var player := AudioStreamPlayer2D.new()
	player.max_distance = AUDIBLE_DISTANCE
	player.attenuation = mix.attenuation
	player.panning_strength = mix.panning
	player.volume_db = gain
	player.max_polyphony = mix.polyphony
	return player


static func play(player: AudioStreamPlayer2D, clip: AudioStream, pitch: float) -> void:
	if DisplayServer.get_name() == "headless" and not OS.has_feature("movie"):
		return
	if player.stream != clip:
		player.stream = clip
	player.pitch_scale = pitch
	player.play()


static func play_attack(player: AudioStreamPlayer2D, key: String, is_heavy: bool = false) -> void:
	if DisplayServer.get_name() == "headless" and not OS.has_feature("movie"):
		return
	var clip: AudioStream = heavy_slam_stream if (is_heavy and heavy_slam_stream != null) else ATTACKS.get(key, ATTACKS["heavy"])
	player.stream = clip
	player.pitch_scale = randf_range(mix.heavy_pitch_min, mix.heavy_pitch_max) if is_heavy else 1.0
	player.volume_db = mix.heavy_gain_db if is_heavy else mix.attack_gain_db
	player.play()
