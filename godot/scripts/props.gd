extends Node3D
## Street furniture: trees and lamp posts along every sidewalk, drawn as MultiMeshes in 250 m chunks so far ones cull.
## Positions come from city.kerb_pts (just behind the kerb, clear of junctions); anything inside a building is skipped.

const Slice := preload("res://scripts/slice.gd")
const CHUNK := 250.0
const SEE := 420.0
const SIGN_COL := {"restaurant": Color("#ffd23f"), "cafe": Color("#ffb37a"), "fast_food": Color("#ff6b5e"), "bar": Color("#ff5fa2"), "pub": Color("#ff5fa2"), "grocery": Color("#8fe38a"), "pharmacy": Color("#7fd6ff"), "bank": Color("#9fb7ff")}

const City := preload("res://scripts/city.gd")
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

## Traffic signals on two corners where big streets meet (one green, one red), stop signs where a side street comes out
## on a big one, hydrants, and the small things that fill a sidewalk. Signal timing comes from the GPS graph's nodes,
## the same ones traffic obeys. MultiMeshes in 250 m chunks that drop out of sight, so the far side of town costs nothing.
func furniture(astar: AStar2D, city: Node) -> void:
	var poles := []; var arms := []; var heads := []; var lamps := []; var seen := {}
	for id in astar.get_point_ids():
		if Slice.due(): await Slice.rest()
		var cn := astar.get_point_connections(id)
		if cn.size() < 3: continue
		var c: Vector2 = astar.get_point_position(id); var g := Vector2i(floori(c.x / 30.0), floori(c.y / 30.0))
		if seen.has(g): continue
		var spots: Array = city.light_corners(c)
		if spots.is_empty(): continue  # alleys and side streets: no signals hang there, and traffic.sig_ref() skips them too
		seen[g] = true
		var first: Vector2 = spots[0][0]; var second := first
		for q in spots:
			if (q[0] as Vector2).distance_to(first) > second.distance_to(first): second = q[0]
		for k in 2:
			if k == 1 and second == first: continue
			var at := first if k == 0 else second
			if city.blocked(at): continue
			var to := (c - at).normalized(); var yaw := atan2(-to.y, to.x); var bs := Basis(Vector3.UP, yaw)
			var p3 := Vector3(at.x, 0, at.y); var t3 := Vector3(to.x, 0, to.y)
			poles.append(Transform3D(Basis(), p3 + Vector3(0, 2.7, 0)))
			arms.append(Transform3D(bs, p3 + t3 * 1.9 + Vector3(0, 5.2, 0)))
			heads.append(Transform3D(bs, p3 + t3 * 3.6 + Vector3(0, 4.75, 0)))
			lamps.append([Transform3D(bs, p3 + t3 * 3.6 + Vector3(0, 4.75, 0)), Color(preload("res://scripts/traffic.gd").sig_off(c), float(k), 0, 0)])  # pole k shows axis k
	var hyd := []
	for q in city.kerb_pts:
		if Slice.due(): await Slice.rest()
		if hash(Vector2i(roundi(q.x), roundi(q.y))) % 29 == 7 and not city.blocked(q): hyd.append(Transform3D(Basis(), Vector3(q.x, 0.36, q.y)))
	var pm := CylinderMesh.new(); pm.top_radius = 0.08; pm.bottom_radius = 0.11; pm.height = 5.4; pm.radial_segments = 6; pm.rings = 1; pm.material = _mat(Color("#2b2e33"))
	var am := BoxMesh.new(); am.size = Vector3(3.8, 0.12, 0.12); am.material = pm.material
	var hm := BoxMesh.new(); hm.size = Vector3(0.34, 0.95, 0.34); hm.material = _mat(Color("#1d1f22"))
	var lm := SphereMesh.new(); lm.radius = 0.12; lm.height = 0.24; lm.radial_segments = 8; lm.rings = 4
	var lmat := ShaderMaterial.new(); lmat.shader = preload("res://scripts/signal.gdshader"); lm.material = lmat
	var ym := CylinderMesh.new(); ym.top_radius = 0.13; ym.bottom_radius = 0.17; ym.height = 0.72; ym.radial_segments = 8; ym.rings = 1; ym.material = _mat(Color("#b3262a"))
	for set in [[pm, poles], [am, arms], [hm, heads], [ym, hyd]]: _mm(set[0], set[1], 380.0 if set[0] != ym else 160.0)
	_mm(lm, lamps.map(func(l): return l[0]), 700.0, lamps.map(func(l): return l[1]))
	_kit_up(city)
	signals = poles.size(); hydrants = hyd.size()
	print("props ", signals, " signal poles, ", hydrants, " hydrants, ", kit_n, " pieces of street furniture")

var signals := 0
var lamp_mat: StandardMaterial3D
## Street lamps: a soft glow by day, bright heads at night (main._daylight).
func set_night(n: float) -> void:
	if lamp_mat: lamp_mat.emission_energy_multiplier = lerpf(0.4, 6.0, n)
