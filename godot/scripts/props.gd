extends Node3D
## Street furniture: trees and lamp posts along every sidewalk, drawn as MultiMeshes in 250 m chunks so far ones cull.
## Positions come from city.kerb_pts (just behind the kerb, clear of junctions); anything inside a building is skipped.

const CHUNK := 250.0
const SEE := 420.0
const SIGN_COL := {"restaurant": Color("#ffd23f"), "cafe": Color("#ffb37a"), "fast_food": Color("#ff6b5e"), "bar": Color("#ff5fa2"), "pub": Color("#ff5fa2"), "grocery": Color("#8fe38a"), "pharmacy": Color("#7fd6ff"), "bank": Color("#9fb7ff")}

var pois: Array = []
var signs: Array[Label3D] = []
var towers: Array = []                # city.named: tower names, shown on the nearest ones
var names: Array[Label3D] = []
var sign_t := 0.0
var far: Node3D          # mountains: follow the camera like a backdrop
var font: Font

## Map metres from lat/lon, same projection as the map data (origin 49.2833, -123.1187; +x east, +z south).
static func at(lat: float, lon: float) -> Vector3:
	return Vector3((lon + 123.1187) * 72614.0, 0, -(lat - 49.2833) * 111200.0)

## Traffic signals on two corners of every intersection (one green, one red) and hydrants along the curbs.
## Signals come from the GPS graph: any node where three or more streets meet. All MultiMeshes, a few draw calls.
func furniture(astar: AStar2D, city: Node) -> void:
	var poles := []; var arms := []; var heads := []; var lamps := []; var seen := {}
	for id in astar.get_point_ids():
		var cn := astar.get_point_connections(id)
		if cn.size() < 3: continue
		var c: Vector2 = astar.get_point_position(id); var g := Vector2i(floori(c.x / 30.0), floori(c.y / 30.0))
		if seen.has(g): continue
		seen[g] = true
		var a: Vector2 = (astar.get_point_position(cn[0]) - c).normalized(); var b: Vector2 = (astar.get_point_position(cn[1]) - c).normalized()
		if a.dot(b) < -0.8: b = (astar.get_point_position(cn[2]) - c).normalized()
		var d := (a + b).normalized()
		for k in 2:
			var sgn := 1.0 if k == 0 else -1.0; var at := Vector2.INF
			for r in [9.0, 7.0]:
				if not city.blocked(c + d * r * sgn): at = c + d * r * sgn; break
			if at == Vector2.INF: continue
			var to := (c - at).normalized(); var yaw := atan2(-to.y, to.x); var bs := Basis(Vector3.UP, yaw)
			var p3 := Vector3(at.x, 0, at.y); var t3 := Vector3(to.x, 0, to.y)
			poles.append(Transform3D(Basis(), p3 + Vector3(0, 2.7, 0)))
			arms.append(Transform3D(bs, p3 + t3 * 1.9 + Vector3(0, 5.2, 0)))
			heads.append(Transform3D(bs, p3 + t3 * 3.6 + Vector3(0, 4.75, 0)))
			lamps.append([Transform3D(bs, p3 + t3 * 3.6 + Vector3(0, 4.55 if k == 0 else 4.95, 0)), Color(0.2, 1.0, 0.45) if k == 0 else Color(1.0, 0.18, 0.12)])
	var hyd := []
	for q in city.kerb_pts:
		if hash(Vector2i(roundi(q.x), roundi(q.y))) % 29 == 7 and not city.blocked(q): hyd.append(Transform3D(Basis(), Vector3(q.x, 0.36, q.y)))
	var pm := CylinderMesh.new(); pm.top_radius = 0.08; pm.bottom_radius = 0.11; pm.height = 5.4; pm.radial_segments = 6; pm.rings = 1; pm.material = _mat(Color("#2b2e33"))
	var am := BoxMesh.new(); am.size = Vector3(3.8, 0.12, 0.12); am.material = pm.material
	var hm := BoxMesh.new(); hm.size = Vector3(0.34, 0.95, 0.34); hm.material = _mat(Color("#1d1f22"))
	var lm := SphereMesh.new(); lm.radius = 0.12; lm.height = 0.24; lm.radial_segments = 8; lm.rings = 4
	var lmat := StandardMaterial3D.new(); lmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; lmat.vertex_color_use_as_albedo = true; lm.material = lmat
	var ym := CylinderMesh.new(); ym.top_radius = 0.13; ym.bottom_radius = 0.17; ym.height = 0.72; ym.radial_segments = 8; ym.rings = 1; ym.material = _mat(Color("#b3262a"))
	for set in [[pm, poles], [am, arms], [hm, heads], [ym, hyd]]: _mm(set[0], set[1])
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = lm; mm.instance_count = lamps.size()
	for i in lamps.size(): mm.set_instance_transform(i, lamps[i][0]); mm.set_instance_color(i, lamps[i][1])
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)
	signals = poles.size(); hydrants = hyd.size()
	print("props ", signals, " signal poles, ", hydrants, " hydrants")

