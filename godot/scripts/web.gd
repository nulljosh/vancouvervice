extends Node
## The browser build. main.gd makes this first thing and asks it for the map. Its partner is the page script,
## tools/web_boot.js (window.vv). What it does:
## - Streets first: the game starts on the streets round the hero, then the whole city is built behind it, a few
##   milliseconds a frame (slice.gd), and takes the small one's place (grow, _swap).
## - Late packs: the other heroes, walkers, cars, art and music download after you're in the street (late).
## - A light start: every browser begins with 720 lines, no shadows and a short view, and steps up to the player's settings
##   once frames are steady. A browser drops the whole game when the graphics card runs out of memory or stays busy too
##   long (Safari: 15 seconds), and the first frame at full settings asked for everything at once.
## - /native/?play=1: straight into the street, for the landing page's frame. Asleep (no mouse, no sound) until a click.
## Headless QA runs all of it with --weblight: nothing here needs a browser except the page.

const Slice := preload("res://scripts/slice.gd")
const Traffic := preload("res://scripts/traffic.gd")
const LIGHT := {"shadows": false, "aa": 0, "view": 800.0}
const STEPS := ["", "scale", "view", "shadows", "aa"]
const WAIT := 4.0              # seconds of steady frames before each step up
const SMALL := 1200000         # a map with this much text or less is built whole
const ROOM := 400000           # the start streets reach as far as this much text goes (twice as much for the title's fly-over)
const NEAR := 500.0            # but never less than this many metres round the hero
const TITLE := 700.0           # (the title sees further)
const SHARE := 6000            # microseconds a frame for building the rest while you play, at the least (_pace)
const RUSH := 60000            # and at the most, when nobody is playing (the title, a pause)
const PLAY := 9000             # at the most while you play: the rest of the city never costs you the frame rate
const EDGE := 16000            # and when you are driving off the start streets
const PACKS := ["street", "heroes", "art", "music"]  # in the order they come (tools/web_packs.gd says what is in each)

var main: Node
var lvl := 0                   # steps up taken
var hold := false              # stay light: phones, and a browser that already lost the game once
var slow := 0                  # the longest one kind of material took to compile, in ms
var play := false              # ?play=1
var asleep := false            # nobody has clicked the game yet
var away := false              # scrolled out of view, or another tab
var part := false              # only the streets round `mid` are up
var growing := false           # the whole city is being built behind it
var rush := false              # somebody is waiting for it
var _calm := 16667.0           # microseconds a frame took just before the building began
var _most := RUSH              # the share that still left the frames alone
var fresh := false             # a new game began on the part map: the others' spots are worked out again on the whole one
var met := {}                  # heroes played on the part map: they stay where you left them
var moved := {}                # and those who came to the start streets for it, with the spot they came from
var mid := Vector2.ZERO
var reach := 0.0
var have := {}                 # packs that are in
var grown := 0                 # ms from the start of the rest of the city to the swap, for QA
var rough := 0.0               # the longest frame while it was built, in seconds
var _whole := {}               # the map, when it isn't in the page (QA)
var _probe := false
var _t := 0.0; var _n := 0; var _worst := 0.0
var _probe_t := 0.0; var _pack_t := 0.0
var _late := false             # the packs have been asked for
var _last := 0
var _state := ""
var _call: JavaScriptObject

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; Slice.stop()  # (a drive into the next town can leave a city half built)
	lvl = int(Engine.get_meta("vv_web_lvl", 0)); have = Engine.get_meta("vv_packs", {})
	if not OS.has_feature("web"): return
	hold = main.phone_web() or bool(js("vv.lite")); _probe = bool(js("/[?&]probe/.test(location.search)")); play = bool(js("vv.play"))
	asleep = play and not bool(js("vv.awake")); AudioServer.set_bus_mute(0, asleep)
	_call = JavaScriptBridge.create_callback(_from_page); JavaScriptBridge.get_interface("window").vvGame = _call; js("vv.sight()")
	stage("engine up")

