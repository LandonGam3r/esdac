extends Node
## Runs before anything else. The land is a file of its own (ESDAC-land.pck): it seldom changes, so an update can leave it alone,
## and no file of the game grows past the 100 MB that GitHub accepts.
const LAND := "ESDAC-land.pck"
func _init() -> void:
	if FileAccess.file_exists("res://world/height.bin"): return # started from the project folder
	var p := OS.get_executable_path().get_base_dir().path_join(LAND)
	if ProjectSettings.load_resource_pack(p, false) and FileAccess.file_exists("res://world/height.bin"): return
	OS.alert("%s is missing or damaged. Unpack the whole download again, into one folder." % LAND, "E.S.D.A.C."); OS.kill(OS.get_process_id())
