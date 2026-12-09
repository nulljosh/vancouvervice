extends Node3D
## Vancouver Vice, native. Builds the real downtown map, plays the opening over it, then the title screen.
## In game: Tab switches between Joshua and Dad, Esc pauses. Saves and settings live in user://.
## QA: Godot --path godot -- --qa /tmp/shot   (walks through intro, title, play and pause, writes _1.._6.png, quits)

const HEROES := {
	"Joshua": {"scene": "res://assets/joshua.glb", "at": Vector2(8, 16),
		"anims": {"idle": "Idle", "walk": "Casual_Walk", "run": "Run_02", "jump": "Regular_Jump", "shoot": "Walk_Forward_While_Shooting_inplace"}},
	"Brian": {"scene": "res://assets/dad.glb", "at": Vector2(-2668, 1636),
		"anims": {"idle": "Idle", "walk": "Casual_Walk", "run": "Run_02", "jump": "Regular_Jump", "shoot": "Walk_Forward_While_Shooting_inplace", "anims_from": "res://assets/joshua.glb"}},
	# Joshua's brother: Yaletown, grey hoodie, blue snapback (player._hat). Same rig, so Joshua's clips again.
	"Ben": {"scene": "res://assets/ben.glb", "at": Vector2(-203, 978),
		"anims": {"idle": "Idle", "walk": "Casual_Walk", "run": "Run_02", "jump": "Regular_Jump", "shoot": "Walk_Forward_While_Shooting_inplace", "anims_from": "res://assets/joshua.glb", "hat": "#4b6e8e", "hat_back": true}},
}
# QA only (`--demo --as Ben`): Ben has no missions yet, so the demo drives him around on the step runner.
const BEN_ROAM := {"hero": "Ben", "title": "DAY OFF", "sub": "No jobs today. Just English Bay.",
	"places": {"start": "home", "bay": [-1677, -389, "curb"], "beach": [-1677, -389, "curb"]},
	"car": ["start", "bay"], "reward": 0, "passed": "A whole day and nobody asked about a hard drive.",
	"steps": [{"type": "steal", "text": "Steal a car (E)"},
		{"type": "drive_to", "at": "bay", "r": 16.0, "text": "Drive to English Bay"},
		{"type": "walk_to", "at": "beach", "r": 3.0, "text": "Walk to the beach"}]}
var SAVE := "user://save.json"  # QA runs use their own file so they never touch a real save
const CFG := "user://settings.json"

var city: Node3D
var player: CharacterBody3D
var ui: CanvasLayer
var audio: Node
var action: Node3D
var sun: DirectionalLight3D
var env: Environment
var drone: Camera3D
var state := "boot"
var who := "Joshua"
var spots := {}
var settings := {"sens": 1.0, "view": 1800.0, "shadows": true, "fullscreen": false, "master": 0.8, "music": 0.7, "sfx": 0.8, "inv": false, "fov": 70.0, "cam": 4.2, "minimap": true}
var map: Control   # radar + big map (minimap.gd)
var cash := 0      # dollars: mission rewards, saved with the game
var health := 100.0
var played := 0.0
var drone_t := 0.0
var qa := ""
var qa_t := 0.0
var demo := false   # --demo: the QA run plays Dad's mission start to finish (for the video)
var demo_t := -1.0

func _ready() -> void:
	DisplayServer.window_set_title("Vancouver Vice")
	for a in [["forward", KEY_W], ["back", KEY_S], ["left", KEY_A], ["right", KEY_D], ["run", KEY_SHIFT], ["jump", KEY_SPACE], ["swap", KEY_TAB], ["map", KEY_M], ["look_back", KEY_C]]:
		InputMap.add_action(a[0]); var ev := InputEventKey.new(); ev.physical_keycode = a[1]; InputMap.action_add_event(a[0], ev)
	var args := OS.get_cmdline_user_args(); var i := args.find("--qa")
	if i >= 0 and i + 1 < args.size(): qa = args[i + 1]; SAVE = "user://qa_save.json"; DirAccess.remove_absolute(SAVE)
	demo = "--demo" in args
	var f := FileAccess.get_file_as_string(CFG)
	if f != "": settings.merge(JSON.parse_string(f), true)
	_sky()
	ui = preload("res://scripts/ui.gd").new(); ui.main = self; add_child(ui)
	audio = preload("res://scripts/audio.gd").new(); audio.main = self; add_child(audio)
	for k in ["master", "music", "sfx"]: audio.set_volume(k.capitalize() if k != "sfx" else "SFX", settings[k])
	ui.loading()
	await get_tree().process_frame; await get_tree().process_frame
	if qa != "" and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(qa + "_0.png")
	var path := "res://data/downtown.json"
	if not FileAccess.file_exists(path): path = ProjectSettings.globalize_path("res://").path_join("../site/data/downtown.json")
	var t0 := Time.get_ticks_msec()
	city = preload("res://scripts/city.gd").new(); add_child(city)
	var map_data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	city.build(map_data)
	print("city built in ", Time.get_ticks_msec() - t0, " ms")
	var props := preload("res://scripts/props.gd").new(); add_child(props); props.build(city); props.pois = map_data.get("pois", []); props.towers = city.named
	action = preload("res://scripts/action.gd").new(); action.main = self; action.city = city; add_child(action)
	map = preload("res://scripts/minimap.gd").new(); ui.add_child(map); ui.move_child(map, 0); map.build(map_data, self)
	for h in HEROES: spots[h] = city.open_spot(HEROES[h].at)
	drone = Camera3D.new(); drone.far = 4000; drone.fov = 55; add_child(drone); drone.current = true
	for k in settings: set_setting(k, settings[k], false)
	_dusk(true); state = "intro"
	await get_tree().process_frame; await get_tree().process_frame  # let the long post-load frame pass, or the opening's tweens jump to the end
	if state == "intro": ui.intro()