var signals := 0
var hydrants := 0
func _mm(mesh: Mesh, xf: Array) -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = xf.size()
	for i in xf.size(): mm.set_instance_transform(i, xf[i])
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; add_child(mi)

func build(city: Node) -> void:
	var cells := {}  # Vector2i -> {trees: [], lamps: []}
	var i := 0
	for p in city.kerb_pts:
		i += 1
		if city.blocked(p): continue
		var k := Vector2i(floori(p.x / CHUNK), floori(p.y / CHUNK))
		if not cells.has(k): cells[k] = {"trees": [], "lamps": []}
		var h := hash(Vector2i(roundi(p.x), roundi(p.y)))
		if h % 5 == 0: cells[k].lamps.append(p)
		elif h % 5 < 4: cells[k].trees.append(p)
	var trunk := _trunk()
	var crown := _canopy()
	var pole := CylinderMesh.new(); pole.top_radius = 0.06; pole.bottom_radius = 0.09; pole.height = 6.0; pole.radial_segments = 6; pole.rings = 1
	pole.material = _mat(Color("#2b2e33"))
	var head := BoxMesh.new(); head.size = Vector3(0.9, 0.12, 0.3)
	var hm := _mat(Color("#fff1c9")); hm.emission_enabled = true; hm.emission = Color("#ffe6a0"); hm.emission_energy_multiplier = 1.2; head.material = hm
	var n := 0
	for k in cells:
		var c: Dictionary = cells[k]
		_multi(trunk, c.trees, 1.3, true, k); _multi(crown, c.trees, 3.2, true, k, true)
		_multi(pole, c.lamps, 3.0, false, k); _multi(head, c.lamps, 6.0, false, k)
		n += c.trees.size() + c.lamps.size()
	if city.origin.is_equal_approx(Vector2(49.2833, -123.1187)): _landmarks()  # downtown's towers sit in downtown's coordinates
	_mountains(); _sky_life()
	font = load("res://assets/Anton.woff2")
	for i2 in 36:
		var l := Label3D.new(); l.font = font; l.font_size = 72; l.pixel_size = 0.011; l.outline_size = 18; l.outline_modulate = Color(0, 0, 0, 0.9)
		l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y; l.visible = false; add_child(l); signs.append(l)
	for i3 in 16:  # building names: flat on the wall, readable from the street, invisible from behind
		var l := Label3D.new(); l.font = font; l.font_size = 96; l.outline_size = 14; l.outline_modulate = Color(0, 0, 0, 0.55)
		l.modulate = Color(0.96, 0.97, 0.98); l.double_sided = false; l.visible = false; add_child(l); names.append(l)
	print("props ", n, " trees and lamps in ", cells.size(), " chunks")

func _mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = col; m.roughness = 0.9; m.metallic_specular = 0.1; _near_fade(m); return m

## Dither out within 3 m of the camera, so a trunk or crown never fills the screen (trees don't block the camera).
static func _near_fade(m: BaseMaterial3D) -> void:
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER; m.distance_fade_min_distance = 1.2; m.distance_fade_max_distance = 3.0

