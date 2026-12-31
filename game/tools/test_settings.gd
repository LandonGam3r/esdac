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
	ok(Settings.upgrade({"schema": 4, "clip_light": true}).clip_size == 2 and Settings.upgrade({"schema": 4, "clip_light": false}).clip_size == 0, "light clips stay light, full ones full")
	ok(Settings.upgrade({"schema": 5, "assist": true}).assist == 1 and Settings.upgrade({"schema": 5, "assist": false}).assist == 0 and Settings.upgrade({"schema": 6, "assist": 2}).assist == 2, "flight help stays on or off, light stays light")
	var s := Settings.new(); s.path = "user://t.json"; s.d.axes["throttle"] = ["abc", 3, false]; s.d.volume = 0.25; s.save_file(); var t := Settings.new(); t.path = s.path; t.load_file(); ok(t.d == s.d, "save and load give the same settings")
	var f := FileAccess.open(s.path, FileAccess.WRITE); f.store_string('{"schema":1,"units":"metric"}'); f.close(); t.load_file(); ok(FileAccess.file_exists("user://t-v1.json") and t.d.units == "metric", "the old file is kept when upgrading"); DirAccess.remove_absolute(ProjectSettings.globalize_path("user://t.json")); DirAccess.remove_absolute(ProjectSettings.globalize_path("user://t-v1.json"))
	ok(absf(Controls.shape(0.03, 0.04, 0.3)) < 1e-6 and absf(Controls.shape(1, 0.04, 0.3) - 1) < 1e-6 and Controls.shape(-0.5, 0.04, 0.3) < 0, "stick curve: dead centre, full throw, right sign"); _hardware()
	var fa := {"flying": true, "mode": "fight", "metric": true, "kills": 2, "left": 1, "enemies": 3, "dead": false, "replay": false, "tempo": 1.0, "hits": 5, "shots": 100, "m": {}, "s": {"brake_hp": 1300.0, "cool_c": 104.0, "oil_c": 80.0, "oil_psi": 78.0, "bearing_c": 95.0, "g_worst": 0.5, "peak_psi": 900.0}, "r": {"alt": 2873.0, "ias": 131.0, "heading": 0.0, "g": 1.0, "rpm": 2700.0, "map": 46.0}}
	var pg := Presence.pages(fa); ok(pg.size() == 6 and pg[0].details == "2870 m, 472 km/h" and pg[1].details == "Dogfight, 1 of 3 left", "Discord pages in a fight")
	ok(pg.all(func(x: Dictionary) -> bool: return x.details.length() < 60 and x.state.length() < 60), "Discord lines are short enough")
	fa.host = "https://x.workers.dev"; fa.foe = {"name": "Nora Feld", "elo": 1200.0, "won": 1, "fights": 2, "beat": 0, "fell": 0, "temper": "Calm today", "range": 900.0, "hits": 0}; ok(Presence.live(fa) == "https://x.workers.dev/card.png?a=2870&v=131&g=1.0&b=0&p=0&w=0.76&f=50&u=m&k=2.3&n=Nora%20Feld", "the live picture's address"); fa.host = ""; fa.foe = {}; ok(Presence.live(fa) == "" and Presence.clean_host("https://a.b.dev/ ") == "https://a.b.dev" and Presence.clean_host("http://a.b") == "", "no live picture without a proper server")
	fa.m = {"kind": 1, "name": "Loop", "age": 2.0, "g": 4.0, "height": -120.0, "count": [0, 1]}; ok(Presence.news(fa).details == "Loop" and Presence.news(fa).state == "Up to 4.0 g, height -120 m", "Discord shows a loop at once")
	fa.tempo = 0.01; ok(Presence.pages(fa)[0].state == "Merlin turning at 27.0 rpm", "Discord shows slow motion"); fa.flying = false; ok(Presence.pages(fa)[0].details == "In the hangar", "Discord lines in the menu")
	var pr := Presence.new(); pr.online = true; var ac := pr.activity(Presence.INTRO, fa, false); ok(ac.name == "E.S.D.A.C." and ac.assets.large_image.ends_with("media/intro.gif?v=" + Presence.VERSION) and not ac.assets.has("small_image") and FileAccess.file_exists("res://../media/intro.gif"), "the moving intro comes first"); var wf := {"flying": false}; var wt := Presence.GREET_MS; ok(pr.welcome(wf, 1000) and pr.welcome(wf, 999 + wt) and not pr.welcome(wf, 1000 + wt) and not pr.welcome(wf, 1001 + wt), "it plays three times in the menu"); pr.greet = 0; ok(pr.welcome(wf, 5) and not pr.welcome({"flying": true}, 6) and not pr.welcome(wf, 7), "a flight ends it"); pr.greet = 0; pr.online = false; ok(not pr.welcome(wf, 5) and pr.greet == 0, "it waits for the pictures to be reachable")
	var cl := pr.activity(Presence.CLIP, fa, false); pr.online = true; cl = pr.activity(Presence.CLIP, fa, false); ok(cl.assets.large_image.ends_with("media/clips/sample.webp?v=" + Presence.VERSION), "the test clip has its address")
	ok(Controls.book_rpm(1) == 3000 and absf(Controls.book_rpm(34.0 / 49) - 2700) < 1 and absf(Controls.book_rpm(24.0 / 49) - 2400) < 1 and Controls.book_rpm(0) == 1800, "the propeller lever follows the book")
	var k := Controls.new(); k.cfg = Settings.new(); k.cfg.path = "user://keys-test.json"; k.rebuild(); ok(k._map[KEY_G] == "gear" and k._map[-1] == "fire", "the usual keys")
	var seen := {}; var twice := 0
	for q in Controls.ACTIONS:
		for c in q[3]:
			if seen.has(c): twice += 1
			seen[c] = 1
	ok(twice == 0, "no key does two things"); ok(k.set_key("gear", 0, KEY_V) == "flap_down" and k._map[KEY_V] == "gear" and not k._map.has(KEY_G) and k.keys_for("flap_down").is_empty(), "a changed key leaves its old action")
	var c2 := Settings.new(); c2.path = k.cfg.path; c2.load_file(); ok(c2.d.keys.get("gear", []) == [KEY_V], "changed keys are kept"); ok(Settings._keys({"nonsense": [5], "gear": ["x", 71.0, 0]}) == {"gear": [71]}, "damaged keys are left out"); k.free()
	var js := Settings.upgrade({"schema": 3, "buttons": {"gear": ["S", 4.0], "view": ["", -1.0]}, "keys": {"zoom": [90.0]}, "pilots": 2.0}); ok(js.keys.gear == [KEY_G, "joy|S|4"] and js.keys.zoom == [90] and not js.keys.has("view") and js.pilots == 1, "joystick buttons from 0.5.0 are kept")
	var old := Settings.upgrade({"schema": 3, "units": "metric"}); ok(old.discord == true and old.discord_id == "" and old.units == "metric", "settings from 0.3.0 gain the Discord choice")
	print("settings: %d failed" % bad); quit(1 if bad else 0)

