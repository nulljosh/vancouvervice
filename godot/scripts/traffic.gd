extends Node3D
## Traffic: cars that drive the GPS street graph in the right-hand lane. They run on rails (graph edges never pass
## through buildings), wander at junctions, queue behind the car ahead, stop and honk for you, U-turn when the way
## stays blocked, and give up their car when you pull the driver out (E). action.gd owns this node and calls tick().

const MAX := 14
const LANE := 1.25           # metres right of the centreline: clear of the oncoming lane and of cars parked at 3.2 m
const NEAR := 230.0          # cars further than this from the hero are removed
const LONG := 4.4            # bumper to bumper, for the overlap test (the sedan is 4.56 m long, 1.96 m wide)
const PAINT := ["#f2f2f2", "#2a2c30", "#c8343a", "#2f5d9e", "#b8bec6", "#3f6b4a", "#e0b23a", "#7a3b5e"]

var action: Node3D
var cars: Array = []         # {node, a, b, c (graph ids: from, to, after), t (0..1 along a-b), v, cruise, h, wait, blocked_t, honk_t, moved}
var last = null        # the car hits() last bumped into
var _spawn_t := 0.0
var horn: AudioStreamPlayer3D

func setup(a: Node3D) -> void:
	action = a
	horn = AudioStreamPlayer3D.new(); horn.stream = load("res://assets/audio/horn.ogg"); horn.bus = "SFX"; horn.unit_size = 14.0; horn.max_polyphony = 3; add_child(horn)

func clear() -> void:
	for c in cars: c.node.queue_free()
	cars.clear()

func _g() -> AStar2D: return action.main.map.astar
func _pos(id: int) -> Vector2: return _g().get_point_position(id)
static func _right(d: Vector2) -> Vector2: return Vector2(-d.y, d.x)   # the driver's right, with +x east and +z south

## Where a car sits on its rail: along a-b, shifted into the right-hand lane.
func rail(c: Dictionary) -> Vector2:
	var pa := _pos(c.a); var pb := _pos(c.b); var d := (pb - pa).normalized()
	return pa.lerp(pb, c.t) + _right(d) * LANE

func _dir(c: Dictionary) -> Vector2: return (_pos(c.b) - _pos(c.a)).normalized()

## The next node after cur, coming from prev: mostly straight on, sometimes a turn, a U-turn only at a dead end.
## A fleeing car (flee) picks whichever way takes it furthest from you.
func _next(prev: int, cur: int, flee := false) -> int:
	var g := _g(); var come := (_pos(cur) - _pos(prev)).normalized(); var best := prev; var bw := -INF
	var me: Vector2 = action.here(); var away: Vector2 = (_pos(cur) - me).normalized()
	for n in g.get_point_connections(cur):
		if n == prev or g.is_point_disabled(n): continue
		var dn := (_pos(n) - _pos(cur)).normalized()
		var w: float = come.dot(dn) * 0.5 + away.dot(dn) * 2.0 + randf() * 0.6 if flee else come.dot(dn) + randf() * 1.6
		if w > bw: bw = w; best = n
	return best

## A mission car that runs from you: spawned on the road nearest p, fast, never despawned, steering away from you.
func flee(p: Vector2) -> Dictionary:
	var c := spawn(_g().get_closest_point(p))
	if c.is_empty(): return c
	c.flee = true; c.cruise = 11.5; c.c = _next(c.a, c.b, true)
	return c

func spawn(at_id: int) -> Dictionary:
	var g := _g(); var outs: Array = []
	for n in g.get_point_connections(at_id):
		if not g.is_point_disabled(n): outs.append(n)
	if outs.is_empty(): return {}
	var b: int = outs[randi() % outs.size()]
	var n := Node3D.new(); add_child(n)
	var roll := randf(); var kind := "taxi" if roll < 0.14 else ("van" if roll < 0.26 else "sedan")
	var m: Node3D = action.car_body(kind); n.add_child(m); n.set_meta("kind", kind)
	action.solid(n)  # solid on foot: its box rides the rail with it
	var tint := Color(PAINT[randi() % PAINT.size()])
	for mi in (m.find_children("*", "MeshInstance3D", true, false) if kind == "sedan" else []):
		for i in mi.mesh.get_surface_count():
			var bm = mi.mesh.surface_get_material(i)
			if bm is StandardMaterial3D: bm = bm.duplicate(); bm.albedo_color = tint; mi.set_surface_override_material(i, bm)
	var c := {"node": n, "a": at_id, "b": b, "c": -1, "t": 0.0, "v": 0.0, "cruise": randf_range(9.0, 13.0), "h": 0.0, "wait": -9.0, "blocked_t": 0.0, "honk_t": 0.0, "moved": 0.0}
	c.c = _next(c.a, c.b)
	var p := rail(c); var d := _dir(c)
	c.h = atan2(-d.x, -d.y); n.global_position = Vector3(p.x, 0.0, p.y); n.rotation.y = c.h; action.smooth(n)
	cars.append(c)
	return c

