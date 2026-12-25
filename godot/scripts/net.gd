extends Node3D
## Online play (Settings > Game > Play online, off until you turn it on): the same shared world the browser's real-streets
## map uses, one relay in worker.js. Ten times a second it sends where you are, which way you face and whether you drive;
## everyone else in the city walks or drives past you with their name overhead. On foot you can't walk through each other;
## you can't shoot or rob each other yet, and other players' cars aren't solid.
## Positions travel in downtown's metres whatever map you're on, so two players meet only when they're in the same place.

const URL := "wss://vancouvervice.jaybulb.com/ws"
const NEAR := 400.0        # a player's body is only built this close
const MAX_BODIES := 16
const GONE := 10.0         # seconds without a word before a player is dropped

var main: Node
var ws: WebSocketPeer
var others := {}           # id -> {to: Vector2, yaw, drive, name, quiet, node, anim}
static var me := "%s %d" % [["Joshua", "Ben", "Dad", "Stranger"][Time.get_ticks_usec() % 4], 10 + Time.get_ticks_msec() % 90]  # kept from town to town; off the clock, so QA's seeded world stays the same
var _retry := 0.0
var _send := 0.0

func _process(dt: float) -> void:
	if not (main.settings.online and main.qa == "" and main.player and main.state in ["play", "pause", "map"] and main.areas.has("downtown")):
		if ws or not others.is_empty(): hang_up(); _retry = 0.0
		return
	tick(dt)
	if ws == null:
		_retry -= dt
		if _retry > 0.0: return
		_retry = 5.0; var peer := WebSocketPeer.new()
		if peer.connect_to_url(URL) == OK: ws = peer
		return
	ws.poll()
	if ws.get_ready_state() == WebSocketPeer.STATE_CLOSED: hang_up(); return
	if ws.get_ready_state() != WebSocketPeer.STATE_OPEN: return
	while ws.get_available_packet_count() > 0: take(ws.get_packet().get_string_from_utf8())
	_send -= dt
	if _send <= 0.0: _send = 0.1; ws.send_text(JSON.stringify(mine()))

func _physics_process(_dt: float) -> void:
	if not others.is_empty() and main.state == "play": keep_apart()

## On foot, another player is as solid as a walker (action._bump), but only you move: their game says where they stand.
func keep_apart() -> void:
	var A: Node3D = main.action; var h: CharacterBody3D = main.player
	if A.car or A.entering or h.collision_layer == 0 or absf(h.global_position.y) > 50.0: return  # in a car, or in a store's room above the street
	for o in others.values():
		if o.node == null or o.drive: continue
		var d: Vector3 = h.global_position - o.node.global_position; d.y = 0.0
		var l := d.length()
		if l >= A.BUMP_R or l < 0.001: continue
		var to: Vector3 = h.global_position + d / l * (A.BUMP_R - l)
		if not main.city.blocked(Vector2(to.x, to.z)): h.global_position = to  # never pushed into a wall

func hang_up() -> void:
	if ws: ws.close(); ws = null
	for id in others.keys(): _drop(id)

## A point on one map in another map's metres. Plain floats: a Vector2 holds a longitude only to half a metre.
func convert_spot(p: Vector2, from: String, to: String) -> Vector2:
	var a: Array = main._proj(from); var b: Array = main._proj(to)
	var lat: float = float(a[0]) - p.y / float(a[3]); var lon: float = float(a[1]) + p.x / float(a[2])
	return Vector2((lon - float(b[1])) * float(b[2]), -(lat - float(b[0])) * float(b[3]))

## The browser's heading is measured from east toward south, ours from north: the same sum turns either into the other.
static func turn_heading(h: float) -> float: return atan2(-cos(h), -sin(h))

## What the others hear about you.
func mine() -> Dictionary:
	var A: Node3D = main.action; var p := convert_spot(A.here(), main.area, "downtown")
	var yaw: float = A.car_h if A.car else main.player.model.rotation.y - main.player.turn - PI
	return {"x": snappedf(p.x, 0.01), "z": snappedf(p.y, 0.01), "a": snappedf(turn_heading(yaw), 0.01), "d": A.car != null, "n": me}

