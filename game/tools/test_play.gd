extends SceneTree
## Plays the game through its real input: changed keys, slow motion, a replay and flying on. Run with --fixed-fps 60
var bad := 0
var g: Node
func ok(c: bool, what: String) -> void: print("ok   " if c else "FAIL ", what); bad += 0 if c else 1
func press(k: int, shift := false) -> void:
	for on in [true, false]: var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = on; e.shift_pressed = shift; Input.parse_input_event(e); await frames(2)
func hold(k: int, n: int) -> void:
	for on in [true, false]: var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = on; Input.parse_input_event(e); await frames(n if on else 3)
func frames(n: int) -> void: for i in n: await process_frame
func _initialize() -> void:
	g = load("res://main.tscn").instantiate(); g.test = {"quiet": 1}; g.cfg.d.enemies = 1; g.cfg.d.pilots = 1; root.add_child(g); await frames(5); g.cfg.d = Settings.defaults(); g.cfg.d.enemies = 1; g.controls.rebuild()
	g.menu.open("keys", "key:gear:0"); await press(KEY_J); ok(g.controls.keys_for("gear") == [KEY_J] and g.menu.page == "keys", "a new key for the gear, chosen in the menu")
	g.start("free"); await frames(10); var gear: bool = g.gear; await press(KEY_G); ok(g.gear == gear, "the old key does nothing"); await press(KEY_J); ok(g.gear != gear, "the new key moves the gear"); await press(KEY_J)
	g.cfg.d.keys = {}; g.controls.rebuild(); await frames(600)
	var t0: float = g.sim.replay_time(); for i in 5: await press(KEY_MINUS)
	ok(g.tempo == 0.01, "five times slower gives 1/100"); t0 = g.r.time; var a0: float = g.sim.systems(0).theta; await frames(60); ok(absf(g.r.time - t0 - 0.01) < 0.005, "a second then takes 10 ms of the flight"); var turned := fposmod(g.sim.systems(0).theta - a0, 720.0); ok(absf(turned - g.r.rpm * 6 * 0.01) < 12, "the crank turned %.0f degrees in it, as it should at %.0f rpm" % [turned, g.r.rpm])
	for i in 5: await press(KEY_EQUAL)
	ok(g.tempo == 1.0, "back to real time"); await frames(300); var before := [g.sim.position(0), g.r.rpm]; await press(KEY_F4); await press(KEY_F4); await frames(90); before = [g.sim.position(0), g.r.rpm]; await press(KEY_F5); ok(g.sim.replay_on() and g.bar.visible, "F5 opens the replay"); await press(KEY_P); ok(g.halted, "P pauses it")
	var a: float = g.sim.replay_time(); await press(KEY_LEFT); ok(absf(a - g.sim.replay_time() - 5.0) < 0.05 or g.sim.replay_time() == 0.0, "Left goes back 5 seconds"); g.replay_to(3.0); await frames(3); var x: Vector3 = Vector3(g.sim.position(0)[0], g.sim.position(0)[1], g.sim.position(0)[2]); g.replay_to(8.0); await frames(3); g.replay_to(3.0); await frames(3); var y: Vector3 = Vector3(g.sim.position(0)[0], g.sim.position(0)[1], g.sim.position(0)[2]); ok(x == y, "the same moment is the same place")
	ok(g.cutaway == 0, "before a layer was opened the replay shows none"); g.replay_to(g.sim.replay_length() - 0.2); await frames(3); ok(g.cutaway == 2, "the replay shows the layer that was open at that moment"); g.replay_to(3.0); await frames(3); await press(KEY_F4); await frames(20); ok(g.cutaway == 1, "a layer chosen in the replay stays"); g.own_layer = false; await frames(3)
	for i in 3: await press(KEY_F4)
	ok(g.cutaway == 3, "the engine can be inspected in a replay"); await press(KEY_F5); ok(not g.sim.replay_on() and not g.bar.visible, "F5 closes it"); ok(g.cutaway == 2, "and the layer of the flight is back"); await frames(60); ok(not g.paused and g.flying, "and the flight goes on")
	g.cfg.d.clips = 2; g.cfg.d.clip_keep = true; g.start("free"); await frames(60); g.tempo = 0.01; await frames(60 * 12); ok(not g.clips.clip.is_empty(), "slow motion is filmed"); var n0: int = g.clips.clip.n; await frames(60); ok(g.clips.clip.n - n0 >= 7, "at its normal pace: %d pictures in a second" % (g.clips.clip.n - n0))
	g.tempo = 1.0; await frames(300); await press(KEY_F5); await frames(60 * 12); ok(g.clips.past[-1].again and not g.clips.clip.is_empty(), "a replay is filmed too"); await press(KEY_P); var n1: int = g.clips.drawn; await frames(60); ok(g.halted and g.clips.drawn - n1 >= 7, "and goes on while it is halted"); await press(KEY_F5); await frames(600); ok(not g.clips.past[-1].again and not g.clips.past[-1].jump, "and the flight after it"); g.cfg.d.clips = 0; g.cfg.d.clip_keep = false
	g.start("fight"); g.sim.set_ai(0, true, 0.9); g.planes[0]["auto"] = 1; ok(g.crew.size() == 3, "every pilot in the fight comes from the squadron: %s" % g.introduce(g.crew.values()[-1])); for i in 60 * 150: await process_frame
	var e: Dictionary = g.presence.errs; print("     " + g.presence.report()); ok(e.ahead[2] >= 1 and e.ahead[1] < e.plain[1] * 1.2, "looking ahead is checked and useful"); ok(g.presence.shown.has("details"), "a page is ready: %s / %s" % [g.presence.shown.get("details"), g.presence.shown.get("state")])
	await press(KEY_F5); g.replay_to(1.0); await frames(120); ok(g.planes.all(func(p: Dictionary) -> bool: return p.model.visible and not p.dead), "at the start of the replay everyone is alive again"); await press(KEY_ESCAPE); ok(g.menu.visible and not g.sim.replay_on(), "Esc goes to the menu")
	var v := Vector3(0, 0, -900); var gun := Vector3(0, 0, -160); ok(is_equal_approx(Effects.streak(v, gun, gun, 0.01), 0.01) and is_equal_approx(Effects.streak(v, gun, gun, 1.0), 0.022) and is_equal_approx(Effects.streak(v, gun, Vector3.ZERO, 0.01) * 900.0, 7.4), "a tracer's streak never reaches back past its barrel")
	var S: Scenery = g.scenery; var big := 0; var small_ := 0; for kind in 2: big += g.sim.scatter(0.0, -15360.0, 1024.0, 8.5, kind).size() / 16
	for kind in 2: for i in 256: small_ += g.sim.scatter((i % 16) * 64.0, -15360.0 + (i / 16) * 64.0, 64.0, 8.5, kind).size() / 16
	ok(big > 1000 and big == small_, "every tree stands in one square only, whatever the size of the squares: %d and %d" % [big, small_])
	var gap := false; for i in range(1, S.layers.size()): if not S.layers[i].has("hedge") and not S.layers[i].has("clip") and not S.layers[i].has("only"): gap = gap or S.layers[i].lo != (S.layers[i - 1].r if not S.layers[i - 1].has("hedge") else S.layers[i - 2].r)
	ok(not gap, "the bands of distance follow each other without a gap")
	g.cfg.d.plane = 1; g.start("free"); await frames(5); var wd: Vector2 = Vector2(DisplayServer.window_get_size()) * g.world.cloud_scale; ok(absf(g.world.cloud_vp.size.x - maxf(64, wd.x * minf(1.0, g.get_viewport().scaling_3d_scale * 1.15))) < 2.0, "the clouds are drawn at the size that the quality asks for: %d" % g.world.cloud_vp.size.x)
	var M: AircraftModel = g.planes[0].model
	var gap_: float = top(M, M.parts.hood) - top(M, M.parts.head); ok(gap_ > 0.02, "the K-4's pilot sits under his hood: %.0f cm of room" % (gap_ * 100)); var P_: MeshInstance3D = M.parts.pilot; ok(range(P_.mesh.get_surface_count()).all(func(i: int) -> bool: return P_.get_active_material(i) == AircraftModel.mats()[P_.mesh.surface_get_name(i)]), "and wears his own clothes")
	g.clips.calm = true; var sz: int = g.clips.size(); g.clips.calm = false; ok(sz == 192, "ordinary flight in a continuous stream is sent light")
	g.cfg.d.clips = 1; g.cfg.d.clip_keep = true; g.cfg.d.clip_host = ""; g.start("free"); await frames(60 * 13); ok(not g.clips.clip.is_empty() and g.clips.clip.card in Cards.KINDS, "between highlights the film shows moving instruments: %s" % g.clips.clip.get("card", "nothing")); var was: String = g.clips.clip.get("text", "")
	g.clips.event("kill", 0, -1); await frames(60 * 6); ok(not g.clips.clip.is_empty() and g.clips.clip.card == "", "a highlight gets the camera in time"); ok(was in Cards.TITLE.values() and not Presence.under(g).contains("km/h"), "the words beside it hold no numbers that age: %s / %s" % [was, Presence.under(g)])
	g.cfg.d.clip_host = "https://x.invalid"; ok(g.presence.filming(g), "while the film runs, the pages of numbers keep silent"); g.cfg.d.clip_host = ""; ok(not g.presence.filming(g), "without a clip server they go on as before"); g.cfg.d.clips = 0
	g.start("free"); await frames(3); var sh0: Vector2i = g.sim.shells(0); await hold(KEY_J, 40); var sh1: Vector2i = g.sim.shells(0); await hold(KEY_Y, 40); var sh2: Vector2i = g.sim.shells(0); ok(sh1.x < sh0.x and sh1.y == sh0.y and sh2.y < sh1.y and sh2.x == sh1.x, "each trigger of the K-4 fires its own guns: %s %s %s" % [sh0, sh1, sh2])
	g.start("cold"); await frames(5); await press(KEY_I); await frames(60 * 20); ok(g.sim.systems(0).lit > 0.9 and g.r.rpm > 400, "the DB 605 starts from cold with its flywheel: %d rpm" % g.r.rpm)
	for lay_ in 6: await press(KEY_F4); await frames(3)
	ok(g.cutaway == 0 and g.planes[0].model.works.kind == 1, "all five layers open on the K-4")
	g.data.next(); g.start("arena"); await frames(5); ok(g.data.page == 0, "the data screen does not follow into the next flight"); g.start("free"); await frames(30)
	var seen_ := 0; for L in g.scenery.layers: for k_ in L.c: seen_ += L.c[k_].size()
	ok(seen_ > 100, "trees worked out on another core arrive: %d" % seen_)
	print("play: %d failed" % bad); quit(1 if bad else 0)

## the highest point of a part, in the axes of the aircraft
func top(m: AircraftModel, n: Node3D) -> float:
	var t := -9.0
	for mi in ([n] if n is MeshInstance3D else []) + n.find_children("*", "MeshInstance3D", true, false): t = maxf(t, ((m.frame.global_transform.affine_inverse() * mi.global_transform) * mi.mesh.get_aabb()).end.y)
	return t
