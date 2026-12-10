extends Node3D
## Builds a city from map data in the web game's format (site/data/*.json, or osm.gd for anywhere on Earth):
## metres, +x east, +y south (Godot +z). Buildings become extruded, windowed blocks merged into chunks;
## roads get concrete sidewalks, asphalt and painted lines; parks, water and parking lots are flat polygons.
## Also answers "is this spot inside a building" and "what street is this" from small spatial grids.

const CHUNK := 250.0
const GRID := 50.0
const ROAD_W := {"trunk": 16.0, "primary": 14.0, "secondary": 12.0, "tertiary": 10.0, "residential": 8.0, "unclassified": 8.0,
	"living_street": 6.0, "service": 4.5, "pedestrian": 5.0, "footway": 1.8}
const FOOT := ["footway", "pedestrian"]
const SIDEWALK := 2.4          # concrete each side of every drivable, non-service road
## Flat layers, bottom to top. Gaps are a few cm so far-away layers never z-fight.
const Y_WATER := 0.015
const Y_PARK := 0.03
const Y_LOT := 0.045
const Y_WALK := 0.06
const Y_ROAD := 0.08
const Y_PAINT := 0.10
## Low and mid-rise walls: concretes, whites, bricks, slates. Towers: Vancouver's teal, blue and smoked glass.
const PALETTE := [Color("#c9ced3"), Color("#aeb5bc"), Color("#8f979f"), Color("#e4e7ea"), Color("#8e5446"), Color("#6d4038"),
	Color("#5f6b75"), Color("#a7b6b9"), Color("#4a4f55"), Color("#b9c4cc"), Color("#9c6a5c"), Color("#d3d9de")]
## Houses and walk-ups (under 12 m): West Coast siding, painted in muted heritage colours.
const HOUSE := [Color("#5e7a8c"), Color("#7d8f6a"), Color("#a3593f"), Color("#c9b26a"), Color("#4f6b5a"), Color("#8c4a4a"),
	Color("#6a7f99"), Color("#b8bcc0"), Color("#3f4f5f"), Color("#9a7a5a"), Color("#d9dcdf"), Color("#5a6a4a")]
const TOWER := [Color("#4d7480"), Color("#5d7489"), Color("#3f5566"), Color("#6f8f97"), Color("#8197a8"), Color("#2f3d48"), Color("#567d7a")]

var origin := Vector2.ZERO          # lat, lon of (0, 0)
var _blocks := {}                   # Vector2i -> Array[PackedVector2Array]
var _streets := {}                  # Vector2i -> Array[[Vector2, Vector2, String]]
var _drive := {}                    # Vector2i -> Array[[Vector2, Vector2]], drivable centrelines
var kerb_pts := PackedVector2Array()  # spots on the sidewalk just behind the kerb, every 16 m, clear of junctions: for trees and lamps
var _road_pts: Array[Vector2] = []  # midpoints of named drivable roads, for spawns and parked cars
var _wall_mat: ShaderMaterial
var named: Array = []                 # [name, sign spot Vector2, outward Vector2, height, wall length]: towers 18 m+ with a name
var _flat_mat: StandardMaterial3D
var stats := {}

func clear() -> void:
	for c in get_children(): c.queue_free()
	_blocks.clear(); _streets.clear(); _road_pts.clear(); _open_grid.clear(); named.clear(); kerb_pts = PackedVector2Array(); _drive.clear(); stats.clear()

func build(d: Dictionary) -> void:
	clear()
	if d.has("origin"): origin = Vector2(d.origin[0], d.origin[1])
	span = 10000.0
	for r in d.get("roads", []):
		for q in r.p: span = maxf(span, maxf(absf(q[0]), absf(q[1])))
	_wall_mat = ShaderMaterial.new(); _wall_mat.shader = load("res://scripts/building.gdshader")
	_flat_mat = StandardMaterial3D.new(); _flat_mat.vertex_color_use_as_albedo = true; _flat_mat.vertex_color_is_srgb = true
	_flat_mat.roughness = 0.92; _flat_mat.metallic_specular = 0.2
	_ground()
	_flats(d.get("water", []), Color("#2d5a78"), Y_WATER)
	_flats(d.get("parks", []), Color("#55804a"), Y_PARK)
	_flats(d.get("lots", []), Color("#4b5056"), Y_LOT)
	_roads(d.get("roads", []))
	_buildings(d.get("buildings", []))
	print("city ", stats)

