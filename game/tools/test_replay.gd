extends SceneTree
## A replay must be the same flight again, to the last bit. Run: godot --headless --path game -s res://tools/test_replay.gd
var bad := 0
func ok(c: bool, what: String) -> void: print("ok   " if c else "FAIL ", what); bad += 0 if c else 1
func _init() -> void:
	var s := FlightSim.new(); s.reset(); for i in 5: s.add_plane(0 if i == 0 else 1); s.place(i, i * 150.0, 3000, -2500.0 * signi(i), 150, 0.0 if i == 0 else PI, 0, false); if i: s.set_ai(i, true, 0.8)
	s.set_detail(0, true); s.record(true); var T := 0.0; var marks := {}
	for f in 60 * 70: # wild flying with help on and off, autopilot, damage and changed levers on the way
		var t := f / 60.0; if f % 1500 == 700: s.set_autopilot(0, true)
		if f % 1500 == 800: s.set_autopilot(0, false)
		if f == 1300: s.test_hits(0, 6)
		s.set_controls(0, sin(t * 0.9) * 0.8, 0.35 + 0.4 * sin(t * 0.5), 0.2 * sin(t), [1, 0, 2][int(t / 7) % 3]); s.set_levers(0, 0.6 + 0.4 * sin(t * 0.3), int(t) % 9 == 0, 0, false, 0, int(t) % 5 == 0, 3000); s.advance(1 / 60.0); T += 1 / 60.0
		if f % 600 == 599: marks[s.replay_time()] = [s.position(0), s.position(3), s.systems(0).theta, s.systems(0).oil_psi, s.ammo(2)]
	var n := s.replay_length(); ok(absf(n - T) < 0.1, "the whole flight is recorded: %.1f s" % n); var before := [s.position(0), s.position(4), s.readings(0).rpm]
	ok(s.replay_begin(), "a replay opens"); var ms := Time.get_ticks_msec(); s.replay_seek(n * 0.5); ok(Time.get_ticks_msec() - ms < 1500, "jumping to the middle takes %d ms" % (Time.get_ticks_msec() - ms))
	var same := true; var order := marks.keys(); order.reverse()
	for t in order: s.replay_seek(t); var m: Array = marks[t]; var a := s.position(0); var b := s.position(3); for k in 3: same = same and absf(a[k] - m[0][k]) < 1e-5 and absf(b[k] - m[1][k]) < 1e-5
	for t in order: s.replay_seek(t); var m: Array = marks[t]; same = same and absf(s.systems(0).theta - m[2]) < 0.01 and absf(s.systems(0).oil_psi - m[3]) < 1e-9 and s.ammo(2) == m[4]
	ok(same, "aircraft, crank angle, oil pressure and ammunition are the same at %d moments, in any order" % marks.size())
	s.replay_seek(0); while s.replay_time() < n - 0.02: s.advance(0.05)
	s.replay_seek(n); ok(s.replay_end() == 0.0, "played from start to end it lands on the same spot, exactly"); ok([s.position(0), s.position(4), s.readings(0).rpm] == before, "closing the replay puts you back where you were")
	s.predict(7.5); var w := 0; var p := {}; while p.is_empty() and w < 300: OS.delay_msec(10); w += 1; p = s.prediction()
	ok(p.has("alt"), "looking 7.5 s ahead took about %d ms on another thread" % (w * 10)); print("replay: %d failed" % bad); quit(1 if bad else 0)
