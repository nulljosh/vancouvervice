extends Node
## Engine auto-pick. One download, the best engine this computer can run:
##   Apple Silicon Mac with 16 GB+ and the Unreal build installed -> hand off to Unreal (photoreal Vancouver).
##   Every other computer -> stay here in Godot (runs on a 2017 iMac with 8 GB; drops to OpenGL on old GPUs).
##   Phones play the Three.js web game (the landing page and Android app send them there).
## Force Godot with `-- --engine=godot`; QA runs never hand off.
const UNREAL_APPS := ["/Applications/Vancouver Vice Unreal.app", "~/Applications/Vancouver Vice Unreal.app"]

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if "--engine=godot" in args or "--qa" in args or OS.get_name() != "macOS": return
	if OS.get_environment("SteamAppId") != "" or OS.get_environment("SteamGameId") != "": return  # started from Steam: this is the game he bought, never open another app
	var app := unreal_app()
	if app != "" and can_run_unreal():
		OS.create_process("/usr/bin/open", ["-a", app]); get_tree().quit()

static func can_run_unreal() -> bool:
	var ram_gb: float = OS.get_memory_info().get("physical", 0) / 1073741824.0
	return Engine.get_architecture_name() == "arm64" and ram_gb >= 15.5

static func unreal_app() -> String:
	for p in UNREAL_APPS:
		var path: String = p.replace("~", OS.get_environment("HOME"))
		if DirAccess.dir_exists_absolute(path): return path
	return ""
