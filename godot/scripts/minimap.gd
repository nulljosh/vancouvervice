extends Control
## The radar and the big map. The whole city is drawn once into one texture (roads, buildings, parks, water from the
## map data); the radar is a round window onto it that turns with the camera, the big map (M, or Map in the pause menu)
## is the same texture flat, north up, with wheel zoom and drag. Overlays: you, the objective, cops and targets.
## That one texture is 2.5 m a pixel, a blur close up. So a second, small one (`fine`) draws the same shapes again for just
## the part you are looking at, a map pixel to a screen pixel, whenever you zoom or leave the part it covers (_sharpen).

const Slice := preload("res://scripts/slice.gd")
const MPP := 2.5                       # metres per map pixel (more on big maps, so the texture stays under 8192 px)
var mpp := MPP
const LAND := Color("#2a2f35")
const WATER := Color("#3c6f96")
const PARK := Color("#3f6b45")
const BLDG := Color("#454c55")
const ROAD := Color("#c9ced4")
const MAJOR := Color("#f2c94c")
const RADAR := 140.0                   # px across, at most

const SHADER := """
shader_type canvas_item;
uniform sampler2D map : filter_linear_mipmap;
uniform vec2 center;      // map uv under the middle of the rect
uniform float rot;        // radians, turns the map so camera-forward is up
uniform vec2 view_m;      // metres across the rect (x, y)
uniform vec2 map_m;       // metres across the whole texture
uniform sampler2D fine : filter_linear;
uniform vec4 fine_uv = vec4(0.0);  // the part of the map `fine` covers: corner and size, in map uv (no size: not drawn yet)
uniform bool round_rect = true;
uniform vec4 sea : source_color = vec4(0.235, 0.435, 0.588, 1.0);
void fragment() {
	vec2 d = UV - 0.5;
	float r = length(d);
	if (round_rect && r > 0.5) discard;
	vec2 m = vec2(cos(rot) * d.x - sin(rot) * d.y, sin(rot) * d.x + cos(rot) * d.y) * view_m;
	vec2 uv = center + m / map_m;
	vec4 c = (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) ? sea : texture(map, uv);
	vec2 f = (uv - fine_uv.xy) / max(fine_uv.zw, vec2(1e-6));
	if (fine_uv.z > 0.0 && f.x > 0.0 && f.y > 0.0 && f.x < 1.0 && f.y < 1.0 && uv.x > 0.0 && uv.y > 0.0 && uv.x < 1.0 && uv.y < 1.0) c = texture(fine, f);
	if (round_rect) c.rgb = mix(c.rgb, vec3(0.02), smoothstep(0.455, 0.5, r));
	COLOR = vec4(c.rgb, 0.94);
}
"""

## Streets: one mesh, with uv.y running from -1 to 1 across each. The edge is softened over one pixel at any zoom.
const STREET := """
shader_type canvas_item;
void fragment() { COLOR.a *= clamp((1.0 - abs(UV.y)) / max(fwidth(UV.y), 1e-5), 0.0, 1.0); }
"""
const FINE := 3072                     # px across the sharp picture, at most (1280 in a browser or on a phone)

var main: Node
var fine: SubViewport
var fine_at := Rect2()                 # what it covers, in metres
var fine_mpp := 0.0                    # and how fine it is (0: not in use)
var _asked := 0.0                      # how fine the screen was when it was drawn
var land: Node   # the city this map is of, while it is still being built behind the one you are in (web.gd)
var origin := Vector2.ZERO             # world x, z of map pixel (0, 0)
var size_px := Vector2i.ONE
var tex: Texture2D
var disc: ColorRect
var mat: ShaderMaterial
var full := false
var zoom := 1600.0                     # metres across the big map
var pan := Vector2.ZERO                # world offset of the big map from you
var _drag := false
var _press := Vector2.ZERO
# GPS: a road graph of the drivable streets, a waypoint you click on the big map, and the route to it (or to the mission marker)
const DRIVE := ["residential", "secondary", "primary", "tertiary", "unclassified", "trunk", "living_street", "service"]
var astar := AStar2D.new()
var waypoint := Vector2.INF
var route := PackedVector2Array()
var _route_t := 0.0
var _blink := 0.0