## A crown of eight lumpy leaf clusters in one mesh, so a MultiMesh draws thousands; foliage.gdshader
## makes the leaves (clumps, ragged edges, cherry blossom on some).
func _canopy() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blobs := [[Vector3(0, 1.3, 0), 1.5], [Vector3(1.0, 0.8, 0.35), 1.1], [Vector3(-0.9, 0.9, -0.45), 1.15], [Vector3(0.25, 0.7, -1.05), 1.0],
		[Vector3(-0.4, 0.75, 0.95), 1.0], [Vector3(-0.3, 2.3, 0.25), 1.0], [Vector3(0.65, 2.0, -0.4), 0.85], [Vector3(0.0, 0.2, 0.0), 1.05]]
	for b in blobs:
		var sm := SphereMesh.new(); sm.radius = b[1]; sm.height = b[1] * 1.7; sm.radial_segments = 10; sm.rings = 6
		var a := sm.get_mesh_arrays(); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for i in idx:
			var j := hash(Vector3i(roundi(v[i].x * 97.0), roundi(v[i].y * 97.0), roundi(v[i].z * 97.0)))  # same jitter on shared seam verts
			var q: Vector3 = v[i] * (0.86 + (j % 29) / 100.0) + b[0]
			st.set_normal(nn[i]); st.add_vertex(q)
	var m := ShaderMaterial.new(); m.shader = preload("res://scripts/foliage.gdshader")
	st.set_material(m); return st.commit()

## Trunk plus three limbs reaching up into the crown.
func _trunk() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var parts := [[0.12, 0.17, 2.6, Basis(), Vector3.ZERO], [0.05, 0.09, 1.7, Basis(Vector3(0, 0, 1), 0.6), Vector3(-0.35, 1.3, 0)],
		[0.05, 0.08, 1.5, Basis(Vector3(1, 0, 0), -0.55), Vector3(0, 1.2, 0.3)], [0.04, 0.08, 1.5, Basis(Vector3(0.7, 0, -0.7).normalized(), 0.65), Vector3(0.28, 1.15, 0.28)]]
	for p in parts:
		var cm := CylinderMesh.new(); cm.top_radius = p[0]; cm.bottom_radius = p[1]; cm.height = p[2]; cm.radial_segments = 6; cm.rings = 1
		var a := cm.get_mesh_arrays(); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var bs: Basis = p[3]; var off: Vector3 = p[4]
		for i in idx: st.set_normal(bs * nn[i]); st.add_vertex(bs * v[i] + off)
	st.set_material(_mat(Color("#584a40"))); return st.commit()

func _multi(mesh: Mesh, pts: Array, y: float, vary: bool, k: Vector2i, tint := false) -> void:
	if pts.is_empty(): return
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = tint; mm.mesh = mesh; mm.instance_count = pts.size()
	var origin := Vector3((k.x + 0.5) * CHUNK, 0, (k.y + 0.5) * CHUNK)
	for i in pts.size():
		var p: Vector2 = pts[i]; var h := hash(Vector2i(roundi(p.x * 3.0), roundi(p.y * 3.0)))
		var s := 0.8 + (h % 100) / 180.0 if vary else 1.0
		var b := Basis(Vector3.UP, (h % 628) / 100.0).scaled(Vector3(s, s, s))
		mm.set_instance_transform(i, Transform3D(b, Vector3(p.x, y + (s - 1.0) * 1.2, p.y) - origin))
		if tint: mm.set_instance_color(i, Color((h % 20) / 19.0, (h % 13) / 12.0, 0.0))  # foliage.gdshader: r picks cherry, g the green
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.position = origin; mi.visibility_range_end = SEE; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if vary else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _solid(mesh: PrimitiveMesh, col: Color, pos: Vector3, emit := 0.0) -> MeshInstance3D:
	var m := _mat(col); m.roughness = 0.6
	if emit > 0.0: m.emission_enabled = true; m.emission = col; m.emission_energy_multiplier = emit
	mesh.material = m; var mi := MeshInstance3D.new(); mi.mesh = mesh; add_child(mi); mi.position = pos; return mi