func _key(x: float, z: float, size: float) -> Vector2i:
	return Vector2i(floori(x / size), floori(z / size))

var span := 10000.0  # furthest road from the origin, in metres: the ground plane covers it

func _ground() -> void:
	var m := MeshInstance3D.new(); var p := PlaneMesh.new(); p.size = Vector2(1, 1) * maxf(20000.0, span * 2.0 + 4000.0)  # covers the whole map, corridor included
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color("#5c6166"); mat.roughness = 1.0; mat.metallic_specular = 0.1; p.material = mat
	m.mesh = p; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m)
	var body := StaticBody3D.new(); var s := CollisionShape3D.new(); s.shape = WorldBoundaryShape3D.new(); body.add_child(s); add_child(body)

## Map polygon to points, dropping the closing duplicate and any near-duplicate neighbours (they break triangulation).
func _poly(src: Array) -> PackedVector2Array:
	var poly := PackedVector2Array()
	for p in src:
		var v := Vector2(p[0], p[1])
		if poly.is_empty() or poly[poly.size() - 1].distance_to(v) > 0.05: poly.append(v)
	while poly.size() > 2 and poly[0].distance_to(poly[poly.size() - 1]) < 0.05: poly.remove_at(poly.size() - 1)
	return poly

## Triangle indices for a polygon; self-touching footprints that the ear-clipper rejects fall back to their hull.
func _tris(poly: PackedVector2Array) -> Array:
	var idx := Geometry2D.triangulate_polygon(poly)
	if not idx.is_empty(): return [poly, idx]
	stats.fallback = stats.get("fallback", 0) + 1
	var hull := Geometry2D.convex_hull(poly)
	if hull.size() > 1: hull.remove_at(hull.size() - 1)
	return [hull, Geometry2D.triangulate_polygon(hull)]

func _flats(polys: Array, col: Color, y: float) -> void:
	var chunks := {}
	for src in polys:
		var poly := _poly(src)
		if poly.size() < 3: continue
		var t := _tris(poly); var pp: PackedVector2Array = t[0]; var idx: PackedInt32Array = t[1]
		if idx.is_empty(): continue
		var k := _key(pp[0].x, pp[0].y, CHUNK * 4)
		if not chunks.has(k): chunks[k] = PackedVector3Array()
		var v: PackedVector3Array = chunks[k]
		for i in range(0, idx.size(), 3):
			_tri(v, Vector3(pp[idx[i]].x, y, pp[idx[i]].y), Vector3(pp[idx[i + 1]].x, y, pp[idx[i + 1]].y), Vector3(pp[idx[i + 2]].x, y, pp[idx[i + 2]].y), Vector3.UP)
		chunks[k] = v
	for k in chunks: _flat_mesh(chunks[k], col)

func _flat_mesh(v: PackedVector3Array, col: Color) -> void:
	if v.is_empty(): return
	var n := PackedVector3Array(); n.resize(v.size()); n.fill(Vector3.UP)
	var c := PackedColorArray(); c.resize(v.size()); c.fill(col)
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = n; arr[Mesh.ARRAY_COLOR] = c
	var mesh := ArrayMesh.new(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); mesh.surface_set_material(0, _flat_mat)
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)

## Big flat layers (roads, sidewalks, paint) are split into chunks so the camera culls what it can't see.
func _chunked(v: PackedVector3Array, col: Color) -> void:
	var chunks := {}
	for i in range(0, v.size(), 3):
		var k := _key(v[i].x, v[i].z, CHUNK * 2)
		if not chunks.has(k): chunks[k] = PackedVector3Array()
		var c: PackedVector3Array = chunks[k]; c.append(v[i]); c.append(v[i + 1]); c.append(v[i + 2]); chunks[k] = c
	for k in chunks: _flat_mesh(chunks[k], col)