var hydrants := 0
## One mesh at many spots, split into chunks drawn within `see` metres. data: a Color per spot for the shader (INSTANCE_CUSTOM).
func _mm(mesh: Mesh, xf: Array, see: float, data := []) -> void:
	var cells := {}
	for i in xf.size():
		var o: Vector3 = xf[i].origin; var k := Vector2i(floori(o.x / CHUNK), floori(o.z / CHUNK))
		if not cells.has(k): cells[k] = []
		cells[k].append(i)
	for k in cells:
		var ids: Array = cells[k]; var mid := Vector3((k.x + 0.5) * CHUNK, 0, (k.y + 0.5) * CHUNK)
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = not data.is_empty(); mm.use_colors = mm.use_custom_data; mm.mesh = mesh; mm.instance_count = ids.size()
		for n in ids.size():
			var t: Transform3D = xf[ids[n]]; mm.set_instance_transform(n, Transform3D(t.basis, t.origin - mid))
			if not data.is_empty(): mm.set_instance_custom_data(n, data[ids[n]]); mm.set_instance_color(n, Color.WHITE)  # unset, the browser multiplies by black
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.position = mid; mi.visibility_range_end = see + CHUNK * 0.5  # measured to the chunk's middle
		if see < 300.0 or not data.is_empty(): mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

var kit_n := 0
enum {BENCH, BIN, RACK, METER, BOXES, PLANTER, CABINET, STOP}
## Benches, bins, bike racks, meters, paper boxes, planters and cabinets along the kerb, between the trees and lamps:
## thick on shopping streets, a few elsewhere. Stop signs at the mouths of side streets. All one mesh (kit.gdshader).
func _kit_up(city: Node) -> void:
	var xf := []; var data := []; var pts: PackedVector2Array = city.kerb_pts
	for i in range(0, pts.size() - 1, 2):  # city.gd adds them in pairs, one each side of the road
		var out := (pts[i] - pts[i + 1]).normalized()
		for s in 2:
			var p := pts[i + s]; var o := out if s == 0 else -out; var h := absi(hash(Vector2i(roundi(p.x * 2.0), roundi(p.y * 2.0))))
			var busy: bool = city.paved(p)
			if not busy and h % 9 != 0: continue
			for n in (3 if busy else 1):
				var kind: int = [BENCH, BIN, RACK, METER, BOXES, PLANTER, METER, CABINET][(h / 16 + n * 3) % 8] if busy else [BIN, CABINET, BENCH][(h / 16) % 3]
				var at := p + o.orthogonal() * (-5.2 + n * 3.6 + (h / 128 % 10) * 0.12) - o * (0.62 if kind in [METER, RACK] else 0.35)
				if city.blocked(at) or city.blocked(at + o): continue
				xf.append(Transform3D(Basis(Vector3.UP, atan2(o.x, o.y)), Vector3(at.x, 0.06, at.y))); data.append(Color(kind, (h / 64 % 11) / 10.0, 0, 0))  # local +z faces the shops
	for st in city.stops:
		var p: Vector2 = st[0]; var u: Vector2 = st[1]
		if city.blocked(p): continue
		xf.append(Transform3D(Basis(Vector3.UP, atan2(u.x, u.y)), Vector3(p.x, 0.06, p.y))); data.append(Color(STOP, 0.5, 0, 0))  # faces the driver
	kit_n = xf.size()
	if kit_n > 0: _mm(_kit(), xf, 110.0, data)

