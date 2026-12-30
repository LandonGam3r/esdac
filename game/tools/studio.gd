extends Node3D
## Developer tool: close pictures of the inside, without the landscape. Each picture: name view yaw pitch dist x y z [key=value ...] separated by "/"
## keys: g (pull that many g first), oil/coolant/hydraulic/cylN (bullet holes), tear (elements), ang (crank angle), fov
func _ready() -> void:
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.045, 0.055, 0.07); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.75, 0.82, 0.95); env.environment.ambient_light_energy = 0.55; env.environment.tonemap_mode = Environment.TONE_MAPPER_ACES; add_child(env)
	for q in [[Vector3(-50, 35, 0), 1.5], [Vector3(-20, -140, 0), 0.6]]: var l := DirectionalLight3D.new(); l.rotation_degrees = q[0]; l.light_energy = q[1]; add_child(l)
	var cam := Camera3D.new(); cam.near = 0.02; add_child(cam); cam.make_current(); get_viewport().msaa_3d = Viewport.MSAA_4X
	for shot in " ".join(OS.get_cmdline_user_args()).split("/"):
		var a := shot.strip_edges().split(" ", false); var kv := {}; for x in a.slice(8): kv[x.split("=")[0]] = x.split("=")[1]
		var sim := FlightSim.new(); sim.reset(); var id := sim.add_plane(0); sim.place(id, 0, 3000, 0, 165, 0, 0, false); sim.set_detail(0, true); sim.set_levers(0, 1, false, 0, false, 0, false, 3000); for i in 80: sim.advance(0.05)
		for k in kv: if k in ["oil", "coolant", "hydraulic", "fuel"] or k.begins_with("cyl"): sim.hurt_system(0, k, float(kv[k]))
		if kv.has("gear"): sim.set_levers(0, 0.6, false, 0, true, 0, false, 2700); for i in int(kv.gear): sim.advance(0.05)
		if kv.has("tear"): for e in kv.tear.split(","): sim.hurt_element(0, int(e), 1.0)
		if kv.has("cut"): for e in kv.cut.split(","): sim.cut_cable(0, int(e))
		if kv.has("stick"): sim.set_controls(0, 0, float(kv.stick), 1, true)
		if kv.has("g"): sim.set_controls(0, 0, float(kv.g), 0, true)
		for i in int(kv.get("run", "20")): sim.advance(0.05)
		var m := AircraftModel.new(); add_child(m); m.setup(true); m.pose(sim.surfaces(0), float(kv.get("dt", "0.001"))); m.cutaway(int(a[1])); m.damage(sim.sections(0), 0.0); m.tear(sim.torn(0))
		if m.works: for i in 3: m.works.update(sim, 0, sim.readings(0), float(kv.get("dt", "0.00001")))
		if kv.has("fold"): m.parts.gearL.visible = true; m.parts.gearR.visible = true; m.works.update(sim, 0, sim.readings(0), 0.00001)
		if int(a[1]): m.show_parts(sim.damage(0).parts)
		cam.fov = float(kv.get("fov", "40")); var off := Basis(Vector3.UP, deg_to_rad(float(a[2]))) * Basis(Vector3.RIGHT, deg_to_rad(float(a[3]))); cam.transform = Transform3D(off, AircraftModel.CG + Vector3(float(a[5]), float(a[6]), float(a[7])) + off * Vector3(0, 0, float(a[4])))
		if kv.has("office"): # the cockpit by itself, seen from its own zero point
			for c in m.frame.get_children(): if c is Node3D: c.visible = c == m.cockpit and kv.office == "1" or c == m.parts.seat or kv.office == "pilot" and c in [m.parts.pilot, m.parts.head]
			if kv.office == "pilot": for i in m.parts.pilot.mesh.get_surface_count(): if m.parts.pilot.mesh.surface_get_name(i) in ["bay", "dark"]: m.parts.pilot.set_surface_override_material(i, AircraftModel.mats()["dialglass"])
			if kv.office != "1": for c in m.cockpit.get_children(): c.visible = c is MeshInstance3D and c.mesh.resource_path.ends_with("cockpit_%s.res" % kv.office)
			cam.position += AircraftModel.COCKPIT - AircraftModel.CG + m.frame.position
		for i in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("/tmp/st_%s.jpg" % a[0], 0.92); print("STUDIO ", a[0], " g=%.1f worst=%.2f" % [sim.readings(0).g, sim.systems(0).g_worst]); m.queue_free()
	get_tree().quit()