## Rasterises the map once, on the GPU, in a SubViewport that renders a single frame.
func build(data: Dictionary, host: Node) -> void:
	main = host
	var lo := Vector2(INF, INF); var hi := Vector2(-INF, -INF)
	for r in data.get("roads", []):
		if Slice.due(): await Slice.rest()
		for q in r.p: lo = lo.min(Vector2(q[0], q[1])); hi = hi.max(Vector2(q[0], q[1]))
	lo -= Vector2(300, 300); hi += Vector2(300, 300)
	mpp = maxf(MPP, maxf(hi.x - lo.x, hi.y - lo.y) / 8000.0)
	origin = lo; size_px = Vector2i(ceili((hi.x - lo.x) / mpp), ceili((hi.y - lo.y) / mpp))
	var vp := SubViewport.new(); vp.size = size_px; vp.disable_3d = true; vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED; add_child(vp)
	var bg := ColorRect.new(); bg.color = LAND; bg.size = Vector2(size_px); vp.add_child(bg)
	var tri := MeshInstance2D.new(); tri.mesh = await _fills(data); vp.add_child(tri)
	var roads: Array = data.get("roads", [])
	var st := MeshInstance2D.new(); st.mesh = await _streets(roads); st.material = ShaderMaterial.new(); st.material.shader = Shader.new(); st.material.shader.code = STREET; vp.add_child(st)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE  # drawn once, when every street is in
	tex = vp.get_texture()
	fine = SubViewport.new(); fine.disable_3d = true; fine.size = Vector2i(2, 2); fine.world_2d = vp.world_2d; fine.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if RenderingServer.get_current_rendering_method() != "gl_compatibility": fine.msaa_2d = Viewport.MSAA_4X  # building corners
	add_child(fine)
	await _graph(roads)
	mat = ShaderMaterial.new(); mat.shader = Shader.new(); mat.shader.code = SHADER
	mat.set_shader_parameter("map", tex); mat.set_shader_parameter("fine", fine.get_texture()); mat.set_shader_parameter("map_m", Vector2(size_px) * mpp)
	disc = ColorRect.new(); disc.material = mat; disc.show_behind_parent = true; disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	disc.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(disc)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layout()
	get_viewport().size_changed.connect(_layout)

func _px(x: float, z: float) -> Vector2: return (Vector2(x, z) - origin) / mpp

## Water, parks and building footprints as one triangle mesh: each polygon triangulated once, invalid ones skipped.
func _fills(data: Dictionary) -> ArrayMesh:
	var v := PackedVector2Array(); var c := PackedColorArray()
	for layer in [["water", WATER], ["parks", PARK], ["buildings", BLDG]]:
		for poly in data.get(layer[0], []):
			if Slice.due(): await Slice.rest()
			var ring: Array = poly.p if poly is Dictionary else poly
			if ring.size() < 3: continue
			var pts := PackedVector2Array()
			for q in ring: pts.append(_px(q[0], q[1]))
			var idx := Geometry2D.triangulate_polygon(pts)
			for i in idx: v.append(pts[i]); c.append(layer[1])
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_COLOR] = c
	var m := ArrayMesh.new()
	if v.size() > 0: m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