## The skyline people recognise, as simple shapes at their real coordinates.
func _landmarks() -> void:
	# Harbour Centre: slim shaft, saucer observation deck, antenna (147 m).
	var hc := at(49.2846, -123.1116)
	var shaft := CylinderMesh.new(); shaft.top_radius = 7.0; shaft.bottom_radius = 9.0; shaft.height = 130.0; _solid(shaft, Color("#8e99a3"), hc + Vector3(0, 65, 0))
	var deck := CylinderMesh.new(); deck.top_radius = 20.0; deck.bottom_radius = 13.0; deck.height = 7.0; _solid(deck, Color("#2b3440"), hc + Vector3(0, 133, 0))
	var glass := CylinderMesh.new(); glass.top_radius = 19.0; glass.bottom_radius = 20.0; glass.height = 4.0; _solid(glass, Color("#ffd98a"), hc + Vector3(0, 138.5, 0), 1.2)
	var cap := CylinderMesh.new(); cap.top_radius = 6.0; cap.bottom_radius = 19.0; cap.height = 4.0; _solid(cap, Color("#3a4450"), hc + Vector3(0, 142.5, 0))
	var mast := CylinderMesh.new(); mast.top_radius = 0.3; mast.bottom_radius = 0.8; mast.height = 30.0; _solid(mast, Color("#d8dde2"), hc + Vector3(0, 159, 0))
	# Canada Place: five white sails on the pier.
	var cp := at(49.2888, -123.1111)
	for i in 5:
		var sail := CylinderMesh.new(); sail.top_radius = 0.0; sail.bottom_radius = 26.0; sail.height = 34.0; sail.radial_segments = 4
		_solid(sail, Color("#f4f6f8"), cp + Vector3(0, 40, -i * 44.0 + 60.0)).rotation.y = PI / 4
	# BC Place: the white dome with its ring of masts.
	var bc := at(49.2768, -123.1120)
	var dome := SphereMesh.new(); dome.radius = 115.0; dome.height = 70.0; dome.is_hemisphere = true; _solid(dome, Color("#eef1f4"), bc + Vector3(0, 28, 0))
	for i in 18:
		var a := i * TAU / 18.0; var post := CylinderMesh.new(); post.top_radius = 0.8; post.bottom_radius = 1.4; post.height = 78.0
		_solid(post, Color("#f4f6f8"), bc + Vector3(cos(a) * 118.0, 39, sin(a) * 118.0))
	# Science World: the geodesic sphere at the end of False Creek.
	var sw := at(49.2734, -123.1038)
	var ball := SphereMesh.new(); ball.radius = 24.0; ball.height = 48.0; ball.radial_segments = 12; ball.rings = 6
	var bm := _solid(ball, Color("#c9d2da"), sw + Vector3(0, 38, 0)); (bm.mesh.material as StandardMaterial3D).metallic = 0.7; (bm.mesh.material as StandardMaterial3D).roughness = 0.25

## The North Shore mountains: a ridge of dark blue peaks with snow caps, always to the north.
func _mountains() -> void:
	far = Node3D.new(); add_child(far)
	var rock := StandardMaterial3D.new(); rock.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; rock.albedo_color = Color("#566b85"); rock.disable_fog = true
	var snow := rock.duplicate(); snow.albedo_color = Color("#e9eef4")
	for i in 16:
		var h := 300.0 + float(hash(i * 77) % 260); var r := 520.0 + float(hash(i * 31) % 300)
		var x := -3300.0 + i * 440.0 + float(hash(i * 13) % 160)
		var m := CylinderMesh.new(); m.top_radius = 0.0; m.bottom_radius = r; m.height = h; m.radial_segments = 7; m.material = rock
		var mi := MeshInstance3D.new(); mi.mesh = m; mi.position = Vector3(x, h * 0.5 - 20.0, -2550.0 - float(hash(i * 5) % 200)); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; far.add_child(mi)
		if h > 430.0:
			var c := CylinderMesh.new(); c.top_radius = 0.0; c.bottom_radius = r * 0.24; c.height = h * 0.24; c.radial_segments = 7; c.material = snow
			var ci := MeshInstance3D.new(); ci.mesh = c; ci.position = mi.position + Vector3(0, h * 0.385, 0); ci.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; far.add_child(ci)

## Shop signs: the real names of the businesses around you, shown for the nearest ones only.
func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	if far: far.position = Vector3(cam.global_position.x, 0, cam.global_position.z)
	_fly(dt, cam.global_position)
	sign_t -= dt
	if sign_t > 0.0 or pois.is_empty(): return
	sign_t = 0.6
	var c := Vector2(cam.global_position.x, cam.global_position.z); var near := []
	for p in pois:
		var d := c.distance_squared_to(Vector2(p[0], p[1]))
		if d < 8100.0: near.append([d, p])
	near.sort_custom(func(a, b): return a[0] < b[0])
	for i in signs.size():
		var l := signs[i]
		if i >= near.size(): l.visible = false; continue
		var p: Array = near[i][1]
		l.text = String(p[3]).to_upper(); l.modulate = SIGN_COL.get(p[2], Color("#f3f1ec")); l.position = Vector3(p[0], 4.6, p[1]); l.visible = true
	var tn := []
	for t in towers:
		var d := c.distance_squared_to(t[1])
		if d < 202500.0: tn.append([d, t])
	tn.sort_custom(func(a, b): return a[0] < b[0])
	for i in names.size():
		var l := names[i]
		if i >= tn.size(): l.visible = false; continue
		var t: Array = tn[i][1]; var spot: Vector2 = t[1]; var out: Vector2 = t[2]; var h: float = t[3]; var wl: float = t[4]
		var letters: float = clampf(wl * 0.8 / (maxf(4.0, String(t[0]).length()) * 0.5), 1.0, 4.5)  # letter height that fits the wall
		l.text = String(t[0]).to_upper(); l.pixel_size = letters / 96.0
		l.position = Vector3(spot.x, h - letters * 1.1 - 1.0, spot.y); l.rotation.y = atan2(out.x, out.y); l.visible = true