func _kit() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steel := Color("#3b4046"); var wood := Color("#6b5443"); var dark := Color("#24282c"); var green := Color("#2f4a40"); var pale := Color("#a9afb4")
	# piece, middle, size, colour, takes the instance's shade
	for b in [[BENCH, Vector3(0, 0.45, 0), Vector3(1.8, 0.06, 0.44), wood, 1.0], [BENCH, Vector3(0, 0.72, -0.22), Vector3(1.8, 0.34, 0.05), wood, 1.0],
		[BENCH, Vector3(-0.72, 0.22, 0), Vector3(0.07, 0.44, 0.42), steel, 0.0], [BENCH, Vector3(0.72, 0.22, 0), Vector3(0.07, 0.44, 0.42), steel, 0.0],
		[BIN, Vector3(0, 0.48, 0), Vector3(0.52, 0.96, 0.52), green, 1.0], [BIN, Vector3(0, 1.0, 0), Vector3(0.6, 0.09, 0.6), dark, 0.0], [BIN, Vector3(0, 0.78, 0.262), Vector3(0.34, 0.14, 0.02), Color("#0d0f11"), 0.0],
		[METER, Vector3(0, 0.55, 0), Vector3(0.06, 1.1, 0.06), steel, 0.0], [METER, Vector3(0, 1.24, 0), Vector3(0.17, 0.3, 0.13), dark, 0.6], [METER, Vector3(0, 1.3, 0.068), Vector3(0.11, 0.09, 0.01), pale, 0.0],
		[BOXES, Vector3(-0.5, 0.56, 0), Vector3(0.46, 0.94, 0.42), Color("#8a3236"), 0.7], [BOXES, Vector3(0.02, 0.56, 0), Vector3(0.46, 0.94, 0.42), Color("#2f4f78"), 0.7], [BOXES, Vector3(0.54, 0.56, 0), Vector3(0.46, 0.94, 0.42), Color("#3d6a5c"), 0.7],
		[BOXES, Vector3(-0.5, 0.74, 0.215), Vector3(0.34, 0.4, 0.01), pale, 0.0], [BOXES, Vector3(0.02, 0.74, 0.215), Vector3(0.34, 0.4, 0.01), pale, 0.0], [BOXES, Vector3(0.54, 0.74, 0.215), Vector3(0.34, 0.4, 0.01), pale, 0.0],
		[PLANTER, Vector3(0, 0.28, 0), Vector3(1.5, 0.56, 0.7), Color("#7d8489"), 1.0], [PLANTER, Vector3(0, 0.555, 0), Vector3(1.36, 0.03, 0.56), Color("#2d2721"), 0.0],
		[CABINET, Vector3(0, 0.62, 0), Vector3(0.8, 1.24, 0.42), Color("#5d6b66"), 1.0], [CABINET, Vector3(0, 1.26, 0), Vector3(0.86, 0.05, 0.48), steel, 0.0], [CABINET, Vector3(0, 0.62, 0.212), Vector3(0.02, 1.1, 0.01), dark, 0.0],
		[STOP, Vector3(0, 1.2, -0.03), Vector3(0.06, 2.4, 0.05), pale, 0.0]]:
		var bm := BoxMesh.new(); bm.size = b[2]; _piece(st, bm, Transform3D(Basis(), b[1]), b[0], b[3], b[4])
	for x in [-0.55, 0.0, 0.55]:  # a rack: three hoops
		var hoop := TorusMesh.new(); hoop.inner_radius = 0.30; hoop.outer_radius = 0.35; hoop.rings = 10; hoop.ring_segments = 4
		_piece(st, hoop, Transform3D(Basis(Vector3(0, 0, 1), PI / 2) * Basis.from_scale(Vector3(1.35, 1, 1)), Vector3(x, 0.38, 0)), RACK, pale, 0.4)
	for q in [Vector3(-0.42, 0.78, 0), Vector3(0.05, 0.85, 0.04), Vector3(0.46, 0.76, -0.04)]:
		var sm := SphereMesh.new(); sm.radius = 0.32; sm.height = 0.52; sm.radial_segments = 7; sm.rings = 4; _piece(st, sm, Transform3D(Basis(), q), PLANTER, Color("#3f5a35"), 1.0)
	for f in [[0.40, 0.0, Color("#c9ced2")], [0.365, 0.012, Color("#9c2226")]]:  # the octagon, no lettering: white rim, red face
		var oc := CylinderMesh.new(); oc.top_radius = f[0]; oc.bottom_radius = f[0]; oc.height = 0.02; oc.radial_segments = 8; oc.rings = 1
		_piece(st, oc, Transform3D(Basis(Vector3(1, 0, 0), PI / 2) * Basis(Vector3.UP, PI / 8), Vector3(0, 2.25, f[1])), STOP, f[2], 0.0)
	var m := ShaderMaterial.new(); m.shader = load("res://scripts/kit.gdshader"); st.set_material(m); return st.commit()

func _piece(st: SurfaceTool, mesh: PrimitiveMesh, t: Transform3D, kind: int, col: Color, shade: float) -> void:
	var a := mesh.get_mesh_arrays(); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var c := col.srgb_to_linear()
	for i in a[Mesh.ARRAY_INDEX]: st.set_color(c); st.set_uv(Vector2(kind, shade)); st.set_normal((t.basis.orthonormalized() * nn[i]).normalized()); st.add_vertex(t * v[i])