static func js(code: String): return JavaScriptBridge.eval(code, true) if OS.has_feature("web") else null

## Tells the page how far the game has got.
func stage(what: String) -> void:
	print("web stage ", what)
	js("vvStage('%s',%d)" % [what, int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576)])

# --- the map -----------------------------------------------------------------

func areas_text() -> String:
	if not OS.has_feature("web"): return ""
	return await _page("vvMaps.areas()")

## Asks the page for a text until it has it. The page does the downloading and the retrying, and says so if it can't.
func _page(code: String) -> String:
	while true:
		var got = js(code)
		if got is String and got != "": return got
		await get_tree().process_frame
	return ""

## The map to start on: the streets round where the hero will stand, or all of it when it's small.
func first_map() -> Dictionary:
	mid = _where(); reach = NEAR if play or not main.handoff.is_empty() else TITLE; var d := {}
	if OS.has_feature("web"):
		d = main.read_map(await _page("vvMaps.cut('%s',%f,%f,%f,%d,%d)" % [main.area, mid.x, mid.y, reach, ROOM if reach == NEAR else ROOM * 2, SMALL])); reach = d.get("reach", reach)
	else:
		_whole = main.read_map(main._file_text(main.area)); if _whole.is_empty(): return {}
		bake(main, main.area, _whole); d = cut(_whole, mid, reach)
	part = d.get("part", false); stage("map read")
	return d

func _where() -> Vector2:
	var h: Dictionary = main.handoff
	if h.is_empty() and not play: return Vector2(main.FLY.x, main.FLY.z)  # the title
	if h.has("lat") and not h.has("switch") and not h.get("resume", false): return main.from_latlon(Vector2(h.lat, h.lon), main.area)
	var s: Dictionary = h if not h.is_empty() else main.read_save(main.SAVE); var name: String = h.get("switch", s.get("who", "Joshua"))
	var at = s.get("spots", {}).get(name)
	if at != null and s.get("areas", {}).get(name, main.area) == main.area and not h.get("fresh", false): return Vector2(at[0], at[1])
	return main.HEROES.Joshua.at if main.area == "downtown" else Vector2.ZERO

## Everything a map gets before a browser sees it: neighbours joined on, and each building's own draw (its seed and colour),
## so a building looks the same on the start map as on the whole one. tools/web_maps.gd runs this for every map.
static func bake(m: Node, name: String, d: Dictionary) -> void:
	m.whole_map(name, d, func(j: String) -> Dictionary: return m.read_map(m._file_text(j)))
	var c: Node = preload("res://scripts/city.gd").new(); var rng := RandomNumberGenerator.new(); rng.seed = 604  # city._buildings' own
	for b in d.buildings:
		if c._poly(b.p).size() < 3: continue
		b["rs"] = snappedf(rng.randf(), 0.0001); b["rp"] = rng.randi() % 5040  # (short, they are a tenth of the download; 5040 gives every palette the same colour the whole number would)
	c.free()

## What of a map lies within r of p. (vvMaps.cut in tools/web_boot.js does the same in the page.)
static func cut(d: Dictionary, p: Vector2, r: float) -> Dictionary:
	var out := {"part": true}
	for k in d:
		if not d[k] is Array or k == "origin": out[k] = d[k]; continue
		out[k] = d[k].filter(func(it) -> bool:
			var ring: Array = it.p if it is Dictionary else (it if it.size() > 0 and it[0] is Array else [it])
			var lo := Vector2(INF, INF); var hi := Vector2(-INF, -INF)
			for q in ring: lo.x = minf(lo.x, q[0]); lo.y = minf(lo.y, q[1]); hi.x = maxf(hi.x, q[0]); hi.y = maxf(hi.y, q[1])
			return lo.x < p.x + r and hi.x > p.x - r and lo.y < p.y + r and hi.y > p.y - r)
	return out

