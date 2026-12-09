extends Node3D
## Street furniture: trees and lamp posts along every sidewalk, drawn as MultiMeshes in 250 m chunks so far ones cull.
## Positions come from city.kerb_pts (just behind the kerb, clear of junctions); anything inside a building is skipped.

const CHUNK := 250.0
const SEE := 420.0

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
