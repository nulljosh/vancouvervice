extends Node3D
## Pickups on the sidewalks: food that heals and guns of every kind. One spot per CELL-metre square of the map, picked
## from the kerb points so it's always on a sidewalk; what lies there is fixed per spot (food mostly, now and then a
## gun, rarely a launcher). Only spots near the hero get a node. Take one and it comes back after a while.

const Slice := preload("res://scripts/slice.gd")
const CELL := 180.0
const NEAR := 260.0
const BACK := {"food": 90.0, "gun": 180.0}   # seconds until a taken pickup returns
const HEAL := 40.0
const FOODS := ["HOT DOG", "POUTINE", "SUSHI ROLL", "NANAIMO BAR", "SALMON BURGER"]
const GUNS := ["smg", "smg", "shotgun", "shotgun", "rifle", "rifle", "sniper", "launcher"]

var main: Node
var action: Node
var spots := {}   # Vector2i cell -> {at: Vector2, kind: "food"|"gun", what: String}
var nodes := {}   # Vector2i -> Node3D
var taken := {}   # Vector2i -> seconds left until it's back
var scan_t := 0.0
var t := 0.0
var eaten := 0
var guns_found := 0

func build(city: Node) -> void:
	spots.clear()
	for p in city.kerb_pts:
		if Slice.due(): await Slice.rest()
		var k := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
		if spots.has(k): continue
		var h := absi(hash(k)) % 100
		if h < 18: continue  # some squares have nothing
		var kind := "gun" if h % 4 == 0 else "food"
		var h2 := absi(hash(Vector2i(k.x * 7 + 3, k.y * 13 + 1)))  # a second, independent roll for what it is
		spots[k] = {"at": p, "kind": kind, "what": GUNS[h2 % GUNS.size()] if kind == "gun" else FOODS[h2 % FOODS.size()]}

func _process(dt: float) -> void:
	t += dt
	for k in taken.keys():
		taken[k] -= dt
		if taken[k] <= 0.0: taken.erase(k)
	for k in nodes:  # spin and bob
		var n: Node3D = nodes[k]; n.rotation.y = t * 1.8; n.position.y = 0.75 + sin(t * 2.4 + k.x) * 0.08
	if main == null or main.state != "play" or main.player == null: return
	var me: Vector2 = action.here()
	scan_t -= dt
	if scan_t <= 0.0: scan_t = 0.3; _stream(me)
	var reach := 2.6 if action.car else 1.4
	for k in nodes.keys():
		var s: Dictionary = spots[k]
		if me.distance_to(s.at) < reach: take(k)

func _stream(me: Vector2) -> void:
	var c := Vector2i(floori(me.x / CELL), floori(me.y / CELL)); var r := ceili(NEAR / CELL)
	var want := {}
	for gx in range(c.x - r, c.x + r + 1):
		for gz in range(c.y - r, c.y + r + 1):
			var k := Vector2i(gx, gz)
			if spots.has(k) and not taken.has(k) and me.distance_to(spots[k].at) < NEAR: want[k] = true
	for k in nodes.keys():
		if not want.has(k): nodes[k].queue_free(); nodes.erase(k)
	for k in want:
		if not nodes.has(k): nodes[k] = _make(spots[k])

## Walk (or drive) over it. Food only when you're hurt, like the arcade games; a gun always.
func take(k: Vector2i) -> bool:
	var s: Dictionary = spots[k]
	if s.kind == "food":
		if main.health >= 100.0: return false
		main.health = minf(100.0, main.health + HEAL); eaten += 1
		action._say(s.what, "+%d health" % int(HEAL))
	else:
		action.give_weapon(s.what); guns_found += 1
		action._say(action.WEAPONS[s.what].name.to_upper(), "Yours now.")
	action.pick_snd.global_position = Vector3(s.at.x, 1, s.at.y); action.pick_snd.play()
	taken[k] = BACK[s.kind]
	if nodes.has(k): nodes[k].queue_free(); nodes.erase(k)
	main.mark("pickup_" + s.kind)
	return true

func _make(s: Dictionary) -> Node3D:
	var root := Node3D.new(); add_child(root); root.position = Vector3(s.at.x, 0.75, s.at.y)
	var ring := MeshInstance3D.new(); var tm := TorusMesh.new(); tm.inner_radius = 0.42; tm.outer_radius = 0.5
	var rm := StandardMaterial3D.new(); rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.albedo_color = Color("#5fd35a") if s.kind == "food" else Color("#4fa3ff"); tm.material = rm; ring.mesh = tm
	ring.rotation.x = PI / 2; root.add_child(ring)
	if s.kind == "food":
		var bun := MeshInstance3D.new(); var bm := CapsuleMesh.new(); bm.radius = 0.09; bm.height = 0.42
		var bmat := StandardMaterial3D.new(); bmat.albedo_color = Color("#d9a35b"); bm.material = bmat; bun.mesh = bm; bun.rotation.z = PI / 2; root.add_child(bun)
		var dog := MeshInstance3D.new(); var dm := CapsuleMesh.new(); dm.radius = 0.05; dm.height = 0.5
		var dmat := StandardMaterial3D.new(); dmat.albedo_color = Color("#9b3b25"); dm.material = dmat; dog.mesh = dm; dog.rotation.z = PI / 2; dog.position.y = 0.06; root.add_child(dog)
	else:
		var len: float = action.WEAPONS[s.what].len * 1.6
		var mat := StandardMaterial3D.new(); mat.albedo_color = Color("#15171b"); mat.roughness = 0.45; mat.metallic = 0.4
		var body := MeshInstance3D.new(); var gm := BoxMesh.new(); gm.size = Vector3(len, 0.08, 0.06); gm.material = mat; body.mesh = gm; root.add_child(body)
		var grip := MeshInstance3D.new(); var gp := BoxMesh.new(); gp.size = Vector3(0.06, 0.14, 0.05); gp.material = mat; grip.mesh = gp; grip.position = Vector3(-len * 0.2, -0.1, 0); root.add_child(grip)
		if s.what == "launcher":
			var tube := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.07; cm.bottom_radius = 0.07; cm.height = len
			var lm := StandardMaterial3D.new(); lm.albedo_color = Color("#3d4a2f"); cm.material = lm; tube.mesh = cm; tube.rotation.z = PI / 2; tube.position.y = 0.06; root.add_child(tube)
	return root
