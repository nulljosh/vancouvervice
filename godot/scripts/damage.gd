extends Node3D
## Car damage and bullet impacts, owned by action.gd.
## Every car has 100 hp (node meta "hp"). Crashes and rounds dent the body where they land (the mesh is copied per car
## and its vertices pushed in), scuff the paint, then smoke under 55, burn under 25 and blow up a few seconds later.
## A wreck is charred, can't be driven and stays where it lands. Knocked cars slide, spin and stop.

const FUSE := 5.0          # seconds a car burns before it goes up
var action: Node3D
var loose: Array = []      # {node, v: Vector2, spin}
var burning: Array = []    # car nodes on fire
var holes: Array = []      # bullet hole quads, oldest first
var debris: Array = []     # panels knocked off: {node, v: Vector3, spin: Vector3, floor, rest}; the last 30 stay on the road
var panels := 0            # panels knocked off so far (QA)
var casings := 0           # brass thrown so far (QA)
var crash_snd: AudioStreamPlayer3D
var boom_snd: AudioStreamPlayer3D
var tink_snd: AudioStreamPlayer3D

func _ready() -> void:
	crash_snd = _snd("crash", 16.0, 0.0); boom_snd = _snd("boom", 30.0, 3.0); tink_snd = _snd("tink", 8.0, -6.0)
	crash_snd.max_polyphony = 3; tink_snd.max_polyphony = 4