## Builds the whole city behind the one you're standing in, then changes over in one frame.
func grow() -> void:
	if not part or growing: return
	growing = true; rough = 0.0
	var t0 := Time.get_ticks_msec(); _since = t0; var m := main; Slice.start(_top() if rush else _least())
	var d := _whole
	if OS.has_feature("web"):
		var i := 0
		while true:  # a piece a frame: one parse of the lot would freeze the game for a second
			var piece: Dictionary = JSON.parse_string(await _page("vvMaps.piece('%s',%d)" % [m.area, i])); i += 1
			if piece.is_empty(): break
			for k in piece:
				if d.has(k) and d[k] is Array: d[k].append_array(piece[k])
				else: d[k] = piece[k]
			await Slice.rest()
	var c: Node3D = preload("res://scripts/city.gd").new(); c.visible = false; c.eager = false; m.add_child(c)
	await c.build(d); print("grow city ", Time.get_ticks_msec() - t0, " ms")
	var p: Node3D = preload("res://scripts/props.gd").new(); p.visible = false; p.process_mode = Node.PROCESS_MODE_DISABLED; m.add_child(p)
	await p.build(c); p.pois = d.get("pois", []); p.towers = c.named
	p.highway(c, m._towns(), float(m.areas.get(m.area, {}).get("scale", 1.0)))
	var l: Node = preload("res://scripts/loot.gd").new(); l.main = m; l.action = m.action; l.process_mode = Node.PROCESS_MODE_DISABLED; m.add_child(l); await l.build(c)
	var s: Node = null
	if m.shops:
		s = preload("res://scripts/shops.gd").new(); s.main = m; s.action = m.action; s.city = c; s.visible = false; s.process_mode = Node.PROCESS_MODE_DISABLED; m.add_child(s)
		await s.build(d.get("pois", []))
	print("grow props ", Time.get_ticks_msec() - t0, " ms")
	var mp: Control = preload("res://scripts/minimap.gd").new(); mp.visible = false; mp.process_mode = Node.PROCESS_MODE_DISABLED; mp.land = c; m.ui.add_child(mp); m.ui.move_child(mp, 0)
	await mp.build(d, m); await p.furniture(mp.astar, c); print("grow map ", Time.get_ticks_msec() - t0, " ms")
	for q in c._road_pts:  # city._open(), a bit at a time
		if Slice.due(): await Slice.rest()
		if c.blocked(q): continue
		var g: Vector2i = c._key(q.x, q.y, c.GRID)
		if not c._open_grid.has(g): c._open_grid[g] = []
		c._open_grid[g].append(q)
	c.set_view(m.view_now); var eye := _eye(); var keys: Array = c._blds.keys()
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return c._mid(a).distance_squared_to(eye) < c._mid(b).distance_squared_to(eye))
	for k: Vector2i in keys:
		if c._mid(k).distance_to(eye) > m.view_now + c.CHUNK * 2.0: break
		c._raise(k)
		if Slice.due(): await Slice.rest()
	var cells := {}
	for j in mp.astar.get_point_ids():
		if Slice.due(): await Slice.rest()
		Traffic.sig_add(mp.astar, j, cells, c)
	Slice.stop()
	while _busy(): await get_tree().process_frame
	_swap(c, p, l, s, mp, cells); growing = false; grown = Time.get_ticks_msec() - t0
	print("whole city up in ", grown, " ms, longest frame ", int(rough * 1000.0), " ms"); stage("whole city")

## Not while the camera is crossing to another hero, or he is in a shop: its room and its counter belong to the old streets.
func _busy() -> bool:
	var s: Node = main.shops
	return main.switching or (s != null and (s.inside != "" or s.open or s.wear_open or s.bay_open or not s.robbing.is_empty()))

func _eye() -> Vector2:
	var cam := get_viewport().get_camera_3d(); return Vector2(cam.global_position.x, cam.global_position.z) if cam else mid