func build(city: Node) -> void:
	var cells := {}  # Vector2i -> {trees: [], lamps: []}
	var i := 0
	for p in city.kerb_pts:
		i += 1
		if Slice.due(): await Slice.rest()
		if city.blocked(p): continue
		var k := Vector2i(floori(p.x / CHUNK), floori(p.y / CHUNK))
		if not cells.has(k): cells[k] = {"trees": [], "lamps": []}
		var h := hash(Vector2i(roundi(p.x), roundi(p.y)))
		if h % 5 == 0: cells[k].lamps.append(p)
		elif h % 5 < 4: cells[k].trees.append(p)
	var trunk := _trunk(true)
	var crown := _canopy(); far_crown = _canopy(true)
	land = city; _wtrunk = _trunk(false); _wcrown = crown; _conifer = _fir(); _wnoise.seed = 7; _wnoise.frequency = 0.08
	var pole := CylinderMesh.new(); pole.top_radius = 0.06; pole.bottom_radius = 0.09; pole.height = 6.0; pole.radial_segments = 6; pole.rings = 1
	pole.material = _mat(Color("#2b2e33"))
	var head := BoxMesh.new(); head.size = Vector3(0.9, 0.12, 0.3)
	var hm := _mat(Color("#fff1c9")); hm.emission_enabled = true; hm.emission = Color("#ffe6a0"); hm.emission_energy_multiplier = 1.2; head.material = hm; lamp_mat = hm
	var n := 0
	for k in cells:
		if Slice.due(): await Slice.rest()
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
var far_crown: ArrayMesh   # the same crown at a fifth of the triangles, drawn past NEAR_LOD
const NEAR_LOD := 110.0     # full-detail crowns (and their shadows) only this close; the sun's shadows end at 120 m anyway
func _canopy(low := false) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blobs := [[Vector3(0, 1.3, 0), 1.5], [Vector3(1.0, 0.8, 0.35), 1.1], [Vector3(-0.9, 0.9, -0.45), 1.15], [Vector3(0.25, 0.7, -1.05), 1.0],
		[Vector3(-0.4, 0.75, 0.95), 1.0], [Vector3(-0.3, 2.3, 0.25), 1.0], [Vector3(0.65, 2.0, -0.4), 0.85], [Vector3(0.0, 0.2, 0.0), 1.05]]
	for b in blobs:
		if low and b[1] < 1.05: continue  # far away the small clusters vanish into the big ones
		var sm := SphereMesh.new(); sm.radius = b[1]; sm.height = b[1] * 1.7; sm.radial_segments = 6 if low else 9; sm.rings = 3 if low else 5
		var a := sm.get_mesh_arrays(); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for i in idx:
			var j := hash(Vector3i(roundi(v[i].x * 97.0), roundi(v[i].y * 97.0), roundi(v[i].z * 97.0)))  # same jitter on shared seam verts
			var q: Vector3 = v[i] * (0.86 + (j % 29) / 100.0) + b[0]
			st.set_normal(nn[i]); st.add_vertex(q)
	var m := ShaderMaterial.new(); m.shader = preload("res://scripts/foliage.gdshader")
	st.set_material(m); return st.commit()

## Trunk plus three limbs reaching up into the crown.
func _trunk(pit: bool) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var parts := [[0.12, 0.17, 2.6, Basis(), Vector3.ZERO], [0.05, 0.09, 1.7, Basis(Vector3(0, 0, 1), 0.6), Vector3(-0.35, 1.3, 0)],
		[0.05, 0.08, 1.5, Basis(Vector3(1, 0, 0), -0.55), Vector3(0, 1.2, 0.3)], [0.04, 0.08, 1.5, Basis(Vector3(0.7, 0, -0.7).normalized(), 0.65), Vector3(0.28, 1.15, 0.28)]]
	for p in parts:
		var cm := CylinderMesh.new(); cm.top_radius = p[0]; cm.bottom_radius = p[1]; cm.height = p[2]; cm.radial_segments = 6; cm.rings = 1
		var a := cm.get_mesh_arrays(); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var bs: Basis = p[3]; var off: Vector3 = p[4]
		for i in idx: st.set_color(Color("#54483f")); st.set_normal(bs * nn[i]); st.add_vertex(bs * v[i] + off)
	for ring in [] if not pit else [[0.66, -1.196, Color("#6a6f74")], [0.56, -1.192, Color("#2b2622")]]:  # the pit it grows from: a stone edge round dark soil, flat on the sidewalk
		var r: float = ring[0]; var y: float = ring[1]
		for q in [Vector3(-r, y, -r), Vector3(r, y, -r), Vector3(r, y, r), Vector3(-r, y, -r), Vector3(r, y, r), Vector3(-r, y, r)]: st.set_color(ring[2]); st.set_normal(Vector3.UP); st.add_vertex(q)
	st.set_material(City.paint(Color.WHITE, 2.4)); return st.commit()

func _multi(mesh: Mesh, pts: Array, y: float, vary: bool, k: Vector2i, tint := false) -> void:
	if pts.is_empty(): return
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = tint; mm.mesh = mesh; mm.instance_count = pts.size()
	var origin := Vector3((k.x + 0.5) * CHUNK, 0, (k.y + 0.5) * CHUNK)
	# a crown: the detailed one up close, the light one beyond, with the same instances written to both
	# (copying mm.buffer read it back from the GPU per chunk, and headless it came back the wrong size: 520 errors a run)
	var mm2: MultiMesh = null
	if tint and far_crown:
		mm2 = MultiMesh.new(); mm2.transform_format = MultiMesh.TRANSFORM_3D; mm2.use_colors = true; mm2.mesh = far_crown; mm2.instance_count = pts.size()
	for i in pts.size():
		var p: Vector2 = pts[i]; var h := hash(Vector2i(roundi(p.x * 3.0), roundi(p.y * 3.0)))
		var s := 0.8 + (h % 100) / 180.0 if vary else 1.0
		var b := Basis(Vector3.UP, (h % 628) / 100.0).scaled(Vector3(s, s, s))
		var xf := Transform3D(b, Vector3(p.x, y + (s - 1.0) * 1.2, p.y) - origin)
		mm.set_instance_transform(i, xf)
		if mm2: mm2.set_instance_transform(i, xf)
		if tint:
			var col := Color((h % 20) / 19.0, (h % 13) / 12.0, 0.0)  # foliage.gdshader: r picks cherry, g the green
			mm.set_instance_color(i, col)
			if mm2: mm2.set_instance_color(i, col)
	if mm2:
		var far := MultiMeshInstance3D.new(); far.multimesh = mm2; far.position = origin; far.visibility_range_begin = NEAR_LOD; far.visibility_range_end = SEE
		far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(far)
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.position = origin; mi.visibility_range_end = NEAR_LOD if tint and far_crown else (220.0 if vary else SEE);  # trunks hide in the crowns past 220 m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if vary else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
	# The real one is a 47 m geodesic ball of small triangular panels sitting on its 9 m base, so it rests there, not floats.
	var sw := at(49.2734, -123.1038)
	var ball := MeshInstance3D.new(); ball.mesh = _geodesic(23.5, 3); ball.position = sw + Vector3(0, 9.0 + 21.0, 0); add_child(ball)
	var sb := StaticBody3D.new(); var ss := CollisionShape3D.new(); var sph := SphereShape3D.new(); sph.radius = 23.5; ss.shape = sph; sb.add_child(ss); sb.position = ball.position; add_child(sb)
	var ring := CylinderMesh.new(); ring.top_radius = 16.0; ring.bottom_radius = 18.0; ring.height = 3.0; _solid(ring, Color("#6f7a84"), sw + Vector3(0, 10.0, 0))  # the collar it sits in