func _sky() -> void:
	env = Environment.new(); var sky := Sky.new(); var mat := ShaderMaterial.new(); mat.shader = preload("res://scripts/sky.gdshader")
	sky.sky_material = mat; sky.radiance_size = Sky.RADIANCE_SIZE_256; env.background_mode = Environment.BG_SKY; env.sky = sky
	# The Mobile renderer only keeps light up to 2.0, so white has to sit at or under 2 or the image goes flat.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.tonemap_mode = Environment.TONE_MAPPER_ACES; env.tonemap_white = 2.0; env.tonemap_exposure = 0.78
	env.adjustment_enabled = true; env.adjustment_contrast = 1.12; env.adjustment_saturation = 1.12
	env.glow_enabled = true; env.glow_hdr_threshold = 0.9; env.glow_intensity = 0.35; env.glow_bloom = 0.0; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	# Neutral fill so shaded streets read as daylight, not blue murk; the sky still tints it a little.
	env.ambient_light_color = Color("#c9ccd0"); env.ambient_light_sky_contribution = 0.45; env.ambient_light_energy = 1.1
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.fog_enabled = true; env.fog_light_color = Color("#c4d4e4"); env.fog_density = 0.0008; env.fog_sky_affect = 0.2
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	sun = DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-40, -35, 0); sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.light_energy = 2.0; sun.shadow_bias = 0.08; sun.shadow_normal_bias = 2.5; add_child(sun)  # bias: bright facades showed shadow acne

## The opening and title sit in a pink Vancouver dusk; the game itself is a clear day.
func _dusk(on: bool) -> void:
	var m: ShaderMaterial = env.sky.sky_material
	var hz := Color("#f2b8c6") if on else Color("#c4d4e4")
	m.set_shader_parameter("top_color", Color("#5a6fa8") if on else Color("#2f62a3")); m.set_shader_parameter("horizon_color", hz)
	m.set_shader_parameter("cloud_light", Color("#ffd9c9") if on else Color("#fdfcf8")); m.set_shader_parameter("cloud_shade", Color("#7d6f93") if on else Color("#9aa6b8"))
	env.fog_light_color = hz; env.fog_density = (0.45 if on else 1.4) / settings.view
	sun.light_color = Color("#ffd2b8") if on else Color("#fff2e2"); sun.light_energy = 1.5 if on else 2.0; sun.rotation_degrees = Vector3(-18 if on else -40, -35, 0)

# --- flow ------------------------------------------------------------------

func show_title() -> void:
	_dusk(true)
	state = "title"; ui.hud.visible = false; drone.current = true; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if player: player.visible = false; _freeze(true)
	ui.title(_save_summary())

func new_game() -> void:
	spots.clear(); for h in HEROES: spots[h] = preload("res://scripts/player.gd").curb(city, city.open_spot(HEROES[h].at))
	who = "Joshua"; played = 0.0; cash = 0; health = 100.0; action.done = []; _start()

func continue_game() -> void:
	var s = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if typeof(s) != TYPE_DICTIONARY: new_game(); return
	who = s.get("who", "Joshua"); played = s.get("played", 0.0); cash = int(s.get("cash", 0)); action.done = s.get("done", ["dads_drive"] if cash >= 500 else [])  # saves before 2.5.0 have no "done"
	for h in s.get("spots", {}): spots[h] = Vector2(s.spots[h][0], s.spots[h][1])
	_start()

func _start() -> void:
	_dusk(false)
	if not player:
		player = preload("res://scripts/player.gd").new(); add_child(player)
	player.visible = true
	for k in ["sens", "inv", "fov", "cam"]: set_setting(k, settings[k], false)
	action.reset()
	_become(who, false)
	ui.clear(); ui.hud.visible = true; state = "play"; _freeze(false)
	_grab()

func pause_game() -> void:
	ui.street_hud(action.wanted, action.objective(), "", "")  # no mission banner over the pause menu
	state = "pause"; _freeze(true); Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; ui.pause()

## The big map: M in the street, or Map in the pause menu. Time stops while you read it.
func open_map() -> void:
	ui.clear(); state = "map"; _freeze(true); Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; map.show_full(true)
	for l in [ui.hud, ui.stars, ui.goal, ui.big, ui.keys, ui.cross, ui.money, ui.hp_bg]: l.visible = false

func close_map() -> void:
	map.show_full(false); ui.hud.visible = true; resume()

func resume() -> void:
	ui.clear(); state = "play"; _freeze(false); _grab()

func to_title() -> void:
	save_game(); show_title()

func quit_game() -> void:
	if player and state != "title": save_game()
	get_tree().quit()