func _swap(c: Node3D, p: Node3D, l: Node, s: Node, mp: Control, cells: Dictionary) -> void:
	var m := main; var T: Node = m.action.traffic; var g: AStar2D = m.map.astar
	for i in range(T.cars.size() - 1, -1, -1):  # traffic runs on the street graph's points: the same points, by their new numbers
		var car: Dictionary = T.cars[i]; var ok := true; var ids := {}
		for k in ["a", "b", "c"]:
			if car[k] < 0: continue
			var at := g.get_point_position(car[k]); var id := mp.astar.get_closest_point(at) as int
			ids[k] = id; ok = ok and id >= 0 and mp.astar.get_point_position(id).distance_to(at) < 0.5
		if ok: car.merge(ids, true)
		elif car.node != m.action.car: car.node.queue_free(); T.cars.remove_at(i)
	T._cells = cells; l.taken = m.loot.taken; mp.waypoint = m.map.waypoint
	var full: bool = m.map.full
	for o in [m.city, m.props, m.loot, m.shops, m.map]: if o: o.queue_free()
	m.map.visible = false; m.props.visible = false; m.city.visible = false
	if s:
		for k in ["drops", "sprays", "bought", "picked", "robs", "saves", "upgrades", "dressed", "_home_in", "_garage_done"]: s.set(k, m.shops.get(k))
		for cash in s.drops: cash.node.reparent(s)
		m.shops = s; s.visible = true; s.process_mode = Node.PROCESS_MODE_INHERIT
	m.city = c; m.props = p; m.loot = l; m.map = mp; m.action.city = c
	c.visible = true; p.visible = true
	for n in [p, l, mp]: n.process_mode = Node.PROCESS_MODE_INHERIT
	p.set_night(maxf(m.night, m.rain * 0.35)); if full: mp.show_full(true)
	part = false; _whole = {}
	if m.area == "downtown" and fresh:
		for h in m.HEROES: if h != m.who and (moved.has(h) or not met.has(h)): m.spots[h] = preload("res://scripts/player.gd").curb(c, c.open_spot(m.HEROES[h].at))
	elif not fresh:
		for h in moved: if h != m.who: m.spots[h] = moved[h]
	met = {}; moved = {}
	_job()

## A save whose hero stands off the start streets starts over on his own, like one in another town.
func far(p: Vector2) -> bool: return part and p.distance_to(mid) > reach * 0.6

## Tab works before the whole city is up: a hero whose own street isn't built yet comes to the start streets, a block or so
## from the middle. Once the city is up and you have switched away again, he is back where he was (_swap).
func place(hero: String) -> void:
	if not part: return
	met[main.who] = true; met[hero] = true
	if not far(main.spots[hero]): return
	var i: int = main.HEROES.keys().find(hero); var at: Vector2 = main.city.open_spot(mid + Vector2.from_angle(TAU * (i + 0.5) / main.HEROES.size()) * minf(140.0, reach * 0.3))
	if not moved.has(hero): moved[hero] = main.spots[hero]
	main.spots[hero] = preload("res://scripts/player.gd").curb(main.city, at)

## Waits for a hero's model, which is a download of its own. False: something else happened meanwhile.
func ready_for(hero: String, swap: bool) -> bool:
	var need := func() -> bool: return ResourceLoader.exists(main.HEROES[hero].scene)
	if need.call(): return true
	var was: String = main.state; var before: String = main.who; var said := 0.0; var line := "Getting %s ready" % ("Dad" if hero == "Brian" else hero)
	late(); js("vvPacks.first('heroes')"); js("vvSay('%s')" % line)
	while not need.call():
		if said <= 0.0: said = 3.0; main.ui.say(line + ".")
		await get_tree().process_frame
		said -= get_process_delta_time()
		if main.state != was or (swap and main.who != before): return false
	return true

## A new game on the start streets: the others are at home, which isn't up yet. _swap finds each a proper spot there.
func new_game() -> void:
	fresh = true; met = {}; moved = {}
	if part and main.area == "downtown":
		for h in main.HEROES: if h != "Joshua": main.spots[h] = main.HEROES[h].at

## You are about to drive off the start streets: a bigger share, still a playable one.
func hurry() -> void:
	rush = true
	if growing and Slice.share > 0: Slice.share = _top()