## A geodesic sphere: an icosahedron split `sub` times, every triangle flat-shaded with its own normal and a
## slightly different tint, so it glints panel by panel like Science World's steel skin.
func _geodesic(r: float, sub: int) -> ArrayMesh:
	var t := (1.0 + sqrt(5.0)) / 2.0
	var v := [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0), Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	var f := [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	var tris := []
	for tri in f: tris.append([v[tri[0]].normalized(), v[tri[1]].normalized(), v[tri[2]].normalized()])
	for k in sub:
		var nxt := []
		for tr in tris:
			var a: Vector3 = tr[0]; var b: Vector3 = tr[1]; var c: Vector3 = tr[2]
			var ab := (a + b).normalized(); var bc := (b + c).normalized(); var ca := (c + a).normalized()
			nxt += [[a, ab, ca], [b, bc, ab], [c, ca, bc], [ab, bc, ca]]
		tris = nxt
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var i := 0
	for tr in tris:
		var n: Vector3 = ((tr[1] - tr[0]).cross(tr[2] - tr[0])).normalized()
		if n.dot(tr[0]) < 0.0: n = -n; tr = [tr[0], tr[2], tr[1]]
		var shade := 0.86 + 0.14 * float(hash(i) % 7) / 6.0; i += 1
		for p in [tr[0], tr[2], tr[1]]: st.set_color(Color(shade, shade, shade * 1.02)); st.set_normal(n); st.add_vertex(p * r)
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.albedo_color = Color("#d4dbe2"); m.metallic = 0.85; m.roughness = 0.28
	st.set_material(m); return st.commit()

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

## Highway scenery (3.0): tall light standards every 80 m on a motorway's right shoulder, their heads lit at night
## with the street lamps, and BC's green guide signs every 1.4 km naming the next town ahead and how far it is in
## real kilometres (the corridor is half scale). towns: [[name, spot in this map]].
var hw_lights := 0
var hw_signs := []  # [Label3D text] for QA
func highway(city: Node, towns: Array, scale: float) -> void:
	var cells := {}
	for l in city.fwy_lights:
		var p: Vector2 = l[0]; var d: Vector2 = l[1]; var k := Vector2i(floori(p.x / CHUNK), floori(p.y / CHUNK))
		if not cells.has(k): cells[k] = []
		cells[k].append(Transform3D(Basis(Vector3.UP, atan2(-d.y, d.x)), Vector3(p.x, 0, p.y)))  # local +x points over the road
	var pole := CylinderMesh.new(); pole.top_radius = 0.09; pole.bottom_radius = 0.16; pole.height = 12.0; pole.radial_segments = 6; pole.rings = 1
	var arm := BoxMesh.new(); arm.size = Vector3(3.2, 0.12, 0.12)
	var head := BoxMesh.new(); head.size = Vector3(0.9, 0.18, 0.4)
	var grey := _mat(Color("#8c9196")); grey.metallic = 0.6; grey.roughness = 0.45
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(pole, 0, Transform3D(Basis(), Vector3(0, 6.0, 0))); st.append_from(arm, 0, Transform3D(Basis(), Vector3(1.5, 11.9, 0)))
	var pm := st.commit(); pm.surface_set_material(0, grey)
	head.material = lamp_mat if lamp_mat else _mat(Color("#fff1c9"))
	for k in cells:
		for m in [[pm, Vector3.ZERO], [head, Vector3(3.0, 11.8, 0)]]:
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = m[0]; mm.instance_count = cells[k].size()
			for i in cells[k].size(): mm.set_instance_transform(i, cells[k][i] * Transform3D(Basis(), m[1]))
			var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.visibility_range_end = 900.0; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)
		hw_lights += cells[k].size()
	if towns.is_empty(): print("highway ", hw_lights, " lights"); return
	var board := BoxMesh.new(); board.size = Vector3(6.4, 2.6, 0.12)
	var green := _mat(Color("#0d6b3c")); green.roughness = 0.5; board.material = green
	var post := BoxMesh.new(); post.size = Vector3(0.18, 5.6, 0.18); post.material = grey
	for sg in city.fwy_signs:
		var p: Vector2 = sg[0]; var d: Vector2 = sg[1]
		var best := ""; var bd := INF
		for t in towns:  # the nearest town ahead, within 40 degrees of the road's heading, past the next 1.5 km
			var v: Vector2 = t[1] - p; var dist := v.length()
			if dist * 2.0 > 1500.0 * 2.0 * scale and v.normalized().dot(d) > 0.77 and dist < bd: bd = dist; best = t[0]
		if best == "": continue
		var root := Node3D.new(); root.position = Vector3(p.x, 0, p.y); root.rotation.y = atan2(-d.x, -d.y)  # +z faces oncoming traffic
		add_child(root)
		for x in [-2.4, 2.4]:
			var pi3 := MeshInstance3D.new(); pi3.mesh = post; pi3.position = Vector3(x, 2.8, -0.12); pi3.visibility_range_end = 700.0; root.add_child(pi3)
		var bi := MeshInstance3D.new(); bi.mesh = board; bi.position = Vector3(0, 5.0, 0); bi.visibility_range_end = 700.0; root.add_child(bi)
		var l := Label3D.new(); l.font = load("res://assets/Anton.woff2"); l.font_size = 96; l.pixel_size = 0.012; l.modulate = Color(0.97, 0.98, 0.97)
		l.text = "%s  %d km" % [best.to_upper(), maxi(1, roundi(bd / scale / 1000.0))]; l.double_sided = false; l.position = Vector3(0, 5.0, 0.07)
		l.visibility_range_end = 450.0; root.add_child(l); hw_signs.append(l.text)
	print("highway ", hw_lights, " lights, ", hw_signs.size(), " signs: ", ", ".join(hw_signs.slice(0, 5)))