## Up to n new cars on the streets 70 to 170 m from p.
func populate(p: Vector2, n: int) -> void:
	var ids: PackedInt32Array = action.main.map.points_near(p, 170.0)
	var tries := 0
	while n > 0 and cars.size() < MAX and tries < 40 and ids.size() > 0:
		tries += 1
		var id := ids[randi() % ids.size()]; var q := _pos(id)
		if q.distance_to(p) < 70.0: continue
		var free := true
		for c in cars:
			if Vector2(c.node.global_position.x, c.node.global_position.z).distance_to(q) < 15.0: free = false; break
		if free: spawn(id); n -= 1

## Distance to the nearest car or person in the lane ahead of p heading d (INF if clear), and whether it's the hero.
func ahead(p: Vector2, d: Vector2, reach: float, skip = null) -> Array:
	var r := _right(d); var res := [INF, false, false, ""]  # distance, is it you, is it a car waiting at a light, what it is
	var check := func(q: Vector2, width: float, is_hero: bool, queued := false, what := ""):
		var rel := q - p; var f := rel.dot(d)
		if f > 0.5 and f < reach and absf(rel.dot(r)) < width and f < res[0]: res[0] = f; res[1] = is_hero; res[2] = queued; res[3] = what
	for o in cars:
		if o != skip: check.call(Vector2(o.node.global_position.x, o.node.global_position.z), 1.6, false, o.get("queued", false), "traffic")
	for c in action.cops: check.call(Vector2(c.node.global_position.x, c.node.global_position.z), 1.8, false, false, "cop")
	var mc = action.mission.get("car")
	if mc != null and is_instance_valid(mc) and mc != action.car: check.call(Vector2(mc.global_position.x, mc.global_position.z), 1.8, false, false, "mission car")
	var blocker: Node3D = null
	for n in action.cars:  # parked and abandoned cars, the hero's included
		if is_instance_valid(n) and n != action.car:
			var f0: float = res[0]
			check.call(Vector2(n.global_position.x, n.global_position.z), 1.9, false, false, "parked")
			if res[0] < f0: blocker = n
	check.call(action.here(), 2.0, true, false, "hero")
	# Traffic nose to nose with a parked car in its lane: the tow truck comes for it (action._populate). The Rainy Day
	# film sat 5 minutes behind a sedan parked sideways across a lane at Granville and 4th.
	if skip != null and blocker != null and res[3] == "parked" and res[0] < 8.0: blocker.set_meta("tow", true)
	return res

## A blocked car turns round once, then not again for 20 s: boxed in front and back (a stopped hero, a jam) it used to
## flip every 5 s and spin in place (seen live 2026-12-13 on Burrard Bridge).
static func may_turn(blocked_t: float, turned_t: float, flee: bool) -> bool:
	return blocked_t > (1.5 if flee else 5.0) and turned_t <= 0.0

## A car crossing my path at a junction: yield to traffic on my right (the other car then sees me on its left and
## goes), so two cars never meet in the middle. Looks 2.5 s ahead for the closest approach between the two.
func _cross(c: Dictionary, p: Vector2, d: Vector2) -> bool:
	for o in cars:
		if o == c: continue
		var q := Vector2(o.node.global_position.x, o.node.global_position.z); var rel := q - p
		if rel.length() > 22.0 or rel.dot(d) < -2.0: continue
		var od := Vector2(-sin(o.h), -cos(o.h))
		if absf(od.dot(d)) > 0.7: continue  # same or opposite way: the lane check handles those
		var dv: Vector2 = od * o.v - d * maxf(c.v, 2.0)
		var t := clampf(-rel.dot(dv) / maxf(dv.length_squared(), 0.01), 0.0, 2.5)
		if (rel + dv * t).length() < 3.4 and rel.dot(_right(d)) > 0.0: return true
	return false

