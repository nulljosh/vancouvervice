extends Node3D
## Street action: pedestrians on the sidewalks, parked cars you can jack (E) and drive, a pistol (click or F),
## wanted stars, and Dad's first mission ("Dad's Hard Drive"). main.gd owns flow; this owns everything on the street.
## Demo/QA: set `auto` (a Dictionary of fake inputs) to drive it without a keyboard.

const PEDS := ["res://assets/peds/ped_f.glb", "res://assets/peds/ped_m.glb"]  # made for the game (Higgsfield/Meshy), same 24-bone rig as Joshua
const ANIMS := "res://assets/joshua.glb"   # peds borrow his walk, run and fall clips
const CAR := "res://assets/sedan.glb"
const CAR_SCALE := 2.4
const CAR_LIFT := 0.74        # sedan.glb's floor sits 0.308 below its origin
const CAR_TURN := -PI / 2     # the sedan's nose points down -X
const MAX_PEDS := 22
const MAX_CARS := 6

var main: Node
var city: Node
var peds: Array = []          # {node, anim, dir: Vector2, speed, dead, t}
var cars: Array[Node3D] = []
var car: Node3D = null        # the car you're driving
var car_v := 0.0
var car_h := 0.0              # heading, same convention as player.yaw
var wanted := 0
var wanted_t := 0.0
var kills := 0
var cool := 0.0
var spawn_t := 0.0
var shot_snd: AudioStreamPlayer3D
var engine: AudioStreamPlayer3D
var flash: OmniLight3D
var mission := {}             # step, pawn, garage, thieves, banner
var banner := ""
var banner_t := 0.0
var cops: Array = []            # {node, v, h, bar_r, bar_b, siren, t}
var _lib: AnimationLibrary
var auto := {}                # demo inputs: move (Vector2), throttle, steer, shoot (bool), aim (Vector3)

func _ready() -> void:
	shot_snd = AudioStreamPlayer3D.new(); shot_snd.stream = load("res://assets/audio/gunshot.ogg"); shot_snd.bus = "SFX"; shot_snd.unit_size = 12.0; shot_snd.max_polyphony = 4; add_child(shot_snd)
	var e: AudioStreamOggVorbis = load("res://assets/audio/engine.ogg"); e.loop = true
	engine = AudioStreamPlayer3D.new(); engine.stream = e; engine.bus = "SFX"; engine.unit_size = 10.0; engine.volume_db = -8.0; add_child(engine)
	flash = OmniLight3D.new(); flash.light_color = Color("#ffd27a"); flash.omni_range = 6.0; flash.light_energy = 0.0; add_child(flash)
	for a in [["shoot", KEY_F], ["use", KEY_E]]:
		if not InputMap.has_action(a[0]):
			InputMap.add_action(a[0]); var ev := InputEventKey.new(); ev.physical_keycode = a[1]; InputMap.action_add_event(a[0], ev)
	var mb := InputEventMouseButton.new(); mb.button_index = MOUSE_BUTTON_LEFT; InputMap.action_add_event("shoot", mb)

func reset() -> void:
	for p in peds: p.node.queue_free()
	for c in cars: c.queue_free()
	for c in cops: c.node.queue_free()
	cops.clear()
	peds.clear(); cars.clear(); car = null; car_v = 0.0; wanted = 0; kills = 0; mission = {}; banner = ""
	engine.stop()

func hero() -> CharacterBody3D: return main.player
func here() -> Vector2: return Vector2(hero().global_position.x, hero().global_position.z)

# --- the street -------------------------------------------------------------------

## Direction of the nearest drivable segment at p (for lining cars and walkers up with the street).
func street_dir(p: Vector2) -> Vector2:
	var bd := INF; var dir := Vector2.RIGHT
	for list in city._drive.values():
		for s in list:
			var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, s[0], s[1]))
			if d < bd: bd = d; dir = (s[1] - s[0]).normalized()
	return dir

