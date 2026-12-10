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
var score := {}  # original GTA-style score (tools/make_music.py): cruise, mission, chase_1..3 stems, all looping in sync

func _ready() -> void:
	for b in ["Music", "SFX"]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus(); var i := AudioServer.bus_count - 1; AudioServer.set_bus_name(i, b); AudioServer.set_bus_send(i, "Master")
	if main.qa != "" and Engine.get_write_movie_path() == "": AudioServer.set_bus_mute(0, true)
	var theme: AudioStreamOggVorbis = load(DIR + "title_theme.ogg"); theme.loop = true
	var rain: AudioStreamOggVorbis = load(DIR + "city_rain.ogg"); rain.loop = true
	music = _player(theme, "Music", -4.0); bed = _player(rain, "SFX", -80.0)
	for k in ["cruise", "mission", "chase_1", "chase_2", "chase_3"]:
		var st: AudioStreamOggVorbis = load(DIR + "music_%s.ogg" % k); st.loop = true
		score[k] = _player(st, "Music", -80.0); score[k].play()  # the chase stems start together so they stay locked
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
	_score(dt, scene)

## Which cue plays: wanted stars bring in the chase stems one by one (1, 2, 3+ stars); otherwise a mission's tension
## loop, or the cruise loop in a car. On foot with nothing going on, just the city. Pause ducks it, menus mute it.
func _score(dt: float, scene: String) -> void:
	var want := {"cruise": -80.0, "mission": -80.0, "chase_1": -80.0, "chase_2": -80.0, "chase_3": -80.0}
	var a = main.action
	if scene != "menu" and a != null:
		var w: int = a.wanted
		if w > 0:
			want.chase_1 = -2.0
			if w >= 2: want.chase_2 = -5.0
			if w >= 3: want.chase_3 = -5.0
		elif not a.mission.is_empty() and not a.mission.get("passed", false): want.mission = -9.0
		elif a.car != null: want.cruise = -9.0
		if scene == "pause":
			for k in want: want[k] -= 12.0
	for k in score:
		var p: AudioStreamPlayer = score[k]
		p.volume_db = move_toward(p.volume_db, want[k], dt * (40.0 if want[k] > p.volume_db else 18.0))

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
