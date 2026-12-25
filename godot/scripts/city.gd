extends Node3D
## Builds a city from map data in the web game's format (site/data/*.json, or osm.gd for anywhere on Earth):
## metres, +x east, +y south (Godot +z). Buildings become extruded, windowed blocks merged into chunks;
## roads get concrete sidewalks, asphalt and painted lines; parks, water and parking lots are flat polygons.
## Also answers "is this spot inside a building" and "what street is this" from small spatial grids.

const Slice := preload("res://scripts/slice.gd")
const CHUNK := 250.0
const GRID := 50.0
const WET_GRID := 250.0   # water polygons can be whole bays: a coarse grid keeps the index small
const ROAD_W := {"trunk": 16.0, "primary": 14.0, "secondary": 12.0, "tertiary": 10.0, "residential": 8.0, "unclassified": 8.0,
	"living_street": 6.0, "service": 4.5, "pedestrian": 5.0, "footway": 1.8}
const FOOT := ["footway", "pedestrian"]
const HALLS := ["Waterfront Station"]   # buildings you can walk into: a shell with doorways and a furnished hall inside
const FREEWAY := ["motorway", "motorway_link", "trunk_link"]
const SIDEWALK := 2.4          # concrete each side of every drivable, non-service road
## Flat layers, bottom to top. Gaps are a few cm so far-away layers never z-fight.
const Y_FIELD := 0.008
const Y_WATER := 0.015
const Y_PARK := 0.03
const Y_LOT := 0.045
const Y_WALK := 0.06
const Y_ROAD := 0.08
## Low and mid-rise walls: concretes, whites, slates, muted greens and blues (brick comes from building.gdshader).
## Towers: Vancouver's teal, blue and smoked glass.
const PALETTE := [Color("#c3c8cd"), Color("#a6adb4"), Color("#8b949c"), Color("#d8dcdf"), Color("#7d6a68"), Color("#6b5f60"),
	Color("#5f6b75"), Color("#9dabaf"), Color("#565c63"), Color("#b1bbc2"), Color("#86797a"), Color("#c9cfd4"), Color("#77858a"), Color("#6f7d74")]
## Houses and walk-ups (under 12 m): West Coast siding, painted in muted heritage colours.
const HOUSE := [Color("#64798a"), Color("#7c8873"), Color("#86594d"), Color("#8f9a92"), Color("#566b60"), Color("#76555a"),
	Color("#6f8093"), Color("#b4b9be"), Color("#475462"), Color("#878d93"), Color("#d2d6d9"), Color("#626d58"), Color("#a3b0b8"), Color("#5a5f66")]
const ROOF := [Color("#3a3d42"), Color("#4a3c34"), Color("#2f3438"), Color("#55524c"), Color("#3d4a45"), Color("#5a4038")]  # asphalt shingles
const TOWER := [Color("#4d7480"), Color("#5d7489"), Color("#3f5566"), Color("#6f8f97"), Color("#8197a8"), Color("#2f3d48"), Color("#567d7a")]

var origin := Vector2.ZERO          # lat, lon of (0, 0)
var _blocks := {}                   # Vector2i -> Array[PackedVector2Array]
var _streets := {}                  # Vector2i -> Array[[Vector2, Vector2, String]]
var _forest := {}                   # Vector2i (WET_GRID cell) -> forest polygons, for in_woods()
var _wet := {}                      # Vector2i (GRID cell) -> water polygons touching it, for open_land()
var _drive := {}                    # Vector2i -> Array[[Vector2, Vector2, float]], drivable centrelines and half width, sidewalk included
var fwy_lights := []  # [spot, dir] every 80 m on a motorway's right shoulder, for props.highway()
var fwy_signs := []   # [spot, dir] every 1.4 km of motorway, on the right shoulder: green signs to the next town
var kerb_pts := PackedVector2Array()  # spots on the sidewalk just behind the kerb, every 16 m, clear of junctions: for trees and lamps
var big_kerb := []  # the same along primary, secondary and trunk roads: [kerb point, outward normal], for gas stations
var _road_pts: Array[Vector2] = []  # midpoints of named drivable roads, for spawns and parked cars
var _wall_mat: ShaderMaterial
var named: Array = []                 # [name, sign spot Vector2, outward Vector2, height, wall length]: towers 18 m+ with a name, and Brookswood's low landmarks
var brookswood := false               # this map is Brookswood: its schools, churches and halls wear their names
var _flat_mat: ShaderMaterial
var stats := {}

func clear() -> void:
	for c in get_children(): c.queue_free()
	_blds.clear(); _live.clear(); _feet.clear(); _todo.clear(); _at = Vector2i.MAX
	_blocks.clear(); _wet.clear(); _forest.clear(); _streets.clear(); _road_pts.clear(); _open_grid.clear(); named.clear(); kerb_pts = PackedVector2Array(); _drive.clear(); stats.clear()

func build(d: Dictionary) -> void:
	clear()
	if d.has("origin"): origin = Vector2(d.origin[0], d.origin[1])
	brookswood = origin.is_equal_approx(Vector2(49.0757, -122.6688)) and not d.has("scale")  # the half-scale corridor shares this origin
	span = 10000.0
	for r in d.get("roads", []):
		if Slice.due(): await Slice.rest()
		for q in r.p: span = maxf(span, maxf(absf(q[0]), absf(q[1])))
	_wall_mat = ShaderMaterial.new(); _wall_mat.shader = load("res://scripts/building.gdshader")
	_flat_mat = paint()
	_ground()
	_mask(d)
	await _flats(d.get("fields", []), Color("#606b45"), Y_FIELD)   # farms, meadows, golf courses: a lighter, yellower green
	await _flats(d.get("woods", []), Color("#334229"), Y_FIELD)    # forest floor, dark under the trees props.gd plants
	_forest.clear()
	for src in d.get("woods", []):
		_index(_poly(src), _forest)
		if Slice.due(): await Slice.rest()
	await _flats(d.get("water", []), Color("#2d5a78"), Y_WATER, _water_mat())
	_wet.clear()
	for src in d.get("water", []):
		_index(_poly(src), _wet)
		if Slice.due(): await Slice.rest()
	await _flats(d.get("parks", []), Color("#55804a"), Y_PARK, _lawn)
	_street_mat = ShaderMaterial.new(); _street_mat.shader = load("res://scripts/street.gdshader")
	await _flats(d.get("lots", []), Color("#4b5056"), Y_LOT, _street_mat)   # no UVs: street.gdshader's bare asphalt
	var t0 := Time.get_ticks_msec(); await _roads(d.get("roads", [])); stats.roads_ms = Time.get_ticks_msec() - t0
	_port_mann(d.get("roads", []))
	await _buildings(d.get("buildings", []))
	print("city ", stats)

func _key(x: float, z: float, size: float) -> Vector2i:
	return Vector2i(floori(x / size), floori(z / size))

var span := 10000.0  # furthest road from the origin, in metres: the ground plane covers it

## One plain colour from the mesh's vertices or instances, the same in both renderers.
static func paint(tone := Color.WHITE, shy := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = preload("res://scripts/paint.gdshader")
	m.set_shader_parameter("tone", Vector3(tone.r, tone.g, tone.b)); m.set_shader_parameter("shy", shy); return m

func _ground() -> void:
	var m := MeshInstance3D.new(); var p := PlaneMesh.new(); p.size = Vector2(1, 1) * maxf(20000.0, span * 2.0 + 4000.0)  # covers the whole map, corridor included
	_land = ShaderMaterial.new(); _land.shader = load("res://scripts/ground.gdshader"); p.material = _land  # grass, not grey: fields, lawns and verges
	_lawn = ShaderMaterial.new(); _lawn.shader = _land.shader  # parks: greener, and never paved
	_lawn.set_shader_parameter("lush", Vector3(0.247, 0.353, 0.204)); _lawn.set_shader_parameter("dry", Vector3(0.337, 0.400, 0.255))
	m.mesh = p; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m)
	var body := StaticBody3D.new(); var s := CollisionShape3D.new(); s.shape = WorldBoundaryShape3D.new(); body.add_child(s); add_child(body)

var _land: ShaderMaterial
var _lawn: ShaderMaterial
var _paving: Image            # one byte a pixel: where the ground is slabs, for ground.gdshader and paved()
var _paving_at := Vector2.ZERO
var _paving_m := 10.0         # metres a pixel
## Paved land: within 32 m of a shop, a bar, a bank..., and round buildings of 24 m and up. The corridor has neither.
func _mask(d: Dictionary) -> void:
	_paving = null
	if d.has("scale"): return
	var lo := Vector2(INF, INF); var hi := Vector2(-INF, -INF); var discs := []  # [x, z, radius]
	for p in d.get("pois", []):
		if not String(p[2]) in ["park", "school", "church", "place_of_worship", "playground"]: discs.append(Vector3(p[0], p[1], 32.0))
	for b in d.get("buildings", []):
		if float(b.get("h", 9.0)) < 24.0: continue
		var c := Vector2.ZERO; var r := 0.0
		for q in b.p: c += Vector2(q[0], q[1])
		c /= b.p.size()
		for q in b.p: r = maxf(r, c.distance_to(Vector2(q[0], q[1])))
		discs.append(Vector3(c.x, c.y, minf(r, 60.0) + 14.0))
	if discs.is_empty(): return
	for q: Vector3 in discs: lo = lo.min(Vector2(q.x - q.z, q.y - q.z)); hi = hi.max(Vector2(q.x + q.z, q.y + q.z))
	_paving_m = maxf(10.0, maxf(hi.x - lo.x, hi.y - lo.y) / 700.0); _paving_at = lo - Vector2.ONE * _paving_m * 2.0
	var size := Vector2i(((hi - lo) / _paving_m).ceil()) + Vector2i(4, 4); var px := PackedByteArray(); px.resize(size.x * size.y)
	for q: Vector3 in discs:
		var c := (Vector2(q.x, q.y) - _paving_at) / _paving_m - Vector2(0.5, 0.5); var r := q.z / _paving_m
		for y in range(maxi(0, ceili(c.y - r)), mini(size.y - 1, floori(c.y + r)) + 1):
			var half := sqrt(maxf(0.0, r * r - (y - c.y) * (y - c.y)))
			for x in range(maxi(0, ceili(c.x - half)), mini(size.x - 1, floori(c.x + half)) + 1): px[y * size.x + x] = 255
	_paving = Image.create_from_data(size.x, size.y, false, Image.FORMAT_L8, px)
	_land.set_shader_parameter("paved", ImageTexture.create_from_image(_paving))
	_land.set_shader_parameter("paved_box", Vector4(_paving_at.x, _paving_at.y, 1.0 / (size.x * _paving_m), 1.0 / (size.y * _paving_m)))
	stats.paving = "%dx%d" % [size.x, size.y]