## Streets at their real width as one mesh; the wide arterials and highways go last, in yellow, like a road atlas. Corners
## are mitred, and each end runs on a little so that streets meet without a notch.
func _streets(roads: Array) -> ArrayMesh:
	var v := PackedVector2Array(); var c := PackedColorArray(); var uv := PackedVector2Array(); var ix := PackedInt32Array()
	for major in [false, true]:
		for r in roads:
			if Slice.due(): await Slice.rest()
			var w: float = r.get("w", 8.0)
			if (w >= 15.0) != major: continue
			var pts := PackedVector2Array()
			for q in r.p:
				var at := _px(q[0], q[1])
				if pts.is_empty() or at.distance_squared_to(pts[-1]) > 0.0001: pts.append(at)
			var n := pts.size()
			if n < 2: continue
			var half := maxf(w / mpp, 1.6) * 0.5; var col := MAJOR if major else ROAD
			for i in n:
				var a := (pts[i] - pts[i - 1]).normalized() if i > 0 else (pts[1] - pts[0]).normalized()
				var b := (pts[i + 1] - pts[i]).normalized() if i < n - 1 else a
				var side := (a + b).orthogonal()
				side = a.orthogonal() if side.length_squared() < 0.01 else side.normalized() / maxf(side.normalized().dot(a.orthogonal()), 0.5)
				var p := pts[i] + (-a * half * 0.7 if i == 0 else (a * half * 0.7 if i == n - 1 else Vector2.ZERO))
				var k := v.size(); v.append(p + side * half); v.append(p - side * half); uv.append(Vector2(0, 1)); uv.append(Vector2(0, -1)); c.append(col); c.append(col)
				if i > 0: ix.append_array(PackedInt32Array([k - 2, k - 1, k, k, k - 1, k + 1]))
	var m := ArrayMesh.new()
	if v.size() > 0:
		var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_COLOR] = c; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_INDEX] = ix
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

## Draws the part in view again, sharp. `c`: the middle, `view`: metres across. Nothing to do while the last one still
## covers the view and is about as fine as the screen, or when the whole-map texture is fine enough already.
func _sharpen(c: Vector2, view: Vector2) -> void:
	var px := size.x * maxf(get_viewport().get_final_transform().get_scale().x, 1.0)  # real pixels: the UI is laid out in 1280x720
	var want := view.x / maxf(px, 1.0)
	if want > mpp * 0.8: _coarse(); return
	var need := Rect2(c - view * 0.5, view) if full else Rect2(c - view * 0.71, view * 1.42)  # the radar turns
	if fine_mpp > 0.0 and fine_at.encloses(need) and want > _asked * 0.7 and want < _asked * 1.5: return
	var most := 1280 if OS.has_feature("web") or OS.has_feature("mobile") else FINE
	var over := need.grow(maxf(need.size.x, need.size.y) * (0.15 if full else 0.5))
	fine_mpp = maxf(want, maxf(over.size.x, over.size.y) / most)
	if fine_mpp > mpp * 0.8: _coarse(); return
	_asked = want; fine_at = over; var at := Vector2i((over.size / fine_mpp).ceil()).max(Vector2i(2, 2))
	if fine.size != at: fine.size = at
	var k := mpp / fine_mpp  # the shapes are in the big texture's pixels
	fine.canvas_transform = Transform2D(0.0, Vector2(k, k), 0.0, -_px(over.position.x, over.position.y) * k)
	fine.render_target_update_mode = SubViewport.UPDATE_ONCE
	var all := Vector2(size_px) * mpp; var o := (over.position - origin) / all; var sz := Vector2(at) * fine_mpp / all
	mat.set_shader_parameter("fine_uv", Vector4(o.x, o.y, sz.x, sz.y))

func _coarse() -> void:
	if fine_mpp > 0.0 and fine_at.has_area(): fine.size = Vector2i(2, 2)  # its memory goes back
	fine_mpp = 0.0; fine_at = Rect2(); mat.set_shader_parameter("fine_uv", Vector4.ZERO)