func _snd(name: String, unit: float, db: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new(); p.stream = load("res://assets/audio/%s.ogg" % name); p.bus = "SFX"; p.unit_size = unit; p.volume_db = db; add_child(p)
	return p

func hp(n: Node3D) -> float: return float(n.get_meta("hp", 100.0))
## Engine health, apart from the body: hits on the front half hurt it most. Under 40 it loses power and sputters,
## at 0 it stalls and won't drive at all, though the car hasn't caught fire yet.
func engine(n: Node3D) -> float: return float(n.get_meta("engine", 100.0))
func wrecked(n: Node3D) -> bool: return n != null and n.get_meta("wreck", false)

## Half extents of a car's box in its own frame: x across, y full height / 2, z along (forward is -z).
func half(n: Node3D) -> Vector3:
	match String(n.get_meta("kind", "sedan")):
		"van": return Vector3(1.05, 1.15, 2.8)
		"boat": return Vector3(1.2, 0.9, 3.4)
		"taxi": return Vector3(0.95, 0.8, 2.3)
	return Vector3(1.0, 0.8, 2.3)

## Distance along a ray (dir normalised) to a car's box, or INF.
func ray_car(from: Vector3, dir: Vector3, n: Node3D) -> float:
	var inv := n.global_transform.affine_inverse()
	var o: Vector3 = inv * from; var d: Vector3 = inv.basis * dir
	var e := half(n); var lo := Vector3(-e.x, 0.15, -e.z); var hi := Vector3(e.x, e.y * 2.0, e.z)
	var t0 := 0.0; var t1 := INF
	for a in 3:
		if absf(d[a]) < 1e-6:
			if o[a] < lo[a] or o[a] > hi[a]: return INF
			continue
		var ta: float = (lo[a] - o[a]) / d[a]; var tb: float = (hi[a] - o[a]) / d[a]
		if ta > tb: var s := ta; ta = tb; tb = s
		t0 = maxf(t0, ta); t1 = minf(t1, tb)
		if t0 > t1: return INF
	return t0

## Damage a car: dent the body at `at` pushed along `push`, scuff the paint, and move it through the stages.
var own_scale := 1.0  # damage to the hero's car; the scripted mission demo crashes constantly, so it gets 0

func hit(n: Node3D, at: Vector3, push: Vector3, dmg: float) -> void:
	if n == null or not is_instance_valid(n) or wrecked(n) or dmg <= 0.0: return
	if n == action.car: dmg *= own_scale
	if int(n.get_meta("plate", 0)) > 0: dmg *= 0.5  # respray armour plating
	var left := maxf(0.0, hp(n) - dmg); n.set_meta("hp", left)
	var front := (at - n.global_position).dot(-n.global_basis.z) > 0.4  # the engine is under the bonnet
	n.set_meta("engine", maxf(0.0, engine(n) - dmg * (1.3 if front else 0.45)))
	dent(n, at, push, clampf(dmg * 0.006, 0.02, 0.28))
	_scuff(n, 1.0 - left / 100.0)
	if left < 55.0 and not n.has_meta("smoke"): n.set_meta("smoke", _smoke(n, Color(0.35, 0.35, 0.36, 0.45), 1.6))
	if left < 25.0 and not n in burning:
		burning.append(n); n.set_meta("fuse", FUSE); n.set_meta("fire", _fire(n))
	if left <= 0.0 and n in burning: n.set_meta("fuse", minf(float(n.get_meta("fuse", FUSE)), 0.6))
	if dmg >= 8.0 and left < 70.0: _panel_off(n, "bumper", at, push)  # a hard hit: the bumper goes first, then the bonnet
	if dmg >= 8.0 and left < 40.0: _panel_off(n, "hood", at, push)

## A panel comes off: a slab in the car's paint flies from the hit end, tumbles, bounces and lies on the road.
func _panel_off(n: Node3D, what: String, at: Vector3, push: Vector3) -> void:
	if n.get_meta("lost_" + what, false): return
	n.set_meta("lost_" + what, true); panels += 1
	var e := half(n); var fw := -n.global_basis.z; var end := 1.0 if (at - n.global_position).dot(fw) >= 0.0 else -1.0
	var size := Vector3(e.x * 1.9, 0.26, 0.2) if what == "bumper" else Vector3(e.x * 1.7, 0.05, e.z * 0.55)
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = size; mi.mesh = bm
	var m := StandardMaterial3D.new(); m.albedo_color = _paint_of(n); m.metallic = 0.45; m.roughness = 0.4; bm.material = m
	add_child(mi); mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mi.global_position = n.global_position + fw * end * e.z * (0.95 if what == "bumper" else 0.45) + Vector3(0, 0.5 if what == "bumper" else 1.0, 0)
	mi.rotation.y = n.rotation.y
	var away: Vector3 = fw * end  # out of the end that was hit
	debris.append({"node": mi, "v": away * 3.5 + Vector3(randf_range(-1.5, 1.5), 4.0 + randf() * 2.0, randf_range(-1.5, 1.5)),
		"spin": Vector3(randf_range(-6, 6), randf_range(-4, 4), randf_range(-6, 6)), "floor": n.global_position.y + size.y * 0.5, "rest": false})
	while debris.size() > 30:
		var old: Dictionary = debris.pop_front()
		if is_instance_valid(old.node): old.node.queue_free()

func _paint_of(n: Node3D) -> Color:
	if str(n.get_meta("paint", "")) != "": return Color(str(n.get_meta("paint")))
	match str(n.get_meta("kind", "sedan")):  # the textured bodies keep a white albedo: their colour is in the texture
		"taxi": return Color("#f0b81c")
		"van": return Color("#e9eaec")
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or mi.mesh.get_surface_count() == 0: continue
		var m = mi.get_surface_override_material(0)
		if m == null: m = mi.mesh.surface_get_material(0)
		if m is StandardMaterial3D: return (m as StandardMaterial3D).albedo_color
	return Color(0.55, 0.56, 0.6)

## A spent case flies out to the right of the gun, spinning brass, and drops.
var _case_mesh: BoxMesh
func eject(at: Vector3, right: Vector3) -> void:
	casings += 1
	if _case_mesh == null:
		_case_mesh = BoxMesh.new(); _case_mesh.size = Vector3(0.014, 0.014, 0.034)
		var m := StandardMaterial3D.new(); m.albedo_color = Color(0.86, 0.66, 0.3); m.metallic = 0.9; m.roughness = 0.3; m.emission_enabled = true; m.emission = Color(0.25, 0.18, 0.06); _case_mesh.material = m
	var p := CPUParticles3D.new(); p.amount = 1; p.lifetime = 0.7; p.one_shot = true; p.explosiveness = 1.0; p.mesh = _case_mesh
	p.direction = (right + Vector3(0, 1.1, 0)).normalized(); p.spread = 14.0; p.initial_velocity_min = 2.2; p.initial_velocity_max = 3.2
	p.gravity = Vector3(0, -9.8, 0); p.particle_flag_rotate_y = true; p.angular_velocity_min = 400.0; p.angular_velocity_max = 900.0
	add_child(p); p.global_position = at; p.emitting = true
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)