## The most of a frame the building may have right now. (Under 4 frames a second nobody is playing anyway, a test machine
## with no graphics card: half of each, or the city would never come.)
func _top() -> int:
	if main.state != "play" or main.qa != "": return RUSH
	return maxi(EDGE if rush else PLAY, int(_calm * 0.5) if _calm > 250000.0 else 0)

## No job until the whole city is up, everything but the music is in, and somebody is playing.
func hold_missions() -> bool: return part or asleep or not PACKS.all(func(n): return n == "music" or have.has(n))

func _job() -> void:
	if main.state in ["play", "map"] and not hold_missions() and main.action.mission.is_empty(): main.action.hero_changed(main.who)

# --- packs ---------------------------------------------------------------------

## Once the hero stands in the street (or the title is up): the page fetches the packs one after another.
func late() -> void:
	if _late: return
	_late = true
	if OS.has_feature("web"): js("vvPacks.start()")
	else: for n in PACKS: have[n] = true

func _packs() -> void:
	for n in PACKS:
		if have.has(n) or not bool(js("vvPacks.in('%s')" % n)): continue
		if not ProjectSettings.load_resource_pack("/%s.pck" % n): js("vvPacks.bad('%s')" % n); continue
		have[n] = true; Engine.set_meta("vv_packs", have); stage("pack " + n)
		if n == "music": main.audio.tune_in()
		if n == "art": art()
		if n == "heroes" and asleep: _dress()
		_job()
	if have.size() < PACKS.size() and bool(js("vvPacks.trouble()")): print("web: a download failed, told the player"); main.ui.say("Still fetching the rest of the game. Trying again.")

## Reads the other heroes' models before the first click, so the first Tab doesn't stop to do it.
var _crew := []
func _dress() -> void:
	for h in main.HEROES:
		await get_tree().process_frame
		if asleep: _crew.append(load(main.HEROES[h].scene))

## The menus' pictures. One that is still on its way shows the downtown panel and turns into itself when it lands. The comic
## sheet's panels are measured on the 3200 px original, and the browser's copy is smaller (tools/web_textures.sh).
func art() -> void:
	for a: Dictionary in main.ui.ART:
		var here := ResourceLoader.exists(a.tex); var t: Texture2D = load(a.tex if here else "res://assets/art/panel0.jpg"); var key := "%s%s" % [a.tex, a.get("region", "")]
		var at: AtlasTexture = main.ui._tex.get(key, AtlasTexture.new()); var k := t.get_width() / 3200.0
		at.atlas = t; at.region = Rect2(a.region.position * k, a.region.size * k) if here and a.has("region") else Rect2(Vector2.ZERO, t.get_size())
		main.ui._tex[key] = at

# --- start ----------------------------------------------------------------------

func start() -> void:
	stage("streets built")
	if lvl < STEPS.size() - 1:
		for k in LIGHT: if STEPS.find(k) > lvl: use(k, minf(LIGHT[k], main.settings[k]) if k == "view" else LIGHT[k])
		main._render_scale()
	if OS.has_feature("web"): js("vvPacks.start()")  # the other heroes and the cars download while the shaders compile
	await _warm()
	if OS.has_feature("web"): _packs()  # the art comes with the first download when there's a title to show
	var h: Dictionary = main.handoff
	if not h.is_empty() and not h.get("fresh", false): await ready_for(str(h.get("switch", h.get("who", "Joshua"))), false)
	if main.qa != "": rush = DisplayServer.get_name() != "headless"; late(); await grow()  # QA checks the whole city, the one that took over

## Puts a setting in use without changing what the player chose.
func use(k: String, v) -> void:
	var chosen = main.settings[k]; main.set_setting(k, v, false); main.settings[k] = chosen