func _roads(roads: Array) -> void:
	var asphalt := PackedVector3Array(); var walk := PackedVector3Array(); var yellow := PackedVector3Array(); var white := PackedVector3Array()
	# Junctions: nodes that two or more drivable roads share. Paint stops short of them.
	var hits := {}
	for r in roads:
		if r.get("k", "residential") in FOOT: continue
		var seen := {}
		for p in r.p:
			var k := Vector2i(roundi(p[0] * 2.0), roundi(p[1] * 2.0))
			if not seen.has(k): seen[k] = true; hits[k] = hits.get(k, 0) + 1
	var junc := {}  # Vector2i (25 m cell) -> Array[Vector2]
	for k in hits:
		if hits[k] < 2: continue
		var p := Vector2(k) * 0.5; var c := _key(p.x, p.y, 25.0)
		if not junc.has(c): junc[c] = []
		junc[c].append(p)
	for r in roads:
		var kind: String = r.get("k", "residential")
		var foot := kind in FOOT
		var w: float = ROAD_W.get(kind, 2.5) if foot or kind == "service" else float(r.get("w", ROAD_W.get(kind, 8.0)))
		var pts := _poly(r.p)
		if pts.size() < 2: continue
		var name: String = r.get("n", "")
		var hw := w * 0.5
		var sw := hw + (SIDEWALK if not foot and kind != "service" else 0.0)
		var dist := 0.0  # distance along the road, so dashes keep their rhythm across short segments
		for i in pts.size() - 1:
			var a := pts[i]; var b := pts[i + 1]
			var len := a.distance_to(b)
			if len < 0.1: continue
			var dir := (b - a) / len; var nrm := dir.orthogonal()
			if not foot and kind != "service":
				for j in int(len / 16.0):
					var c := a + dir * (j + 0.5) * 16.0; var clear := true
					var ck := _key(c.x, c.y, 25.0)
					for ox in [-1, 0, 1]:
						for oy in [-1, 0, 1]:
							for jp in junc.get(ck + Vector2i(ox, oy), []):
								if c.distance_to(jp) < 14.0: clear = false
					if clear: kerb_pts.append(c + nrm * (hw + 1.1)); kerb_pts.append(c - nrm * (hw + 1.1))
			if foot:
				_quad(walk, a + nrm * hw, b + nrm * hw, b - nrm * hw, a - nrm * hw, Y_WALK)
			else:
				_quad(asphalt, a + nrm * hw, b + nrm * hw, b - nrm * hw, a - nrm * hw, Y_ROAD)
				if sw > hw: _quad(walk, a + nrm * sw, b + nrm * sw, b - nrm * sw, a - nrm * sw, Y_WALK)
				if i > 0: # fill the wedge a bend opens on its outer side
					var pa := pts[i - 1]
					if pa.distance_to(a) > 0.1:
						var n0 := (a - pa).normalized().orthogonal()
						if n0.dot(nrm) < 0.999:
							_fan(asphalt, a, n0, nrm, hw, Y_ROAD)
							if sw > hw: _fan(walk, a, n0, nrm, sw, Y_WALK)
				for c in _cells(a, b):
					if not _drive.has(c): _drive[c] = []
					_drive[c].append([a, b])
				if w >= 10.0: _paint(yellow, white, a, b, dir, nrm, len, dist, w, junc)
			dist += len
			if name != "" and not foot:
				var seg := [a, b, name]
				for k in _cells(a, b):
					if not _streets.has(k): _streets[k] = []
					_streets[k].append(seg)
				if kind in ["primary", "secondary", "tertiary", "residential"] and len > 20.0: _road_pts.append((a + b) * 0.5)
	_chunked(walk, Color("#7f8488"))
	_chunked(asphalt, Color("#363a3e"))
	_chunked(yellow, Color("#d9b23c"))
	_chunked(white, Color("#e4e6e8"))
	stats.road_tris = (walk.size() + asphalt.size() + yellow.size() + white.size()) / 3

func _fan(out: PackedVector3Array, c: Vector2, n0: Vector2, n1: Vector2, r: float, y: float) -> void:
	for s: float in [1.0, -1.0]:
		var A := Vector3(c.x, y, c.y); var p := c + n0 * r * s; var q := c + n1 * r * s
		_tri(out, A, Vector3(p.x, y, p.y), Vector3(q.x, y, q.y), Vector3.UP)