## One message from the relay: hello (you're in), p (someone moved) or bye (someone left).
func take(text: String) -> void:
	var js := JSON.new(); if js.parse(text) != OK or not js.data is Dictionary: return
	var m: Dictionary = js.data
	if m.get("t") == "hello" and m.get("players") is float:
		main.ui.say("Online as %s. %d in the city" % [me, int(m.players)]); return
	if not m.get("id") is String: return
	if m.get("t") == "bye": _drop(m.id); return
	if m.get("t") != "p" or not (m.get("x") is float and m.get("z") is float and m.get("a") is float): return
	if not others.has(m.id): others[m.id] = {"node": null, "anim": null, "drive": false}
	var o: Dictionary = others[m.id]
	o.to = convert_spot(Vector2(m.x, m.z), "downtown", main.area); o.yaw = turn_heading(m.a); o.quiet = 0.0
	o.name = str(m.get("n", "")) if str(m.get("n", "")) != "" else "Player"
	var drive: bool = m.get("d") == true
	if drive != o.drive: o.drive = drive; _undress(o)  # got in or out: the other body

## Moves everyone toward where they last said they were, and builds or clears bodies as they come and go.
func tick(dt: float) -> void:
	var here: Vector2 = main.action.here(); var bodies := 0
	for id in others.keys():
		var o: Dictionary = others[id]; o.quiet += dt
		if o.quiet > GONE: _drop(id); continue
		var to: Vector2 = o.to
		if to.distance_to(here) > NEAR or bodies >= MAX_BODIES: _undress(o); continue
		bodies += 1
		if o.node == null: _build(o, String(id))
		var n: Node3D = o.node; var at := Vector2(n.position.x, n.position.z); var gap := at.distance_to(to)
		at = to if gap > 30.0 else at.lerp(to, minf(1.0, 8.0 * dt))  # far off means a jump across town: no slide
		n.position = Vector3(at.x, 0.0, at.y)
		n.rotation.y = lerp_angle(n.rotation.y, float(o.yaw) + (0.0 if o.drive else PI), minf(1.0, 10.0 * dt))  # cars face -Z, people +Z
		var ap: AnimationPlayer = o.anim
		if ap:
			var clip := "Run_02" if gap > 0.55 else ("Casual_Walk" if gap > 0.08 else "Idle")
			if ap.has_animation(clip) and ap.current_animation != clip: ap.get_animation(clip).loop_mode = Animation.LOOP_LINEAR; ap.play(clip, 0.2)

func _build(o: Dictionary, id: String) -> void:
	var A: Node3D = main.action; var n: Node3D
	if o.drive: n = Node3D.new(); n.add_child(A.car_body())
	else:
		var path: String = A.PEDS[absi(hash(id)) % A.PEDS.size()]  # the same person every time you see them
		n = (load(path) as PackedScene).instantiate()
		var found := n.find_children("*", "AnimationPlayer", true, false)
		if found.size() > 0: o.anim = found[0]; A._clips(found[0])
		A._dress(n, randf(), A.PED_TOP.get(path.get_file().get_basename(), ""))
	var tag := Label3D.new(); tag.text = o.name; tag.font = load("res://assets/Anton.woff2"); tag.font_size = 48; tag.pixel_size = 0.005; tag.outline_size = 12
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED; tag.position.y = 2.2; n.add_child(tag)
	add_child(n); o.node = n
	n.position = Vector3(o.to.x, 0.0, o.to.y); n.rotation.y = float(o.yaw) + (0.0 if o.drive else PI)

func _undress(o: Dictionary) -> void:
	if o.node: o.node.queue_free()
	o.node = null; o.anim = null

func _drop(id: String) -> void:
	if others.has(id): _undress(others[id]); others.erase(id)