## True if a car body at q overlaps another car more than it did at p: the last guard, so a car never drives into
## or through another one however the lane checks missed it.
func _overlaps(c: Dictionary, p: Vector2, q: Vector2) -> bool:
	var others: Array = []
	for o in cars: if o != c: others.append(o.node)
	for k in action.cops: others.append(k.node)
	for n in action.cars: if n != action.car: others.append(n)
	if action.car: others.append(action.car)
	for n in others:
		if not is_instance_valid(n): continue
		var o := Vector2(n.global_position.x, n.global_position.z); var rel := q - o
		if rel.length() > 6.0 or rel.length() >= (p - o).length(): continue
		var f := Vector2(-sin(n.rotation.y), -cos(n.rotation.y))
		var lim_a := LONG * (0.5 + 0.5 * absf(cos(angle_difference(c.h, n.rotation.y)))) + 0.3
		if absf(rel.dot(f)) < lim_a and absf(rel.dot(_right(f))) < 1.9: return true
	return false

func tick(dt: float) -> void:
	var me: Vector2 = action.here()
	_spawn_t -= dt
	if _spawn_t <= 0.0:
		_spawn_t = 0.5
		for c in cars.duplicate():
			if not c.get("flee", false) and Vector2(c.node.global_position.x, c.node.global_position.z).distance_to(me) > NEAR: c.node.queue_free(); cars.erase(c)
		populate(me, 2)
	for c in cars: _step(c, dt)
	for c in cars.duplicate():  # a jam that never clears: _step marks the stuck car, out of sight, that leaves the map
		if c.get("gone", false): c.node.queue_free(); cars.erase(c)

## Traffic lights (3.0). Every junction where three or more streets meet runs a 24 s cycle: one axis green 10 s and
## amber 2 s while the crossing axis is red, then the other way round. The axis is set by the junction's first street;
## nodes are grouped in 30 m cells like the signal poles (props.furniture), which paint their lamps from the same cycle
## (signal.gdshader reads the global sig_clock = action.clock), so the lamp you see is the one the cars obey.
## Cars stop 9 m short on red, and on amber if they can stop in time. Fleeing cars run them; you can too.
const CYCLE := 24.0
static func sig_state(off: float, axis: int, t: float) -> int:  # 0 green, 1 amber, 2 red
	var k := fposmod(t + off, CYCLE)
	if axis == 0: return 0 if k < 10.0 else (1 if k < 12.0 else 2)
	return 2 if k < 12.0 else (0 if k < 22.0 else 1)
static func sig_cell(p: Vector2) -> Vector2i: return Vector2i(floori(p.x / 30.0), floori(p.y / 30.0))
static func sig_off(p: Vector2) -> float: return float(hash(sig_cell(p)) % 240) / 10.0
var _cells := {}  # 30 m cell -> its first junction's reference direction, built once like props.furniture's poles
func sig_ref(id: int):
	var g := _g()
	if _cells.is_empty():
		_cells["built"] = true
		for j in g.get_point_ids():
			var cn := g.get_point_connections(j)
			if cn.size() < 3: continue
			var cp := g.get_point_position(j); var k := sig_cell(cp)
			if not _cells.has(k): _cells[k] = (g.get_point_position(cn[0]) - cp).normalized()
	if g.get_point_connections(id).size() < 3: return null
	return _cells.get(sig_cell(g.get_point_position(id)))
## Metres to the stop line of a red (or amber it can stop for) on the next two pieces of road, or INF.
func red_ahead(c: Dictionary) -> float:
	var pa := _pos(c.a); var pb := _pos(c.b); var to_go: float = (1.0 - c.t) * pa.distance_to(pb)
	var legs := [[c.a, c.b, to_go]]
	if c.c >= 0 and c.c != c.a: legs.append([c.b, c.c, to_go + pb.distance_to(_pos(c.c))])
	for leg in legs:
		var ref = sig_ref(leg[1])
		if ref == null: continue
		var d: Vector2 = (_pos(leg[1]) - _pos(leg[0])).normalized(); var dist: float = leg[2]
		var st := sig_state(sig_off(_pos(leg[1])), 0 if absf(d.dot(ref)) > 0.707 else 1, action.clock)
		if dist > 8.0 and (st == 2 or (st == 1 and dist - 9.0 > c.v * c.v / 12.0)): return dist - 9.0
		return INF  # the first light ahead is green (or too late to stop): go
	return INF

