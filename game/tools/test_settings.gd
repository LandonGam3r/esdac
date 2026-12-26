extends SceneTree
## Saved settings must survive every update. Run: godot --headless --path game -s res://tools/test_settings.gd
var bad := 0
func ok(c: bool, what: String) -> void: print("ok   " if c else "FAIL ", what); bad += 0 if c else 1
func _init() -> void:
	ok(Settings.upgrade(null) == Settings.defaults(), "a missing or broken file gives the defaults")
	var a := Settings.upgrade({"schema": 1, "units": "metric", "stick": {"axes": {"roll": [2, true]}, "buttons": {"fire": 5}}})
	ok(a.schema == Settings.SCHEMA and a.units == "metric", "an older file keeps its choices"); ok(a.sticks.any.axes.roll == [2, true] and a.sticks.any.buttons.fire == 5 and a.sticks.any.axes.pitch == [1, false], "the old single joystick moves into the new list")
	var b := Settings.upgrade({"schema": 99, "units": "metric", "future": 1, "quality": 3.0}); ok(b.units == "metric" and b.quality == 3 and not b.has("future"), "a file from a newer version still loads")
	ok(Settings.upgrade({"schema": 2, "volume": "loud", "quality": "x"}).volume == 0.7, "values of the wrong kind are ignored")
	var s := Settings.new(); s.path = "user://t.json"; s.stick("abc").axes.throttle = [3, false]; s.d.volume = 0.25; s.save_file(); var t := Settings.new(); t.path = s.path; t.load_file(); ok(t.d == s.d, "save and load give the same settings")
	var f := FileAccess.open(s.path, FileAccess.WRITE); f.store_string('{"schema":1,"units":"metric"}'); f.close(); t.load_file(); ok(FileAccess.file_exists("user://t-v1.json") and t.d.units == "metric", "the old file is kept when upgrading"); DirAccess.remove_absolute(ProjectSettings.globalize_path("user://t.json")); DirAccess.remove_absolute(ProjectSettings.globalize_path("user://t-v1.json"))
	ok(absf(Controls.shape(0.03, Settings.stick_defaults())) < 1e-6 and absf(Controls.shape(1, Settings.stick_defaults()) - 1) < 1e-6 and Controls.shape(-0.5, Settings.stick_defaults()) < 0, "stick curve: dead centre, full throw, right sign")
	print("settings: %d failed" % bad); quit(1 if bad else 0)
