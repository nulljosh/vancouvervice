extends Node
## QA pictures of the street: `--qa <path> --streets` parks a free camera at fixed spots downtown and saves one PNG
## each, with the draw calls and triangles of that view. The same spots every run, so a change can be laid over the
## last one. `--only a,b` takes some of them. Run by the `streets` job in .github/workflows/reel.yml, never on the iMac.

## name, camera [x, y, z], looks at [x, y, z], hour
const SPOTS := [
	["robson", [-92, 1.75, 203], [-300, 6, 8], 13.0],                 # Robson from Granville, west along the shops
	["georgia", [-190, 1.75, -146], [60, 10, 100], 13.0],             # West Georgia at Burrard
	["water", [735, 1.75, -100], [893, 5, -58], 13.0],                # Gastown
	["mainland", [-141, 1.75, 842], [-250, 5, 958], 13.0],            # Yaletown
	["denman", [-1672, 1.75, -447], [-1560, 5, -560], 13.0],          # the West End
	["comox", [-903, 1.75, 20], [-1010, 4, -80], 13.0],               # houses and walk-ups
	["shopfront", [], [], 13.0],                                      # close on a ground floor on Robson, found at run time
	["crossing", [-318, 6.5, 22], [-290, 0, -8], 13.0],               # Robson and Burrard from a first-floor window
	["roofs", [-60, 95, 330], [-260, 25, 40], 13.0],
	["skyline", [-150, 45, 1500], [-150, 40, 500], 16.5],             # over False Creek
	["robson_night", [-92, 1.75, 203], [-300, 6, 8], 21.5],
]
var main: Node
var todo: Array = []
var cam: Camera3D
var frames := 0

func _ready() -> void:
	var args := OS.get_cmdline_user_args(); var i := args.find("--only")
	var only: PackedStringArray = args[i + 1].split(",") if i >= 0 and i + 1 < args.size() else PackedStringArray()
	for s in SPOTS:
		if only.is_empty() or s[0] in only: todo.append(s)
	cam = Camera3D.new(); cam.fov = 62.0; cam.far = 4000.0; add_child(cam)

## A shopfront to stand in front of: the first awning's wall within reach of Robson, seen from 7 m out and to one side.
func _front() -> Array:
	var best := []; var bd := INF; var c := Vector2(-200, 100)
	for mi in main.city.get_children():
		if not mi is MultiMeshInstance3D or not mi.multimesh.use_colors: continue
		for k in mi.multimesh.instance_count:
			var xf: Transform3D = mi.multimesh.get_instance_transform(k); var p := Vector2(xf.origin.x, xf.origin.z)
			if p.distance_to(c) > 300.0: continue
			var d := p.distance_to(c); var o := Vector2(xf.basis.z.x, xf.basis.z.z).normalized()
			if d < bd and not main.city.blocked(p + o * 9.0): bd = d; best = [p, o]
	if best.is_empty(): return [Vector3(0, 2, 0), Vector3(10, 2, 0)]
	var q: Vector2 = best[0]; var o2: Vector2 = best[1]; var eye := q + o2 * 7.0 + o2.orthogonal() * 5.0
	return [Vector3(eye.x, 1.7, eye.y), Vector3(q.x, 2.4, q.y)]

func _process(_dt: float) -> void:
	if main == null or main.city == null or main.state == "boot": return
	if main.state != "play":
		main.new_game(); main.ui.clear(); main.state = "play"; main._freeze(false); main.ui.visible = false
		if main.touch: main.touch.visible = false
		return
	if todo.is_empty(): print("STREETS done"); get_tree().quit(0); set_process(false); return
	var s: Array = todo[0]; frames += 1
	if frames == 1:
		var a := Vector3.ZERO; var b := Vector3.ZERO
		if s[1].is_empty(): var f := _front(); a = f[0]; b = f[1]
		else: a = Vector3(s[1][0], s[1][1], s[1][2]); b = Vector3(s[2][0], s[2][1], s[2][2])
		cam.look_at_from_position(a, b); cam.current = true
		var back := (a - b); back.y = 0.0
		var at: Vector2 = main.city.open_spot(Vector2(a.x, a.z) + Vector2(back.x, back.z).normalized() * 12.0)
		main.player.global_position = Vector3(at.x, 0.2, at.y); main.player.velocity = Vector3.ZERO  # behind the camera, so the street fills with people and cars
		main.clock = s[3]; main._daylight(s[3]); main.city.near(Vector2(a.x, a.z))
	cam.current = true
	if frames < 24: return  # chunks stream in, shadows and the sky's probe settle
	get_viewport().get_texture().get_image().save_png(main.qa + "_%s.png" % s[0])
	print("STREETS %s draws %d tris %d vram %.1f MB buffers %.1f MB" % [s[0], Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0])
	todo.pop_front(); frames = 0