## Shop signs: the real names of the businesses around you, shown for the nearest ones only.
## Woods: trees on open land (fields, verges, yards, parks), streamed in WOOD-metre cells around the camera so the
## whole corridor can be wooded without building all of it. A slow noise sets the density: forest, copse or open
## field. Mostly conifers (this is BC), some broadleaf. Each cell is three MultiMeshes.
const WOOD := 250.0
const WOOD_SEE := 950.0
var land: Node                 # the city, for open_land()
var woods := {}                # Vector2i -> Node3D (or null: nothing grows there)
var wood_t := 0.0
var _conifer: ArrayMesh
var _wtrunk: ArrayMesh
var _wcrown: ArrayMesh
var _wnoise := FastNoiseLite.new()

func _woods(c: Vector2) -> void:
	var k0 := Vector2i(floori(c.x / WOOD), floori(c.y / WOOD)); var r := ceili(WOOD_SEE / WOOD)
	var want := []
	for gx in range(k0.x - r, k0.x + r + 1):
		for gz in range(k0.y - r, k0.y + r + 1):
			var d := Vector2((gx + 0.5) * WOOD, (gz + 0.5) * WOOD).distance_to(c)
			if d < WOOD_SEE: want.append([d, Vector2i(gx, gz)])
	want.sort_custom(func(x, y): return x[0] < y[0])
	var keep := {}
	for w in want: keep[w[1]] = true
	for k in woods.keys():
		if not keep.has(k):
			if woods[k] != null: woods[k].queue_free()
			woods.erase(k)
	var built := 0
	for w in want:
		if woods.has(w[1]): continue
		woods[w[1]] = _wood_cell(w[1]); built += 1
		if built >= 2: break  # a couple of cells a tick: no hitch while driving

func _wood_cell(k: Vector2i) -> Node3D:
	var d := clampf(_wnoise.get_noise_2d(k.x * 3.1, k.y * 3.1) * 0.5 + 0.5, 0.0, 1.0)
	var n := 3 + int(40.0 * smoothstep(0.45, 0.8, d))   # outside mapped forest: open field, a few trees, or a copse
	var firs := []; var broad := []
	for i in 90:   # mapped forest (OSM wood) takes every candidate; elsewhere the first n
		var h := absi(hash(Vector3i(k.x, k.y, i)))
		var p := Vector2((k.x + (h % 1000) / 1000.0) * WOOD, (k.y + ((h / 1000) % 1000) / 1000.0) * WOOD)
		if i >= n and not land.in_woods(p): continue
		if not land.open_land(p) or land.paved(p): continue  # no firs between the shops
		if h % 10 < 7: firs.append(p)
		else: broad.append(p)
	if firs.is_empty() and broad.is_empty(): return null
	var root := Node3D.new(); root.position = Vector3((k.x + 0.5) * WOOD, 0, (k.y + 0.5) * WOOD); add_child(root)
	_wood_mm(root, _conifer, firs, 0.0, true)
	_wood_mm(root, _wtrunk, broad, 1.3, false); _wood_mm(root, _wcrown, broad, 3.2, true)
	return root