func _freeze(on: bool) -> void:
	if not player: return
	player.set_physics_process(not on and not (action and action.car)); player.set_process_unhandled_input(not on)
	if player.anim: player.anim.speed_scale = 0.0 if on else 1.0

## Tab order: Joshua, Dad, Ben, back to Joshua.
func next_hero() -> String:
	var ks: Array = HEROES.keys()
	return ks[(ks.find(who) + 1) % ks.size()]

func _become(name: String, keep := true) -> void:
	if action and action.car: action.use()  # hop out before swapping
	if keep and player: spots[who] = Vector2(player.global_position.x, player.global_position.z)
	who = name
	var h: Dictionary = HEROES[name]
	player.wear(load(h.scene), h.anims)
	var p: Vector2 = spots[name]
	player.global_position = Vector3(p.x, 0.2, p.y); player.velocity = Vector3.ZERO; player.face_open(city)
	player.cam_pivot.global_position = player.global_position + Vector3(0, 1.6, 0)
	player.arm.get_child(0).current = true
	action.hero_changed(name)

# --- saves and settings --------------------------------------------------------

func save_game() -> void:
	if not player: return
	spots[who] = Vector2(player.global_position.x, player.global_position.z)
	var out := {"who": who, "played": played, "time": Time.get_unix_time_from_system(), "street": city.street(spots[who]), "spots": {}, "cash": cash, "done": action.done}
	for h in spots: out.spots[h] = [spots[h].x, spots[h].y]
	var f := FileAccess.open(SAVE, FileAccess.WRITE); f.store_string(JSON.stringify(out))

func _save_summary() -> String:
	var s = JSON.parse_string(FileAccess.get_file_as_string(SAVE)) if FileAccess.file_exists(SAVE) else null
	if typeof(s) != TYPE_DICTIONARY: return ""
	var name: String = "Dad" if s.get("who") == "Brian" else s.get("who", "Joshua")
	var mins := int(s.get("played", 0.0) / 60.0)
	return "%s on %s, %d min played" % [name, s.get("street", "the street") if s.get("street", "") != "" else "the street", mins]

func set_setting(k: String, v, store := true) -> void:
	settings[k] = v
	match k:
		"sens": if player: player.sens = v
		"inv": if player: player.inv = v
		"fov": if player: player.base_fov = v
		"cam": if player: player.arm_len = v
		"view": city.set_view(v); drone.far = v + 600.0; env.fog_density = 1.4 / v
		"shadows": sun.shadow_enabled = v
		"fullscreen": DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if v else DisplayServer.WINDOW_MODE_WINDOWED)
		"master": audio.set_volume("Master", v)
		"music": audio.set_volume("Music", v)
		"sfx": audio.set_volume("SFX", v)
	if store: FileAccess.open(CFG, FileAccess.WRITE).store_string(JSON.stringify(settings))

# --- per frame -------------------------------------------------------------------

func _unhandled_input(e: InputEvent) -> void:
	if state == "map" and (e.is_action_pressed("ui_cancel") or e.is_action_pressed("map")): close_map(); get_viewport().set_input_as_handled(); return
	if state != "play": return
	if e.is_action_pressed("map"): open_map(); get_viewport().set_input_as_handled(); return
	if e.is_action_pressed("ui_cancel"): pause_game(); get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton and e.pressed: _grab()
	elif e.is_action_pressed("swap"): _become(next_hero())

var last_street := ""

func _process(dt: float) -> void:
	if state in ["intro", "title"] and drone: _fly(dt)
	if state == "play":
		played += dt
		var st: String = city.street(action.here())   # the car's street while driving
		if st != "": last_street = st
		ui.hud.text = "%s  ·  %s" % [("Dad" if who == "Brian" else who).to_upper(), last_street]
		ui.money.text = ui.dollars(cash); ui.set_health(health / 100.0)
		ui.street_hud(action.wanted, action.objective(), action.banner if action.banner_t > 0.0 else "", "W A S D move   Shift run   Right-click aim   Click / F shoot   E car   C look back   M map   Tab switch   Esc pause")
		ui.cross.visible = player.aiming and not action.car
		if int(played) % 60 == 0 and int(played - dt) % 60 != 0: save_game()
	if qa != "": (_demo(dt) if demo else _qa(dt))

## QA: distance from the nearest drivable centreline.
func _off_road(p: Vector2) -> float:
	var bd := INF
	for list in city._drive.values():
		for sg in list: bd = minf(bd, p.distance_to(Geometry2D.get_closest_point_to_segment(p, sg[0], sg[1])))
	return bd

## QA: the hero stands on the ground with arms down (no T-pose, no sinking). Heights are above his feet.
func _qa_body(check: Callable) -> void:
	var b: Dictionary = player.body
	if b.is_empty(): check.call(false, "%s has a posed skeleton" % who); return
	check.call(absf(b.sole) < 0.08, "%s's soles on the ground (%.2f m)" % [who, b.sole])
	check.call(b.hands < b.hip + 0.1, "%s's arms hang down, no T-pose (hands %.2f m, hips %.2f m)" % [who, b.hands, b.hip])