## Centre line (dashed yellow, or double solid on 14 m+ arterials) and white edge lines on 12 m+ roads,
## in 1.5 m steps so a run stops cleanly before each junction and restarts after it.
func _paint(yellow: PackedVector3Array, white: PackedVector3Array, a: Vector2, b: Vector2, dir: Vector2, nrm: Vector2, len: float, dist: float, w: float, junc: Dictionary) -> void:
	var clear_r := w * 0.5 + 5.0
	var near: Array = []
	var lo := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2.ONE * clear_r; var hi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2.ONE * clear_r
	for gx in range(floori(lo.x / 25.0), floori(hi.x / 25.0) + 1):
		for gz in range(floori(lo.y / 25.0), floori(hi.y / 25.0) + 1):
			for j in junc.get(Vector2i(gx, gz), []):
				var t: float = (j - a).dot(dir); var d: float = absf((j - a).dot(nrm))
				if d < clear_r:
					var half := sqrt(clear_r * clear_r - d * d); near.append(Vector2(t - half, t + half))
	var dbl := w >= 14.0; var edge := w >= 12.0
	var STEP := 1.5
	var run_c := -1.0; var run_e := -1.0
	var t := 0.0
	while t < len:
		var t1 := minf(t + STEP, len)
		var mid := (t + t1) * 0.5
		var free := true
		for iv in near:
			if mid > iv.x and mid < iv.y: free = false; break
		var dash := fmod(dist + t, 9.0) < 3.0
		var on_c := free and (dbl or dash); var on_e := free and edge
		if on_c and run_c < 0.0: run_c = t
		if not on_c and run_c >= 0.0: _centre(yellow, a, dir, nrm, run_c, t, dbl); run_c = -1.0
		if on_e and run_e < 0.0: run_e = t
		if not on_e and run_e >= 0.0: _edges(white, a, dir, nrm, run_e, t, w); run_e = -1.0
		t = t1
	if run_c >= 0.0: _centre(yellow, a, dir, nrm, run_c, len, dbl)
	if run_e >= 0.0: _edges(white, a, dir, nrm, run_e, len, w)

func _line(out: PackedVector3Array, a: Vector2, dir: Vector2, nrm: Vector2, t0: float, t1: float, off: float, hw: float) -> void:
	var p0 := a + dir * t0 + nrm * off; var p1 := a + dir * t1 + nrm * off
	_quad(out, p0 + nrm * hw, p1 + nrm * hw, p1 - nrm * hw, p0 - nrm * hw, Y_PAINT)

func _centre(out: PackedVector3Array, a: Vector2, dir: Vector2, nrm: Vector2, t0: float, t1: float, dbl: bool) -> void:
	if dbl: _line(out, a, dir, nrm, t0, t1, 0.14, 0.06); _line(out, a, dir, nrm, t0, t1, -0.14, 0.06)
	else: _line(out, a, dir, nrm, t0, t1, 0.0, 0.07)

func _edges(out: PackedVector3Array, a: Vector2, dir: Vector2, nrm: Vector2, t0: float, t1: float, w: float) -> void:
	var off := w * 0.5 - 0.5
	_line(out, a, dir, nrm, t0, t1, off, 0.06); _line(out, a, dir, nrm, t0, t1, -off, 0.06)

func _cells(a: Vector2, b: Vector2) -> Array:
	var out := {}
	var steps := int(ceil(a.distance_to(b) / GRID)) + 1
	for i in steps + 1:
		var p := a.lerp(b, float(i) / steps); out[_key(p.x, p.y, GRID)] = true
	return out.keys()

func _quad(v: PackedVector3Array, a: Vector2, b: Vector2, c: Vector2, d: Vector2, y: float) -> void:
	var A := Vector3(a.x, y, a.y); var B := Vector3(b.x, y, b.y); var C := Vector3(c.x, y, c.y); var D := Vector3(d.x, y, d.y)
	_tri(v, A, B, C, Vector3.UP); _tri(v, A, C, D, Vector3.UP)

## Godot treats clockwise triangles as front faces, so wind each one to face its normal.
func _tri(v: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	if (b - a).cross(c - a).dot(n) > 0.0: v.append(a); v.append(c); v.append(b)
	else: v.append(a); v.append(b); v.append(c)

## How many metres of drivable centreline run through a footprint.
func _road_inside(poly: PackedVector2Array) -> float:
	var lo := poly[0]; var hi := poly[0]
	for p in poly: lo = lo.min(p); hi = hi.max(p)
	var seen := {}; var total := 0.0
	for gx in range(floori(lo.x / GRID), floori(hi.x / GRID) + 1):
		for gz in range(floori(lo.y / GRID), floori(hi.y / GRID) + 1):
			for s in _drive.get(Vector2i(gx, gz), []):
				var id := str(s[0], s[1])
				if seen.has(id): continue
				seen[id] = true
				for piece in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([s[0], s[1]]), poly):
					for i in piece.size() - 1: total += piece[i].distance_to(piece[i + 1])
	return total