## Push the body's vertices in around a point. Each car gets its own copy of the mesh on its first dent.
func dent(n: Node3D, at: Vector3, push: Vector3, depth: float) -> float:
	var moved := 0.0
	for node in n.find_children("*", "MeshInstance3D", true, false):
		var m := node as MeshInstance3D
		if m.mesh == null or not m.mesh is ArrayMesh: continue
		if not m.has_meta("own"): m.set_meta("orig", m.mesh); m.mesh = m.mesh.duplicate(); m.set_meta("own", true)  # orig: the respray puts it back
		var mesh: ArrayMesh = m.mesh
		var sc: float = m.global_transform.basis.get_scale().x
		var inv := m.global_transform.affine_inverse()
		var lp: Vector3 = inv * at; var ld: Vector3 = (inv.basis * push).normalized()
		var r := 1.0 / sc; var dd := depth / sc
		var surfaces := []
		for s in mesh.get_surface_count():
			var arr := mesh.surface_get_arrays(s); var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			for i in v.size():
				var dist := v[i].distance_to(lp)
				if dist < r:
					var f := 1.0 - dist / r; var off := ld * dd * f * f * randf_range(0.7, 1.0)
					v[i] += off; moved = maxf(moved, off.length() * sc)
			arr[Mesh.ARRAY_VERTEX] = v
			surfaces.append([mesh.surface_get_primitive_type(s), arr, mesh.surface_get_material(s), m.get_surface_override_material(s) if s < m.get_surface_override_material_count() else null])
		mesh.clear_surfaces()
		for k in surfaces.size():
			mesh.add_surface_from_arrays(surfaces[k][0], surfaces[k][1]); mesh.surface_set_material(k, surfaces[k][2])
			if surfaces[k][3] != null: m.set_surface_override_material(k, surfaces[k][3])
	return moved

## Paint goes duller and darker with damage; a wreck is charred black.
func _scuff(n: Node3D, wear: float) -> void:
	for node in n.find_children("*", "MeshInstance3D", true, false):
		var m := node as MeshInstance3D
		for s in m.mesh.get_surface_count():
			var base = m.get_meta("paint_%d" % s) if m.has_meta("paint_%d" % s) else null
			if base == null:
				base = m.get_surface_override_material(s) if m.get_surface_override_material(s) else m.mesh.surface_get_material(s)
				if not base is StandardMaterial3D: continue
				m.set_meta("paint_%d" % s, base)
			var mat: StandardMaterial3D = (base as StandardMaterial3D).duplicate()
			mat.albedo_color = mat.albedo_color.lerp(Color("#141312"), 0.9 if wear > 1.0 else clampf(wear, 0.0, 1.0) * 0.55)  # over 1: a burnt-out wreck
			var w := clampf(wear, 0.0, 1.0)  # a wreck passes 1.6: unclamped, metallic went negative and roughness past 1, the lighting returned NaN and glow smeared it into a black disc
			mat.roughness = lerpf(mat.roughness, 1.0, w); mat.metallic = mat.metallic * (1.0 - w)
			m.set_surface_override_material(s, mat)