## Is the open ground at p slabs (shops, towers) and not grass?
func paved(p: Vector2) -> bool:
	if _paving == null: return false
	var q := Vector2i(((p - _paving_at) / _paving_m).floor())
	return q.x >= 0 and q.y >= 0 and q.x < _paving.get_width() and q.y < _paving.get_height() and _paving.get_pixelv(q).r > 0.5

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

func _water_mat() -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = preload("res://scripts/water.gdshader"); return m

func _flats(polys: Array, col: Color, y: float, mat: Material = null) -> void:
	var chunks := {}
	for src in polys:
		if Slice.due(): await Slice.rest()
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
	for k in chunks:
		_flat_mesh(chunks[k], col, mat)
		if Slice.due(): await Slice.rest()

func _flat_mesh(v: PackedVector3Array, col: Color, mat: Material = null) -> void:
	if v.is_empty(): return
	var n := PackedVector3Array(); n.resize(v.size()); n.fill(Vector3.UP)
	var c := PackedColorArray(); c.resize(v.size()); c.fill(col)
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = n; arr[Mesh.ARRAY_COLOR] = c
	var mesh := ArrayMesh.new(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); mesh.surface_set_material(0, mat if mat else _flat_mat)
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)

## Big flat layers (roads, sidewalks, paint) are split into chunks so the camera culls what it can't see.
func _chunked(v: PackedVector3Array, col: Color) -> void:
	var chunks := {}
	for i in range(0, v.size(), 3):
		if i % 3072 == 0 and Slice.due(): await Slice.rest()
		var k := _key(v[i].x, v[i].z, CHUNK * 2)
		if not chunks.has(k): chunks[k] = PackedVector3Array()
		var c: PackedVector3Array = chunks[k]; c.append(v[i]); c.append(v[i + 1]); c.append(v[i + 2]); chunks[k] = c
	for k in chunks:
		_flat_mesh(chunks[k], col)
		if Slice.due(): await Slice.rest()

const RANK := {"trunk": 4, "primary": 4, "primary_link": 3, "secondary": 3, "secondary_link": 3, "tertiary": 2, "tertiary_link": 2}
const CORNER := 3.5            # radius of the kerb round a street corner
var _strips := {}              # Vector2i -> [vertices, UV, UV2, indices] while _roads() runs
var street_quads := 0
var crosswalks := 0            # painted, for QA
var corners := {}              # Vector2i (0.5 m) of a junction -> [[spot behind the rounded kerb, way out from the junction]]
var lights := {}               # Vector2i (GRID cell) -> [[junction, its corners]] where big streets meet: these get traffic signals
var stops := []                # [spot, way the driver comes from] where a side street meets a big one: these get stop signs

## Streets as strips for street.gdshader: [kind, code] and metres across and along on every corner, so the shader knows
## where each pixel sits on its road and paints lanes, stop bars and crosswalks itself. Alleys lie under the sidewalk,
## which carries on across them; at a junction the asphalt covers both sidewalks and the corners are rounded off.
func _roads(roads: Array) -> void:
	_strips.clear(); corners.clear(); lights.clear(); stops.clear(); crosswalks = 0; street_quads = 0
	var deck := PackedVector3Array()  # bridges: a concrete fascia under the edge and a parapet on each side
	var hits := {}
	for r in roads:
		if Slice.due(): await Slice.rest()
		if r.get("k", "residential") in FOOT: continue
		var seen := {}
		for p in r.p:
			var k := _node(p)
			if not seen.has(k): seen[k] = true; hits[k] = hits.get(k, 0) + 1
	var fwy_run := 0.0  # motorway distance so far, across ways, so short ways still get their share of signs
	var junc := {}  # Vector2i (25 m cell) -> Array[Vector2]
	for k in hits:
		if hits[k] < 2: continue
		var p := Vector2(k) * 0.5; var c := _key(p.x, p.y, 25.0)
		if not junc.has(c): junc[c] = []
		junc[c].append(p)
	var nodes: Dictionary = await _junctions(roads, hits)
	for r in roads:
		if Slice.due(): await Slice.rest()
		var kind: String = r.get("k", "residential")
		var foot := kind in FOOT
		var w: float = ROAD_W.get(kind, 2.5) if foot or kind == "service" else float(r.get("w", ROAD_W.get(kind, 8.0)))
		var pts := _poly(r.p)
		if pts.size() < 2: continue
		var name: String = r.get("n", "")
		var hw := w * 0.5
		var fwy := kind in FREEWAY
		var sw := hw + (SIDEWALK if not foot and kind != "service" and not fwy else 0.0)  # freeways have shoulders and barriers, not sidewalks
		var dist := 0.0  # distance along the road, so dashes keep their rhythm across short segments
		var bridge: bool = int(r.get("layer", 0)) > 0 and not foot
		var h := float(absi(hash(name + kind)) % 64) / 64.0  # two streets never lie at quite the same height
		var y := (Y_WALK - 0.003 if foot else Y_WALK - 0.008) if foot or kind == "service" else Y_ROAD + 0.0005 * hw + 0.004 * h
		var zones: Array = [] if foot or kind == "service" else _zones(r, pts, w, nodes)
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
					if clear and kind in ["primary", "secondary", "trunk"]: big_kerb.append([c + nrm * (hw + 1.1), nrm]); big_kerb.append([c - nrm * (hw + 1.1), -nrm])
			if foot: _strip(a, dir, hw, -hw, 0.0, len, dist, y, 3.0, 3.0, hw)
			else:
				if zones.is_empty(): _strip(a, dir, hw, -hw, 0.0, len, dist, y, 0.0, 0.0, hw)
				for z in zones:
					var s0: float = maxf(z[0], dist); var s1: float = minf(z[1], dist + len)
					if s1 - s0 < 0.01: continue
					var span_z: float = z[1] - z[0]
					_strip(a, dir, hw, -hw, s0 - dist, s1 - dist, dist, y, lerpf(z[3], z[4], (s0 - z[0]) / span_z), lerpf(z[3], z[4], (s1 - z[0]) / span_z), z[2])
				if sw > hw:
					var yw := Y_WALK + 0.006 * h
					_strip(a, dir, sw, hw, 0.0, len, dist, yw, 2.0, 2.0, hw); _strip(a, dir, -hw, -sw, 0.0, len, dist, yw, 2.0, 2.0, hw)
				if i > 0: # fill the wedge a bend opens on its outer side
					var pa := pts[i - 1]
					if pa.distance_to(a) > 0.1:
						var n0 := (a - pa).normalized().orthogonal()
						if n0.dot(nrm) < 0.999:
							var lm := _lanes(r, w); var bare: bool = kind == "service" or nodes.has(_node([a.x, a.y]))
							_bend(a, n0, nrm, 0.0, hw, dist, y, 0.0 if bare else 1.0, hw if bare else hw + 32.0 * lm.x + 512.0 * lm.y)
							if sw > hw: _bend(a, n0, nrm, hw, sw, dist, Y_WALK + 0.006 * h, 2.0, hw)
				for c in _cells(a, b):
					if not _drive.has(c): _drive[c] = []
					_drive[c].append([a, b, sw])
				if fwy and not bridge and kind == "motorway":  # jersey barriers both sides, broken where ramps meet
					for s2: float in [1.0, -1.0]: _barrier(deck, a, b, dir, nrm * s2, hw + 0.9, len, junc)
					var t := 80.0 * ceilf(fwy_run / 80.0)
					while t < fwy_run + len:
						fwy_lights.append([a + dir * (t - fwy_run) - nrm * (hw + 2.6), dir]); t += 80.0
					if int((fwy_run + 700.0) / 1400.0) != int((fwy_run + len + 700.0) / 1400.0) and len > 30.0:
						fwy_signs.append([a + dir * (len * 0.5) - nrm * (hw + 4.0), dir])
					fwy_run += len
				if bridge:
					var e := sw + 0.25
					for s: float in [1.0, -1.0]:
						_wall(deck, a + nrm * e * s, b + nrm * e * s, -1.6, Y_ROAD + 1.0)       # fascia and parapet, outer face
						_wall(deck, a + nrm * (e - 0.35) * s, b + nrm * (e - 0.35) * s, Y_ROAD, Y_ROAD + 1.0)  # parapet, inner face
						_quad(deck, a + nrm * e * s, b + nrm * e * s, b + nrm * (e - 0.35) * s, a + nrm * (e - 0.35) * s, Y_ROAD + 1.0)  # its top
					if int(dist / 45.0) != int((dist + len) / 45.0):  # a pier every 45 m
						var pc := a + dir * (45.0 * ceilf(dist / 45.0) - dist)
						for s: float in [1.0, -1.0]:
							var q := pc + nrm * (hw * 0.6) * s
							for k in 4:
								var o := Vector2(1.2, 1.2).rotated(k * PI / 2.0); var o2 := Vector2(1.2, 1.2).rotated((k + 1) * PI / 2.0)
								_wall(deck, q + o, q + o2, -8.0, -1.6)
			dist += len
			if name != "" and not foot:
				var seg := [a, b, name]
				for k in _cells(a, b):
					if not _streets.has(k): _streets[k] = []
					_streets[k].append(seg)
				if kind in ["primary", "secondary", "tertiary", "residential"] and len > 20.0: _road_pts.append((a + b) * 0.5)
	await _street_mesh()
	if not deck.is_empty(): await _chunked(deck, Color("#9a9c9a"))
	stats.road_tris = street_quads * 2; stats.crosswalks = crosswalks; stats.corners = corners.size()

