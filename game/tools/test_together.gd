extends SceneTree
## Multiplayer in the game itself: practice over a bad line, then hosting and joining between two copies of the simulation. Runs in real time.
var bad := 0
var g: Node
func ok(c: bool, what: String) -> void: print("ok   " if c else "FAIL ", what); bad += 0 if c else 1
func secs(s: float) -> void: var e := Time.get_ticks_msec() + int(s * 1000); while Time.get_ticks_msec() < e: await process_frame
func _initialize() -> void:
	g = load("res://main.tscn").instantiate(); g.test = {"quiet": 1}; root.add_child(g); for i in 5: await process_frame
	g.menu.open("together"); await secs(0.3); g.cfg.d.net_name = "Landon"; g.cfg.d.net_line = 2; g.cfg.d.skill = 3; g.others.practice(); await secs(3); var st: Dictionary = g.sim.net_state()
	ok(st.practice and st.planes == 2 and g.planes.size() == 2 and g.planes[1].model.visible and g.planes[1].name == "Visitor", "practice: the visitor is here and has a name"); ok(st.rtt > 0.15 and st.rtt < 0.4, "delay shown: %d ms there and back" % roundi(st.rtt * 1000))
	var a: Array = Array(g.sim.position(0)); g.act("menu"); await secs(1); var b: Array = Array(g.sim.position(0)); ok(g.paused and Vector3(a[0] - b[0], a[1] - b[1], a[2] - b[2]).length() > 80, "the flight goes on behind the menu"); g.resume(); g.act("slower"); ok(g.tempo == 1.0, "time cannot be slowed"); g.act("replay"); ok(not g.sim.replay_on(), "no replay")
	g.sim.break_part(0, 0, -1, 1); await secs(1.0); ok(not g.sim.alive(0) and g.planes[0].dead, "a wing off: down"); g.sim.net_line(0, 0, 0); g.act("restart"); await secs(0.5); ok(g.sim.alive(0) and not g.planes[0].dead and g.sim.sections(0)[1] > 0, "a new aircraft after Backspace")
	g.others.leave(); ok(not g.sim.net_state().on, "left"); g.cfg.d.net_line = 0
	g.others.host(); await secs(0.5); ok(g.others.on and g.sim.net_state().hosting, "hosting"); var s := FlightSim.new(); s.reset(); s.add_plane(1); s.place(0, 300, 3000, -2000, 150, PI, 0, false); s.net_find(); await secs(0.7); var f := s.net_found(); ok(f.size() > 0 and "Landon" in f[0].text, "found by itself: %s" % (f[0].text if f else "nothing"))
	var z := FlightSim.new(); z.reset(); z.add_plane(1); var hit := -1; for i in 8: hit = z.net_seek(g.others.code) if hit < 0 else hit; await secs(0.15)
	ok(g.others.code.length() == 8 and hit > 0, "found by its invite code"); z.reset(); z.add_plane(1); z.net_seek("22222222"); await secs(0.5); ok(z.net_seek("22222222") < 0, "a wrong code gets no answer")
	if f: ok(s.net_join(f[0].id, "Landon", 1), "joining")
	var e := Time.get_ticks_msec() + 3000; while Time.get_ticks_msec() < e: s.advance(0.0); await process_frame
	var o := s.net_state(); ok(o.stage == 2 and o.name == "Landon (2)", "in, as %s" % o.get("name")); ok(g.planes.size() == 2 and g.planes[1].model.visible and g.planes[1].team == 1, "the host sees him as an opponent")
	var p: PackedFloat64Array = g.sim.position(1); var q := s.position(0); var off := Vector3(p[0] - q[0], p[1] - q[1], p[2] - q[2]).length(); ok(off < 8, "in the right place, within %.1f m between two pictures" % off); ok(Presence.pages(g).any(func(x: Dictionary) -> bool: return x.get("details", "") == "Flying with 1 other"), "Discord knows")
	s.net_leave(); await secs(0.5); ok(not g.planes[1].model.visible and g.sim.net_state().players == 1, "he left, and is gone from the picture"); g.start("free"); await secs(0.5); ok(not g.others.on and g.planes.size() == 1, "another flight closes the connection")
	g.others.join("no-such-pc.invalid"); await secs(0.5); ok(g.menu.visible and g.menu.page == "together" and not g.flying, "an unknown PC leads back to the menu"); s = null
	print("together: %d failed" % bad); g.quit(); quit(1 if bad else 0)