## The opening and the title screen float over downtown: one slow glide in, then a wide, slow circle.
func _fly(dt: float) -> void:
	drone_t += dt
	var c := Vector3(-250, 0, 250)
	if state == "intro":
		var k := clampf(drone_t / 11.0, 0.0, 1.0); k = k * k * (3.0 - 2.0 * k)
		drone.global_position = Vector3(900, 260, 1100).lerp(Vector3(-150, 110, 520), k)
		drone.look_at(c.lerp(Vector3(-200, 20, 0), k))
	else:
		var a := drone_t * 0.035
		drone.global_position = c + Vector3(cos(a) * 560, 190, sin(a) * 560)
		drone.look_at(c + Vector3(0, 40, 0))

func _qa(dt: float) -> void:
	qa_t += minf(dt, 0.1)  # the first frame after loading can be seconds long
	var headless := DisplayServer.get_name() == "headless"
	var at := func(s: float) -> bool: return qa_t >= s and qa_t - minf(dt, 0.1) < s
	var shot := func(n: String):
		if not headless: get_viewport().get_texture().get_image().save_png(qa + n)
		print("qa ", n, " ", state, " fps ", Engine.get_frames_per_second(), " mem ", int(OS.get_static_memory_usage() / 1048576.0), " MB")
	var check := func(ok: bool, what: String):
		print("PASS " if ok else "FAIL ", what)
		if not ok: set_meta("failed", true)
	if at.call(2.0): shot.call("_1.png"); check.call(state == "intro", "opening plays after the city loads")
	if at.call(6.0): shot.call("_2.png"); show_title(); check.call(state == "title" and ui.mode == "title", "title screen shows")
	if at.call(8.0):
		shot.call("_3.png"); new_game(); player.qa_forward = true; set_meta("p0", player.global_position)
		check.call(state == "play" and who == "Joshua", "new game starts as Joshua")
		for h in spots: check.call(_off_road(spots[h]) > 3.0, "%s spawns off the road centre (%.1f m)" % [h, _off_road(spots[h])])
		var sr: Dictionary = action.mission
		check.call(sr.get("id", "") == "seed_round" and action.objective() == "Steal a car (E)", "new game starts Seed Round for Joshua")
		var sc: Vector2 = sr.at.clock; var ho: Vector2 = sr.at.hotel; var lo: Vector2 = sr.at.loft
		check.call(sc.distance_to(Vector2(715, -129)) < 40.0 and ho.distance_to(Vector2(116, -546)) < 40.0 and lo.distance_to(sc) < 30.0, "Seed Round places: Steam Clock %s, Fairmont %s, loft %.0f m from the clock" % [sc.round(), ho.round(), lo.distance_to(sc)])
		var leg: PackedVector2Array = map.astar.get_point_path(map.nearest(sr.at.start), map.nearest(sc))
		check.call(leg.size() > 3, "GPS has a road route from the Apple Store to the Steam Clock (%d points)" % leg.size())
	if qa_t > 8.6 and qa_t < 10.9 and state == "play":  # steady walking frames, traffic and peds on, for the BENCH
		var now := Time.get_ticks_usec(); var ft: Array = get_meta("ft", [])
		if has_meta("ft_at"): ft.append((now - get_meta("ft_at")) / 1000.0)  # wall clock between frames: what a player feels
		set_meta("ft_at", now); set_meta("ft", ft)
	if at.call(9.5): _qa_body(check)
	if at.call(10.0): player.qa_jump = true; set_meta("y0", player.global_position.y)
	if at.call(10.3): check.call(player.global_position.y - get_meta("y0") > 0.4, "Space jumps (%.2f m up)" % (player.global_position.y - get_meta("y0")))
	if at.call(11.0):
		shot.call("_4.png"); player.qa_forward = false
		var moved: float = player.global_position.distance_to(get_meta("p0"))
		check.call(moved > 3.0, "Joshua walks (%.1f m in 3 s)" % moved)
		check.call(city.street(Vector2(player.global_position.x, player.global_position.z)) != "", "HUD names the street")
		check.call(next_hero() == "Brian", "Tab goes Joshua to Dad")
		_become("Ben"); Input.action_press("look_back"); set_meta("arm", player.arm_len); player.arm_len = 1.5; player.pitch = -0.05  # close-up of his face
		var hat: Node = player.model.find_child("Hat", true, false) if player.model else null
		check.call(who == "Ben" and player.model != null and hat != null, "Ben plays, in his blue snapback")
		check.call(next_hero() == "Joshua", "Tab goes from Ben back to Joshua")
	if at.call(11.6):
		shot.call("_8.png"); Input.action_release("look_back"); player.arm_len = get_meta("arm")
		_become("Brian"); check.call(who == "Brian" and player.model != null, "Tab switches to Dad")
		check.call(action.mission.get("id", "") == "dads_drive", "switching to Dad drops Seed Round and starts Dad's Hard Drive")
	if at.call(12.0):
		_qa_body(check)
		# walk Dad straight at the nearest wall: he should stop at it, not pass through
		var c: Vector2 = city.open_spot(Vector2(8, 16)); var to := Vector2.ZERO
		for i in 32:
			var d := Vector2.from_angle(i * TAU / 32.0)
			for r in range(1, 24):
				if not city.blocked(c + d * r * 0.5): continue
				if to == Vector2.ZERO or r * 0.5 < to.length(): to = d * r * 0.5
				break
		if to.length() > 2.0: c += to - to.normalized() * 2.0; to = to.normalized() * 2.0  # 2 m out: a 1 s walk would carry him 0.4 m inside
		player.global_position = Vector3(c.x, 0.2, c.y); player.velocity = Vector3.ZERO; set_meta("wall", to)
		if to != Vector2.ZERO: player.yaw = atan2(-to.x, -to.y)
		player.qa_forward = true
	if at.call(13.0):
		var wp := Vector2(player.global_position.x, player.global_position.z); var cp: Vector3 = player.cam.global_position
		if get_meta("wall") != Vector2.ZERO: check.call(not city.blocked(wp), "Dad stops at a building wall (%.1f m away at start)" % get_meta("wall").length())
		check.call(not city.blocked(Vector2(cp.x, cp.z)), "camera stays outside buildings")
		player.qa_forward = false; shot.call("_5.png"); pause_game(); set_meta("p1", player.global_position); cash = 1234; action.done = ["seed_round"]
		save_game(); check.call(FileAccess.file_exists(SAVE) and _save_summary().begins_with("Dad"), "save writes Dad's position")
	if at.call(14.0):
		check.call(player.global_position == get_meta("p1") and ui.mode == "pause", "pause freezes the player")
		shot.call("_6.png"); resume(); to_title(); continue_game()
		check.call(who == "Brian" and state == "play", "continue restores the save")
		check.call(cash == 1234 and ui.dollars(cash) == "$1,234", "cash survives save and Continue ($1,234)")
		check.call(action.done == ["seed_round"] and action.next_for("Joshua") == "", "passed missions survive Continue and don't start again")
		map._process(0.0); check.call(map.size_px.x > 1000 and map.visible, "radar shows the city map (%dx%d px)" % [map.size_px.x, map.size_px.y])
		open_map(); check.call(state == "map" and map.full, "M opens the big map")
		set_setting("fov", 80.0, false); check.call(player.base_fov == 80.0, "field of view setting applies")
		set_setting("fov", settings.fov, false)
	if at.call(15.0):
		shot.call("_7.png"); close_map(); check.call(state == "play" and not map.full, "the map closes back to the street")
		cash = 500; action.hurt(40.0); check.call(health == 60.0, "damage lowers health (60)")
		action.hurt(100.0); var at_v := Vector2(player.global_position.x, player.global_position.z)
		check.call(health == 100.0 and cash == 400 and at_v.distance_to(action.VGH) < 150.0, "WASHED OUT: back at VGH, healed, -$100 (%.0f m)" % at_v.distance_to(action.VGH))
		map.waypoint = at_v + Vector2(400, -300); map.update_route()
		var r: PackedVector2Array = map.route
		check.call(r.size() > 3 and r[0].distance_to(at_v) < 60.0 and r[r.size() - 1].distance_to(map.waypoint) < 80.0, "GPS routes along roads to a waypoint (%d points)" % r.size())
		map.waypoint = Vector2.INF
		action.wanted = 2; action.cops.append(action._cruiser(at_v + Vector2(5, 0)))
		for i in 4: action._police(1.0)
		var bv := Vector2(player.global_position.x, player.global_position.z)
		check.call(action.wanted == 0 and cash == 200 and bv.distance_to(action.VPD) < 150.0, "BOOKED next to a stopped cruiser: VPD on Cambie, -$200 (%.0f m)" % bv.distance_to(action.VPD))
		_qa_runner(check)
		_qa_traffic(check)
		var ft: Array = get_meta("ft", [0.0]); var mean := 0.0; var peak := 0.0
		for f in ft: mean += f / ft.size(); peak = maxf(peak, f)
		print("BENCH play frames %.1f ms mean, %.1f ms worst over %d frames (wall clock, headless: scripts and physics)" % [mean, peak, ft.size()])
		if DisplayServer.get_name() == "headless": check.call(mean < 16.0, "play frames average under 16 ms (%.1f ms)" % mean)  # rendered runs sit at the 60 Hz vsync
		var tris := 0; var meshes := 0
		for c in city.get_children():
			if c is MeshInstance3D and c.mesh is ArrayMesh: meshes += 1; tris += c.mesh.surface_get_array_len(0) / 3
		var t0 := Time.get_ticks_usec(); var here_v: Vector2 = action.here()
		for i in 20: action.street_dir(here_v + Vector2(i * 37.0, -i * 23.0)); city.open_spot(here_v + Vector2(-i * 41.0, i * 19.0)); city.road_points_near(here_v, 120.0)
		var us := (Time.get_ticks_usec() - t0) / 20.0
		print("BENCH spawn lookups %.2f ms per street_dir + open_spot + road_points_near" % (us / 1000.0))
		check.call(us < 2000.0, "spawn lookups stay under 2 ms (%.2f ms)" % (us / 1000.0))
		print("BENCH meshes ", meshes, " triangles ", tris, " mem ", int(OS.get_static_memory_usage() / 1048576.0), " MB")
		print("QA ", "FAILED" if has_meta("failed") else "ALL PASS")
		get_tree().quit(1 if has_meta("failed") else 0)

