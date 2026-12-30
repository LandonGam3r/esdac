extends SceneTree
## The hangar through its real input: open it during a flight, point at parts, take the aircraft apart, close it. Run with --fixed-fps 60
var bad := 0
var g: Node
func ok(c: bool, what: String) -> void: print("ok   " if c else "FAIL ", what); bad += 0 if c else 1
func frames(n: int) -> void: for i in n: await process_frame
func click(h: Hangar, at: Vector2, dbl := false) -> void:
	for on in [true, false]: var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = on; e.position = at; e.double_click = dbl and on; h._mouse(e)
func _initialize() -> void:
	g = load("res://main.tscn").instantiate(); g.test = {"quiet": 1}; root.add_child(g); await frames(5); g.start("free"); await frames(60); g.act("menu"); var t0: float = g.sim.readings(0).time
	g.enter_hangar(); await frames(30); var h: Hangar = g.hangar; ok(h != null and not g.menu.visible, "the hangar opens during a flight"); ok(root.disable_3d, "the world behind it is not drawn")
	ok(h._index.size() > 950, "%d parts have a name" % h._index.size()); var bare: Array = h._index.filter(func(e: Dictionary) -> bool: return e.title in ["Part", "Part without a name", "Tank", ""] or e.from == ""); ok(bare.is_empty(), "each with a source" + ("" if bare.is_empty() else ": " + str(bare.slice(0, 4))))
	ok(absf(h.model.global_position.y - 1.4) < 0.25 and h.sim.surfaces(0)[12] > 0.005, "it stands on its wheels, %.0f mm of tyre pressed in" % (h.sim.surfaces(0)[12] * 1000))
	var mid := h.cam.unproject_position(h.model.to_global(Vector3(0.45, 0.35, 0.6))); click(h, mid); ok(h.chosen.get("title", "") in ["Fuselage skin with scoop", "Right wing skin, section 1", "Windscreen and canopy glass"], "a click on the skin: %s" % h.chosen.get("title", "nothing"))
	h.skin_mode = 2; h.shown["Propeller"] = false; await frames(3); click(h, h.cam.unproject_position(h.works.global_transform * Vector3(0.33, 0.0, -2.0))); ok(h.chosen.get("title", "") != "" and h.chosen.surf != "", "without its skin: %s" % h.chosen.get("title", "nothing"))
	click(h, Vector2(root.size.x - 5, 5)); ok(h.chosen.is_empty(), "a click on nothing lets go")
	for q in Hangar.GROUPS: h.shown[q[0]] = true
	await frames(2); var lost := []; for i in range(0, h._index.size(), 7): h.select(h._index[i], true); if h.glow.mesh == null: lost.append(h._index[i].title)
	for e in h._index: if e.surf != "stress": h.select(e, true); if h.glow.mesh == null: lost.append(e.title)
	ok(lost.is_empty(), "every part in the list can be found and lit" + ("" if lost.is_empty() else ": " + str(lost.slice(0, 5))))
	h.find.text = "left wing main spar cap"; h._fill(); ok(h.list.item_count >= 36, "searching: %d spar caps in the left wing" % h.list.item_count); h.list.item_selected.emit(3); await frames(60); ok(h.eye.at.distance_to(h.glow.global_transform * h.glow.mesh.get_aabb().get_center()) < 0.2, "the camera goes there"); ok("%" in h.label.text, "and its load is shown")
	h._engine(true); h.time = 1; await frames(60); ok(h.sim.readings(0).rpm > 500, "the engine runs at %.0f rpm" % h.sim.readings(0).rpm); h.ctl.gear = 0.0; h.apart = 1.0; h.ctl.yaw = 1.0; await frames(120); ok(h.model.position.y > 2.5 and absf(h.model.rotation.x) < 0.02, "taken apart it hangs level on its stands"); ok(not h.model.parts.gearL.visible, "with the wheels away")
	h.apart = 0.0; h.ctl.gear = 1.0; await frames(180); var home := true
	for n: Node3D in h.rest: if h.model.parts.values().has(n) and n.position.distance_to(h.rest[n]) > 0.002: home = false
	ok(home and h.model.position.y < 1.7, "and everything goes back to its place"); ok(Presence.pages(g)[0].details == "Inspecting a P-51D", "Discord: %s" % Presence.pages(g)[0].state)
	g.act("menu"); await frames(3); ok(g.hangar == null and g.menu.visible and not root.disable_3d and g.paused, "Esc goes back to the menu"); ok(g.sim.readings(0).time == t0, "the flight has waited"); g.resume(); await frames(30); ok(g.sim.readings(0).time > t0, "and goes on")
	print("hangar: %d failed" % bad); quit(1 if bad else 0)