func _populate(dt: float) -> void:
	spawn_t -= dt
	if spawn_t > 0.0: return
	spawn_t = 1.0
	var me := here()
	for p in peds.duplicate():
		if p.node.global_position.distance_to(hero().global_position) > 110.0 and p.get("role", "") == "": p.node.queue_free(); peds.erase(p)
	for c in cars.duplicate():
		if c != car and c.global_position.distance_to(hero().global_position) > 160.0: c.queue_free(); cars.erase(c)
	var near: Array = city.road_points_near(me, 70.0); near.shuffle()
	for q in near:
		if peds.size() >= MAX_PEDS: break
		if q.distance_to(me) < 15.0: continue
		var s: Vector2 = preload("res://scripts/player.gd").curb(city, q)
		if s != q: add_ped(s)
	var far: Array = city.road_points_near(me, 120.0); far.shuffle()
	for q in far:
		if cars.size() >= MAX_CARS: break
		if q.distance_to(me) < 8.0: continue
		var ok := true
		for c in cars: if Vector2(c.global_position.x, c.global_position.z).distance_to(q) < 12.0: ok = false
		if ok: add_car(q, street_dir(q))

func add_ped(at: Vector2, role := "") -> Dictionary:
	var n: Node3D = (load(PEDS[randi() % PEDS.size()]) as PackedScene).instantiate(); add_child(n)
	n.global_position = Vector3(at.x, 0.0, at.y); n.scale = Vector3.ONE * randf_range(0.92, 1.06)
	var d := street_dir(at) * (1.0 if randf() < 0.5 else -1.0)
	var ap: AnimationPlayer = null
	var f := n.find_children("*", "AnimationPlayer", true, false)
	if f.size():
		ap = f[0]
		if _lib == null:
			var donor := (load(ANIMS) as PackedScene).instantiate()
			_lib = (donor.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer).get_animation_library("").duplicate(true); donor.free()
		if ap.has_animation_library(""): ap.remove_animation_library("")
		ap.add_animation_library("", _lib)
		if ap.has_animation("Casual_Walk"): ap.get_animation("Casual_Walk").loop_mode = Animation.LOOP_LINEAR; ap.play("Casual_Walk"); ap.seek(randf() * 1.0, true)
	for mi in n.find_children("*", "MeshInstance3D", true, false):  # same metallic-export fix the heroes get
		for i in mi.get_surface_override_material_count():
			var m = mi.mesh.surface_get_material(i)
			if m is StandardMaterial3D: m = m.duplicate(); m.metallic = 0.0; m.roughness = 0.85; mi.set_surface_override_material(i, m)
	var p := {"node": n, "anim": ap, "dir": d, "speed": 1.2 + randf() * 0.4, "dead": false, "t": 0.0, "role": role}
	if role == "thief":
		var tag := MeshInstance3D.new(); var cone := CylinderMesh.new(); cone.top_radius = 0.0; cone.bottom_radius = 0.18; cone.height = 0.35
		var tm := StandardMaterial3D.new(); tm.albedo_color = Color("#e8343a"); tm.emission_enabled = true; tm.emission = Color("#e8343a"); tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cone.material = tm; tag.mesh = cone; tag.rotation_degrees.x = 180; tag.position.y = 2.25; n.add_child(tag)
		p.speed = 0.0
		if ap and ap.has_animation("Idle"): ap.play("Idle")
	peds.append(p)
	return p

func add_car(at: Vector2, dir: Vector2) -> Node3D:
	var c := Node3D.new(); add_child(c)
	var m: Node3D = (load(CAR) as PackedScene).instantiate(); m.scale = Vector3.ONE * CAR_SCALE; m.position.y = CAR_LIFT; m.rotation.y = CAR_TURN; c.add_child(m)
	var side := dir.orthogonal() * 3.2  # parked at the kerb, not in the lane centre
	var p := at + side
	if city.blocked(p): p = at - side
	c.global_position = Vector3(p.x, 0.0, p.y); c.rotation.y = atan2(-dir.x, -dir.y)
	cars.append(c)
	return c

func _walk(dt: float) -> void:
	for p in peds:
		var n: Node3D = p.node
		if p.dead:
			p.t += dt
			if p.t > 10.0: n.visible = false
			continue
		if p.speed <= 0.0: continue
		var cur := Vector2(n.global_position.x, n.global_position.z)
		var nxt: Vector2 = cur + p.dir * p.speed * dt
		if city.blocked(nxt + p.dir * 0.6) or randf() < 0.002: p.dir = -p.dir; continue
		n.global_position = Vector3(nxt.x, 0.0, nxt.y); n.rotation.y = atan2(p.dir.x, p.dir.y)