func _node(p: Array) -> Vector2i: return Vector2i(roundi(p[0] * 2.0), roundi(p[1] * 2.0))

## Street junctions, alleys left out: node -> its arms [direction out, half width, rank, metres of road that way].
## Only nodes with three arms or more: where one way simply hands over to the next, the paint runs through.
## The kerb is rounded off between neighbouring arms here too.
func _junctions(roads: Array, hits: Dictionary) -> Dictionary:
	var nodes := {}
	for r in roads:
		if Slice.due(): await Slice.rest()
		var kind: String = r.get("k", "residential")
		if kind in FOOT or kind == "service": continue
		var pts := _poly(r.p); var n := pts.size()
		if n < 2: continue
		var hw := float(r.get("w", ROAD_W.get(kind, 8.0))) * 0.5; var rank: int = RANK.get(kind, 0)
		var total := 0.0
		for i in n - 1: total += pts[i].distance_to(pts[i + 1])
		var s := 0.0
		for i in n:
			if i > 0: s += pts[i - 1].distance_to(pts[i])
			var k := _node([pts[i].x, pts[i].y])
			if hits.get(k, 0) < 2: continue
			if not nodes.has(k): nodes[k] = []
			var fwy := kind in FREEWAY
			if i > 0: nodes[k].append([(pts[i - 1] - pts[i]).normalized(), hw, rank, s, fwy, pts[i]])
			if i < n - 1: nodes[k].append([(pts[i + 1] - pts[i]).normalized(), hw, rank, total - s, fwy, pts[i]])
	for k in nodes.keys():
		if nodes[k].size() < 3: nodes.erase(k)
		else: _corners(k, nodes[k])
	for k in corners:
		if Slice.due(): await Slice.rest()
		var c: Vector2 = nodes[k][0][5]; var big := 0; var top := 0
		for m in nodes[k]:
			if int(m[2]) >= 2: big += 1
			top = maxi(top, m[2])
		if big >= 3:
			var g := _key(c.x, c.y, GRID)
			if not lights.has(g): lights[g] = []
			lights[g].append([c, corners[k]])
		elif top >= 2:
			for m in nodes[k]:  # on the driver's right as he comes up the side street
				if int(m[2]) >= 2: continue
				var u: Vector2 = m[0]; var best := []; var bd := INF
				for q in corners[k]:
					var d := (q[0] as Vector2) - c
					if d.dot(u.orthogonal()) > 0.0 and d.dot(u) > 0.0 and d.length() < bd: bd = d.length(); best = q
				if not best.is_empty(): stops.append([best[0], u])
	return nodes

## The corners of the signalled junction within 20 m of p, or [].
func light_corners(p: Vector2) -> Array:
	var g := _key(p.x, p.y, GRID); var best := []; var bd := 20.0
	for ox in [-1, 0, 1]:
		for oz in [-1, 0, 1]:
			for l in lights.get(g + Vector2i(ox, oz), []):
				var d := p.distance_to(l[0])
				if d < bd: bd = d; best = l[1]
	return best

func _corners(k: Vector2i, arms: Array) -> void:
	var c: Vector2 = arms[0][5]; var by := arms.duplicate()
	by.sort_custom(func(x: Array, z: Array) -> bool: return (x[0] as Vector2).angle() < (z[0] as Vector2).angle())
	for i in by.size():
		var A: Array = by[i]; var B: Array = by[(i + 1) % by.size()]
		var u: Vector2 = A[0]; var v: Vector2 = B[0]; var phi := fposmod(v.angle() - u.angle(), TAU)
		if phi < 0.7 or phi > 2.5 or A[4] or B[4]: continue
		var ha: float = A[1]; var hb: float = B[1]
		# the kerb lines meet at c + u * s + side * ha, side being A's flank toward B
		var na := Vector2(-u.y, u.x); var sn := sin(phi)
		var tip := c + u * ((hb + ha * cos(phi)) / sn) + na * ha
		var cut := CORNER / tan(phi * 0.5)
		if float(A[3]) < tip.distance_to(c) + cut or float(B[3]) < tip.distance_to(c) + cut: continue
		var mid := (u + v).normalized(); var o := tip + mid * (CORNER / sin(phi * 0.5))
		var p0 := tip + u * cut; var p1 := tip + v * cut
		var a0 := (p0 - o).angle(); var sweep := wrapf((p1 - o).angle() - a0, -PI, PI)
		var last := p0; var lasti := o + (p0 - o) * (1.0 - 0.16 / CORNER)
		for j in range(1, 6):
			var q := o + Vector2.from_angle(a0 + sweep * j / 5.0) * CORNER; var qi := o + (q - o) * (1.0 - 0.16 / CORNER)
			_face([tip, last, q, q], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], Y_ROAD - 0.004, [0.0, 0.0, 0.0, 0.0], 8.0)
			_face([last, q, qi, lasti], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], Y_ROAD - 0.002, [4.0, 4.0, 4.0, 4.0], 0.0)
			last = q; lasti = qi
		if not corners.has(k): corners[k] = []
		corners[k].append([tip + mid * (CORNER * (1.0 / sin(phi * 0.5) - 1.0) + 0.7), mid, u, v, maxi(A[2], B[2])])

## How many lanes a road carries, and which set of marks street.gdshader paints on it (0 none, 1 two-way, 2 one-way, 3 freeway).
func _lanes(r: Dictionary, w: float) -> Vector2i:
	var kind: String = r.get("k", "residential"); var ow := int(r.get("ow", 0)) == 1
	var lanes := clampi(int(r.get("lanes", 0)), 0, 12)
	if lanes == 0: lanes = maxi(1, roundi((w - 0.8) / 3.6))
	if (w - 0.8) / lanes < 2.4: lanes = maxi(1, int((w - 0.8) / 2.7))
	if lanes < 2: return Vector2i(lanes, 0)
	if kind in FREEWAY: return Vector2i(lanes, 3 if ow else 0)
	if int(RANK.get(kind, 0)) < 2 and w < 10.0: return Vector2i(lanes, 0)  # side streets have no paint
	return Vector2i(lanes, 2 if ow else 1)

## What lies along a road, as [from, to, code for street.gdshader, wear at from, wear at to] in metres along it: bare asphalt
## where other streets cross, then on each side a crosswalk, a stop bar and the lane lines, held solid for the last 22 m.
func _zones(r: Dictionary, pts: PackedVector2Array, w: float, nodes: Dictionary) -> Array:
	var kind: String = r.get("k", "residential"); var hw := w * 0.5; var rank: int = RANK.get(kind, 0); var fwy := kind in FREEWAY
	var ow := int(r.get("ow", 0)) == 1; var lm := _lanes(r, w); var lanes := lm.x; var base := lm.y
	var cores := []; var total := 0.0  # [from, to, crosswalk]
	for i in pts.size():
		if i > 0: total += pts[i - 1].distance_to(pts[i])
		var arms: Array = nodes.get(_node([pts[i].x, pts[i].y]), [])
		if arms.is_empty(): continue
		var along := ((pts[i + 1] - pts[i]) if i < pts.size() - 1 else (pts[i] - pts[i - 1])).normalized()
		var reach := 0.0; var big := 0; var top := 0
		for m in arms:
			if int(m[2]) >= 2: big += 1
			top = maxi(top, m[2])
			var sn := absf(along.cross(m[0]))
			if sn > 0.26: reach = maxf(reach, minf((float(m[1]) + hw * absf(along.dot(m[0]))) / sn, float(m[1]) * 2.0 + hw))
		if reach > 0.0: cores.append([total - reach, total + reach, not fwy and (big >= 3 or (top >= 3 and rank < 2))])
	cores.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var merged := []
	for c in cores:
		if not merged.is_empty() and c[0] - merged[-1][1] < 9.0: merged[-1][1] = maxf(merged[-1][1], c[1]); merged[-1][2] = merged[-1][2] and c[2]  # both sides of a boulevard are one crossing
		else: merged.append(c)
	var out := []; var at := 0.0; var left := []  # left: the crossing the free stretch starts from
	for i in merged.size() + 1:
		var right: Array = merged[i] if i < merged.size() else []
		var end: float = clampf(right[0], 0.0, total) if not right.is_empty() else total
		if end > at: _stretch(out, at, end, hw, lanes, base, ow, not left.is_empty(), not left.is_empty() and left[2], not right.is_empty(), not right.is_empty() and right[2])
		if right.is_empty(): break
		var stop: float = clampf(right[1], 0.0, total)
		if stop > maxf(at, end): out.append([maxf(at, end), stop, hw, 0.0, 0.0])
		at = maxf(at, stop); left = right
	return out