## Smoke fades in, swells as it rises and thins out: born at full alpha and full size, dark puffs stacked into a solid black ball.
func _smoke(n: Node3D, col: Color, size: float) -> CPUParticles3D:
	var p := _parts(col, size, 18, 3.0); p.local_coords = false
	p.direction = Vector3.UP; p.spread = 30.0; p.gravity = Vector3(0, 1.2, 0); p.initial_velocity_min = 1.2; p.initial_velocity_max = 2.6
	var g := Gradient.new(); g.set_color(0, Color(col.r, col.g, col.b, 0.0)); g.set_color(1, Color(col.r * 1.3, col.g * 1.3, col.b * 1.3, 0.0))
	g.add_point(0.18, col); g.add_point(0.6, Color(col.r * 1.15, col.g * 1.15, col.b * 1.15, col.a * 0.55)); p.color_ramp = g
	var c := Curve.new(); c.add_point(Vector2(0.0, 0.35)); c.add_point(Vector2(1.0, 1.0)); p.scale_amount_curve = c
	n.add_child(p); p.position = Vector3(0, 1.0, -half(n).z + 0.6); p.emitting = true
	return p

func _fire(n: Node3D) -> Node3D:
	var root := Node3D.new(); n.add_child(root); root.position = Vector3(0, 1.0, -half(n).z + 0.7)
	var p := _parts(Color(1.0, 0.55, 0.15, 0.9), 0.7, 26, 0.6); p.local_coords = false
	p.direction = Vector3.UP; p.spread = 25.0; p.gravity = Vector3(0, 2.5, 0); p.initial_velocity_min = 0.8; p.initial_velocity_max = 2.2
	root.add_child(p); p.emitting = true
	var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.55, 0.2); l.light_energy = 2.5; l.omni_range = 9.0; root.add_child(l)
	return root

## A particle emitter of soft square flakes that fade out over their life.
func _parts(col: Color, size: float, amount: int, life: float) -> CPUParticles3D:
	var p := CPUParticles3D.new(); p.amount = amount; p.lifetime = life
	var q := QuadMesh.new(); q.size = Vector2(size, size)
	var mat := StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mat.vertex_color_use_as_albedo = true; mat.albedo_texture = _soft(); q.material = mat; p.mesh = q
	var g := Gradient.new(); g.set_color(0, col); g.set_color(1, Color(col.r, col.g, col.b, 0.0)); p.color_ramp = g
	p.scale_amount_min = 0.6; p.scale_amount_max = 1.4
	return p

var _puff: GradientTexture2D
## A round, soft-edged dot, so smoke and fire read as puffs and not as squares.
func _soft() -> GradientTexture2D:
	if _puff: return _puff
	var g := Gradient.new(); g.set_color(0, Color(1, 1, 1, 1)); g.set_color(1, Color(1, 1, 1, 0)); g.add_point(0.45, Color(1, 1, 1, 0.75))
	_puff = GradientTexture2D.new(); _puff.gradient = g; _puff.fill = GradientTexture2D.FILL_RADIAL
	_puff.fill_from = Vector2(0.5, 0.5); _puff.fill_to = Vector2(1.0, 0.5); _puff.width = 64; _puff.height = 64
	return _puff

## A one-shot burst: sparks, glass, dust, blood, debris.
func burst(at: Vector3, col: Color, n: int, speed: float, life: float, size: float, fall := 9.8) -> void:
	var p := _parts(col, size, n, life); p.one_shot = true; p.explosiveness = 1.0
	p.direction = Vector3.UP; p.spread = 180.0; p.gravity = Vector3(0, -fall, 0); p.initial_velocity_min = speed * 0.35; p.initial_velocity_max = speed
	add_child(p); p.global_position = at; p.emitting = true
	get_tree().create_timer(life + 0.3).timeout.connect(p.queue_free)