func kill(p: Dictionary, from: Vector3) -> void:
	if p.dead: return
	p.dead = true; p.t = 0.0; kills += 1
	var n: Node3D = p.node
	var ap: AnimationPlayer = p.anim
	var away := (n.global_position - from); away.y = 0
	if away.length() > 0.01: n.rotation.y = atan2(-away.x, -away.z)  # face the shooter, fall back
	if ap and ap.has_animation("Shot_and_Fall_Backward"): ap.get_animation("Shot_and_Fall_Backward").loop_mode = Animation.LOOP_NONE; ap.play("Shot_and_Fall_Backward")
	elif ap and ap.has_animation("falling_down"): ap.get_animation("falling_down").loop_mode = Animation.LOOP_NONE; ap.play("falling_down")
	else: create_tween().tween_property(n, "rotation:x", -PI / 2, 0.4)
	crime(1)
	for o in peds:  # everyone nearby panics and runs
		if not o.dead and o.role == "" and o.node.global_position.distance_to(n.global_position) < 25.0:
			var d: Vector3 = o.node.global_position - n.global_position; o.dir = Vector2(d.x, d.z).normalized(); o.speed = 4.5
			if o.anim and o.anim.has_animation("Run_02"): o.anim.get_animation("Run_02").loop_mode = Animation.LOOP_LINEAR; o.anim.play("Run_02")

## Health: cruisers that ram you hurt; at zero you're WASHED OUT and wake up at VGH, $100 lighter, no stars.
const VGH := Vector2(-334.0, 2357.0)   # Vancouver General Hospital, 49.2621, -123.1233
func hurt(n: float) -> void:
	main.health = maxf(0.0, main.health - n)
	if main.health > 0.0: return
	_respawn(VGH, 100, "WASHED OUT", "Vancouver General patched you up. -$100")

## BOOKED: at 2+ stars, on foot within 8 m of a stopped cruiser for 3 s. You walk out of VPD on Cambie, $200 lighter.
const VPD := Vector2(269.0, 2013.0)    # 2120 Cambie St, 49.2652, -123.1150
var book_t := 0.0
func booked() -> void:
	book_t = 0.0; _respawn(VPD, 200, "BOOKED", "Released from VPD on Cambie. -$200")

func _respawn(where: Vector2, fee: int, title: String, sub: String) -> void:
	if car: use()
	var h := hero(); var spot: Vector2 = city.open_spot(where)
	h.global_position = Vector3(spot.x, 0.5, spot.y); h.velocity = Vector3.ZERO
	main.health = 100.0; main.cash = maxi(0, main.cash - fee); wanted = 0
	for c in cops: c.node.queue_free()
	cops.clear()
	_say(title, sub)

func crime(stars: int) -> void:
	wanted = mini(5, wanted + stars); wanted_t = 0.0

# --- guns -------------------------------------------------------------------------------

func shoot() -> void:
	if cool > 0.0: return
	cool = 0.28
	var h := hero()
	var from: Vector3 = h.cam.global_position
	var fwd: Vector3 = -h.cam.global_transform.basis.z
	if auto.has("aim"): fwd = (auto.aim - from).normalized()
	if car == null:
		h.model.rotation.y = atan2(fwd.x, fwd.z) + h.turn  # face where you shoot
		h.shoot_t = 0.6
		if h.aimer: h.aimer.aim_dir = fwd
	var muzzle := h.global_position + Vector3(0, 1.35, 0) + Vector3(fwd.x, 0, fwd.z).normalized() * 0.6
	var hit_at: Vector3 = from + fwd * 80.0; var best := 80.0; var target = null
	for p in peds:
		if p.dead: continue
		var c: Vector3 = p.node.global_position + Vector3(0, 1.1, 0)
		var t: float = (c - from).dot(fwd)
		if t < 0.5 or t > best: continue
		if (from + fwd * t).distance_to(c) < 0.65: best = t; target = p; hit_at = from + fwd * t
	flash.global_position = muzzle; flash.light_energy = 6.0
	create_tween().tween_property(flash, "light_energy", 0.0, 0.08)
	_tracer(muzzle, hit_at)
	shot_snd.global_position = muzzle; shot_snd.pitch_scale = randf_range(0.92, 1.08); shot_snd.play()
	if target != null: kill(target, h.global_position)
	elif wanted == 0: crime(1)  # gunfire downtown gets you noticed