func _stretch(out: Array, a: float, b: float, hw: float, lanes: int, base: int, ow: bool, la: bool, lx: bool, ra: bool, rx: bool) -> void:
	var code := hw + 32.0 * lanes; var L := b - a; var need := 7.0 * (int(la) + int(ra))
	if L < need or not (la or ra):
		out.append([a, b, (code + 512.0 * base) if not (la or ra) else hw, 1.0 if not (la or ra) else 0.0, 1.0 if not (la or ra) else 0.0]); return
	var s := a; var e := b; var tail := []
	if la:
		if lx:
			out.append_array([[s, s + 0.4, hw, 0.0, 0.0], [s + 0.4, s + 3.2, code + 512.0 * 4, 0.0, 0.0]]); s += 3.2; crosswalks += 1
			if not ow: out.append_array([[s, s + 1.2, hw, 0.0, 0.0], [s + 1.2, s + 1.65, code + 512.0 * 10, 0.0, 0.0]]); s += 1.65
	if ra:
		if rx:
			tail = [[e - 3.2, e - 0.4, code + 512.0 * 4, 0.0, 0.0], [e - 0.4, e, hw, 0.0, 0.0]]; e -= 3.2; crosswalks += 1
			tail.push_front([e - 1.2, e, hw, 0.0, 0.0]); tail.push_front([e - 1.65, e - 1.2, code + 512.0 * (5 if ow else 9), 0.0, 0.0]); e -= 1.65
	var hold_l := la and lx and base == 1; var hold_r := ra and rx and base in [1, 2]
	var lc := code + 512.0 * (6 if hold_l else base); var rc := code + 512.0 * ((7 if base == 1 else 8) if hold_r else base); var mc := code + 512.0 * base
	var ramp := minf(3.0, (e - s) * 0.4); var m0 := s; var m1 := e
	if la: out.append([s, s + ramp, lc, 0.0, 1.0]); m0 = s + ramp
	if ra: m1 = e - ramp
	var hold := 22.0 if m1 - m0 > 52.0 else 0.0
	if hold_l and hold > 0.0: out.append([m0, m0 + hold, lc, 1.0, 1.0]); m0 += hold
	var held_from := m1 - hold if hold_r and hold > 0.0 else m1
	if held_from > m0: out.append([m0, held_from, mc, 1.0, 1.0])
	if held_from < m1: out.append([held_from, m1, rc, 1.0, 1.0])
	if ra: out.append([m1, e, rc, 1.0, 0.0])
	out.append_array(tail)

## One flat piece from t0 to t1 along `dir` from a, between two offsets across it (left is +). Written out flat: a big
## town has 200,000 of these.
func _strip(a: Vector2, dir: Vector2, left: float, right: float, t0: float, t1: float, dist: float, y: float, k0: float, k1: float, code: float) -> void:
	var nx := dir.y; var nz := -dir.x  # dir.orthogonal()
	var x0 := a.x + dir.x * t0; var z0 := a.y + dir.y * t0; var x1 := a.x + dir.x * t1; var z1 := a.y + dir.y * t1; var s0 := dist + t0; var s1 := dist + t1
	var st: Array = _strip_cell(x0, z0); var n: int = st[0].size()
	st[0].append_array(PackedVector3Array([Vector3(x0 + nx * left, y, z0 + nz * left), Vector3(x1 + nx * left, y, z1 + nz * left), Vector3(x1 + nx * right, y, z1 + nz * right), Vector3(x0 + nx * right, y, z0 + nz * right)]))
	st[1].append_array(PackedVector2Array([Vector2(left, s0), Vector2(left, s1), Vector2(right, s1), Vector2(right, s0)]))
	st[2].append_array(PackedVector2Array([Vector2(k0, code), Vector2(k1, code), Vector2(k1, code), Vector2(k0, code)]))
	st[3].append_array(PackedInt32Array([n, n + 1, n + 2, n, n + 2, n + 3]))  # clockwise seen from above, Godot's front
	street_quads += 1

func _strip_cell(x: float, z: float) -> Array:
	var key := _key(x, z, CHUNK * 2)
	if not _strips.has(key): _strips[key] = [PackedVector3Array(), PackedVector2Array(), PackedVector2Array(), PackedInt32Array()]
	return _strips[key]

## The wedge outside a bend, on both sides, from r0 to r1 off the centre line.
func _bend(c: Vector2, n0: Vector2, n1: Vector2, r0: float, r1: float, s: float, y: float, k: float, code: float) -> void:
	for sd: float in [1.0, -1.0]:
		_face([c + n0 * r0 * sd, c + n0 * r1 * sd, c + n1 * r1 * sd, c + n1 * r0 * sd], [Vector2(r0 * sd, s), Vector2(r1 * sd, s), Vector2(r1 * sd, s), Vector2(r0 * sd, s)], y, [k, k, k, k], code)

func _face(q: Array, uv: Array, y: float, k: Array, code: float) -> void:
	var c: Vector2 = q[0]; var st: Array = _strip_cell(c.x, c.y); var n: int = st[0].size()
	for i in 4:
		var p: Vector2 = q[i]
		st[0].append(Vector3(p.x, y, p.y)); st[1].append(uv[i]); st[2].append(Vector2(k[i], code))
	var cw: bool = ((q[1] as Vector2) - c).cross((q[2] as Vector2) - c) + ((q[2] as Vector2) - c).cross((q[3] as Vector2) - c) > 0.0  # Godot's front faces turn clockwise seen from above
	st[3].append_array(PackedInt32Array([n, n + 1, n + 2, n, n + 2, n + 3]) if cw else PackedInt32Array([n, n + 2, n + 1, n, n + 3, n + 2]))
	street_quads += 1

var _street_mat: ShaderMaterial
func _street_mesh() -> void:
	for k in _strips:
		var st: Array = _strips[k]; var arr := []; arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = st[0]; arr[Mesh.ARRAY_TEX_UV] = st[1]; arr[Mesh.ARRAY_TEX_UV2] = st[2]; arr[Mesh.ARRAY_INDEX] = st[3]
		var mesh := ArrayMesh.new(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); mesh.surface_set_material(0, _street_mat)
		var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)
		if Slice.due(): await Slice.rest()
	_strips.clear()

var pm_towers := 0  # the Port Mann's towers built, for QA

## The Port Mann's overhead steel, as in site/city.html: two concrete towers in the median and stay cables fanning
## from each tower down to the deck. The deck here is still flat, so the cables meet the road, not a raised deck.
func _port_mann(roads: Array) -> void:
	pm_towers = 0
	var spans: Array = []  # the Port Mann's carriageways, each a list of [x, z] points
	for r in roads:
		if String(r.get("n", "")).contains("Port Mann"): spans.append(r.p)
	if spans.is_empty(): return
	var longest: Array = spans[0]
	for s in spans:
		if s.size() > longest.size(): longest = s
	if longest.size() < 2: return
	var u: Vector2 = (_pt(longest[longest.size() - 1]) - _pt(longest[0])).normalized()
	var conc := StandardMaterial3D.new(); conc.albedo_color = Color("#b9c0c7"); conc.roughness = 0.85
	var cab_mat := StandardMaterial3D.new(); cab_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; cab_mat.albedo_color = Color("#e4e8ec")
	var cab := ImmediateMesh.new(); cab.surface_begin(Mesh.PRIMITIVE_LINES, cab_mat)
	for t: float in [0.26, 0.74]:  # a tower either side of mid-span
		var q: Vector2 = _along(longest, t); var o: Vector2 = q; var best := INF
		for s in spans:  # the nearest point on the other carriageway: each tower sits halfway between the two
			if is_same(s, longest): continue
			for p in s:
				var v: Vector2 = _pt(p)
				if v.distance_to(q) < best: best = v.distance_to(q); o = v
		var m: Vector2 = (q + o) * 0.5; var H := 110.0
		var shaft := CylinderMesh.new(); shaft.top_radius = 1.6; shaft.bottom_radius = 3.2; shaft.height = H; shaft.radial_segments = 4; shaft.material = conc
		var tower := MeshInstance3D.new(); tower.mesh = shaft; tower.position = Vector3(m.x, H * 0.5, m.y); add_child(tower)
		for s2 in range(-110, 111, 11):
			if absi(s2) < 8: continue
			var k: float = absf(float(s2)) / 110.0
			for sd: float in [1.0, -1.0]:
				var d: Vector2 = m + u * float(s2) + Vector2(-u.y, u.x) * 14.0 * sd
				cab.surface_add_vertex(Vector3(m.x, H * (0.62 + 0.35 * (1.0 - k)), m.y))
				cab.surface_add_vertex(Vector3(d.x, Y_ROAD + 1.0, d.y))
		pm_towers += 1
	cab.surface_end()
	var cabs := MeshInstance3D.new(); cabs.mesh = cab; cabs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(cabs)

static func _pt(p: Array) -> Vector2:
	return Vector2(float(p[0]), float(p[1]))

## The point a fraction t of the way along a line of [x, z] points.
static func _along(p: Array, t: float) -> Vector2:
	var total := 0.0
	for i in range(1, p.size()): total += _pt(p[i]).distance_to(_pt(p[i - 1]))
	var want := total * t; var acc := 0.0
	for i in range(1, p.size()):
		var a: Vector2 = _pt(p[i - 1]); var b: Vector2 = _pt(p[i]); var l := a.distance_to(b)
		if l > 0.0 and acc + l >= want: return a.lerp(b, (want - acc) / l)
		acc += l
	return _pt(p[p.size() - 1])