## The mission runner's newer steps on a throwaway mission: hold, stars, lose_stars, and a timer that runs out.
func _qa_runner(check: Callable) -> void:
	var A: Node3D = action; var me: Vector2 = A.here()
	A.run_mission({"title": "QA", "places": {"spot": "here", "far": [me.x + 900.0, me.y]}, "steps": [
		{"type": "hold", "at": "spot", "r": 30.0, "s": 1.0, "text": "Hold the spot"},
		{"type": "stars", "n": 2}, {"type": "lose_stars"},
		{"type": "walk_to", "at": "far", "r": 5.0, "time": 0.5, "text": "Run"}]})
	A._mission(0.6); check.call(A.mission.step == 0 and A.objective() == "Hold the spot  1s", "hold counts down in the objective (%s)" % A.objective())
	A._mission(0.6); check.call(A.mission.step == 1, "hold: 1 s inside the marker finishes the step")
	A._mission(0.1); check.call(A.wanted >= 2 and A.mission.step == 2, "stars step raises the wanted level (%d)" % A.wanted)
	A._mission(0.1); check.call(A.mission.step == 2, "lose_stars waits while you're wanted")
	A.wanted = 0; A._mission(0.1); check.call(A.mission.step == 3 and A.objective() == "Run   0:01", "lose_stars passes at zero stars, timer shows (%s)" % A.objective())
	A._mission(0.3); A._mission(0.3); check.call(A.mission.fails == 1 and A.mission.step == 0 and A.banner.begins_with("MISSION FAILED"), "timer runs out: MISSION FAILED, back to step one")
	A.end_mission(); check.call(A.mission.is_empty(), "end_mission clears it")