func _tracer(a: Vector3, b: Vector3) -> void:
	var m := MeshInstance3D.new(); var bx := BoxMesh.new(); var len := a.distance_to(b)
	bx.size = Vector3(0.03, 0.03, len); var mat := StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.86, 0.5, 0.9); mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; bx.material = mat; m.mesh = bx
	add_child(m); m.global_position = (a + b) * 0.5; m.look_at(b, Vector3.UP)
	var tw := create_tween(); tw.tween_property(mat, "albedo_color:a", 0.0, 0.09); tw.tween_callback(m.queue_free)

# --- cars ---------------------------------------------------------------------------------

func use() -> void:
	var h := hero()
	if car:  # get out on the kerb side
		var side := Vector3(cos(car_h), 0, -sin(car_h)) * 2.4
		var out := car.global_position + side
		if city.blocked(Vector2(out.x, out.z)): out = car.global_position - side
		car = null; car_v = 0.0; engine.stop()
		h.global_position = out + Vector3(0, 0.2, 0); h.visible = true; h.set_physics_process(true); h.collision_layer = 1; h.collision_mask = 1
		h.driving = false; h.speed_kick = 0.0
		return
	var best: Node3D = null; var bd := 4.5
	for c in cars:
		var d := c.global_position.distance_to(h.global_position)
		if d < bd: bd = d; best = c
	if best == null: return
	car = best; car_h = best.rotation.y; car_v = 0.0
	h.visible = false; h.set_physics_process(false); h.collision_layer = 0; h.collision_mask = 0; h.velocity = Vector3.ZERO
	h.driving = true
	engine.play()
	crime(1)  # it's not your car

func _drive(dt: float) -> void:
	var h := hero()
	var thr := Input.get_axis("back", "forward"); var st := Input.get_axis("right", "left")
	if auto.has("throttle"): thr = auto.throttle
	if auto.has("steer"): st = auto.steer
	var top := 26.0 if Input.is_action_pressed("run") else 19.0
	car_v = move_toward(car_v, thr * top if thr != 0.0 else 0.0, (11.0 if thr != 0.0 else 6.0) * dt)
	car_h += st * clampf(car_v / 6.0, -1.0, 1.0) * 1.9 * dt
	var fwd := Vector2(-sin(car_h), -cos(car_h))
	var cur := Vector2(car.global_position.x, car.global_position.z)
	var nxt := cur + fwd * car_v * dt
	if city.blocked(nxt + fwd * signf(car_v) * 2.3):  # bumper hits a wall: bounce, a little
		car_v = -car_v * 0.25; nxt = cur
		if absf(car_v) > 2.0: crime(0)
	car.global_position = Vector3(nxt.x, 0.0, nxt.y); car.rotation.y = car_h
	for p in peds:  # run them over
		if not p.dead and absf(car_v) > 4.0 and p.node.global_position.distance_to(car.global_position) < 2.2: kill(p, car.global_position)
	h.global_position = car.global_position + Vector3(0, 0.2, 0)
	h.speed_kick = minf(absf(car_v) * 0.45, 14.0)
	if h.look_t > 1.5 and not Input.is_action_pressed("look_back"):  # the camera settles in behind the car unless you're looking around
		h.yaw = lerp_angle(h.yaw, car_h, minf(1.0, 2.5 * dt)); h.pitch = lerpf(h.pitch, -0.22, minf(1.0, 1.5 * dt))
	engine.global_position = car.global_position; engine.pitch_scale = 0.7 + absf(car_v) / 18.0

# --- police --------------------------------------------------------------------------------