## A walk-in landmark: the footprint becomes a shell with two doorways on its street side (the edge facing the most
## south, toward Cordova for Waterfront Station), a marble floor, a coffered ceiling with a skylight, columns in rows,
## benches, and the signs. Walls collide and block cars; the doorways don't. One mesh, one collision body.
func _hall(poly: PackedVector2Array, h: float, title: String) -> void:
	var n := poly.size(); var c := Vector2.ZERO
	for p in poly: c += p
	c /= n
	var area := 0.0
	for i in n: area += poly[i].cross(poly[(i + 1) % n])
	var door_i := 0; var best := -INF
	for i in n:  # the street side: a long edge whose outside faces south (+z)
		var a := poly[i]; var b := poly[(i + 1) % n]; var out := (b - a).orthogonal().normalized() * (1.0 if area > 0.0 else -1.0)
		if (a + b) * 0.5 + out - c == Vector2.ZERO: continue
		if ((a + b) * 0.5 - c).dot(out) < 0.0: out = -out
		var score := out.y * a.distance_to(b)
		if score > best: best = score; door_i = i
	var shell := PackedVector3Array(); var coll := PackedVector3Array()
	var DOOR_W := 4.5; var DOOR_H := 5.0; var CEIL := minf(h - 2.0, 12.0)
	for i in n:
		var a := poly[i]; var b := poly[(i + 1) % n]; var len := a.distance_to(b)
		var gaps := []
		if i == door_i and len > 16.0: gaps = [len / 3.0, len * 2.0 / 3.0]
		var t := 0.0; var dir := (b - a) / maxf(len, 0.01)
		for g in gaps + [len + DOOR_W]:
			var g0: float = minf(g - DOOR_W * 0.5, len)
			if g0 > t: _hall_wall(shell, coll, a + dir * t, a + dir * g0, 0.0, h)
			if g < len:
				_hall_wall(shell, coll, a + dir * g0, a + dir * (g + DOOR_W * 0.5), DOOR_H, h)  # lintel over the doorway
				t = g + DOOR_W * 0.5
	var t2 := _tris(poly); var pp: PackedVector2Array = t2[0]; var idx: PackedInt32Array = t2[1]
	var floor := PackedVector3Array(); var ceil := PackedVector3Array(); var roof := PackedVector3Array()
	for i in range(0, idx.size(), 3):
		var A := pp[idx[i]]; var B := pp[idx[i + 1]]; var C := pp[idx[i + 2]]
		_tri(floor, Vector3(A.x, Y_ROAD + 0.02, A.y), Vector3(B.x, Y_ROAD + 0.02, B.y), Vector3(C.x, Y_ROAD + 0.02, C.y), Vector3.UP)
		_tri(ceil, Vector3(A.x, CEIL, A.y), Vector3(B.x, CEIL, B.y), Vector3(C.x, CEIL, C.y), Vector3.DOWN)
		_tri(roof, Vector3(A.x, h, A.y), Vector3(B.x, h, B.y), Vector3(C.x, h, C.y), Vector3.UP)
		for v in [Vector3(A.x, h, A.y), Vector3(B.x, h, B.y), Vector3(C.x, h, C.y)]: coll.append(v)
	_hall_mesh(shell, Color("#c8b9a0"), 0.85)      # sandstone
	_hall_mesh(floor, Color("#d9d4cb"), 0.35)      # polished marble
	_hall_mesh(ceil, Color("#f1ede4"), 0.9)
	_hall_mesh(roof, Color("#59606a"), 0.95)
	# columns in rows down the hall, benches between them, a skylight strip and two warm lights
	var lo := poly[0]; var hi := poly[0]
	for p in poly: lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y)); hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
	var col_mesh := CylinderMesh.new(); col_mesh.top_radius = 0.5; col_mesh.bottom_radius = 0.6; col_mesh.height = CEIL; col_mesh.radial_segments = 12
	col_mesh.material = _hall_mat(Color("#f3efe6"), 0.6)
	var bench := BoxMesh.new(); bench.size = Vector3(3.2, 0.45, 0.6); bench.material = _hall_mat(Color("#5a3b26"), 0.7)
	var x := lo.x + 9.0
	while x < hi.x - 6.0:
		var z := lo.y + 9.0
		while z < hi.y - 6.0:
			var q := Vector2(x, z)
			if Geometry2D.is_point_in_polygon(q, poly) and _edge_dist(q, poly) > 5.0:
				var pm := MeshInstance3D.new(); pm.mesh = col_mesh; pm.position = Vector3(x, CEIL * 0.5, z); add_child(pm)
				var cs := StaticBody3D.new(); var sh := CollisionShape3D.new(); var cy := CylinderShape3D.new(); cy.radius = 0.6; cy.height = CEIL
				sh.shape = cy; cs.add_child(sh); cs.position = pm.position; add_child(cs)
				var bq := q + Vector2(6.0, 0.0)
				if Geometry2D.is_point_in_polygon(bq, poly) and _edge_dist(bq, poly) > 4.0:
					var bm := MeshInstance3D.new(); bm.mesh = bench; bm.position = Vector3(bq.x, 0.3, bq.y); add_child(bm)
			z += 14.0
		x += 12.0
	var sky := MeshInstance3D.new(); var sp := PlaneMesh.new(); sp.size = Vector2((hi.x - lo.x) * 0.5, 6.0); sp.flip_faces = true
	var sm := StandardMaterial3D.new(); sm.albedo_color = Color("#dfeeff"); sm.emission_enabled = true; sm.emission = Color("#dfeeff"); sm.emission_energy_multiplier = 1.6; sp.material = sm
	sky.mesh = sp; sky.position = Vector3(c.x, CEIL - 0.02, c.y); add_child(sky)
	for k in [-1.0, 1.0]:
		var l := OmniLight3D.new(); l.light_color = Color("#ffe2b8"); l.light_energy = 2.2; l.omni_range = maxf(hi.x - lo.x, hi.y - lo.y) * 0.6
		l.position = Vector3(c.x + k * (hi.x - lo.x) * 0.22, CEIL - 1.5, c.y); add_child(l)
	var body := StaticBody3D.new(); var cshape := CollisionShape3D.new(); var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true; shape.set_faces(coll); cshape.shape = shape; body.add_child(cshape); add_child(body)
	# signs: the name over the doors outside, the lines inside
	var da := poly[door_i]; var db := poly[(door_i + 1) % n]; var dm := (da + db) * 0.5; var dout := (db - da).orthogonal().normalized()
	if (dm - c).dot(dout) < 0.0: dout = -dout
	var font: Font = load("res://assets/Anton.woff2")
	for sgn in [[title.to_upper(), dm + dout * 0.3, DOOR_H + 2.2, 120, atan2(dout.x, dout.y)], ["SKYTRAIN  ·  SEABUS  ·  WEST COAST EXPRESS", dm - dout * 0.4, DOOR_H + 1.0, 64, atan2(-dout.x, -dout.y)]]:
		var lb := Label3D.new(); lb.font = font; lb.text = sgn[0]; lb.font_size = sgn[3]; lb.pixel_size = 0.01; lb.modulate = Color("#1d2833") if sgn[3] == 120 else Color("#f6f2e8")
		lb.outline_size = 0 if sgn[3] == 120 else 10; lb.position = Vector3(sgn[1].x, sgn[2], sgn[1].y); lb.rotation.y = sgn[4]; lb.double_sided = false; add_child(lb)
	stats.halls = stats.get("halls", 0) + 1

## One solid stretch of a hall's wall from y0 to y1: both faces drawn, collision, and a thin block so cars stop at it.
func _hall_wall(out: PackedVector3Array, coll: PackedVector3Array, a: Vector2, b: Vector2, y0: float, y1: float) -> void:
	if a.distance_to(b) < 0.05: return
	var m := out.size(); _wall(out, a, b, y0, y1)
	for j in range(m, out.size()): coll.append(out[j])
	if y0 < 2.0:  # walls down to the ground stop cars and walkers too
		var nrm := (b - a).normalized().orthogonal() * 0.3
		var thin := PackedVector2Array([a + nrm, b + nrm, b - nrm, a - nrm])
		for g in _cells(a, b):
			if not _blocks.has(g): _blocks[g] = []
			_blocks[g].append(thin)

func _hall_mat(col: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = col; m.roughness = rough; m.cull_mode = BaseMaterial3D.CULL_DISABLED; return m

func _hall_mesh(v: PackedVector3Array, col: Color, rough: float) -> void:
	if v.is_empty(): return
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in v: st.add_vertex(p)
	st.generate_normals(); st.set_material(_hall_mat(col, rough))
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); add_child(mi)

func _edge_dist(q: Vector2, poly: PackedVector2Array) -> float:
	var d := INF
	for i in poly.size(): d = minf(d, q.distance_to(Geometry2D.get_closest_point_to_segment(q, poly[i], poly[(i + 1) % poly.size()])))
	return d

## Stretches of a road near junctions (t along a->b), where paint and barriers stop.
func _junc_gaps(a: Vector2, dir: Vector2, nrm: Vector2, len: float, clear_r: float, junc: Dictionary) -> Array:
	var near := []; var b := a + dir * len
	var lo := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2.ONE * clear_r; var hi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2.ONE * clear_r
	for gx in range(floori(lo.x / 25.0), floori(hi.x / 25.0) + 1):
		for gz in range(floori(lo.y / 25.0), floori(hi.y / 25.0) + 1):
			for j in junc.get(Vector2i(gx, gz), []):
				var t: float = (j - a).dot(dir); var d: float = absf((j - a).dot(nrm))
				if d < clear_r:
					var half := sqrt(clear_r * clear_r - d * d); near.append(Vector2(t - half, t + half))
	return near

## A concrete jersey barrier, 0.85 m tall, `off` metres to one side (side carries the sign), gapped at junctions.
func _barrier(out: PackedVector3Array, a: Vector2, b: Vector2, dir: Vector2, side: Vector2, off: float, len: float, junc: Dictionary) -> void:
	var gaps := _junc_gaps(a, dir, side, len, off + 12.0, junc)
	var t := 0.0
	while t < len:
		var t1 := minf(t + 4.0, len); var mid := (t + t1) * 0.5; var free := true
		for iv in gaps:
			if mid > iv.x and mid < iv.y: free = false; break
		if free:
			var p0 := a + dir * t + side * off; var p1 := a + dir * t1 + side * off; var q0 := p0 + side * 0.4; var q1 := p1 + side * 0.4
			_wall(out, p0, p1, 0.0, 0.85); _wall(out, q0, q1, 0.0, 0.85)
			_quad(out, p0, p1, q1, q0, 0.85)
		t = t1

func _cells(a: Vector2, b: Vector2) -> Array:
	var out := {}
	var steps := int(ceil(a.distance_to(b) / GRID)) + 1
	for i in steps + 1:
		var p := a.lerp(b, float(i) / steps); out[_key(p.x, p.y, GRID)] = true
	return out.keys()

func _quad(v: PackedVector3Array, a: Vector2, b: Vector2, c: Vector2, d: Vector2, y: float) -> void:
	var A := Vector3(a.x, y, a.y); var B := Vector3(b.x, y, b.y); var C := Vector3(c.x, y, c.y); var D := Vector3(d.x, y, d.y)
	_tri(v, A, B, C, Vector3.UP); _tri(v, A, C, D, Vector3.UP)