## Two cars meet: crunch, sparks and glass where they touch, and a jolt for the camera.
func crunch(at: Vector3, speed: float) -> void:
	if speed > 12.0: action.main.mark("crash")
	crash_snd.global_position = at; crash_snd.volume_db = linear_to_db(clampf(speed / 18.0, 0.35, 1.3)); crash_snd.pitch_scale = randf_range(0.9, 1.1); crash_snd.play()
	burst(at, Color(1.0, 0.8, 0.4), 14, 7.0, 0.35, 0.08)
	burst(at, Color(0.8, 0.9, 1.0, 0.9), int(clampf(speed, 6.0, 24.0)), 4.5, 0.9, 0.07)
	if speed > 9.0: burst(at, Color(0.2, 0.2, 0.22), 8, 5.0, 1.2, 0.18)
	_shake(at, clampf(speed / 22.0, 0.15, 0.9))
	if speed > 15.0 and action.hero().global_position.distance_to(at) < 20.0: slowmo(0.4)

## A beat of slow motion for big moments (real seconds, whatever the time scale).
func slowmo(secs: float) -> void:
	if Engine.time_scale < 1.0: return
	Engine.time_scale = 0.35
	get_tree().create_timer(secs, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0)

func _shake(at: Vector3, amount: float) -> void:
	var h: Node3D = action.hero()
	if h and "shake" in h: h.shake = maxf(h.shake, amount * clampf(1.0 - h.global_position.distance_to(at) / 40.0, 0.0, 1.0))

## Send a car sliding (a knocked parked or traffic car), with some spin.
func shove(n: Node3D, v: Vector2) -> void:
	n.set_meta("tow", true)  # knocked: if it stops in a lane, action._populate tows it once it is out of shot
	for l in loose:
		if l.node == n: l.v += v; l.spin += randf_range(-1.0, 1.0) * v.length() * 0.08; return
	loose.append({"node": n, "v": v, "spin": randf_range(-1.0, 1.0) * v.length() * 0.08})

## A round lands: on a car (ping, sparks, 8 damage), a pedestrian (a red puff) or the world (dust and a hole).
func impact(at: Vector3, normal: Vector3, what: String, n: Node3D = null) -> void:
	match what:
		"car":
			tink_snd.global_position = at; tink_snd.pitch_scale = randf_range(0.85, 1.2); tink_snd.play()
			burst(at, Color(1.0, 0.85, 0.5), 8, 5.0, 0.25, 0.06)
			hit(n, at, -normal, 8.0)
		"ped": burst(at, Color(0.45, 0.04, 0.05, 0.9), 10, 2.5, 0.45, 0.09)
		_:
			burst(at + normal * 0.05, Color(0.7, 0.68, 0.64, 0.8), 9, 2.5, 0.6, 0.12, 4.0)
			_hole(at, normal)

func _hole(at: Vector3, normal: Vector3) -> void:
	var m := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(0.11, 0.11); m.mesh = q
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.05, 0.05, 0.05, 0.85); mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.material_override = mat; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m); m.global_position = at + normal * 0.012
	var up := Vector3.UP if absf(normal.y) < 0.95 else Vector3.FORWARD
	m.look_at(at + normal * 2.0, up); m.rotate_object_local(Vector3.UP, PI)  # the quad faces +z; turn it to face out
	holes.append(m)
	if holes.size() > 40: holes.pop_front().queue_free()