func _buildings(list: Array) -> void:
	var chunks := {}  # Vector2i -> [verts, normals, colors, uvs, collision]
	var rng := RandomNumberGenerator.new(); rng.seed = 604
	for b in list:
		var poly := _poly(b.p)
		if poly.size() < 3: continue
		var h: float = max(float(b.get("h", 9.0)), 3.0)
		var seed := rng.randf()
		var pick := rng.randi()
		var area := 0.0
		for i in poly.size(): area += poly[i].cross(poly[(i + 1) % poly.size()])
		if absf(area) < 4.0: stats.tiny = stats.get("tiny", 0) + 1; continue
		# A low footprint sitting across a street (canopies, mis-tagged bridges) would wall the road off.
		if h < 40.0 and _road_inside(poly) > 12.0: stats.over_road = stats.get("over_road", 0) + 1; continue
		var cx := Vector2.ZERO
		for p in poly: cx += p
		cx /= poly.size()
		var k := _key(cx.x, cx.y, CHUNK)
		if not chunks.has(k): chunks[k] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector2Array(), PackedVector3Array(), PackedVector2Array()]
		var ch: Array = chunks[k]
		var col: Color = (TOWER[pick % TOWER.size()] if h > 40.0 else (HOUSE[pick % HOUSE.size()] if h < 12.0 else PALETTE[pick % PALETTE.size()]))
		var verts: PackedVector3Array = ch[0]; var norms: PackedVector3Array = ch[1]; var cols: PackedColorArray = ch[2]; var uvs: PackedVector2Array = ch[3]; var coll: PackedVector3Array = ch[4]; var edges: PackedVector2Array = ch[5]
		var n0 := verts.size()
		var nm: String = String(b.get("n", "")).split(" - ")[0].strip_edges()
		if nm != "" and h >= 18.0:  # its name goes on the longest wall
			var bi := 0; var bl := 0.0
			for i in poly.size():
				var l := poly[i].distance_to(poly[(i + 1) % poly.size()])
				if l > bl: bl = l; bi = i
			var ea := poly[bi]; var ec := poly[(bi + 1) % poly.size()]; var ee := ec - ea
			var o2 := Vector2(ee.y, -ee.x).normalized() * (-1.0 if area > 0.0 else 1.0)
			named.append([nm, (ea + ec) * 0.5 + o2 * 0.3, o2, h, bl])
		for i in poly.size():
			var a := poly[i]; var c := poly[(i + 1) % poly.size()]
			var e := (c - a)
			if e.length() < 0.05: continue
			var out := Vector3(e.y, 0, -e.x).normalized() * (-1.0 if area > 0.0 else 1.0)
			var A := Vector3(a.x, 0, a.y); var C := Vector3(c.x, 0, c.y); var Ah := A + Vector3(0, h, 0); var Ch := C + Vector3(0, h, 0)
			var m := verts.size()
			_tri(verts, A, C, Ch, out); _tri(verts, A, Ch, Ah, out)
			for j in verts.size() - m: norms.append(out)
			# UV2 for the facade shader: metres along this wall, and its length plus 1000 per inside corner
			# (1000 = the start corner is concave, 2000 = the end one), for corner shadows and window margins.
			var pv := poly[(i - 1 + poly.size()) % poly.size()]; var pn := poly[(i + 2) % poly.size()]
			var cs := 1.0 if (a - pv).cross(e) * area < 0.0 else 0.0
			var ce := 1.0 if e.cross(pn - c) * area < 0.0 else 0.0
			var el := minf(e.length(), 999.0); var ed := e / e.length()
			for j in range(m, verts.size()): edges.append(Vector2(Vector2(verts[j].x - a.x, verts[j].z - a.y).dot(ed), el + 1000.0 * cs + 2000.0 * ce))
			for j in range(m, verts.size()): coll.append(verts[j])
		var t := _tris(poly); var pp: PackedVector2Array = t[0]; var idx: PackedInt32Array = t[1]
		var m2 := verts.size()
		for i in range(0, idx.size(), 3):
			_tri(verts, Vector3(pp[idx[i]].x, h, pp[idx[i]].y), Vector3(pp[idx[i + 1]].x, h, pp[idx[i + 1]].y), Vector3(pp[idx[i + 2]].x, h, pp[idx[i + 2]].y), Vector3.UP)
		for j in verts.size() - m2: norms.append(Vector3.UP); edges.append(Vector2(-1.0, 0.0))
		for j in verts.size() - n0: cols.append(col); uvs.append(Vector2(seed, h))
		var r := 0.0
		for p in poly: r = max(r, p.distance_to(cx))
		for gx in range(floori((cx.x - r) / GRID), floori((cx.x + r) / GRID) + 1):
			for gz in range(floori((cx.y - r) / GRID), floori((cx.y + r) / GRID) + 1):
				var g := Vector2i(gx, gz)
				if not _blocks.has(g): _blocks[g] = []
				_blocks[g].append(poly)
	for k in chunks:
		var ch: Array = chunks[k]
		var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = ch[0]; arr[Mesh.ARRAY_NORMAL] = ch[1]; arr[Mesh.ARRAY_COLOR] = ch[2]; arr[Mesh.ARRAY_TEX_UV] = ch[3]; arr[Mesh.ARRAY_TEX_UV2] = ch[5]
		var mesh := ArrayMesh.new(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); mesh.surface_set_material(0, _wall_mat)
		var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.visibility_range_end = 1800.0; add_child(mi)
		var body := StaticBody3D.new(); var cs := CollisionShape3D.new(); var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true; shape.set_faces(ch[4]); cs.shape = shape; body.add_child(cs); add_child(body)

