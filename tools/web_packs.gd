extends SceneTree
## Packs what the browser game fetches after you're in the street, one .pck per kind, next to the export.
## Run after the import: godot --headless --path godot -s ../tools/web_packs.gd -- export/web
## Whatever is listed here is left out of the Web preset's own pack (exclude_filter in export_presets.cfg), and the game asks
## for it through scripts/web.gd. A file in neither pack or in both stops the build.
const PACKS := {
	"street": ["cars/*", "peds/ped_f*", "peds/ped_m*", "peds/ped_b*", "peds/ped_j*", "peds/ped_w*", "peds/ped_t*"],
	"heroes": ["dad*", "ben*", "sarah*"],
	"art": ["art/dad.jpg*", "art/key-art.png*", "art/panel1.jpg*", "art/panel2.jpg*", "art/panel3.jpg*", "art/heist.jpg*", "art/getaway.jpg*"],
	"music": ["audio/radio_*", "audio/music_*"]}

func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0]; var bad := false; var files := _imports("res://assets/")
	var cfg := ConfigFile.new(); cfg.load("res://export_presets.cfg"); var skip := []
	for s in cfg.get_sections():
		if cfg.get_value(s, "name", "") == "Web": skip = Array(String(cfg.get_value(s, "exclude_filter", "")).split(",")).map(func(x: String) -> String: return x.strip_edges())
	var where := {}
	for f: String in files:
		for n in PACKS:
			if PACKS[n].any(func(p: String) -> bool: return f.trim_prefix("res://assets/").match(p)): where[f] = n
		var res := f.trim_prefix("res://").trim_suffix(".import"); var left_out: bool = skip.any(func(p: String) -> bool: return res.match(p))
		if left_out != where.has(f): print("FAIL ", res, " is in ", "no pack" if left_out else "the main pack and a late one"); bad = true
	for n in PACKS:
		var pk := PCKPacker.new(); var path := out.path_join(n + ".pck"); pk.pck_start(path); var count := 0
		for f: String in where:
			if where[f] != n: continue
			var im := ConfigFile.new(); im.load(f); pk.add_file(f, f); count += 1
			for d in im.get_value("deps", "dest_files", []): pk.add_file(d, d)
		pk.flush(); print("pack ", n, " ", count, " files ", FileAccess.open(path, FileAccess.READ).get_length() / 1024, " KB")
	quit(1 if bad else 0)

func _imports(dir: String) -> Array:
	var out := []
	for f in DirAccess.get_files_at(dir): if f.ends_with(".import"): out.append(dir + f)
	for d in DirAccess.get_directories_at(dir): out.append_array(_imports(dir + d + "/"))
	return out