func _wood_mm(root: Node3D, mesh: Mesh, pts: Array, y: float, tint: bool) -> void:
	if pts.is_empty(): return
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = tint; mm.mesh = mesh; mm.instance_count = pts.size()
	for i in pts.size():
		var p: Vector2 = pts[i]; var h := absi(hash(Vector2i(roundi(p.x * 3.0), roundi(p.y * 3.0))))
		var s := 0.75 + (h % 100) / 110.0
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, (h % 628) / 100.0).scaled(Vector3.ONE * s), Vector3(p.x, y * s, p.y) - root.position))
		if tint: mm.set_instance_color(i, Color(0.2 + (h % 7) / 40.0, (h % 13) / 12.0, 0.0) if mesh == _wcrown else Color.from_hsv(0.29 + (h % 9) / 200.0, 0.48, 0.30 + (h % 11) / 70.0))
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.visibility_range_end = WOOD_SEE; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; root.add_child(mi)  # woods are scenery past the shadow range

## A Douglas fir: three stacked cones on a short trunk, about 13 m tall at scale 1. Colour comes per tree.
func _fir() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tiers := [[2.6, 5.5, 2.0], [2.0, 4.6, 5.0], [1.3, 4.0, 8.2]]   # radius, height, base y
	for t in tiers:
		var cm := CylinderMesh.new(); cm.top_radius = 0.0; cm.bottom_radius = t[0]; cm.height = t[1]; cm.radial_segments = 8; cm.rings = 1
		var a := cm.get_mesh_arrays(); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for i in idx: st.set_color(Color.WHITE); st.set_normal(nn[i]); st.add_vertex(v[i] + Vector3(0, t[2] + t[1] * 0.5, 0))
	var tr := CylinderMesh.new(); tr.top_radius = 0.18; tr.bottom_radius = 0.3; tr.height = 2.4; tr.radial_segments = 6; tr.rings = 1
	var a2 := tr.get_mesh_arrays(); var v2: PackedVector3Array = a2[Mesh.ARRAY_VERTEX]; var n2: PackedVector3Array = a2[Mesh.ARRAY_NORMAL]; var i2: PackedInt32Array = a2[Mesh.ARRAY_INDEX]
	for i in i2: st.set_color(Color(0.9, 0.7, 0.55)); st.set_normal(n2[i]); st.add_vertex(v2[i] + Vector3(0, 1.2, 0))
	st.set_material(City.paint(Color.WHITE, 3.0)); return st.commit()

func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	if far: far.position = Vector3(cam.global_position.x, 0, cam.global_position.z)
	wood_t -= dt
	if land and wood_t <= 0.0: wood_t = 0.25; _woods(Vector2(cam.global_position.x, cam.global_position.z))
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
		var low := h < 18.0  # a school or church: smaller letters just under the roof line
		if low: letters = clampf(wl * 0.8 / (maxf(4.0, String(t[0]).length()) * 0.5), 0.5, 0.9)
		l.text = String(t[0]).to_upper(); l.pixel_size = letters / 96.0
		l.position = Vector3(spot.x, h - letters * 0.5 - 0.35 if low else h - letters * 1.1 - 1.0, spot.y); l.rotation.y = atan2(out.x, out.y); l.visible = true

# --- air traffic: airliners on the way into YVR, floatplanes over the harbour, a news helicopter ----------
# All built from primitives (no branding), flown on simple paths that follow the player like the gulls do.

var air: Array = []   # {node, kind, t, speed, a (path start), d (direction), r (circle radius), h, rotor}

func _plane(len: float, span: float, col: Color, floats := false) -> Node3D:
	var root := Node3D.new(); var m := _mat(col); var dark := _mat(col.darkened(0.45))
	var body := CapsuleMesh.new(); body.radius = len * 0.055; body.height = len; body.radial_segments = 10; body.rings = 2; body.material = m
	var b := MeshInstance3D.new(); b.mesh = body; b.rotation.x = PI / 2; root.add_child(b)  # nose toward -z, like everything else
	var wing := BoxMesh.new(); wing.size = Vector3(span, len * 0.015, len * 0.13); wing.material = m
	var w := MeshInstance3D.new(); w.mesh = wing; w.position = Vector3(0, -len * 0.01 if not floats else len * 0.04, -len * 0.04); root.add_child(w)
	var tail := BoxMesh.new(); tail.size = Vector3(span * 0.32, len * 0.012, len * 0.09); tail.material = m
	var tl := MeshInstance3D.new(); tl.mesh = tail; tl.position = Vector3(0, 0, len * 0.44); root.add_child(tl)
	var fin := BoxMesh.new(); fin.size = Vector3(len * 0.012, len * 0.16, len * 0.1); fin.material = dark
	var fn := MeshInstance3D.new(); fn.mesh = fin; fn.position = Vector3(0, len * 0.09, len * 0.44); root.add_child(fn)
	if floats:  # a floatplane: two pontoons on struts
		for side in [-1.0, 1.0]:
			var pm := CapsuleMesh.new(); pm.radius = len * 0.04; pm.height = len * 0.62; pm.material = _mat(Color("#e9e6df"))
			var p := MeshInstance3D.new(); p.mesh = pm; p.rotation.x = PI / 2; p.position = Vector3(side * span * 0.18, -len * 0.14, -len * 0.04); root.add_child(p)
	else:  # an airliner: two engines under the wings
		for side in [-1.0, 1.0]:
			var em := CylinderMesh.new(); em.top_radius = len * 0.03; em.bottom_radius = len * 0.03; em.height = len * 0.1; em.radial_segments = 8; em.material = dark
			var e := MeshInstance3D.new(); e.mesh = em; e.rotation.x = PI / 2; e.position = Vector3(side * span * 0.22, -len * 0.04, -len * 0.08); root.add_child(e)
	for mi in root.find_children("*", "MeshInstance3D", true, false): mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(root); return root