## Up it goes: a fireball, smoke, debris, a flash and a boom; it hops and lands charred. Anyone close gets hurt.
func explode(n: Node3D) -> void:
	if wrecked(n): return
	n.set_meta("wreck", true); n.set_meta("hp", 0.0); burning.erase(n); action.main.mark("boom")
	for k in ["smoke", "fire"]:
		if n.has_meta(k) and is_instance_valid(n.get_meta(k)): (n.get_meta(k) as Node).queue_free()
		n.remove_meta(k)
	var at := n.global_position + Vector3(0, 1.0, 0)
	boom_snd.global_position = at; boom_snd.play()
	burst(at, Color(1.0, 0.6, 0.15), 40, 9.0, 0.7, 0.9, 2.0)
	burst(at, Color(1.0, 0.9, 0.5), 20, 13.0, 0.35, 0.35, 0.0)
	burst(at, Color(0.12, 0.12, 0.12, 0.8), 16, 6.0, 1.6, 0.25)
	var cloud := _smoke(n, Color(0.2, 0.2, 0.21, 0.5), 2.4); cloud.amount = 24; n.set_meta("smoke", cloud)
	var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.6, 0.25); l.omni_range = 28.0; l.light_energy = 14.0; add_child(l); l.global_position = at
	var tw := create_tween(); tw.tween_property(l, "light_energy", 0.0, 0.9); tw.tween_callback(l.queue_free)
	_scuff(n, 1.6)
	var y0 := n.position.y; var tilt := randf_range(-0.35, 0.35)
	var hop := create_tween(); hop.tween_property(n, "position:y", y0 + 1.4, 0.25).set_ease(Tween.EASE_OUT); hop.parallel().tween_property(n, "rotation:z", tilt, 0.25)
	hop.tween_property(n, "position:y", y0, 0.3).set_ease(Tween.EASE_IN)
	_shake(at, 1.0)
	if action.hero().global_position.distance_to(at) < 30.0: slowmo(0.6)
	action.blown(n, at)

func tick(dt: float) -> void:
	for n in burning.duplicate():
		if not is_instance_valid(n): burning.erase(n); continue
		var f: float = float(n.get_meta("fuse", FUSE)) - dt; n.set_meta("fuse", f)
		if f <= 0.0: explode(n)
	for l in loose.duplicate():
		if not is_instance_valid(l.node) or l.node == action.car: loose.erase(l); continue  # checked first: putting a freed car in a typed var stops the script
		var n: Node3D = l.node
		var p := Vector2(n.global_position.x, n.global_position.z); var nxt: Vector2 = p + l.v * dt
		if action.city.blocked(nxt + l.v.normalized() * 2.2):
			if l.v.length() > 6.0: crunch(n.global_position + Vector3(l.v.normalized().x * 2.2, 0.8, l.v.normalized().y * 2.2), l.v.length()); hit(n, n.global_position + Vector3(0, 0.8, 0), Vector3(-l.v.x, 0, -l.v.y), l.v.length() * 2.0)
			l.v = -l.v * 0.2; nxt = p
		n.global_position = Vector3(nxt.x, n.global_position.y, nxt.y); n.rotation.y += l.spin * dt
		l.v = l.v.move_toward(Vector2.ZERO, 7.5 * dt); l.spin = move_toward(l.spin, 0.0, 2.5 * dt)
		if l.v.length() < 0.05 and absf(l.spin) < 0.05: loose.erase(l)
	for b in debris:
		if b.rest or not is_instance_valid(b.node): continue
		var n: Node3D = b.node; var v: Vector3 = b.v; v.y -= 9.8 * dt
		if action.city.blocked(Vector2(n.global_position.x + v.x * dt, n.global_position.z + v.z * dt)): v.x *= -0.3; v.z *= -0.3  # off a wall, not through it
		n.global_position += v * dt; n.rotation += b.spin * dt
		if n.global_position.y <= b.floor:
			n.global_position.y = b.floor
			if absf(v.y) < 1.5: b.rest = true; n.rotation.x = 0.0; n.rotation.z = 0.0  # flat on the tarmac
			else: v = Vector3(v.x * 0.5, -v.y * 0.3, v.z * 0.5); b.spin = b.spin * 0.5
		b.v = v

func clear() -> void:
	loose.clear(); burning.clear()
	for b in debris:
		if is_instance_valid(b.node): b.node.queue_free()
	debris.clear()
	for h in holes:
		if is_instance_valid(h): h.queue_free()
	holes.clear()
