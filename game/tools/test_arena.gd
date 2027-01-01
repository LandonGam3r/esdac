extends SceneTree
## A battle between computer pilots: everybody can be followed, the replay is the same battle again, and the overlay's sums add up.
## Run: godot --headless --path game --fixed-fps 60 -s res://tools/test_arena.gd
var bad := 0
func ok(c: bool, what: String) -> void: print("ok   " if c else "FAIL ", what); bad += 0 if c else 1
func frames(n: int) -> void: for i in n: await process_frame
func _init() -> void: run.call_deferred()
func run() -> void:
	var g: Node = load("res://main.tscn").instantiate(); g.test = {"quiet": 1}; g.cfg.path = "user://settings-test.json"; root.add_child(g); await frames(3); g.cfg.d.arena_side = 2; g.cfg.d.arena_loop = false; g.cfg.d.weather = 0; g.cfg.d.turbulence = 0
	var duels: int = g.book.d.duels; var sorties: int = g.book.d.sorties; g.start("arena"); await frames(5); ok(g.planes.size() == 4 and g.arena.visible, "two against two"); ok(g.crew.size() == 4 or not g.has_squad, "with %d pilots of the squadron" % g.crew.size())
	var names := {}; for c in g.crew.values(): names[c.who.id] = 1
	ok(names.size() == g.crew.size(), "nobody flies twice")
	for i in 400: g.sim.advance(0.05)
	await frames(2); var fine := true
	for id in 4: g.follow(id); for v in [0, 1, 2, 3, 4]: g.set_view(v); await frames(2); var c: Vector3 = g.cam.global_position; fine = fine and c.is_finite() and g.own == id and (v == 4 or v == 2 or c.distance_to(g.planes[id].model.global_position) < 60)
	ok(fine, "every pilot, from every camera"); ok(g.planes.all(func(p: Dictionary) -> bool: return p.model.cockpit != null), "each has a cockpit by now")
	g.follow(3); for i in 6: g.act("cutaway"); await frames(2)
	ok(g.cutaway == 0 and g.planes[3].model.kind == 0, "six layers in the P-51"); g.follow(2); for i in 4: g.act("cutaway"); await frames(2)
	ok(g.cutaway == 0 and g.own == 2, "every layer inside opens on the followed aircraft")
	# the camera moves while time stands still
	g.act("view5"); g.arena.along = true; g.arena.at = Vector3(0, 4, 16); g.act("pause"); await frames(2); var t0: float = g.sim.readings(0).time; var at: Vector3 = g.arena.at; var e := InputEventKey.new(); e.physical_keycode = KEY_W; e.keycode = KEY_W; e.pressed = true; Input.parse_input_event(e); await frames(20); e = e.duplicate(); e.pressed = false; Input.parse_input_event(e); await frames(2)
	ok(g.sim.readings(0).time == t0 and g.arena.at.distance_to(at) > 1.0, "halted, the free camera still flies: %.1f m" % g.arena.at.distance_to(at)); g.act("pause"); await frames(10); ok(g.sim.readings(0).time > t0, "and time goes on")
	g.act("slower"); g.act("slower"); t0 = g.sim.readings(0).time; await frames(60); ok(absf(g.sim.readings(0).time - t0 - 0.25) < 0.05, "four times slower"); g.act("faster"); g.act("faster")
	# the replay is the same battle, whoever is followed
	var n: float = g.sim.replay_length(); var end := []; for i in 4: end.append(g.sim.position(i))
	g.act("replay"); ok(g.sim.replay_on() and g.bar.visible, "replay of %.0f s" % n); g.follow(1); g.replay_to(n * 0.3); await frames(4); g.halted = true; g.replay_to(n); var far := 0.0
	for i in 4: var p: PackedFloat64Array = g.sim.position(i); for k in 3: far = maxf(far, absf(p[k] - end[i][k]))
	ok(far < 1e-4, "at its end everybody is where he was (%.6f m)" % far); g.act("replay"); ok(not g.sim.replay_on() and g.own == 1, "closed again")
	g.sim.place(1, 9000, 4000, 9000, 150, 0, 0, false) # whole and away from the others: in some fights he lay on the ground by now, and a wreck has no track and no spare power
	g.map.toggle(); for i in 100: g.sim.advance(0.1); await process_frame
	ok(g.map.trail.size() > 10 and g.map.track().size() == g.map.trail.size() + 1, "the track on the map is one line: %d points, and the aircraft once" % g.map.trail.size()); g.map.toggle()
	# the sums
	g.act("data"); await frames(12); var d: Dictionary = g.data.ph; var w := absf(d.lift / (d.q * d.area * maxf(0.01, absf(d.CL))) - signf(d.CL)); ok(w < 0.12, "lift = q S CL within %.1f%%" % (w * 100)); var r: Dictionary = g.sim.readings(g.own)
	ok(absf(d.q - 0.5 * d.rho * d.V * d.V) < 1.0, "q = half rho V squared"); ok(absf(d.weight - d.mass * 9.80665) < 1.0, "weight = m g")
	var s0: Dictionary = g.sim.physics(1); var p0: float = 0.0; var steps := 40; for i in steps: p0 += g.sim.physics(1).ps / steps; g.sim.advance(1 / 240.0)
	var s1: Dictionary = g.sim.physics(1); var rate: float = (s1.energy - s0.energy) / (steps / 240.0); ok(absf(rate - p0) < 1.5 + absf(p0) * 0.05, "spare power %.1f m/s is what the energy height really gains: %.1f" % [p0, rate])
	g.act("data"); g.act("data"); await frames(12); ok(g.data.page == 3 and (g.data.mi.has("mode") or g.planes[1].dead), "what he decides: %s" % g.data.mi.get("mode", "-")); g.act("data"); ok(g.data.page == 0, "and off again")
	ok(g.book.d.duels == duels and g.book.d.sorties == sorties, "your own record is left alone"); ok(Presence.pages(g)[0].id == "arena", "Discord: %s, %s" % [Presence.pages(g)[0].details, Presence.pages(g)[0].state])
	g.act("gear"); g.act("autopilot"); ok(not g.gear and not g.autopilot, "keys that fly do nothing here"); g.start("free"); await frames(5); ok(g.own == 0 and not g.arena.visible and g.view == 0, "and your next flight is your own"); g.act("view5"); ok(g.view == 0, "without the free camera"); g.act("replay"); g.act("view5"); await frames(3); ok(g.view == 4 or not g.sim.replay_on(), "but in its replay it works")
	print("arena: %d failed" % bad); quit(1 if bad else 0)