## A vertical face along a-b from y0 up to y1 (both windings, so it reads from either side).
func _wall(v: PackedVector3Array, a: Vector2, b: Vector2, y0: float, y1: float) -> void:
	var A := Vector3(a.x, y0, a.y); var B := Vector3(b.x, y0, b.y); var C := Vector3(b.x, y1, b.y); var D := Vector3(a.x, y1, a.y)
	v.append(A); v.append(B); v.append(C); v.append(A); v.append(C); v.append(D)
	v.append(A); v.append(C); v.append(B); v.append(A); v.append(D); v.append(C)

## Godot treats clockwise triangles as front faces, so wind each one to face its normal.
func _tri(v: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	if (b - a).cross(c - a).dot(n) > 0.0: v.append(a); v.append(c); v.append(b)
	else: v.append(a); v.append(b); v.append(c)

## A hipped roof for a house: the rectangle round its footprint along the longest wall, eaves 0.25 m out, pitched
## about 37 to 43 degrees. Returns [a, b, c, normal] per triangle, or nothing for a footprint too far from a rectangle.
func _hip(poly: PackedVector2Array, fa: float, h: float, seed: float) -> Array:
	var bi := 0; var bl := 0.0
	for i in poly.size():
		var l := poly[i].distance_squared_to(poly[(i + 1) % poly.size()])
		if l > bl: bl = l; bi = i
	var u := (poly[(bi + 1) % poly.size()] - poly[bi]).normalized(); var v := Vector2(-u.y, u.x)
	var u0 := INF; var u1 := -INF; var v0 := INF; var v1 := -INF
	for p in poly:
		u0 = minf(u0, p.dot(u)); u1 = maxf(u1, p.dot(u)); v0 = minf(v0, p.dot(v)); v1 = maxf(v1, p.dot(v))
	if fa < 0.8 * (u1 - u0) * (v1 - v0): return []
	if v1 - v0 > u1 - u0:  # the longest wall is a gable end on a deep lot: run the ridge the long way
		var tv := u; u = v; v = tv
		var a0 := u0; var a1 := u1; u0 = v0; u1 = v1; v0 = a0; v1 = a1
	u0 -= 0.25; u1 += 0.25; v0 -= 0.25; v1 += 0.25
	var half := (v1 - v0) * 0.5; var vm := (v0 + v1) * 0.5; var rh := half * (0.75 + 0.2 * seed); var d := minf(half, (u1 - u0) * 0.5)
	var p0 := _uv3(u, v, u0, v0, h); var p1 := _uv3(u, v, u1, v0, h); var p2 := _uv3(u, v, u1, v1, h); var p3 := _uv3(u, v, u0, v1, h)
	var r0 := _uv3(u, v, u0 + d, vm, h + rh); var r1 := _uv3(u, v, u1 - d, vm, h + rh)
	var out := []
	for t in [[p0, p1, r1], [p0, r1, r0], [p2, p3, r0], [p2, r0, r1], [p1, p2, r1], [p3, p0, r0]]:
		var a: Vector3 = t[0]; var b: Vector3 = t[1]; var c: Vector3 = t[2]
		var n: Vector3 = (b - a).cross(c - a)
		if n.length() < 1e-4: continue  # a square house's ridge is a point: its two flat slivers drop out
		out.append_array([a, b, c, n.normalized() * (1.0 if n.y > 0.0 else -1.0)])
	return out

func _uv3(u: Vector2, v: Vector2, a: float, b: float, y: float) -> Vector3:
	var q := u * a + v * b
	return Vector3(q.x, y, q.y)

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

## A low landmark's entry for `named`: its name goes on the longest wall that faces the nearest named street.
func _street_sign(nm: String, poly: PackedVector2Array, area: float, c: Vector2, h: float) -> Array:
	var to := Vector2.ZERO; var bd := INF; var k := _key(c.x, c.y, GRID)
	for dx in range(-3, 4):  # schools and churches sit well back from the road
		for dz in range(-3, 4):
			for s in _streets.get(k + Vector2i(dx, dz), []):
				var q := Geometry2D.get_closest_point_to_segment(c, s[0], s[1]); var d := c.distance_to(q)
				if d < bd: bd = d; to = (q - c).normalized()
	var out := []; var best := -INF
	for i in poly.size():
		var a := poly[i]; var b := poly[(i + 1) % poly.size()]; var l := a.distance_to(b)
		var o := (b - a).orthogonal().normalized() * (1.0 if area > 0.0 else -1.0)
		var score := l * (o.dot(to) if to != Vector2.ZERO else 1.0)
		if score > best: best = score; out = [nm, (a + b) * 0.5 + o * 0.3, o, h, l]
	return out

## Reads every footprint into the look-ups (blocked, named) and files it by chunk in _blds. stream() makes the meshes.
func _buildings(list: Array) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 604
	var seen := {}  # footprint key -> true, to skip duplicate footprints
	var fronts := []  # [a, c, out, h, seed] walls of low and mid-rise blocks, for awnings and balconies
	for b in list:
		if Slice.due(): await Slice.rest()
		var poly := _poly(b.p)
		if poly.size() < 3: continue
		var h: float = max(float(b.get("h", 9.0)), 3.0)
		var seed: float = b.rs if b.has("rs") else rng.randf()  # (a browser builds the streets round you first: tools/web_maps.gd writes down each building's draw, so it looks the same in both)
		var pick: int = int(b.rp) if b.has("rp") else rng.randi()
		if String(b.get("n", "")) in HALLS: _hall(poly, h, String(b.n)); continue  # walk-in landmarks get a hollow hall instead of a block
		var area := 0.0
		for i in poly.size(): area += poly[i].cross(poly[(i + 1) % poly.size()])
		if absf(area) < 4.0 or (absf(area) < 50.0 and h >= 9.0 and String(b.get("n", "")) == ""): stats.tiny = stats.get("tiny", 0) + 1; continue  # specks, and chimneys and stair shafts that stood in the street as pillars
		# A low footprint sitting across a street (canopies, mis-tagged bridges) would wall the road off.
		if h < 40.0 and _road_inside(poly) > 12.0: stats.over_road = stats.get("over_road", 0) + 1; continue
		# Z-fighting: OSM often has the same footprint twice (building + building:part) and party walls shared by
		# neighbours. Drop exact repeats, and pull every footprint in by its own few centimetres so no two walls are coplanar.
		var mid := Vector2.ZERO
		for q in poly: mid += q
		mid /= poly.size()
		var dk := Vector3i(roundi(mid.x * 2.0), roundi(mid.y * 2.0), roundi(absf(area) * 0.5))
		if seen.has(dk): stats.dupe = stats.get("dupe", 0) + 1; continue
		seen[dk] = true
		var ins := Geometry2D.offset_polygon(poly, -(0.04 + 0.14 * seed), Geometry2D.JOIN_MITER)
		if ins.size() == 1 and (ins[0] as PackedVector2Array).size() >= 3:
			poly = ins[0]; area = 0.0
			for i in poly.size(): area += poly[i].cross(poly[(i + 1) % poly.size()])
		var cx := Vector2.ZERO
		for p in poly: cx += p
		cx /= poly.size()
		var nm: String = String(b.get("n", "")).split(" - ")[0].strip_edges()
		if nm != "" and h >= 18.0:  # its name goes on the longest wall
			var bi := 0; var bl := 0.0
			for i in poly.size():
				var l := poly[i].distance_to(poly[(i + 1) % poly.size()])
				if l > bl: bl = l; bi = i
			var ea := poly[bi]; var ec := poly[(bi + 1) % poly.size()]; var ee := ec - ea
			var o2 := Vector2(ee.y, -ee.x).normalized() * (-1.0 if area > 0.0 else 1.0)
			named.append([nm, (ea + ec) * 0.5 + o2 * 0.3, o2, h, bl])
		elif nm != "" and brookswood and b.get("k", "") != "house": named.append(_street_sign(nm, poly, area, cx, h))
		for i in poly.size():
			var a := poly[i]; var c := poly[(i + 1) % poly.size()]
			var e := (c - a)
			if e.length() < 0.05: continue
			var out := Vector3(e.y, 0, -e.x).normalized() * (-1.0 if area > 0.0 else 1.0)
			if h < 40.0 and e.length() > 4.0: fronts.append([a, c, out, h, seed])
		var fa: float = absf(area) * 0.5; var rf := []
		if h < 12.0 and fa > 30.0 and fa < 450.0 and nm == "":  # houses wear a hipped roof, not a flat box (5.1: Brookswood read as boxes)
			rf = _hip(poly, fa, h, seed)
			if rf.size() > 0: stats.roofs = int(stats.get("roofs", 0)) + 1
		var k := _key(cx.x, cx.y, CHUNK)
		if not _blds.has(k): _blds[k] = []
		_blds[k].append([poly, area, h, seed, pick, rf])
		var r := 0.0
		for p in poly: r = max(r, p.distance_to(cx))
		for gx in range(floori((cx.x - r) / GRID), floori((cx.x + r) / GRID) + 1):
			for gz in range(floori((cx.y - r) / GRID), floori((cx.y + r) / GRID) + 1):
				var g := Vector2i(gx, gz)
				if not _blocks.has(g): _blocks[g] = []
				_blocks[g].append(poly)
	await _dressing(fronts)

## Streaming: building meshes and their collision exist only within the view distance, so a bigger city costs no more to
## draw or to collide with. The look-ups above always cover the whole map.
const NEAR := 2          # chunks each way round the hero that are never missing, so he can't walk through a wall
const STREAM_MS := 4     # the rest arrive nearest first, about this long a frame
var _blds := {}          # Vector2i -> [[footprint, signed area, height, seed, pick, hipped roof]]
var _live := {}          # Vector2i -> [mesh, collision body], the chunks that are up
var _todo: Array[Vector2i] = []  # chunks to put up, nearest last
var _at := Vector2i.MAX  # the camera's chunk when _todo was made
var _view := 1800.0
var eager := true        # the whole view fills at once; off in a browser, where it streams in behind the game

func _mid(k: Vector2i) -> Vector2: return (Vector2(k) + Vector2(0.5, 0.5)) * CHUNK

## Every frame, from main.gd: puts up the chunks coming into view and frees those well past it. The first call after a
## build (or a new view distance) fills the whole view at once, while the loading card is still up.
func stream(eye: Vector2, hero: Vector2) -> void:
	var first := _at == Vector2i.MAX and eager; var t0 := Time.get_ticks_msec()
	near(hero); _footing(_key(hero.x, hero.y, CHUNK))
	var c := _key(eye.x, eye.y, CHUNK)
	if c != _at:
		_at = c; _todo.clear()
		var o := _mid(c); var h := _key(hero.x, hero.y, CHUNK); var reach := _view + CHUNK * 2.0  # two chunks over: one for where the camera is in its own, one for how far a chunk's middle can be off
		for k: Vector2i in _blds:
			if not _live.has(k) and _mid(k).distance_to(o) < reach: _todo.append(k)
		_todo.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _mid(a).distance_squared_to(o) > _mid(b).distance_squared_to(o))
		for k: Vector2i in _live.keys():
			if _mid(k).distance_to(o) < reach + CHUNK or maxi(absi(k.x - h.x), absi(k.y - h.y)) <= NEAR: continue
			for n in _live[k]: n.queue_free()
			_live.erase(k)
	while not _todo.is_empty():
		_raise(_todo.pop_back())
		if not first and Time.get_ticks_msec() - t0 >= STREAM_MS: break

