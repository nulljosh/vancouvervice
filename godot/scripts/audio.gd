extends Node
## Sound: the title theme over loading, opening and title; the rain-and-traffic bed and gulls in the city;
## footsteps paced from the player's speed; UI hover and click. Three buses (Master, Music, SFX) driven by Settings.
## Every sound is synthesized by tools/make_audio.py (original, CC0, see assets/audio/CREDITS.txt).
## QA never plays out loud: a --qa run is muted unless it is recording a movie (--write-movie mixes to the file only).

const DIR := "res://assets/audio/"

var main: Node
var music: AudioStreamPlayer
var bed: AudioStreamPlayer
var gull: AudioStreamPlayer3D
var steps: Array[AudioStream] = []
var gulls: Array[AudioStream] = []
var ui_player: AudioStreamPlayer
var hover: AudioStream
var click: AudioStream
var _stride := 0.0
var _gull_in := 6.0
var _scene := ""

func _ready() -> void:
	for b in ["Music", "SFX"]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus(); var i := AudioServer.bus_count - 1; AudioServer.set_bus_name(i, b); AudioServer.set_bus_send(i, "Master")
	if main.qa != "" and Engine.get_write_movie_path() == "": AudioServer.set_bus_mute(0, true)
	var theme: AudioStreamOggVorbis = load(DIR + "title_theme.ogg"); theme.loop = true
	var rain: AudioStreamOggVorbis = load(DIR + "city_rain.ogg"); rain.loop = true
	music = _player(theme, "Music", -4.0); bed = _player(rain, "SFX", -80.0)
	ui_player = _player(null, "SFX", -6.0); ui_player.max_polyphony = 4
	gull = AudioStreamPlayer3D.new(); gull.bus = "SFX"; gull.unit_size = 25.0; gull.volume_db = -9.0; add_child(gull)
	for k in 4: steps.append(load(DIR + "step_%d.ogg" % k))
	for k in 2: gulls.append(load(DIR + "gull_%d.ogg" % k))
	hover = load(DIR + "ui_hover.ogg"); click = load(DIR + "ui_click.ogg")
	music.play()

func _player(s: AudioStream, bus: String, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new(); p.stream = s; p.bus = bus; p.volume_db = db; add_child(p); return p

## Settings sliders: 0..1, linear, per bus.
func set_volume(bus: String, v: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i >= 0: AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))

func ui(what: String) -> void:
	ui_player.stream = click if what == "click" else hover; ui_player.volume_db = -4.0 if what == "click" else -12.0; ui_player.play()

func _fade(p: AudioStreamPlayer, db: float, t: float) -> void:
	if not p.playing: p.play()
	create_tween().tween_property(p, "volume_db", db, t)

func _process(dt: float) -> void:
	var s: String = main.state
	var scene := "menu" if s in ["boot", "intro", "title"] else ("pause" if s == "pause" else "city")
	if scene != _scene:
		_scene = scene
		match scene:
			"menu": _fade(music, -4.0, 1.0); _fade(bed, -22.0, 1.5)
			"city": _fade(music, -80.0, 1.5); _fade(bed, -6.0, 1.5)
			"pause": _fade(music, -14.0, 0.6); _fade(bed, -20.0, 0.6)
	if scene == "city": _city(dt)

func _city(dt: float) -> void:
	var p: CharacterBody3D = main.player
	if not p: return
	var v := Vector2(p.velocity.x, p.velocity.z).length()
	if v > 0.6 and p.is_on_floor():
		_stride += v * dt
		var every := 0.75 if v < 4.0 else 1.15
		if _stride >= every:
			_stride = 0.0; _step(p.global_position, v)
	else:
		_stride = 0.55
	_gull_in -= dt
	if _gull_in <= 0.0:
		_gull_in = randf_range(25.0, 55.0)  # now and then, not a constant whoop
		var a := randf() * TAU
		gull.global_position = p.global_position + Vector3(cos(a) * 22.0, 14.0, sin(a) * 22.0)
		gull.stream = gulls[randi() % gulls.size()]; gull.pitch_scale = randf_range(0.9, 1.12); gull.play()

func _step(at: Vector3, speed: float) -> void:
	var sp := AudioStreamPlayer.new(); sp.bus = "SFX"; sp.stream = steps[randi() % steps.size()]
	sp.pitch_scale = randf_range(0.9, 1.1); sp.volume_db = -10.0 if speed < 4.0 else -6.0
	add_child(sp); sp.play(); sp.finished.connect(sp.queue_free)