## Compiles the city's shaders one kind at a time behind the loading picture, a frame each, so no single frame keeps the
## graphics card busy long enough for the browser to give up on it.
func _warm() -> void:
	main.drone.current = true
	if play or not main.handoff.is_empty(): main.drone.global_position = Vector3(mid.x, 30, mid.y + 60); main.drone.rotation = Vector3(-0.35, 0, 0)
	else: main._fly(0.0)
	var c: Node = main.city; c.stream(_eye(), mid); c.eager = false
	var kinds := {}
	for n: GeometryInstance3D in main.find_children("*", "GeometryInstance3D", true, false):
		var key := _kind(n); if not kinds.has(key): kinds[key] = []
		kinds[key].append([n, n.layers]); n.layers = 0
	var all := Time.get_ticks_msec()
	for key in kinds:
		var t := Time.get_ticks_msec()
		for e in kinds[key]: e[0].layers = e[1]
		await get_tree().process_frame; js("(function(){var g=document.querySelector('canvas').getContext('webgl2');return g?g.getError():0})()")  # waits for the card
		var ms := Time.get_ticks_msec() - t; slow = maxi(slow, ms)
		if ms > 250: print("warm ", key, " ", ms, " ms")
	print("warmed ", kinds.size(), " kinds in ", Time.get_ticks_msec() - all, " ms, slowest ", slow, " ms"); stage("warm")

func _kind(n: GeometryInstance3D) -> String:
	var m: Material = n.material_override; var mesh: Mesh = null
	if n is MeshInstance3D: mesh = n.mesh
	elif n is MultiMeshInstance3D and n.multimesh: mesh = n.multimesh.mesh
	if m == null and mesh and mesh.get_surface_count() > 0: m = mesh.surface_get_material(0)
	if m is ShaderMaterial: return "%s %s" % [n.get_class(), m.shader.resource_path.get_file()]
	if m is BaseMaterial3D: return "%s t%d s%d v%d e%d b%d f%d c%d" % [n.get_class(), m.transparency, m.shading_mode, int(m.vertex_color_use_as_albedo), int(m.emission_enabled), m.billboard_mode, m.distance_fade_mode, m.cull_mode]
	return n.get_class()

## ?play=1: no title, straight into the street. A saved game carries on.
func straight_in() -> void:
	if main.read_save(main.SAVE).is_empty(): main.new_game()
	else: main.continue_game()

# --- the page round the game ------------------------------------------------------

func _from_page(args: Array) -> void:
	match str(args[0]):
		"wake":
			if not asleep: return
			asleep = false; AudioServer.set_bus_mute(0, false); main.idle(0)
			if main.state == "play": main._grab()
			_job()
		"unlock":  # Esc gave the mouse back
			if main.state == "play" and main.touch == null and not main.switching: main.pause_game()
		"hide": away = true
		"show": away = false

## Nobody can see it: stop the clock and the drawing. Building the rest carries on.
func _rest() -> void:
	var on: bool = away and main.state in ["play", "title", "pause", "map"]
	if get_tree().paused == on: return
	get_tree().paused = on; RenderingServer.render_loop_enabled = not on

# --- every frame --------------------------------------------------------------------

func _process(dt: float) -> void:
	var st: String = main.state
	if st != _state and st in ["intro", "title", "play"]: _state = st; stage(st); if asleep and st == "play": main.idle(30)
	var now := Time.get_ticks_usec()
	if st != "boot" and (part or not _late) and not growing and _wait((now - _last) / 1000000.0): late(); grow()
	if growing: rough = maxf(rough, (now - _last) / 1000000.0); _pace(now - _last)
	_last = now
	if _late and have.size() < PACKS.size():
		_pack_t -= dt; if _pack_t <= 0.0: _pack_t = 0.3; _packs()
	if part and not rush and main.player and Vector2(main.player.global_position.x, main.player.global_position.z).distance_to(mid) > reach - 200.0: hurry()  # driving off the start streets
	if OS.has_feature("web"): _rest()
	if main.qa == "" and not asleep: step(dt)
	if _probe: _report(dt)