func _step(c: Dictionary, dt: float) -> void:
	var g := _g(); var pa := _pos(c.a); var pb := _pos(c.b); var L := maxf(0.1, pa.distance_to(pb)); var d := (pb - pa) / L
	var p := rail(c)
	var want: float = c.cruise; var flee: bool = c.get("flee", false)
	if flee:
		if action.D.hp(c.node) < 55.0: want *= 0.75  # smoking: it's slowing down
		var gap: float = p.distance_to(action.here())
		if gap > 80.0: want *= 0.5  # he thinks he's lost you: eases off, so the chase stays on
	if c.c >= 0 and c.c != c.a:  # slow for a corner coming up
		var turn := absf(d.angle_to((_pos(c.c) - pb).normalized()))
		if turn > 0.6 and (1.0 - c.t) * L < 16.0: want = minf(want, 7.0 if flee else 5.0)
	var a: Array = ahead(p, d, 16.0, c)
	if a[0] < INF: want = minf(want, maxf(0.0, (a[0] - 6.0) * 1.2))
	c.queued = false
	if not flee:
		var stop := red_ahead(c)
		if stop < INF: want = minf(want, maxf(0.0, stop * 0.9)); c.queued = c.v < 2.0 and stop < 3.0
		if a[2] and a[0] < 10.0 and c.v < 2.0: c.queued = true  # in the queue behind it
	if not flee and _cross(c, p, d): want = minf(want, 0.0 if c.v < 4.0 else c.v * 0.5)
	c.wait -= dt; c.turned_t = maxf(0.0, float(c.get("turned_t", 0.0)) - dt)
	if c.wait > 0.0 or c.get("give_t", 0.0) > 0.0: want = 0.0  # give_t: backing off out of a jam (below)
	c.v = move_toward(c.v, want, (6.0 if want > c.v else 14.0) * dt)
	# stuck behind you or a parked car: honk, then turn around
	if c.v < 0.3 and a[0] < 10.0 and not a[2]:  # (a queue at a light isn't a blockage: no honking, no U-turn)
		c.blocked_t += dt
		if a[1] and c.blocked_t > 1.5: _honk(c)
		if may_turn(c.blocked_t, float(c.get("turned_t", 0.0)), flee): var t0: int = c.a; c.a = c.b; c.b = t0; c.t = 1.0 - c.t; c.c = _next(c.a, c.b); c.blocked_t = 0.0; c.turned_t = 20.0
	else: c.blocked_t = 0.0
	c.honk_t -= dt
	var t_was: float = c.t
	c.t += c.v * dt / L
	if c.t < 1.0 and _overlaps(c, p, rail(c)):  # would push into a car: stop here instead
		c.t = t_was; c.v = 0.0; c.jam_t = c.get("jam_t", 0.0) + dt  # its own timer: the lane check above resets blocked_t
		if c.jam_t > 5.0: var t1: int = c.a; c.a = c.b; c.b = t1; c.t = 1.0 - c.t; c.c = _next(c.a, c.b); c.jam_t = 0.0
	else: c.jam_t = 0.0
	# A jam that never clears (a car stopped across both lanes, queues nose to tail at each end, U-turns that just swap
	# lanes): after 8 s at a standstill, not at a light, a car 45 m or more from you leaves the map (more spawn
	# elsewhere), and one closer backs up to 8 m at a walking pace, if its rear is clear, to give you room to turn.
	if c.v < 0.3 and not c.queued: c.stuck_t = c.get("stuck_t", 0.0) + dt
	else: c.stuck_t = 0.0
	if c.v > 3.0: c.tries = 0  # rolling again: the count starts over
	if c.stuck_t > 8.0:
		c.stuck_t = 0.0; c.tries = c.get("tries", 0) + 1
		# Boxed in near you (a car each end, its back-off blocked too): after three goes it leaves once it's off
		# screen, and after five it leaves anyway. A gridlock that never clears is worse than one car vanishing.
		var cam := get_viewport().get_camera_3d(); var seen: bool = cam != null and cam.is_position_in_frustum(c.node.global_position)
		if p.distance_to(action.here()) > 45.0 or (c.tries >= 3 and not seen) or c.tries >= 5: c.gone = true
		else: c.give_t = 6.0; c.backed = 0.0  # 6 s holding still and backing off, then it tries again
	if c.get("give_t", 0.0) > 0.0:
		c.give_t -= dt
		if c.get("backed", 0.0) < 8.0 and c.t > 0.02:
			var t_back: float = maxf(0.0, c.t - 2.0 * dt / L); var t_now: float = c.t
			c.t = t_back; var q_back := rail(c); c.t = t_now
			if not _overlaps(c, p, q_back): c.t = t_back; c.backed = c.get("backed", 0.0) + 2.0 * dt
	c.moved += c.v * dt
	while c.t >= 1.0:  # on to the next piece of road
		var over: float = (c.t - 1.0) * L
		var nb: int = c.c if c.c >= 0 else _next(c.a, c.b, flee)
		c.a = c.b; c.b = nb; c.c = _next(c.a, c.b, flee)
		L = maxf(0.1, _pos(c.a).distance_to(_pos(c.b))); c.t = over / L
	var q := rail(c); var nd := _dir(c); var n: Node3D = c.node
	n.global_position = n.global_position.lerp(Vector3(q.x, 0.0, q.y), minf(1.0, 12.0 * dt))  # smooths the step where two road pieces meet
	c.h = lerp_angle(c.h, atan2(-nd.x, -nd.y), minf(1.0, 6.0 * dt)); n.rotation.y = c.h