## Traffic, simulated 10 s in fixed steps: cars spawn, drive, stay out of buildings and off each other; E pulls a driver out.
func _qa_traffic(check: Callable) -> void:
	var A: Node3D = action; var T: Node3D = A.traffic; T.clear()
	for k in ["taxi", "van"]:  # the Meshy bodies load and fit the street: right length, wheels on the ground
		var body: Node3D = A.car_body(k); var fit: Array = A._fits.get(k, [0.0, Vector3.ZERO]); var want: float = A.BODIES[k][1]
		check.call(body.scene_file_path.ends_with(k + ".glb") and float(fit[0]) > 0.0 and absf(float(fit[0]) * 1.9 - want) < 0.6, "%s body loads at %.1f m" % [k, float(fit[0]) * 1.9])
		body.free()
	T.populate(A.here(), 10)
	var n: int = T.cars.size()
	for i in 200:
		for c in T.cars: T._step(c, 0.05)
	var moved := 0; var inside := 0; var close := 0
	for c in T.cars:
		var p := Vector2(c.node.global_position.x, c.node.global_position.z)
		if c.moved > 20.0: moved += 1
		if city.blocked(p): inside += 1
		for o in T.cars:
			if o != c and Vector2(o.node.global_position.x, o.node.global_position.z).distance_to(p) < 2.2: close += 1
	check.call(n >= 8, "traffic spawns on the streets (%d cars)" % n)
	check.call(moved >= ceili(n * 0.75), "traffic drives: %d of %d cars went 20 m+ in 10 s" % [moved, n])
	check.call(inside == 0, "no traffic car inside a building (%d)" % inside)
	check.call(close == 0, "no two traffic cars on top of each other (%d)" % (close / 2))
	if n > 0:
		var c: Dictionary = T.cars[0]; var peds_before: int = A.peds.size()
		player.global_position = c.node.global_position + Vector3(1.5, 0.2, 0.0); A.use()
		check.call(A.car == c.node and not c in T.cars and A.peds.size() == peds_before + 1, "E pulls the driver out of a traffic car and he runs")
		if A.car: A.use()
	T.clear()

## Capture the mouse for play, but never during a QA run: QA must not take Joshua's cursor or focus.
func _grab() -> void:
	if qa == "": Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