## Two stars and up, VPD cruisers come for you: lights, siren, and they stay on your bumper until the stars fade.
func _police(dt: float) -> void:
	var want := 0 if wanted < 2 else (1 if wanted < 4 else 2)
	while cops.size() > want:
		var c: Dictionary = cops.pop_back(); c.node.queue_free()
	if cops.size() < want:
		var spots: Array = city.road_points_near(here(), 110.0); spots.shuffle()
		for q in spots:
			if q.distance_to(here()) > 60.0: cops.append(_cruiser(q)); break
	var tgt := hero().global_position
	var held := false
	for c in cops:
		var n: Node3D = c.node; c.t += dt
		var d := tgt - n.global_position; d.y = 0; var dist := d.length()
		var off := angle_difference(c.h, atan2(-d.x, -d.z))
		c.h += clampf(off * 3.0, -1.0, 1.0) * 2.0 * dt
		if dist < 2.6 and c.v > 6.0: hurt(c.v * 1.5); c.v = 0.0  # rammed
		if car == null and wanted >= 2 and dist < 8.0 and c.v < 1.5: held = true
		var top := 0.0 if dist < 7.0 else minf(27.0, dist * 0.8)
		if absf(off) > 0.9: top = minf(top, 7.0)
		c.v = move_toward(c.v, top, 12.0 * dt)
		var fwd := Vector2(-sin(c.h), -cos(c.h)); var cur := Vector2(n.global_position.x, n.global_position.z); var nxt: Vector2 = cur + fwd * c.v * dt
		if city.blocked(nxt + fwd * 2.3):
			c.v = 2.0; c.h += signf(off if off != 0.0 else 1.0) * 2.5 * dt; nxt = cur
		n.global_position = Vector3(nxt.x, 0, nxt.y); n.rotation.y = c.h
		var on := fmod(c.t, 0.5) < 0.25
		c.red.light_energy = 5.0 if on else 0.0; c.blue.light_energy = 0.0 if on else 5.0
		c.red_m.emission_energy_multiplier = 4.0 if on else 0.2; c.blue_m.emission_energy_multiplier = 0.2 if on else 4.0
	book_t = book_t + dt if held else 0.0
	if book_t >= 3.0: booked()

func _cruiser(q: Vector2) -> Dictionary:
	var n := Node3D.new(); add_child(n); n.global_position = Vector3(q.x, 0, q.y)
	var m: Node3D = (load(CAR) as PackedScene).instantiate(); m.scale = Vector3.ONE * CAR_SCALE; m.position.y = CAR_LIFT; m.rotation.y = CAR_TURN; n.add_child(m)
	for mi in m.find_children("*", "MeshInstance3D", true, false):  # black-and-white paint
		for i in mi.mesh.get_surface_count():
			var bm = mi.mesh.surface_get_material(i)
			if bm is StandardMaterial3D: bm = bm.duplicate(); bm.albedo_color = Color("#30343a"); mi.set_surface_override_material(i, bm)
	var out := {"node": n, "v": 0.0, "h": 0.0, "t": randf()}
	for k in 2:
		var col := Color("#ff2a2a") if k == 0 else Color("#2a6bff")
		var bar := MeshInstance3D.new(); var bx := BoxMesh.new(); bx.size = Vector3(0.5, 0.16, 0.3)
		var bm2 := StandardMaterial3D.new(); bm2.albedo_color = col; bm2.emission_enabled = true; bm2.emission = col; bx.material = bm2; bar.mesh = bx
		bar.position = Vector3(-0.28 if k == 0 else 0.28, 1.55, 0.1); n.add_child(bar)
		var l := OmniLight3D.new(); l.light_color = col; l.omni_range = 14.0; l.position = bar.position + Vector3(0, 0.4, 0); n.add_child(l)
		out["red" if k == 0 else "blue"] = l; out["red_m" if k == 0 else "blue_m"] = bm2
	var s: AudioStreamOggVorbis = load("res://assets/audio/siren.ogg"); s.loop = true
	var sp := AudioStreamPlayer3D.new(); sp.stream = s; sp.bus = "SFX"; sp.unit_size = 18.0; sp.volume_db = -6.0; n.add_child(sp); sp.play()
	return out

# --- Dad's mission -----------------------------------------------------------------------------

## Dad's Hard Drive: steal a car, drive down the street to Granville Pawn, deal with the two guys who pawned
## his drive, bring it back to the garage. The pawn shop sits straight down Dad's own street, so the route is clear.
func start_mission() -> void:
	var g := here(); var dir := street_dir(g)
	var road: Vector2 = city.open_spot(g)
	var best := road; var far := 0.0
	for sgn in [1.0, -1.0]:
		var p := road
		for i in 50:
			var n: Vector2 = p + dir * sgn * 5.0
			if city.blocked(n): break
			p = n
		if p.distance_to(road) > far: far = p.distance_to(road); best = p
	mission = {"step": 0, "garage": road, "pawn": best, "markers": []}
	if far < 60.0: mission.pawn = road + dir * 120.0
	var to_pawn: Vector2 = (mission.pawn - road).normalized()
	var mc := add_car(road, to_pawn); mc.global_position = Vector3(road.x, 0, road.y); mc.rotation.y = atan2(-to_pawn.x, -to_pawn.y)  # in the lane, nose toward the pawn shop
	mission.car = mc
	_marker(mission.pawn)
	_say("DAD'S HARD DRIVE", "Someone pawned Dad's hard drive. Get it back.")

