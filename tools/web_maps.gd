extends SceneTree
## Writes the maps the browser game downloads: neighbours joined on and each building's look settled ahead of time
## (web.gd bake), so the page can hand the game the streets round the hero first and the rest in pieces. Downtown also gets
## a small file of just the streets round Joshua's corner and the title's fly-over: a new game only waits for that one.
## Run: godot --headless --path godot -s ../tools/web_maps.gd -- export/web/maps
func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0]; DirAccess.make_dir_recursive_absolute(out)
	var Web := load("res://scripts/web.gd"); var m: Node = load("res://scripts/main.gd").new()
	for f in DirAccess.get_files_at("res://data"):
		if not f.ends_with(".json"): continue
		var text := FileAccess.get_file_as_string("res://data/" + f)
		if f != "areas.json":
			var d: Dictionary = m.read_map(text)
			if d.is_empty(): continue  # not a town (nothing in the game loads it)
			Web.bake(m, f.get_basename(), d); text = JSON.stringify(d, "", false)
			if f == "downtown.json":
				var at: Vector2 = (m.HEROES.Joshua.at + Vector2(m.FLY.x, m.FLY.z)) * 0.5; var near: Dictionary = Web.cut(d, at, 1000.0); near.merge({"x": at.x, "z": at.y, "reach": 1000.0}, true)
				FileAccess.open(out.path_join("downtown.start.json"), FileAccess.WRITE).store_string(JSON.stringify(near, "", false))
		FileAccess.open(out.path_join(f), FileAccess.WRITE).store_string(text)
	m.free(); quit()