## --demo: Dad's whole first mission, played by script for the QA video. Runs, shoots, jacks the car, drives to
## Granville Pawn, takes out the two thieves, drives the drive home. Prints PASS/FAIL like the normal QA.
func _demo(dt: float) -> void:
	qa_t += minf(dt, 0.1)  # the first frame after loading can be seconds long
	var check := func(ok: bool, what: String):
		print("PASS " if ok else "FAIL ", what)
		if not ok: set_meta("failed", true)
	if qa_t < 4.0: return  # let the loading screen and opening play a little
	if demo_t < 0.0:
		var as_who := "Brian"; var ai := OS.get_cmdline_user_args().find("--as")
		if ai >= 0: as_who = OS.get_cmdline_user_args()[ai + 1]
		new_game(); _become(as_who); demo_t = 0.0
		var mi := OS.get_cmdline_user_args().find("--mission")
		if mi >= 0: action.start_mission(OS.get_cmdline_user_args()[mi + 1])
		if action.mission.is_empty() and as_who == "Ben": action.run_mission(BEN_ROAM, "qa_roam")
		elif action.mission.is_empty(): action.start_mission()
		set_meta("p0", player.global_position)
		check.call(who == as_who and not action.mission.is_empty(), "the mission starts as %s" % as_who)
		return
	demo_t += dt
	var A: Node3D = action; var m: Dictionary = A.mission; var t := demo_t
	var aim_at := func(p: Dictionary):
		var c: Vector3 = p.node.global_position + Vector3(0, 1.1, 0); var d := c - player.global_position
		player.yaw = rotate_toward(player.yaw, atan2(-d.x, -d.z), 3.0 * dt); A.auto.aim = c; A.auto.shoot = true
	var nearest := func(role: String):
		var best = null; var bd := 45.0
		for p in A.peds:
			if p.dead or p.role != role: continue
			var d: float = p.node.global_position.distance_to(player.global_position)
			if d < bd: bd = d; best = p
		return best
	var steer_to := func(to: Vector2, left: float, cap: float):  # drive at `to`, `left` metres from the end: brake early, slow for turns, back out if the bumper is on a wall
		var c: Vector3 = A.car.global_position; var d := to - Vector2(c.x, c.z); var off := angle_difference(A.car_h, atan2(-d.x, -d.y))
		if absf(A.car_v) < 0.4 and get_meta("stuck", 0.0) <= 0.0: set_meta("still", get_meta("still", 0.0) + dt)
		else: set_meta("still", 0.0)
		if get_meta("still", 0.0) > 0.8: set_meta("stuck", 1.6); set_meta("still", 0.0)
		if get_meta("stuck", 0.0) > 0.0:
			set_meta("stuck", get_meta("stuck") - dt); A.auto.throttle = -0.6; A.auto.steer = -signf(off); return
		var want := minf(cap, left * 0.45)
		if absf(off) > 0.5: want = minf(want, 6.0)
		A.auto.steer = clampf(off * 2.5, -1.0, 1.0)
		A.auto.throttle = 0.0 if left < 9.0 else (1.0 if A.car_v < want else -1.0)
		if want > 19.0: Input.action_press("run")
		else: Input.action_release("run")
	var follow := func(to: Vector2):  # pure pursuit on the GPS road route: aim 9 m down the line, slow before corners
		var c: Vector3 = A.car.global_position; var me := Vector2(c.x, c.z); var aim := to; var cap := 22.0
		set_meta("path_t", get_meta("path_t", 0.0) - dt)
		if get_meta("path_to", Vector2.INF) != to or get_meta("path_t") <= 0.0:
			set_meta("path", map.astar.get_point_path(map.nearest(me), map.nearest(to))); set_meta("path_to", to); set_meta("path_t", 2.0)
		var path: PackedVector2Array = get_meta("path")
		if me.distance_to(to) > 25.0 and path.size() > 1:
			var k := 0; var bd := INF; var pr := path[0]
			for i in path.size() - 1:
				var q := Geometry2D.get_closest_point_to_segment(me, path[i], path[i + 1])
				if q.distance_to(me) < bd: bd = q.distance_to(me); k = i; pr = q
			var along := func(from: Vector2, j: int, need: float) -> Vector2:  # the point `need` metres down the line
				var p := from
				while j < path.size():
					var seg := p.distance_to(path[j])
					if seg >= need: return p + (path[j] - p).normalized() * need
					need -= seg; p = path[j]; j += 1
				return path[path.size() - 1]
			aim = along.call(pr, k + 1, 9.0)
			var sd: Vector2 = (along.call(pr, k + 1, 10.0) - along.call(pr, k + 1, 8.0)).normalized()
			aim += Vector2(-sd.y, sd.x) * A.traffic.LANE  # keep right, like the traffic
			var d0 := (path[k + 1] - path[k]).normalized(); var ahead: Vector2 = along.call(pr, k + 1, 28.0) - along.call(pr, k + 1, 14.0)
			if ahead.length() > 1.0 and absf(d0.angle_to(ahead)) > 0.5: cap = 8.0  # a corner is coming
			if bd > 5.0: aim = pr; cap = minf(cap, 8.0)  # off the line: get back on it first
		# no progress for 6 s (wedged on a corner, boxed in by traffic): snap back onto the road line, like a GTA NPC driver
		if not has_meta("prog_at") or me.distance_to(get_meta("prog_at")) > 4.0: set_meta("prog_at", me); set_meta("prog_t", 0.0)
		set_meta("prog_t", get_meta("prog_t", 0.0) + dt)
		if get_meta("prog_t") > 6.0 and path.size() > 1:
			var k2 := 0; var b2 := INF
			for i in path.size():
				if path[i].distance_to(me) < b2: b2 = path[i].distance_to(me); k2 = i
			var k3 := mini(k2 + 1, path.size() - 1); var sd2 := (path[k3] - path[k2]).normalized() if k3 != k2 else Vector2.UP
			var to2: Vector2 = path[k2] + Vector2(-sd2.y, sd2.x) * A.traffic.LANE
			A.car.global_position = Vector3(to2.x, 0.0, to2.y); A.car_h = atan2(-sd2.x, -sd2.y); A.car.rotation.y = A.car_h; A.car_v = 0.0
			set_meta("unstick", get_meta("unstick", 0) + 1); set_meta("prog_t", 0.0); set_meta("stuck", 0.0); print("demo unstick at ", me.round())
		var ah: Array = A.traffic.ahead(me, Vector2(-sin(A.car_h), -cos(A.car_h)), 22.0)
		if ah[0] < 22.0: cap = minf(cap, maxf(0.0, (ah[0] - 7.0) * 0.9))  # brake for the car ahead
		steer_to.call(aim, me.distance_to(to), cap)
	var car_near := func() -> Node3D:  # the mission car, or the nearest car if it's far off
		var best = m.get("car")
		if best != null and not is_instance_valid(best): best = null
		var bd: float = best.global_position.distance_to(player.global_position) if best else INF
		if bd < 60.0: return best
		for c in A.cars:
			if c.global_position.distance_to(player.global_position) < bd: bd = c.global_position.distance_to(player.global_position); best = c
		return best
	var run_to := func(to: Vector3) -> float:  # on foot: face it and run
		var d := to - player.global_position; d.y = 0
		player.yaw = rotate_toward(player.yaw, atan2(-d.x, -d.z), 2.5 * dt)
		Input.action_press("forward"); Input.action_press("run")
		return d.length()
	var stop := func(): Input.action_release("forward"); Input.action_release("run")
	A.auto.erase("shoot")
	var st: Dictionary = A.step(); var typ: String = "passed" if m.get("passed", false) else st.get("type", "")
	var seen: Array = get_meta("seen", [])
	if not m.is_empty() and (seen.is_empty() or seen.back() != m.step): seen.append(m.step); set_meta("seen", seen); print("demo step ", m.step, " ", typ)
	var spree: bool = m.get("id", "") == "dads_drive"
	if int(t / 5.0) != int((t - dt) / 5.0):
		print("demo %.0fs step %d at %s v %.1f h %.2f stars %d peds %d" % [t, m.get("step", -1), Vector2(player.global_position.x, player.global_position.z).round(), A.car_v, A.car_h, A.wanted, A.peds.size()])
		if A.car and absf(A.car_v) < 0.5 and typ == "drive_to":  # stuck: who's around
			var me2 := Vector2(A.car.global_position.x, A.car.global_position.z)
			print("  ahead ", A.traffic.ahead(me2, Vector2(-sin(A.car_h), -cos(A.car_h)), 22.0), " stuck ", get_meta("stuck", 0.0), " still ", get_meta("still", 0.0))
			for c in A.traffic.cars:
				var q := Vector2(c.node.global_position.x, c.node.global_position.z)
				if q.distance_to(me2) < 15.0: print("   car at ", q.round(), " v %.1f h %.2f wait %.1f blocked %.1f ahead_of_it %s" % [c.v, c.h, c.wait, c.blocked_t, str(A.traffic.ahead(A.traffic.rail(c), A.traffic._dir(c), 16.0, c))])
	if t < 3.5 and spree:
		Input.action_press("forward"); Input.action_press("run")
	elif t < 8.0 and spree:
		stop.call()
		var p = nearest.call("")
		if p != null: aim_at.call(p)
	elif typ == "steal":
		if not has_meta("jacked") and spree:
			set_meta("jacked", true); check.call(A.kills >= 1, "%s shoots people (%d down)" % [who, A.kills])
			check.call(A.wanted >= 1, "the cops notice (%d stars)" % A.wanted)
		if not A.car:
			var mc: Node3D = car_near.call()
			if mc and run_to.call(mc.global_position) < 3.5: stop.call(); A.auto.use = true
	elif typ == "drive_to" and A.car: follow.call(A.goal())
	elif typ == "walk_to":
		if A.car:
			A.auto.throttle = 0.0; A.auto.steer = 0.0
			if absf(A.car_v) < 1.0: A.auto.use = true
		else: var g: Vector2 = A.goal(); run_to.call(Vector3(g.x, 0, g.y))
	elif typ == "kill":
		A.auto.throttle = 0.0; A.auto.steer = 0.0; Input.action_release("run")
		if A.car and absf(A.car_v) < 1.0: A.auto.use = true
		elif not A.car:
			var p = nearest.call("thief")
			if p != null: aim_at.call(p)
	elif typ == "pickup":
		if A.car: A.auto.use = true
		else: var g: Vector2 = A.goal(); run_to.call(Vector3(g.x, 0, g.y))
	elif typ == "passed" and not has_meta("done"):
		set_meta("done", t); A.auto.throttle = 0.0; A.auto.steer = 0.0; Input.action_release("run")
	if has_meta("done") and t - get_meta("done") > 3.0 or t > 420.0:
		var steps: Array = m.def.steps; var pay: int = m.def.get("reward", 0); var last: Dictionary = steps[steps.size() - 1]
		var end: Vector2 = m.at[last.at]; var off := Vector2(player.global_position.x, player.global_position.z).distance_to(end)
		check.call(m.get("passed", false), "MISSION PASSED: %s (%.0f s, %d fails)" % [m.def.title, t, m.fails])
		check.call(get_meta("seen", []) == range(steps.size() + 1), "the runner took every step in order (%s)" % str(get_meta("seen", [])))
		check.call(cash >= pay, "mission pays %s (cash %s)" % [ui.dollars(pay), ui.dollars(cash)])
		check.call(m.id in A.done and FileAccess.file_exists(SAVE), "the pass is saved (%s)" % str(A.done))
		check.call(A.peds.size() >= 4, "pedestrians on the streets (%d)" % A.peds.size())
		check.call(off < 30.0, "%s ends at the last marker (%.0f m)" % [who, off])
		check.call(get_meta("unstick", 0) <= 2, "autopilot needed %d snap-backs onto the road (2 allowed)" % get_meta("unstick", 0))
		print("QA ", "FAILED" if has_meta("failed") else "ALL PASS")
		get_tree().quit(1 if has_meta("failed") else 0)