func _air_build() -> void:
	var liveries := [Color("#f4f5f7"), Color("#e9edf2"), Color("#dfe4ea")]
	for i in 3:  # airliners: 37 m long, 900 to 1500 m up, crossing the whole sky over a minute or two
		var n := _plane(37.0, 34.0, liveries[i])
		var trail := MeshInstance3D.new(); var tb := BoxMesh.new(); tb.size = Vector3(1.6, 0.8, 320.0)
		var tm := StandardMaterial3D.new(); tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; tm.albedo_color = Color(1, 1, 1, 0.35); tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tb.material = tm; trail.mesh = tb; trail.position.z = 180.0; trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; trail.visible = i == 0; n.add_child(trail)  # one of them is high enough to leave a contrail
		air.append({"node": n, "kind": "jet", "t": randf() * 6000.0, "speed": 70.0 + randf() * 20.0, "h": 900.0 + i * 260.0, "d": Vector2.from_angle(randf() * TAU), "a": Vector2.INF})
	for i in 2:  # floatplanes: 11 m, lazy circles 150 to 260 m up
		var fp := _plane(11.0, 15.0, [Color("#f2f2ee"), Color("#2f5d9e")][i], true)
		air.append({"node": fp, "kind": "float", "t": randf() * TAU, "speed": 0.05 + randf() * 0.02, "h": 150.0 + i * 110.0, "r": 500.0 + i * 260.0})
	var heli := _plane(12.0, 0.6, Color("#c8343a"), false)  # a stubby body; the rotor makes it a helicopter
	var rotor := MeshInstance3D.new(); var rb := BoxMesh.new(); rb.size = Vector3(11.0, 0.08, 0.35); rb.material = _mat(Color("#2a2c30")); rotor.mesh = rb; rotor.position.y = 1.1; heli.add_child(rotor)
	air.append({"node": heli, "kind": "heli", "t": randf() * TAU, "speed": 0.08, "h": 120.0, "r": 320.0, "rotor": rotor})

func _air(dt: float, c: Vector3) -> void:
	for a in air:
		var n: Node3D = a.node
		if a.kind == "jet":  # a straight pass over the player's part of town; a new line each time it leaves
			a.t += a.speed * dt
			if a.a == Vector2.INF or a.t > 6000.0:
				a.t = 0.0; a.d = Vector2.from_angle(randf() * TAU)
				a.a = Vector2(c.x, c.z) - a.d * 3000.0 + a.d.orthogonal() * randf_range(-900.0, 900.0)
			var p: Vector2 = a.a + a.d * a.t
			n.global_position = Vector3(p.x, a.h, p.y); n.rotation = Vector3(0, atan2(-a.d.x, -a.d.y), 0)
		else:  # circling: floatplanes bank a little, the helicopter hangs nose-down
			a.t += a.speed * dt
			var k := Vector3(c.x, 0, c.z); var ang: float = a.t
			n.global_position = k + Vector3(cos(ang) * a.r, a.h, sin(ang) * a.r)
			var tang := Vector2(-sin(ang), cos(ang))
			n.rotation = Vector3(-0.12 if a.kind == "heli" else 0.0, atan2(-tang.x, -tang.y), 0.0 if a.kind == "heli" else 0.25)
			if a.has("rotor"): (a.rotor as Node3D).rotation.y += dt * 28.0

# --- sky life: a flock of gulls wheeling over wherever you are ---------------

var gulls: Array = []        # [node, wing_l, wing_r, phase, radius, height, speed]
var _sky_t := 0.0

func _sky_life() -> void:  # (clouds are sky.gdshader's)
	var gm := _mat(Color("#f2f4f6"))
	for i in 14:
		var g := Node3D.new(); add_child(g)
		var body := MeshInstance3D.new(); var bm := CapsuleMesh.new(); bm.radius = 0.12; bm.height = 0.7; bm.material = gm; body.mesh = bm; body.rotation.x = PI / 2; g.add_child(body)
		var wings := []
		for side in [-1.0, 1.0]:
			var w := MeshInstance3D.new(); var wb := BoxMesh.new(); wb.size = Vector3(0.8, 0.03, 0.22); wb.material = gm; w.mesh = wb
			var pivot := Node3D.new(); g.add_child(pivot); pivot.add_child(w); w.position.x = side * 0.42; wings.append(pivot)
		gulls.append([g, wings[0], wings[1], randf() * TAU, 25.0 + randf() * 45.0, 22.0 + randf() * 30.0, 0.25 + randf() * 0.2])
	_air_build()

func _fly(dt: float, c: Vector3) -> void:
	_sky_t += dt
	_air(dt, c)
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