## A second of play (or of the opening) before the rest starts, so the first steps are smooth. `took` is by the real clock:
## Godot never hands _process more than about 0.13 s, so by `dt` one frame a second looked like seven and _top's rule for
## slow machines never came in (no city after 15 minutes in Chrome on the test machines, 2026-12-25).
var _wait_t := 0.0; var _wait_n := 0
func _wait(took: float) -> bool:
	if _wait_n == 0: _wait_n = 1; return false  # the long frame after loading
	_wait_t += took; _wait_n += 1; _calm = _wait_t * 1000000.0 / (_wait_n - 1); return _wait_t > 1.0 and (_wait_n > 20 or _wait_t > 5.0)

## How much of a frame the building gets: a little more for as long as frames keep their time, less once one runs long. A
## machine that draws slowly gives an eighth of its frame, or the city would take minutes there.
## And the longer it goes on the more it gets, up to half, but never more than _top: with no such limit a machine at 15
## frames a second gave it 30 ms of each, which kept it at 15 (Joshua's iMac, 2026-12-25).
var _since := 0
func _least() -> int:
	var part_of := minf(0.5, 0.125 * (1.0 + (Time.get_ticks_msec() - _since) / 30000.0)); return clampi(int(_calm * part_of), SHARE, _top())
func _pace(took: int) -> void:
	if Slice.share == 0: return
	if rush: Slice.share = _top(); return
	if took > _calm * 1.3: _most = maxi(_least(), Slice.share * 7 / 10); Slice.share = _most
	else: _most = maxi(mini(_most + 20, _top()), _least()); Slice.share = clampi(Slice.share * 11 / 10, _least(), _most)

## One step up after WAIT seconds of steady frames. A step that costs the frame rate is taken back and ends the climb, and
## so is the last one whenever the game stays under 45 frames a second for three looks in a row.
var _low := 0; var _new := false
func step(dt: float) -> void:
	if away or ((part or growing) and lvl >= 1) or not main.state in ["title", "play"]: _t = 0.0; _n = 0; _worst = 0.0; return
	_t += dt; _n += 1; _worst = maxf(_worst, dt)
	if _t < WAIT: return
	var fps := _n / _t; var worst := _worst; _t = 0.0; _n = 0; _worst = 0.0
	if fps >= 45.0: _low = 0; _new = _new and worst > 0.2
	elif lvl >= 2:  # a longer view, shadows or anti-aliasing were too much here
		_low += 1
		if not _new and _low < 3 and fps >= 30.0: return
		use(STEPS[lvl], minf(LIGHT.view, main.settings.view) if STEPS[lvl] == "view" else LIGHT[STEPS[lvl]]); lvl -= 1; Engine.set_meta("vv_web_lvl", lvl); hold = true; _low = 0; _new = false
		print("web graphics: back to step ", lvl, " (", int(fps), " fps)"); return
	if hold or lvl >= STEPS.size() - 1 or fps < 45.0 or worst > 0.2: return
	var k: String = STEPS[lvl + 1]
	if k in ["shadows", "aa"] and slow > 3000: hold = true; print("web graphics: stays at step ", lvl, " (shaders take ", slow, " ms each here)"); return
	lvl += 1; Engine.set_meta("vv_web_lvl", lvl); _new = true
	if k == "scale": main.dyn_s = 0.0
	use(k, main.settings[k]); print("web graphics: step ", lvl, " ", k)

## /native/?probe (tests/web_play.mjs): four times a second, where the hero is and where the buttons are.
func _report(dt: float) -> void:
	_probe_t -= dt; if _probe_t > 0.0: return
	_probe_t = 0.25; var room := get_viewport().get_visible_rect().size; var btn := []; var P: Node3D = main.player
	for b: Button in main.ui.find_children("*", "Button", true, false):
		if b.is_visible_in_tree(): var at := b.get_global_rect().get_center() / room; btn.append([b.text, at.x, at.y])
	var mb := func(what: int) -> float: return snappedf(RenderingServer.get_rendering_info(what) / 1048576.0, 0.1)
	js("window.vvProbe=" + JSON.stringify({"state": main.state, "x": P.global_position.x if P else 0.0, "y": P.global_position.y if P else 0.0, "z": P.global_position.z if P else 0.0, "fps": Engine.get_frames_per_second(), "lvl": lvl, "scale": get_viewport().scaling_3d_scale, "who": main.who,
		"part": part, "share": Slice.share, "cap": Engine.max_fps, "asleep": asleep, "paused": get_tree().paused, "muted": AudioServer.is_bus_mute(0), "mouse": Input.mouse_mode, "packs": have.keys(), "job": main.action.mission.get("id", "") if main.action else "",
		"textures": mb.call(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED), "buffers": mb.call(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED), "total": mb.call(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED), "heap": int(OS.get_static_memory_usage() / 1048576), "buttons": btn}))