func _marker(at: Vector2) -> void:
	for m in mission.get("markers", []): m.queue_free()
	var m := MeshInstance3D.new(); var cy := CylinderMesh.new(); cy.top_radius = 2.2; cy.bottom_radius = 2.2; cy.height = 40.0
	var mat := StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.82, 0.2, 0.28); mat.cull_mode = BaseMaterial3D.CULL_DISABLED; cy.material = mat; m.mesh = cy
	add_child(m); m.global_position = Vector3(at.x, 20.0, at.y); mission.markers = [m]

func _say(title: String, sub: String) -> void:
	banner = title + ("\n" + sub if sub != "" else ""); banner_t = 4.0

func objective() -> String:
	if mission.is_empty(): return ""
	return ["Steal a car (E)", "Drive to Granville Pawn (yellow marker)", "Take out the two guys who pawned it (red tags)", "Pick up Dad's hard drive", "Get back in the car (E)", "Bring it home to the garage", "MISSION PASSED"][mission.step]

func _mission(dt: float) -> void:
	if mission.is_empty(): return
	var pos := Vector2(hero().global_position.x, hero().global_position.z)
	match mission.step:
		0:
			if car: mission.step = 1
		1:
			if pos.distance_to(mission.pawn) < 30.0 and not mission.has("thieves"):  # they're waiting outside before you pull up
				mission.thieves = []
				for k in 2:
					var s: Vector2 = preload("res://scripts/player.gd").curb(city, mission.pawn + street_dir(mission.pawn) * (2.0 + k * 2.5))
					mission.thieves.append(add_ped(s, "thief"))
			if pos.distance_to(mission.pawn) < 14.0 and mission.has("thieves"): mission.step = 2; _say("GRANVILLE PAWN", "There they are.")
		2:
			var left := 0; var last := Vector3.ZERO
			for t in mission.thieves:
				if not t.dead: left += 1
				last = t.node.global_position
			if left == 0:
				mission.step = 3; mission.drive = Vector2(last.x, last.z); _drive_prop(last); _marker(mission.drive)
				_say("THEY'RE DOWN", "Grab the drive.")
		3:
			if car == null and pos.distance_to(mission.drive) < 2.2:
				mission.step = 4; mission.prop.queue_free(); _marker(mission.garage); _say("GOT IT", "Dad's drive. Now get it home.")
		4:
			if car: mission.step = 5
		5:
			if pos.distance_to(mission.garage) < 12.0 and absf(car_v) < 3.0:
				mission.step = 6; main.cash += 500
				for m in mission.markers: m.queue_free()
				mission.markers = []; _say("MISSION PASSED", "+$500   Dad's hard drive is home")

## The drive itself: a small black box with a blue light, spinning where the thieves dropped it.
func _drive_prop(at: Vector3) -> void:
	var m := MeshInstance3D.new(); var bx := BoxMesh.new(); bx.size = Vector3(0.42, 0.1, 0.3)
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color("#15161a"); mat.emission_enabled = true; mat.emission = Color("#3aa0ff"); mat.emission_energy_multiplier = 1.5
	bx.material = mat; m.mesh = bx; add_child(m); m.global_position = at + Vector3(0, 0.9, 0); mission.prop = m
	var tw := create_tween().set_loops(); tw.tween_property(m, "rotation:y", TAU, 2.0).from(0.0)

# --- per frame ------------------------------------------------------------------------------------

func status() -> String:
	var s := ""
	if wanted > 0: s += "   " + "★".repeat(wanted) + "☆".repeat(5 - wanted)
	var o := objective()
	if o != "": s += "\n▸ " + o
	if banner_t > 0.0: s += "\n\n" + banner
	return s

func _physics_process(dt: float) -> void:
	if main.state != "play" or hero() == null: return
	cool -= dt; banner_t -= dt
	_populate(dt); _walk(dt)
	if car: _drive(dt)
	if Input.is_action_pressed("shoot") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or auto.get("shoot", false): shoot()
	if auto.get("use", false): auto.erase("use"); use()
	if wanted > 0:
		wanted_t += dt
		if wanted_t > 25.0: wanted -= 1; wanted_t = 0.0
	_police(dt)
	_mission(dt)

func _unhandled_input(e: InputEvent) -> void:
	if main.state != "play": return
	if e.is_action_pressed("use"): use()
	elif e.is_action_pressed("shoot") and e is InputEventKey: shoot()
