extends SceneTree
## CI load test for vvcore: the library loads in headless Godot, the C++ ribbon matches its GDScript twin, and how much faster it is.

func _ribbon_gd(pts: PackedVector2Array, half: float, y: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in pts.size() - 1:
		var a := pts[i]; var b := pts[i + 1]; var d := b - a; var len := d.length()
		if len < 0.001: continue
		var n := Vector2(-d.y, d.x) / len * half
		var a0 := Vector3(a.x + n.x, y, a.y + n.y); var a1 := Vector3(a.x - n.x, y, a.y - n.y)
		var b0 := Vector3(b.x + n.x, y, b.y + n.y); var b1 := Vector3(b.x - n.x, y, b.y - n.y)
		out.append_array([a0, b0, a1, a1, b0, b1])
	return out

func _init() -> void:
	var ok := ClassDB.class_exists("VVCity")
	print("vvcore loaded: ", ok, " ", ClassDB.class_call_static("VVCity", "version") if ok else "")
	if not ok: quit(1); return
	var pts := PackedVector2Array()
	for i in 200000: pts.append(Vector2(i * 1.5, sin(i * 0.01) * 40.0))
	var t := Time.get_ticks_usec(); var c: PackedVector3Array = ClassDB.class_call_static("VVCity", "ribbon", pts, 4.0, 0.06); var tc := Time.get_ticks_usec() - t
	t = Time.get_ticks_usec(); var g := _ribbon_gd(pts, 4.0, 0.06); var tg := Time.get_ticks_usec() - t
	var same := c.size() == g.size()
	for i in range(0, c.size(), 997): same = same and c[i].is_equal_approx(g[i])
	print("ribbon: C++ %.1f ms, GDScript %.1f ms (%.0fx), %d verts, match %s" % [tc / 1000.0, tg / 1000.0, float(tg) / maxf(1.0, tc), c.size(), same])
	quit(0 if same else 1)