## Streets as a graph: OSM roads share their junction points, so equal coordinates join up. Pieces through buildings are left out.
func _graph(roads: Array) -> void:
	var ids := {}
	for r in roads:
		if Slice.due(): await Slice.rest()
		if not (r.get("k", "") in DRIVE): continue
		var prev := -1
		for q in r.p:
			var key := Vector2i(roundi(q[0] * 10.0), roundi(q[1] * 10.0))
			var id: int = ids.get(key, -1)
			if id < 0: id = ids.size(); ids[key] = id; astar.add_point(id, Vector2(q[0], q[1]))
			if prev >= 0 and prev != id and _clear(astar.get_point_position(prev), astar.get_point_position(id)): astar.connect_points(prev, id)
			prev = id
	# Keep only the biggest connected street network: cutting roads under buildings can leave islands, and a route
	# that starts on one comes back empty. Everything else is disabled, so lookups never land there.
	var comp := {}; var best_c := -1; var best_n := 0
	for id in astar.get_point_ids():
		if comp.has(id): continue
		var c := comp.size(); var todo := [id]; var n := 0; comp[id] = c
		while not todo.is_empty():
			if Slice.due(): await Slice.rest()
			var u: int = todo.pop_back(); n += 1
			for v in astar.get_point_connections(u):
				if not comp.has(v): comp[v] = c; todo.append(v)
		if n > best_n: best_n = n; best_c = c
	_cell_ids.clear()
	for id in astar.get_point_ids():
		if Slice.due(): await Slice.rest()
		if comp[id] != best_c: astar.set_point_disabled(id, true); continue
		var q := astar.get_point_position(id); var k := Vector2i(floori(q.x / CELL), floori(q.y / CELL))
		if not _cell_ids.has(k): _cell_ids[k] = PackedInt32Array()
		_cell_ids[k].append(id)

const CELL := 50.0
var _cell_ids := {}   # Vector2i -> PackedInt32Array of live graph points, for nearest() and traffic spawns