func _dev(id: String, n: String, ax: Array, btn: int) -> Dictionary: var v := PackedFloat32Array(); v.resize(ax.size()); var b := PackedByteArray(); b.resize(btn); return {"id": id, "name": n, "axes": PackedStringArray(ax), "values": v, "buttons": b, "hat": Vector2.ZERO}

## stick with twist and slider, plus separate pedals: the set-up that went wrong in 0.2.0
func _hardware() -> void:
	var c := Controls.new(); c.cfg = Settings.new(); c.cfg.path = "user://t2.json"; root.add_child(c); var ped := _dev("P", "T-Rudder pedals", ["X", "Y", "Rz"], 0); var st := _dev("S", "Flight stick", ["X", "Y", "Rz", "Slider"], 16); c.fake = [ped, st]; c.scan(); c.reset(0.75)
	ok(c.axis_for("roll") == ["S", 0, false] and c.axis_for("pitch") == ["S", 1, false] and c.axis_for("yaw") == ["P", 2, false] and c.axis_for("throttle") == ["S", 3, true], "stick, pedals and slider are recognised")
	ped.values[0] = 1.0; ped.values[1] = -1.0; c.update(0.02); ok(c.roll == 0 and c.pitch == 0 and c.yaw == 0 and c.throttle == 0.75, "toe brakes on the pedals move nothing else")
	ok(c.axis_for("brake_left") == ["P", 1, false] and c.axis_for("brake_right") == ["P", 0, false] and c.brake == 0.0, "toe brakes are recognised and rest where they stand"); ped.values[0] = -1.0; c.update(0.02); ok(c.brake > 0.9 and c.skew > 0.9, "the right toe brakes the right wheel"); ped.values[1] = 1.0; c.update(0.02); ok(c.brake > 0.9 and absf(c.skew) < 0.05, "both toes brake straight"); ped.values[0] = 1.0; ped.values[1] = -1.0; c.update(0.02); ok(c.brake == 0.0, "and let go again")
	ped.values[2] = 1.0; c.update(0.02); ok(c.yaw == 1 and c.roll == 0 and c.pitch == 0, "pedals move only the rudder")
	st.values[3] = -1.0; c.update(0.02); ok(c.throttle == 1.0, "slider forward gives full throttle"); st.values[3] = 1.0; c.update(0.02); ok(c.throttle == 0.0, "slider back gives idle")
	c.listen("axis:yaw"); st.values[2] = 0.9; c._process(0.02); ok(c.axis_for("yaw") == ["S", 2, false] and c.listening == "", "Set picks the axis that moved")
	c.listen("axis:roll"); st.values[1] = 1.0; c._process(0.02); ok(c.axis_for("roll") == ["S", 1, false] and c.axis_for("pitch").is_empty(), "one axis never moves two controls")
	var got := []; c.action.connect(func(n: String) -> void: got.append(n)); c.listen("key:gear:2"); st.buttons[4] = 1; c._process(0.02); ok(c.keys_for("gear") == [KEY_G, "joy|S|4"], "a joystick button joins the keys of an action"); got.clear(); c._process(0.02); st.buttons[4] = 0; c._process(0.02); st.buttons[4] = 1; c._process(0.02); c._process(0.02); ok(got == ["gear"], "a button acts once per press")
	c.listen("key:zoom:2"); st.hat = Vector2(0, 1); c._process(0.02); ok(c.keys_for("zoom")[-1] == "joy|S|up" and c.down("zoom"), "a direction of the hat can do something"); c.look = Vector2.ZERO; c.hats(0.1); ok(c.look == Vector2.ZERO, "and then no longer looks around"); st.hat = Vector2.ZERO
	st.buttons[0] = 1; ok(c.down("fire"), "the trigger fires by itself"); st.buttons[0] = 0; c.set_key("view", 2, "joy|S|0"); st.buttons[0] = 1; ok(not c.down("fire"), "but not when it was given another job"); st.buttons[0] = 0
	c.fake = [ped]; c.scan(); ok(is_nan(c.axis("roll")), "unplugging the stick leaves the keyboard in charge"); DirAccess.remove_absolute(ProjectSettings.globalize_path("user://t2.json"))