## The chunks round p, right now: for anywhere the hero is put down.
func near(p: Vector2) -> void:
	var c := _key(p.x, p.y, CHUNK)
	for dx in range(-NEAR, NEAR + 1):
		for dz in range(-NEAR, NEAR + 1): _raise(c + Vector2i(dx, dz))

## One chunk's buildings as a mesh and a collision body.
func _raise(k: Vector2i) -> void:
	if _live.has(k) or not _blds.has(k): return
	var verts := PackedVector3Array(); var norms := PackedVector3Array(); var cols := PackedColorArray(); var uvs := PackedVector2Array(); var edges := PackedVector2Array()
	var plant := [PackedVector3Array(), PackedVector3Array(), PackedVector2Array()]
	for b in _blds[k]:
		var poly: PackedVector2Array = b[0]; var area: float = b[1]; var h: float = b[2]; var seed: float = b[3]; var pick: int = b[4]; var rf: Array = b[5]
		var col: Color = (TOWER[pick % TOWER.size()] if h > 40.0 else (HOUSE[pick % HOUSE.size()] if h < 12.0 else PALETTE[pick % PALETTE.size()]))
		var n0 := verts.size()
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
		var t := _tris(poly); var pp: PackedVector2Array = t[0]; var idx: PackedInt32Array = t[1]
		var m2 := verts.size(); var ry := h - 0.7 if rf.is_empty() and h >= 9.0 else h  # the walls stand up past a flat roof: a parapet for no extra triangles
		for i in range(0, idx.size(), 3):
			_tri(verts, Vector3(pp[idx[i]].x, ry, pp[idx[i]].y), Vector3(pp[idx[i + 1]].x, ry, pp[idx[i + 1]].y), Vector3(pp[idx[i + 2]].x, ry, pp[idx[i + 2]].y), Vector3.UP)
		for j in verts.size() - m2: norms.append(Vector3.UP); edges.append(Vector2(-1.0, 0.0))
		for j in verts.size() - n0: cols.append(col); uvs.append(Vector2(seed, h))
		var m3 := verts.size()
		for j in range(0, rf.size(), 4):
			_tri(verts, rf[j], rf[j + 1], rf[j + 2], rf[j + 3])
			for q in 3: norms.append(rf[j + 3]); edges.append(Vector2(-1.0, 0.0))
		for j in range(m3, verts.size()): cols.append(ROOF[pick % ROOF.size()]); uvs.append(Vector2(seed, h))
		if rf.is_empty() and h >= 9.0 and absf(area) > 300.0: _plant(plant, poly, absf(area) * 0.5, ry, h, seed)
	var solid := verts.duplicate()  # collision: the walls and roofs, not what stands on them
	if not plant.is_empty():
		verts.append_array(plant[0]); norms.append_array(plant[1]); uvs.append_array(plant[2])
		for j in plant[0].size(): cols.append(Color.WHITE); edges.append(Vector2(-1.0, 0.0))
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = verts; arr[Mesh.ARRAY_NORMAL] = norms; arr[Mesh.ARRAY_COLOR] = cols; arr[Mesh.ARRAY_TEX_UV] = uvs; arr[Mesh.ARRAY_TEX_UV2] = edges
	var mesh := ArrayMesh.new(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); mesh.surface_set_material(0, _wall_mat)
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.visibility_range_end = _view; add_child(mi)
	var body := StaticBody3D.new(); var shell := CollisionShape3D.new(); var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true; shape.set_faces(solid); shell.shape = shape; body.add_child(shell); add_child(body)  # roofs collide too: the camera arm can't drop through one into the rooms
	_live[k] = [mi, body]

## What stands on a flat roof: a recessed crown on towers, a lift housing in the middle, and air handlers on big roofs.
## building.gdshader draws anything with roof height -1 as grey louvres.
func _plant(out: Array, poly: PackedVector2Array, area: float, y: float, h: float, seed: float) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = int(seed * 1e6)
	var c := Vector2.ZERO; var bi := 0; var bl := 0.0
	for i in poly.size():
		c += poly[i]; var l := poly[i].distance_squared_to(poly[(i + 1) % poly.size()])
		if l > bl: bl = l; bi = i
	c /= poly.size()
	var u := (poly[(bi + 1) % poly.size()] - poly[bi]).normalized(); var v := u.orthogonal()
	if h > 40.0:
		var ins := Geometry2D.offset_polygon(poly, -clampf(sqrt(area) * 0.14, 2.0, 5.0), Geometry2D.JOIN_MITER)
		if ins.size() == 1 and (ins[0] as PackedVector2Array).size() < 40: _box(out, ins[0], y, h + rng.randf_range(2.6, 5.5), seed); y = h + 2.5
	var spots := 1 + mini(4, int(area / 500.0))
	for i in spots:
		var q := c if i == 0 else c + u * rng.randf_range(-0.36, 0.36) * sqrt(area) + v * rng.randf_range(-0.3, 0.3) * sqrt(area)
		var a := Vector2(rng.randf_range(1.8, 3.2), rng.randf_range(1.6, 2.4)) if i == 0 else Vector2(rng.randf_range(0.8, 1.7), rng.randf_range(0.6, 1.1))
		var box := PackedVector2Array([q + u * a.x + v * a.y, q - u * a.x + v * a.y, q - u * a.x - v * a.y, q + u * a.x - v * a.y])
		var inside := true
		for p in box: inside = inside and Geometry2D.is_point_in_polygon(p, poly)
		if inside: _box(out, box, y, y + (rng.randf_range(2.8, 3.6) if i == 0 else rng.randf_range(1.0, 1.7)), seed + i * 0.13)

func _box(out: Array, poly: PackedVector2Array, y0: float, y1: float, seed: float) -> void:
	var v: PackedVector3Array = out[0]; var n: PackedVector3Array = out[1]; var uv: PackedVector2Array = out[2]; var from := v.size()
	var area := 0.0
	for i in poly.size(): area += poly[i].cross(poly[(i + 1) % poly.size()])
	for i in poly.size():
		var a := poly[i]; var b := poly[(i + 1) % poly.size()]; var o := Vector3(b.y - a.y, 0, a.x - b.x).normalized() * (-1.0 if area < 0.0 else 1.0)
		_tri(v, Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(b.x, y1, b.y), o); _tri(v, Vector3(a.x, y0, a.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y), o)
		for j in 6: n.append(o)
	var t := Geometry2D.triangulate_polygon(poly)
	for i in range(0, t.size(), 3):
		_tri(v, Vector3(poly[t[i]].x, y1, poly[t[i]].y), Vector3(poly[t[i + 1]].x, y1, poly[t[i + 1]].y), Vector3(poly[t[i + 2]].x, y1, poly[t[i + 2]].y), Vector3.UP)
		for j in 3: n.append(Vector3.UP)
	for j in v.size() - from: uv.append(Vector2(seed, -1.0))
	out[0] = v; out[1] = n; out[2] = uv

## Contact shade: a soft dark skirt on the ground round every building near the hero, so walls stand on the street
## instead of floating over it. One mesh a chunk, the nine chunks round him, one built a frame.
const SKIRT := 1.7
var _feet := {}               # Vector2i -> MeshInstance3D
var _feet_mat: StandardMaterial3D
func _footing(c: Vector2i) -> void:
	for k: Vector2i in _feet.keys():
		if maxi(absi(k.x - c.x), absi(k.y - c.y)) > 1: _feet[k].queue_free(); _feet.erase(k)
	for r in 2:
		for dx in range(-r, r + 1):
			for dz in range(-r, r + 1):
				var k := c + Vector2i(dx, dz)
				if not _feet.has(k) and _blds.has(k): _feet[k] = _foot(k); return