func _honk(c: Dictionary) -> void:
	if c.honk_t > 0.0: return
	c.honk_t = 3.0; horn.global_position = c.node.global_position; horn.pitch_scale = randf_range(0.9, 1.1); horn.play()

## True if moving a car body from `from` to p (heading h) pushes further into a traffic car; that car slows and honks.
## Moves that back out of an overlap are always allowed, so two cars can never lock together.
func hits(from: Vector2, p: Vector2, h: float) -> bool:
	for c in cars:
		var q := Vector2(c.node.global_position.x, c.node.global_position.z); var rel := p - q
		if rel.length() > 6.0 or rel.length() >= (from - q).length(): continue
		var f := Vector2(-sin(c.h), -cos(c.h))
		var along := absf(rel.dot(f)); var side := absf(rel.dot(_right(f)))
		var lim_a := LONG * (0.5 + 0.5 * absf(cos(angle_difference(h, c.h)))) + 0.4  # end on: 4.4 m; side on: about half
		if along < lim_a and side < 1.9:
			if c.get("flee", false): c.v *= 0.6; last = c; return true  # rammed while running: it loses speed, keeps going
			if c.wait < -2.0: c.wait = 2.0  # one 2 s stop per bump, not a fresh one every frame you lean on it
			c.v = minf(c.v, 1.0); _honk(c); last = c
			return true
	return false

## The traffic car whose door is nearest p within r, or null.
func nearest(p: Vector3, r: float):
	var best = null; var bd := r
	for c in cars:
		var d: float = c.node.global_position.distance_to(p)
		if d < bd: bd = d; best = c
	return best

## Pull the driver out: the car leaves traffic and is yours; the driver runs for it.
var last_ped = null  # the driver take() pulled out
func take(c: Dictionary, role := "") -> Node3D:
	cars.erase(c)
	c.node.set_meta("tow", true)  # out of traffic for good: if it ends up stopped in a lane, action._populate tows it
	var n: Node3D = c.node; var f := Vector2(-sin(c.h), -cos(c.h)); var side := _right(f) * -2.2  # driver's door, the left side
	var at := Vector2(n.global_position.x, n.global_position.z) + side
	var ped: Dictionary = action.add_ped(at, role); last_ped = ped
	ped.dir = (side + f * 0.5).normalized(); ped.speed = 4.5
	var ap: AnimationPlayer = ped.anim
	if ap and ap.has_animation("Run_02"): ap.get_animation("Run_02").loop_mode = Animation.LOOP_LINEAR; ap.play("Run_02")
	return n