# --- sky life: drifting clouds and a flock of gulls wheeling over wherever you are ---------------

var clouds: Node3D
var gulls: Array = []        # [node, wing_l, wing_r, phase, radius, height, speed]
var _sky_t := 0.0

func _sky_life() -> void:
	clouds = Node3D.new(); add_child(clouds)
	var cm := StandardMaterial3D.new(); cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; cm.albedo_color = Color(1, 1, 1, 0.82)
	cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; cm.disable_fog = true
	for i in 22:
		var c := Node3D.new(); clouds.add_child(c)
		c.position = Vector3(float(hash(i * 3) % 3000) - 1500.0, 320.0 + float(hash(i * 7) % 140), float(hash(i * 11) % 3000) - 1500.0)
		for j in 4:
			var sm := SphereMesh.new(); var r := 40.0 + float(hash(i * 17 + j) % 50); sm.radius = r; sm.height = r * 0.7; sm.radial_segments = 10; sm.rings = 5; sm.material = cm
			var mi := MeshInstance3D.new(); mi.mesh = sm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.position = Vector3(j * 45.0 - 70.0, float(hash(j * 5 + i) % 20), float(hash(j * 13 + i) % 50) - 25.0); c.add_child(mi)
	var gm := _mat(Color("#f2f4f6"))
	for i in 14:
		var g := Node3D.new(); add_child(g)
		var body := MeshInstance3D.new(); var bm := CapsuleMesh.new(); bm.radius = 0.12; bm.height = 0.7; bm.material = gm; body.mesh = bm; body.rotation.x = PI / 2; g.add_child(body)
		var wings := []
		for side in [-1.0, 1.0]:
			var w := MeshInstance3D.new(); var wb := BoxMesh.new(); wb.size = Vector3(0.8, 0.03, 0.22); wb.material = gm; w.mesh = wb
			var pivot := Node3D.new(); g.add_child(pivot); pivot.add_child(w); w.position.x = side * 0.42; wings.append(pivot)
		gulls.append([g, wings[0], wings[1], randf() * TAU, 25.0 + randf() * 45.0, 22.0 + randf() * 30.0, 0.25 + randf() * 0.2])

func _fly(dt: float, c: Vector3) -> void:
	_sky_t += dt
	if clouds:
		clouds.position.x = fmod(_sky_t * 3.0, 600.0)
		for cl in clouds.get_children():  # keep the cloud field over the player
			var rel: Vector3 = cl.global_position - c
			if rel.x > 1500.0: cl.position.x -= 3000.0
			elif rel.x < -1500.0: cl.position.x += 3000.0
			if rel.z > 1500.0: cl.position.z -= 3000.0
			elif rel.z < -1500.0: cl.position.z += 3000.0
	var centre := Vector3(c.x + 20.0, 0, c.z - 30.0)
	for g in gulls:
		g[3] += g[6] * dt
		var p: Vector3 = centre + Vector3(cos(g[3]) * g[4], g[5] + sin(g[3] * 2.0) * 3.0, sin(g[3]) * g[4])
		var n: Node3D = g[0]
		if n.global_position.distance_to(p) > 80.0: n.global_position = p
		var d := p - n.global_position
		n.global_position = p
		if d.length() > 0.02 and absf(d.normalized().y) < 0.99: n.look_at(p + d.normalized() * 2.0, Vector3.UP)  # tiny steps round to the same point
		var flap := sin(_sky_t * 9.0 + g[3] * 5.0) * 0.5
		g[1].rotation.z = flap; g[2].rotation.z = -flap