func _foot(k: Vector2i) -> MeshInstance3D:
	if _feet_mat == null:
		_feet_mat = StandardMaterial3D.new(); _feet_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; _feet_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_feet_mat.vertex_color_use_as_albedo = true; _feet_mat.disable_receive_shadows = true; _feet_mat.disable_fog = true; _feet_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var v := PackedVector3Array(); var c := PackedColorArray(); var idx := PackedInt32Array()
	for b in _blds[k]:
		var poly: PackedVector2Array = b[0]; var n := poly.size(); var s := 1.0 if b[1] > 0.0 else -1.0; var base := v.size()
		var dark := 0.40 if b[2] < 12.0 else 0.58
		for i in n:
			var e0 := (poly[i] - poly[(i - 1 + n) % n]).normalized().orthogonal() * s; var e1 := (poly[(i + 1) % n] - poly[i]).normalized().orthogonal() * s
			var m := (e0 + e1); m = m / maxf(m.length_squared() * 0.5, 0.6) if m.length() > 0.1 else e1   # mitred, but never a spike
			var o := poly[i] + m * SKIRT
			v.append(Vector3(poly[i].x, 0.112, poly[i].y)); c.append(Color(0.012, 0.014, 0.02, dark))
			v.append(Vector3((poly[i].x + o.x * 0.5 - poly[i].x * 0.5), 0.112, (poly[i].y + o.y) * 0.5)); c.append(Color(0.012, 0.014, 0.02, dark * 0.32))
			v.append(Vector3(o.x, 0.112, o.y)); c.append(Color(0.012, 0.014, 0.02, 0.0))
			var a := base + i * 3; var d := base + ((i + 1) % n) * 3
			idx.append_array(PackedInt32Array([a, d, d + 1, a, d + 1, a + 1, a + 1, d + 1, d + 2, a + 1, d + 2, a + 2]))
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_COLOR] = c; arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); mesh.surface_set_material(0, _feet_mat)
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.sorting_offset = -50.0; add_child(mi)
	return mi

## Awnings over shopfronts and balconies on apartments (3.0). Placed on building.gdshader's own grid, so an awning
## sits over a shop bay and a balcony under a window: the shader's hash h1 is ported as _h1 and fed the same seed.
## Shops: h1(seed + 7.9) <= 0.7 on blocks 9 m and up (the shader's rule); bays run every 2 bw along the wall in
## world space. Balconies: a third of the 12 to 40 m blocks, every other window bay, floors 1 up to the cornice.
## Only walls that face open ground (a street) get them. MultiMeshes per 250 m chunk, culled past 280 m.
static func _h1(x: float) -> float:
	var y := fposmod(x * 0.1031, 1.0); y *= y + 33.33; y *= y + y; return fposmod(y, 1.0)
const AWNING := ["#2a4a3d", "#6b2f34", "#2a3a55", "#2c2f34", "#8a4a3a", "#3c6460", "#4a4e55", "#7d868e"]
var awnings := 0
var balconies := 0
func _dressing(fronts: Array) -> void:
	var aw := {}; var bal := {}  # chunk -> [[Transform3D, Color]] / [Transform3D]
	for f in fronts:
		if Slice.due(): await Slice.rest()
		var a: Vector2 = f[0]; var c: Vector2 = f[1]; var out3: Vector3 = f[2]; var h: float = f[3]; var sd: float = f[4]
		var o := Vector2(out3.x, out3.z); var mid := (a + c) * 0.5
		if blocked(mid + o * 0.3): o = -o  # the stored normal points in on some windings
		if blocked(mid + o * 3.0) or blocked(mid + o * 6.0): continue  # a back wall or a party wall
		var tang := Vector2(-o.y, o.x); var la := a.dot(tang); var lc := c.dot(tang)
		var lo := minf(la, lc) + 0.8; var hi := maxf(la, lc) - 0.8
		var bw := lerpf(1.9, 3.8, _h1(sd + 1.7)); var fh := lerpf(3.1, 3.9, _h1(sd))
		var yaw := atan2(o.x, o.y)  # local +z faces out of the wall
		var base := a + tang * (0.0 - a.dot(tang))  # the wall line, then + tang * along
		var k := _key(mid.x, mid.y, CHUNK)
		if _h1(sd + 7.9) <= 0.7 and h >= 9.0:  # a shop: an awning over every whole bay
			var W := bw * 2.0; var col := Color(AWNING[int(_h1(sd + 21.0) * AWNING.size()) % AWNING.size()])
			for j in range(ceili(lo / W), floori(hi / W)):
				var at := base + tang * ((j + 0.5) * W) + o * 0.05  # hinged at the wall; the mesh is shifted out by half its depth
				if not aw.has(k): aw[k] = []
				aw[k].append([Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, deg_to_rad(18.0)) * Basis.from_scale(Vector3(W * 0.92, 1, 1)), Vector3(at.x, 3.02, at.y)), col])
		if h >= 12.0 and _h1(sd + 13.0) < 0.33:
			var floors := floori((h - 1.0) / fh)
			for j in range(ceili(lo / bw), floori(hi / bw)):
				if j % 2 != 0: continue
				var at := base + tang * ((j + 0.5) * bw) + o * 0.55
				for fl in range(1, floors):
					if not bal.has(k): bal[k] = []
					bal[k].append(Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(bw * 0.78, 1, 1)), Vector3(at.x, fl * fh + 0.02, at.y)))
	# An awning: a 1.3 m deep canvas, hinged at the wall, scaled along the bay. A balcony: slab plus glass rail.
	var am := BoxMesh.new(); am.size = Vector3(1.0, 0.06, 1.3)
	am.material = paint()
	var slab := BoxMesh.new(); slab.size = Vector3(1.0, 0.16, 1.1)
	slab.material = paint(Color("#9aa0a6"))
	var rail := BoxMesh.new(); rail.size = Vector3(1.0, 1.0, 0.04)
	var rmat := StandardMaterial3D.new(); rmat.albedo_color = Color(0.55, 0.7, 0.78, 0.35); rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; rmat.metallic_specular = 0.8; rmat.roughness = 0.1; rail.material = rmat
	var bm := ArrayMesh.new()
	for part in [[slab, Vector3.ZERO], [rail, Vector3(0, 0.58, 0.53)]]:
		var arr: Array = (part[0] as BoxMesh).get_mesh_arrays(); var off: Vector3 = part[1]
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for i in vs.size(): vs[i] += off
		arr[Mesh.ARRAY_VERTEX] = vs; bm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); bm.surface_set_material(bm.get_surface_count() - 1, (part[0] as BoxMesh).material)
	for k in aw:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = am; mm.instance_count = aw[k].size()
		for i in aw[k].size(): mm.set_instance_transform(i, aw[k][i][0] * Transform3D(Basis(), Vector3(0, 0, 0.65))); mm.set_instance_color(i, aw[k][i][1])
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.visibility_range_end = 300.0; add_child(mi); awnings += aw[k].size()
	for k in bal:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = bm; mm.instance_count = bal[k].size()
		for i in bal[k].size(): mm.set_instance_transform(i, bal[k][i])
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.visibility_range_end = 280.0; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi); balconies += bal[k].size()
	print("city ", awnings, " awnings, ", balconies, " balconies")

func set_view(d: float) -> void:
	_view = d; _at = Vector2i.MAX  # stream() works out again what is in reach
	for m: ShaderMaterial in [_wall_mat, _street_mat]:  # the low preset and phones see 1 km or less: the finest detail drops out with it
		if m: m.set_shader_parameter("fine", 1.0 if d > 1000.0 else 0.0)
	for c in get_children():
		if c is MeshInstance3D and c.visibility_range_end > 0.0: c.visibility_range_end = d

## File a polygon under every cell its bounding box touches.
func _index(poly: PackedVector2Array, grid: Dictionary, cell := WET_GRID) -> void:
	if poly.size() < 3: return
	var lo := poly[0]; var hi := poly[0]
	for q in poly: lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.y)); hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.y))
	for gx in range(floori(lo.x / cell), floori(hi.x / cell) + 1):
		for gz in range(floori(lo.y / cell), floori(hi.y / cell) + 1):
			var g := Vector2i(gx, gz)
			if not grid.has(g): grid[g] = []
			grid[g].append(poly)

func in_woods(p: Vector2) -> bool:
	for poly in _forest.get(_key(p.x, p.y, WET_GRID), []):
		if Geometry2D.is_point_in_polygon(p, poly): return true
	return false

func wet(p: Vector2) -> bool:
	for poly in _wet.get(_key(p.x, p.y, WET_GRID), []):
		if Geometry2D.is_point_in_polygon(p, poly): return true
	return false

## Water with no road over it: a bridge deck, with 2 m to spare each side, is not open water.
func open_water(p: Vector2) -> bool:
	if not wet(p): return false
	var c := _key(p.x, p.y, GRID)
	for ox in [-1, 0, 1]:
		for oz in [-1, 0, 1]:
			for s in _drive.get(c + Vector2i(ox, oz), []):
				if p.distance_to(Geometry2D.get_closest_point_to_segment(p, s[0], s[1])) < s[2] + 2.0: return false
	return true

## Metres to the nearest drivable centreline, up to `cap` (checks the 3x3 cells around p).
func road_dist(p: Vector2, cap := 50.0) -> float:
	var c := _key(p.x, p.y, GRID); var bd := cap
	for ox in [-1, 0, 1]:
		for oz in [-1, 0, 1]:
			for s in _drive.get(c + Vector2i(ox, oz), []):
				bd = minf(bd, p.distance_to(Geometry2D.get_closest_point_to_segment(p, s[0], s[1])))
	return bd

## Somewhere a tree could grow: not in a building, not in water, clear of the road and its sidewalk.
func open_land(p: Vector2, clear := 9.0) -> bool:
	return not blocked(p) and not wet(p) and road_dist(p, clear + 1.0) > clear

## The nearest lane to p within `cap` metres: [a, b], the centreline's ends in the order that runs closest to `face`
## (traffic keeps right of it), or [] when there's none.
func lane_near(p: Vector2, face: Vector2, cap := 60.0) -> Array:
	var c := _key(p.x, p.y, GRID); var bd := cap; var best := []
	for ox in [-1, 0, 1]:
		for oz in [-1, 0, 1]:
			for s in _drive.get(c + Vector2i(ox, oz), []):
				var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, s[0], s[1]))
				if d < bd: bd = d; best = s
	if best.is_empty(): return []
	return [best[0], best[1]] if (best[1] - best[0]).dot(face) >= 0.0 else [best[1], best[0]]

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