func set_view(d: float) -> void:
	for c in get_children():
		if c is MeshInstance3D and c.visibility_range_end > 0.0: c.visibility_range_end = d

func blocked(p: Vector2) -> bool:
	for poly in _blocks.get(_key(p.x, p.y, GRID), []):
		if Geometry2D.is_point_in_polygon(p, poly): return true
	return false

func street(p: Vector2) -> String:
	var best := ""; var bd := 40.0
	var k := _key(p.x, p.y, GRID)
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			for s in _streets.get(k + Vector2i(dx, dz), []):
				var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, s[0], s[1]))
				if d < bd: bd = d; best = s[2]
	return best

# Spot lookups run every second for spawns, so they search the 50 m grid outward from p instead of the whole city.
# Anything in ring k+1 is at least k * GRID away, so a search can stop once its best is closer than that.
var _open_grid := {}   # Vector2i -> Array[Vector2]: road points not inside a building

func _open() -> Dictionary:
	if _open_grid.is_empty():
		for q in _road_pts:
			if blocked(q): continue
			var k := _key(q.x, q.y, GRID)
			if not _open_grid.has(k): _open_grid[k] = []
			_open_grid[k].append(q)
	return _open_grid

## The cells at Chebyshev distance k around c.
func _ring(c: Vector2i, k: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if k == 0: out.append(c); return out
	for i in range(-k, k + 1):
		out.append(c + Vector2i(i, -k)); out.append(c + Vector2i(i, k))
		if i != -k and i != k: out.append(c + Vector2i(-k, i)); out.append(c + Vector2i(k, i))
	return out

## Nearest point on a named road that isn't inside a building: where people and cars spawn.
func open_spot(p: Vector2) -> Vector2:
	var g := _open(); var c := _key(p.x, p.y, GRID); var best := p; var bd := INF
	for k in 80:
		for cell in _ring(c, k):
			for q in g.get(cell, []):
				var d: float = q.distance_squared_to(p)
				if d < bd: bd = d; best = q
		if bd <= pow(k * GRID, 2): break
	return best

func road_points_near(p: Vector2, r: float) -> Array[Vector2]:
	var g := _open(); var out: Array[Vector2] = []
	var lo := _key(p.x - r, p.y - r, GRID); var hi := _key(p.x + r, p.y + r, GRID)
	for gx in range(lo.x, hi.x + 1):
		for gz in range(lo.y, hi.y + 1):
			for q in g.get(Vector2i(gx, gz), []):
				if q.distance_to(p) < r: out.append(q)
	return out

## Direction of the nearest drivable centreline at p.
func drive_dir(p: Vector2) -> Vector2:
	var c := _key(p.x, p.y, GRID); var bd := INF; var dir := Vector2.RIGHT
	for k in 40:
		for cell in _ring(c, k):
			for s in _drive.get(cell, []):
				var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, s[0], s[1]))
				if d < bd: bd = d; dir = (s[1] - s[0]).normalized()
		if bd <= k * GRID: break
	return dir
