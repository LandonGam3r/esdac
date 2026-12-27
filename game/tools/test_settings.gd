extends SceneTree
## Saved settings must survive every update. Run: godot --headless --path game -s res://tools/test_settings.gd
var bad := 0
func ok(c: bool, what: String) -> void: print("ok   " if c else "FAIL ", what); bad += 0 if c else 1
func _init() -> void:
	ok(Settings.upgrade(null) == Settings.defaults(), "a missing or broken file gives the defaults")
	var a := Settings.upgrade({"schema": 1, "units": "metric", "stick": {"axes": {"roll": [2, true]}, "deadzone": 0.1}})
	ok(a.schema == Settings.SCHEMA and a.units == "metric", "an older file keeps its choices"); ok(is_equal_approx(a.deadzone, 0.1) and a.axes.is_empty() and not a.has("sticks"), "0.2.0 joystick feel is kept and the axes are recognised again")
	var b := Settings.upgrade({"schema": 99, "units": "metric", "future": 1, "quality": 3.0}); ok(b.units == "metric" and b.quality == 3 and not b.has("future"), "a file from a newer version still loads")
	ok(Settings.upgrade({"schema": 3, "axes": {"roll": 5, "yaw": ["a", 2.0, true]}, "volume": "loud", "quality": "x"}).volume == 0.7, "values of the wrong kind are ignored")
	var s := Settings.new(); s.path = "user://t.json"; s.d.axes["throttle"] = ["abc", 3, false]; s.d.volume = 0.25; s.save_file(); var t := Settings.new(); t.path = s.path; t.load_file(); ok(t.d == s.d, "save and load give the same settings")
	var f := FileAccess.open(s.path, FileAccess.WRITE); f.store_string('{"schema":1,"units":"metric"}'); f.close(); t.load_file(); ok(FileAccess.file_exists("user://t-v1.json") and t.d.units == "metric", "the old file is kept when upgrading"); DirAccess.remove_absolute(ProjectSettings.globalize_path("user://t.json")); DirAccess.remove_absolute(ProjectSettings.globalize_path("user://t-v1.json"))
	ok(absf(Controls.shape(0.03, 0.04, 0.3)) < 1e-6 and absf(Controls.shape(1, 0.04, 0.3) - 1) < 1e-6 and Controls.shape(-0.5, 0.04, 0.3) < 0, "stick curve: dead centre, full throw, right sign"); _hardware()
	var g := {"flying": true, "mode": "fight", "alt": 2873.0, "ias": 131.0, "metric": true, "kills": 2, "left": 1, "ground": false, "dead": false}; ok(Presence.lines(g) == ["Dogfight, 2 shot down", "1 left  ·  P-51D at 2850 m, 470 km/h"], "Discord lines in a fight"); g.flying = false; ok(Presence.lines(g)[0] == "In the hangar", "Discord lines in the menu")
	var old := Settings.upgrade({"schema": 3, "units": "metric"}); ok(old.discord == true and old.discord_id == "" and old.units == "metric", "settings from 0.3.0 gain the Discord choice")
	print("settings: %d failed" % bad); quit(1 if bad else 0)

func _dev(id: String, n: String, ax: Array, btn: int) -> Dictionary: var v := PackedFloat32Array(); v.resize(ax.size()); var b := PackedByteArray(); b.resize(btn); return {"id": id, "name": n, "axes": PackedStringArray(ax), "values": v, "buttons": b, "hat": Vector2.ZERO}

## stick with twist and slider, plus separate pedals: the set-up that went wrong in 0.2.0
func _hardware() -> void:
	var c := Controls.new(); c.cfg = Settings.new(); c.cfg.path = "user://t2.json"; root.add_child(c); var ped := _dev("P", "T-Rudder pedals", ["X", "Y", "Rz"], 0); var st := _dev("S", "Flight stick", ["X", "Y", "Rz", "Slider"], 16); c.fake = [ped, st]; c.scan(); c.reset(0.75)
	ok(c.axis_for("roll") == ["S", 0, false] and c.axis_for("pitch") == ["S", 1, false] and c.axis_for("yaw") == ["P", 2, false] and c.axis_for("throttle") == ["S", 3, true], "stick, pedals and slider are recognised")
	ped.values[0] = 1.0; ped.values[1] = -1.0; c.update(0.02); ok(c.roll == 0 and c.pitch == 0 and c.yaw == 0 and c.throttle == 0.75, "toe brakes on the pedals move nothing else")
	ped.values[2] = 1.0; c.update(0.02); ok(c.yaw == 1 and c.roll == 0 and c.pitch == 0, "pedals move only the rudder")
	st.values[3] = -1.0; c.update(0.02); ok(c.throttle == 1.0, "slider forward gives full throttle"); st.values[3] = 1.0; c.update(0.02); ok(c.throttle == 0.0, "slider back gives idle")
	c.listen("axis:yaw"); st.values[2] = 0.9; c._process(0.02); ok(c.axis_for("yaw") == ["S", 2, false] and c.listening == "", "Set picks the axis that moved")
	c.listen("axis:roll"); st.values[1] = 1.0; c._process(0.02); ok(c.axis_for("roll") == ["S", 1, false] and c.axis_for("pitch").is_empty(), "one axis never moves two controls")
	var got := []; c.action.connect(func(n: String) -> void: got.append(n)); c.listen("button:gear"); st.buttons[4] = 1; c._process(0.02); got.clear(); c._process(0.02); st.buttons[4] = 0; c._process(0.02); st.buttons[4] = 1; c._process(0.02); c._process(0.02); ok(got == ["gear"], "a button acts once per press")
	c.fake = [ped]; c.scan(); ok(is_nan(c.axis("roll")), "unplugging the stick leaves the keyboard in charge"); DirAccess.remove_absolute(ProjectSettings.globalize_path("user://t2.json"))
