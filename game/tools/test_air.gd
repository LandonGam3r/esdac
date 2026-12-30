extends SceneTree
## Weather, map figures, airflow and the pilot's body as the game sees them. godot --headless --path game -s res://tools/test_air.gd
var bad := 0
func ok(c: bool, what: String) -> void: print("ok   " if c else "FAIL ", what); bad += 0 if c else 1
func fresh(kind: int) -> FlightSim: var s := FlightSim.new(); s.reset(); s.set_sky(kind, 99); s.add_plane(0); s.place(0, 0, 1500, 0, 140, 0, 0, false); s.settle(0, 3); s.set_levers(0, 0.8, false, 0, false, 0, false, 2700); return s
func _init() -> void:
	var a := fresh(3); var b := fresh(3); var sk := a.sky(); ok(sk.on and sk.kind == 3 and sk.cover > 0.5 and sk.cloud.length() > 15, "the rough front is there")
	for i in 600: a.set_controls(0, 0.1 * sin(i * 0.05), 0.1, 0, true); a.advance(1.0 / 60); b.set_controls(0, 0.1 * sin(i * 0.05), 0.1, 0, true); b.advance(1.0 / 60)
	ok(a.position(0) == b.position(0), "the same weather and the same stick give the same flight"); var calm := fresh(0); var g := a.wind_grid(-2000, -2000, 500, 9, 1500, false); var w := a.wind_at(0, 1500, 0)
	ok(g.size() == 243 and absf(g[40 * 3] - w.x) < 8 and Vector2(w.x, w.z).length() > 10, "map and aircraft feel the same wind"); ok(calm.wind_at(0, 1500, 0).length() < 8, "a calm morning is calm")
	var f := a.airflow(0, Vector3(0, 3, 12)); ok(f.verts.size() > 5000 and f.verts.size() == f.colors.size() and f.sections.size() % 9 == 0, "airflow drawn: %d points" % f.verts.size()); var fine := true
	for v in f.verts: fine = fine and v.is_finite()
	ok(fine and f.lift > 0.3 * f.weight, "all points are real, and the wing carries")
	# a replay in weather, with a wound in the middle, comes out the same
	var q := fresh(2); q.record(true)
	for i in 900:
		q.set_controls(0, 0.05, 0.25 if i % 200 > 100 else 0.0, 0, false)
		if i == 400: q.hurt_body(0, 4, 0.8)
		q.advance(1.0 / 60)
	var end := q.position(0); var body := q.body(0); var n := q.replay_length(); q.replay_begin(); q.replay_seek(2.0); q.replay_seek(n)
	ok(q.position(0) == end and is_equal_approx(q.body(0).blood, body.blood), "a replay repeats weather, wound and bleeding exactly")
	ok(body.wounds[4] > 0.3 and body.blood < 5.19 and body.grip[0] < 0.95 and body.grip[2] > body.grip[0], "a shot arm bleeds and is weaker")
	var m := AircraftModel.new(); get_root().add_child(m); m.setup(false); for i in 60: m.watch(Vector3(-5, 1, 0), true, 0.05)
	ok((m.parts.head.basis * Vector3.FORWARD).x < -0.9, "his head follows what he sees"); for i in 90: m.watch(Vector3.ZERO, false, 0.05)
	ok((m.parts.head.basis * Vector3.FORWARD).y < -0.6 and m.parts.has("seat"), "and falls forward when he faints"); m.free()
	print("air: %d failed" % bad); quit(1 if bad else 0)