## Headless QA with --weblight, from main._qa.
func qa(check: Callable) -> void:
	var m := main; var s: Dictionary = m.settings; var chosen := s.duplicate(); hold = false; lvl = 0; slow = 0; for k in LIGHT: use(k, LIGHT[k])
	check.call(not part and grown > 0 and m.city._live.size() > 0 and m.action.city == m.city and m.shops.city == m.city and m.props.land == m.city, "a browser starts on the streets round you, and the whole city takes over (%d ms, sliced)" % grown)
	check.call(s == chosen and not m.sun.shadow_enabled and m.city._view == 800.0 and m._dyn_top() <= 1.0, "a browser starts light and keeps the player's settings")
	for i in 4: _t = WAIT; _n = 300; _worst = 0.0; step(0.0)
	check.call(lvl == 4 and m.sun.shadow_enabled == s.shadows and m.city._view == s.view and m.get_viewport().msaa_3d == Viewport.MSAA_2X, "steady frames step a browser up to full graphics")
	lvl = 3; _t = WAIT; _n = 40; step(0.0); check.call(hold and not m.sun.shadow_enabled, "a step that costs the frame rate is taken back")
	hold = false; lvl = 4; use("aa", s.aa); _new = true; _t = WAIT; _n = 100; step(0.0); check.call(hold and lvl == 3 and m.get_viewport().msaa_3d == Viewport.MSAA_DISABLED, "and so is the last one (25 fps)")
	_t = WAIT; _n = 160; step(0.0); var kept := lvl == 3; for i in 2: _t = WAIT; _n = 160; step(0.0)
	check.call(kept and lvl == 2 and not m.sun.shadow_enabled, "40 frames a second for a while gives up one more")
	# Tab before the whole city is up
	var was := [part, mid, reach, m.spots.duplicate(), m.state, m.qa, rush, _calm]
	part = true; mid = m.HEROES.Joshua.at; reach = NEAR; m.spots["Brian"] = mid + Vector2(2600, 0); place("Brian")
	check.call(m.spots.Brian.distance_to(mid) < 300.0 and not far(m.spots.Brian) and moved.has("Brian"), "a hero whose street isn't up yet comes to the start streets (%d m off)" % int(m.spots.Brian.distance_to(mid)))
	m.state = "play"; m.qa = ""; var tops := []
	for r in [false, true]: for c in [16667.0, 66000.0]: rush = r; _calm = c; tops.append(_top())
	var w := [_wait_t, _wait_n]; _wait_t = 0.0; _wait_n = 0; rush = false
	for i in 6: _wait(1.0)
	var slow_top := _top(); _wait_t = w[0]; _wait_n = w[1]
	part = was[0]; mid = was[1]; reach = was[2]; m.spots = was[3]; m.state = was[4]; m.qa = was[5]; rush = was[6]; _calm = was[7]; met = {}; moved = {}
	check.call(tops == [PLAY, PLAY, EDGE, EDGE], "building the rest never takes more than %d ms of a frame you play, on a slow machine too" % (EDGE / 1000))
	check.call(slow_top >= 400000, "at one frame a second it takes half of each, so the city still comes (%d ms)" % (slow_top / 1000))
	lvl = 4; Engine.set_meta("vv_web_lvl", 4); hold = false; _low = 0; _new = false; for k in LIGHT: use(k, s[k])
	m.city.eager = true
