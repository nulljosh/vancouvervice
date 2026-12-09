extends Node3D
## Street furniture: trees and lamp posts along every sidewalk, drawn as MultiMeshes in 250 m chunks so far ones cull.
## Positions come from city.kerb_pts (just behind the kerb, clear of junctions); anything inside a building is skipped.

const CHUNK := 250.0
const SEE := 420.0
const SIGN_COL := {"restaurant": Color("#ffd23f"), "cafe": Color("#ffb37a"), "fast_food": Color("#ff6b5e"), "bar": Color("#ff5fa2"), "pub": Color("#ff5fa2"), "grocery": Color("#8fe38a"), "pharmacy": Color("#7fd6ff"), "bank": Color("#9fb7ff")}

var pois: Array = []
var signs: Array[Label3D] = []
var sign_t := 0.0
var far: Node3D          # mountains: follow the camera like a backdrop
var font: Font

## Map metres from lat/lon, same projection as the map data (origin 49.2833, -123.1187; +x east, +z south).
static func at(lat: float, lon: float) -> Vector3:
	return Vector3((lon + 123.1187) * 72614.0, 0, -(lat - 49.2833) * 111200.0)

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
	var trunk := CylinderMesh.new(); trunk.top_radius = 0.13; trunk.bottom_radius = 0.18; trunk.height = 2.6; trunk.radial_segments = 6; trunk.rings = 1
	trunk.material = _mat(Color("#4a3a2c"))
	var crown := SphereMesh.new(); crown.radius = 1.7; crown.height = 3.6; crown.radial_segments = 8; crown.rings = 4
	crown.material = _mat(Color("#3f7a3a"))
	var pole := CylinderMesh.new(); pole.top_radius = 0.06; pole.bottom_radius = 0.09; pole.height = 6.0; pole.radial_segments = 6; pole.rings = 1
	pole.material = _mat(Color("#2b2e33"))
	var head := BoxMesh.new(); head.size = Vector3(0.9, 0.12, 0.3)
	var hm := _mat(Color("#fff1c9")); hm.emission_enabled = true; hm.emission = Color("#ffe6a0"); hm.emission_energy_multiplier = 1.2; head.material = hm
	var n := 0
	for k in cells:
		var c: Dictionary = cells[k]
		_multi(trunk, c.trees, 1.3, false, k); _multi(crown, c.trees, 4.1, true, k)
		_multi(pole, c.lamps, 3.0, false, k); _multi(head, c.lamps, 6.0, false, k)
		n += c.trees.size() + c.lamps.size()
	_landmarks(); _mountains()
	font = load("res://assets/Anton.woff2")
	for i2 in 36:
		var l := Label3D.new(); l.font = font; l.font_size = 72; l.pixel_size = 0.011; l.outline_size = 18; l.outline_modulate = Color(0, 0, 0, 0.9)
		l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y; l.visible = false; add_child(l); signs.append(l)
	print("props ", n, " trees and lamps in ", cells.size(), " chunks")

func _mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = col; m.roughness = 0.9; m.metallic_specular = 0.1; return m

func _multi(mesh: Mesh, pts: Array, y: float, vary: bool, k: Vector2i) -> void:
	if pts.is_empty(): return
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = pts.size()
	var origin := Vector3((k.x + 0.5) * CHUNK, 0, (k.y + 0.5) * CHUNK)
	for i in pts.size():
		var p: Vector2 = pts[i]; var h := hash(Vector2i(roundi(p.x * 3.0), roundi(p.y * 3.0)))
		var s := 0.8 + (h % 100) / 180.0 if vary else 1.0
		var b := Basis(Vector3.UP, (h % 628) / 100.0).scaled(Vector3(s, s, s))
		mm.set_instance_transform(i, Transform3D(b, Vector3(p.x, y + (s - 1.0) * 1.2, p.y) - origin))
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