## Live graph points within r of p.
func points_near(p: Vector2, r: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	for gx in range(floori((p.x - r) / CELL), floori((p.x + r) / CELL) + 1):
		for gz in range(floori((p.y - r) / CELL), floori((p.y + r) / CELL) + 1):
			for id in _cell_ids.get(Vector2i(gx, gz), PackedInt32Array()):
				if astar.get_point_position(id).distance_to(p) < r: out.append(id)
	return out

## The nearest road-graph point you can drive to in a straight line from p (else the plain nearest one).
func nearest(p: Vector2) -> int:
	var near := []
	for id in points_near(p, 120.0): near.append([astar.get_point_position(id).distance_squared_to(p), id])
	near.sort_custom(func(x, y): return x[0] < y[0])
	for c in near.slice(0, 24):
		if _clear(p, astar.get_point_position(c[1])): return c[1]
	return astar.get_closest_point(p)

## A road piece a car can actually drive: no building on it (OSM service roads and ramps can run under one).
func _clear(a: Vector2, b: Vector2) -> bool:
	var n := maxi(1, ceili(a.distance_to(b) / 5.0))
	for i in range(1, n):
		if (land if land else main.city).blocked(a.lerp(b, float(i) / n)): return false
	return true

func _set_waypoint(screen: Vector2) -> void:
	var here: Vector2 = main.action.here()
	var view := Vector2(zoom, zoom * size.y / size.x)
	var w := here + pan + (screen - size * 0.5) / size * view
	waypoint = Vector2.INF if waypoint != Vector2.INF and waypoint.distance_to(w) < zoom * 0.02 else w  # click it again to clear
	update_route()

## Road route from you to the waypoint, or to the mission marker when there is no waypoint.
func update_route() -> void:
	route = PackedVector2Array()
	if astar.get_point_count() == 0 or main.action == null: return
	var here: Vector2 = main.action.here(); var goal := waypoint
	if goal == Vector2.INF:
		for m in main.action.mission.get("markers", []):
			if is_instance_valid(m): goal = Vector2(m.global_position.x, m.global_position.z)
	if goal == Vector2.INF: return
	if waypoint != Vector2.INF and here.distance_to(waypoint) < 25.0: waypoint = Vector2.INF; return
	route = astar.get_point_path(nearest(here), nearest(goal))

func _layout() -> void:
	var s := get_viewport_rect().size
	if full:
		position = Vector2.ZERO; size = s
	else:
		var r := clampf(s.y * 0.13, 110.0, RADAR)  # about an eighth of the screen height, never more than RADAR
		size = Vector2(r, r); position = Vector2(22, s.y - r - 34)  # health and stamina bars sit under it

func show_full(on: bool) -> void:
	full = on; pan = Vector2.ZERO; _layout(); queue_redraw()
	mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE

## Big-map input, taken in _input so HUD layers above the map can't swallow it. Zoom: mouse wheel, trackpad pinch or
## two-finger scroll, + and - keys. Drag (or arrow keys) to move, click for a waypoint, T for GPS to another town (main.next_town).
func _input(e: InputEvent) -> void:
	if not full or not visible: return
	var used := true
	if e is InputEventMouseButton:
		var pos: Vector2 = e.position - global_position
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed: zoom_by(1.0 / 1.2)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed: zoom_by(1.2)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			_drag = e.pressed
			if e.pressed: _press = pos
			elif pos.distance_to(_press) < 5.0: _set_waypoint(pos)  # a click, not a drag
		else: used = false
	elif e is InputEventMagnifyGesture: zoom_by(1.0 / e.factor)
	elif e is InputEventPanGesture: zoom_by(pow(1.04, e.delta.y))
	elif e is InputEventMouseMotion and _drag: pan -= e.relative * zoom / size.x
	elif e is InputEventKey and e.pressed:
		match e.keycode:
			KEY_EQUAL, KEY_PLUS, KEY_KP_ADD: zoom_by(1.0 / 1.3)
			KEY_MINUS, KEY_KP_SUBTRACT: zoom_by(1.3)
			KEY_UP: pan.y -= zoom * 0.1
			KEY_DOWN: pan.y += zoom * 0.1
			KEY_LEFT: pan.x -= zoom * 0.1
			KEY_RIGHT: pan.x += zoom * 0.1
			_: used = false
	else: used = false
	if used: get_viewport().set_input_as_handled(); queue_redraw()

## A controller has no pointer: the waypoint goes where the crosshair is, the middle of the map.
func drop_pin() -> void: _set_waypoint(size * 0.5); queue_redraw()

func zoom_by(f: float) -> void:
	zoom = clampf(zoom * f, 250.0, 9000.0)

func _process(dt: float) -> void:
	visible = mat != null and main != null and main.player != null and (full or (main.state == "play" and main.settings.get("minimap", true)))
	if not visible: return
	_blink += dt
	_route_t -= dt
	if _route_t <= 0.0: _route_t = 1.0; update_route()
	var A = main.action; var here: Vector2 = A.here() if A else Vector2.ZERO
	var c := here + (pan if full else Vector2.ZERO)
	mat.set_shader_parameter("center", (c - origin) / (Vector2(size_px) * mpp))
	mat.set_shader_parameter("round_rect", not full)
	if full:
		mat.set_shader_parameter("rot", 0.0); mat.set_shader_parameter("view_m", Vector2(zoom, zoom * size.y / size.x)); _sharpen(c, Vector2(zoom, zoom * size.y / size.x))
	else:
		var span := 260.0 + (minf(absf(A.car_v), 30.0) * 8.0 if A and A.car else 0.0)  # pull out at speed
		mat.set_shader_parameter("rot", -main.player.yaw); mat.set_shader_parameter("view_m", Vector2(span, span)); _sharpen(c, Vector2(span, span))
	queue_redraw()

## World point to a spot on this control. The radar turns with the camera and pins far points to its rim.
func _to_screen(p: Vector2, here: Vector2) -> Vector2:
	if full:
		var view := Vector2(zoom, zoom * size.y / size.x)
		return size * 0.5 + (p - here - pan) / view * size
	var vm = mat.get_shader_parameter("view_m")
	var span: float = vm.x if vm != null else 300.0  # (the first draw after a map handoff can beat _process to it)
	var d := (p - here).rotated(main.player.yaw) / span * size.x
	if d.length() > size.x * 0.45: d = d.normalized() * size.x * 0.45
	return size * 0.5 + d

func _draw() -> void:
	if main == null or main.player == null or main.action == null: return
	var A = main.action; var here: Vector2 = A.here()
	if full:
		draw_rect(Rect2(0, 0, size.x, 96), Color(0.04, 0.045, 0.06, 0.85))
		var f: Font = main.ui.display
		draw_string(f, Vector2(40, 72), "VANCOUVER", HORIZONTAL_ALIGNMENT_LEFT, -1, 54, Color.WHITE)
	else:
		draw_arc(size * 0.5, size.x * 0.5 - 1.0, 0, TAU, 64, Color(0, 0, 0, 0.9), 3.0, true)
	# GPS route in magenta, like the real thing; on the radar only the part inside the circle
	if route.size() > 1:
		var pts := PackedVector2Array(); var lim := size.x * 0.44
		for q in route:
			var s := _to_screen(q, here)
			if not full and s.distance_to(size * 0.5) >= lim:
				if pts.size() > 1: draw_polyline(pts, Color("#ff4fd8"), 3.0 if not full else 4.0, true)
				pts = PackedVector2Array(); continue
			pts.append(s)
		if pts.size() > 1: draw_polyline(pts, Color("#ff4fd8"), 3.0 if not full else 4.0, true)
	if waypoint != Vector2.INF: _dot(_to_screen(waypoint, here), Color("#ff4fd8"), 6.0)
	# targets: mission markers yellow, thieves red, cops flashing red/blue
	for m in A.mission.get("markers", []):
		if is_instance_valid(m): _dot(_to_screen(Vector2(m.global_position.x, m.global_position.z), here), Color("#ffd23f"), 7.0)
	for t in A.mission.get("thieves", []):
		if t is Dictionary and not t.get("dead", false) and is_instance_valid(t.get("node")):
			_dot(_to_screen(Vector2(t.node.global_position.x, t.node.global_position.z), here), Color("#ff3b30"), 5.0)
	if main.shops:  # the gun store (orange G) and the respray (blue R)
		_icon(_to_screen(main.shops.gun_at, here), Color("#ff8a3b"), "G")
		_icon(_to_screen(main.shops.spray_at, here), Color("#5ab4ff"), "R")
		for h in main.shops.homes: _icon(_to_screen(h.at, here), Color.WHITE, "H")
		for t in main.shops.threads:
			if full or t.distance_to(here) < 600.0: _icon(_to_screen(t, here), Color("#c9a0ff"), "C")
		for p in main.shops.parlours:  # barber, cafe (F, food) and pawn shop
			if full or p.at.distance_to(here) < 600.0: _icon(_to_screen(p.at, here), Color(str(main.shops.LOOK[p.kind][3])), {"barber": "B", "cafe": "F", "pawn": "P"}[p.kind])
		for st in main.shops.stores:
			if full or st.at.distance_to(here) < 600.0: _icon(_to_screen(st.at, here), (Color("#ffd23f") if st.get("gas", false) else Color("#5fd35a")) if st.cool <= A.clock else Color("#6b7075"), "$")
	for o in main.net.others.values():  # other players, teal
		if full or o.to.distance_to(here) < 600.0: _dot(_to_screen(o.to, here), Color("#3fd9d0"), 5.0)
	for c in A.cops:
		var on := fmod(_blink, 0.5) < 0.25
		_dot(_to_screen(Vector2(c.node.global_position.x, c.node.global_position.z), here), Color("#ff3b30") if on else Color("#2a6bff"), 5.0)
	# you: an arrow pointing the way you face (the radar is already turned to the camera)
	var face: float = A.car_h if A.car else main.player.model.rotation.y - main.player.turn + PI
	var cy: float = 0.0 if full else main.player.yaw
	var rel: float = face - cy
	var at := _to_screen(here, here)
	var fwd := Vector2(-sin(rel), -cos(rel)); var side := Vector2(-fwd.y, fwd.x)
	var tip := at + fwd * 11.0
	draw_colored_polygon(PackedVector2Array([tip, at - fwd * 7.0 + side * 7.0, at - fwd * 3.0, at - fwd * 7.0 - side * 7.0]), Color.WHITE)
	draw_polyline(PackedVector2Array([tip, at - fwd * 7.0 + side * 7.0, at - fwd * 3.0, at - fwd * 7.0 - side * 7.0, tip]), Color(0, 0, 0, 0.8), 1.5, true)
	if full and main.pad and main.pad.on:
		var c := size * 0.5
		for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			draw_line(c + d * 7.0, c + d * 20.0, Color(0, 0, 0, 0.8), 5.0); draw_line(c + d * 8.0, c + d * 19.0, Color.WHITE, 2.0)
		var hint: String = main.pad.names("{A} waypoint    {LT} {RT} zoom    {Y} next town    {B} close"); var hf: Font = main.ui.body
		draw_string(hf, Vector2(40, size.y - 28), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
	if full: _mission_card()

## The big map's side card: the job you're on (title, what it's about, the step you're at, the pay and how far by
## road to the marker), or the next job for this hero when you're between missions, and the key to the colours.
func _mission_card() -> void:
	var A = main.action; var ui = main.ui; var w := 360.0; var x := size.x - w - 32.0; var y := 112.0
	var lines := []  # [text, size, colour, font]
	var m: Dictionary = A.mission
	if not m.is_empty():
		var def: Dictionary = m.def; var steps: Array = def.get("steps", [])
		lines.append([String(def.get("title", "JOB")), 30, Color("#ffd23f"), ui.display])
		if def.get("sub", "") != "": lines.append([String(def.sub), 15, Color(1, 1, 1, 0.75), ui.body])
		lines.append(["NOW  %d / %d" % [mini(int(m.step) + 1, steps.size()), steps.size()], 13, Color(1, 1, 1, 0.5), ui.body])
		lines.append([main.pad.prompt(A.objective()) if main.pad else A.objective(), 18, Color.WHITE, ui.body])
		if route.size() > 1:
			var road := 0.0
			for i in route.size() - 1: road += route[i].distance_to(route[i + 1])
			lines.append(["%s by road" % (("%.1f km" % (road / 1000.0)) if road >= 1000.0 else ("%d m" % int(road))), 15, Color("#ff4fd8"), ui.body])
		if def.has("reward"): lines.append(["Pays %s" % ui.dollars(int(def.reward)), 15, Color("#5fd35a"), ui.body])
	else:
		var nxt: String = A.next_for(main.who)
		lines.append(["NO JOB RIGHT NOW", 26, Color.WHITE, ui.display])
		if nxt != "": lines.append(["Next: %s" % String(A.MISSIONS[nxt].get("title", nxt)), 16, Color("#ffd23f"), ui.body])
		else: lines.append(["Free roam. Set a waypoint and drive.", 15, Color(1, 1, 1, 0.75), ui.body])
	lines.append(["", 8, Color.WHITE, ui.body])
	lines.append([A.story_line(), 13, Color(1, 1, 1, 0.6), ui.body])
	lines.append(["", 8, Color.WHITE, ui.body])
	for k in [["#ffd23f", "Job marker"], ["#ff4fd8", "Your route"], ["#ff3b30", "Targets and cops"], ["#ffffff", "You"]] + ([["#3fd9d0", "Other players"]] if main.settings.online else []):
		lines.append(["●  " + k[1], 14, Color(k[0]), ui.body])
	var h := 24.0
	for l in lines: h += _wrap_h(l[3], l[0], l[1], w - 36.0) + 6.0
	draw_rect(Rect2(x, y, w, h), Color(0.04, 0.045, 0.06, 0.86)); draw_rect(Rect2(x, y, 4, h), Color("#ff3b30"))
	var cy := y + 14.0
	for l in lines:
		var f: Font = l[3]; var fs: int = l[1]
		draw_multiline_string(f, Vector2(x + 20.0, cy + f.get_ascent(fs)), l[0], HORIZONTAL_ALIGNMENT_LEFT, w - 36.0, fs, -1, l[2])
		cy += _wrap_h(f, l[0], fs, w - 36.0) + 6.0

func _wrap_h(f: Font, text: String, fs: int, width: float) -> float:
	if text == "": return float(fs)
	return f.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, fs).y

func _icon(p: Vector2, col: Color, letter: String) -> void:
	draw_rect(Rect2(p - Vector2(9, 9), Vector2(18, 18)), Color(0, 0, 0, 0.85)); draw_rect(Rect2(p - Vector2(7.5, 7.5), Vector2(15, 15)), col)
	var f: Font = main.ui.display; var w := f.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	draw_string(f, p + Vector2(-w * 0.5, 5.5), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.05, 0.05, 0.06))

func _dot(p: Vector2, col: Color, r: float) -> void:
	draw_circle(p, r + 1.5, Color(0, 0, 0, 0.85)); draw_circle(p, r, col)
