extends Node3D
## The aircraft for the app icon, seen from above: bare structure on one side, finished skin on the other. Argument: out file. tools/icon.py makes the icon
func _ready() -> void:
	var env := WorldEnvironment.new(); var e := Environment.new(); env.environment = e; e.background_mode = Environment.BG_CLEAR_COLOR; e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.8, 0.86, 0.95); e.ambient_light_energy = 0.6; e.tonemap_mode = Environment.TONE_MAPPER_ACES; e.tonemap_exposure = 0.8
	var sky := Sky.new(); var pm := ProceduralSkyMaterial.new(); pm.sky_top_color = Color(0.36, 0.47, 0.64); pm.sky_horizon_color = Color(0.95, 0.93, 0.88); sky.sky_material = pm; e.sky = sky; e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY; add_child(env); get_viewport().transparent_bg = true; get_viewport().msaa_3d = Viewport.MSAA_4X
	for q in [[Vector3(-50, 35, 0), 0.8], [Vector3(-60, -140, 0), 0.4]]: var l := DirectionalLight3D.new(); l.rotation_degrees = q[0]; l.light_energy = q[1]; add_child(l)
	var sim := FlightSim.new(); sim.reset(); sim.add_plane(0); sim.place(0, 0, 3000, 0, 175, 0, 0, false); sim.set_detail(0, true); sim.set_levers(0, 1, true, 0, false, 0, false, 3000); sim.set_controls(0, 0, 0.8, 0, true); for i in 24: sim.advance(0.05)
	var g := AircraftModel.new(); add_child(g); g.setup(true); g.pose(sim.surfaces(0), 0.0004); g.cutaway(Inside.SYSTEMS); var w := g.works
	for v in [Inside.STRESS, Inside.SYSTEMS]: w.show_view(v); w.update(sim, 0, sim.readings(0), 0.00001)
	w.m["frame"].visible = true; w.rivets.visible = true; w.dark.visible = false; for p in ["blades", "disc", "pilot", "head"]: g.parts[p].visible = false
	var h := AircraftModel.new(); add_child(h); h.setup(false); h.pose(sim.surfaces(0), 0.0004); h.parts["disc"].visible = false; h.parts["blades"].visible = true; var done := []
	for p in h.parts: if not p in ["blades", "disc"]: for mi in Cutter.meshes(h.parts[p]): for s in mi.mesh.get_surface_count():
		var o: Material = mi.get_active_material(s); if o in done: continue
		var c := Cutter.of(o, "wp.x", 3.0); if c: c.set_shader_parameter("cutz", 0.0); done.append(c); mi.set_surface_override_material(s, c)
	h.parts["hood"].visible = false; h.parts["glass"].visible = false
	var cam := Camera3D.new(); cam.fov = 14; cam.near = 1; add_child(cam); cam.make_current(); cam.look_at_from_position(Vector3(0, 48, 9), Vector3(0, 0, 1.2), Vector3.FORWARD); await get_tree().process_frame
	Cutter.fit(cam, ["body", "spin", "wingL6", "wingR6", "wingL2", "wingR2", "tailL1", "tailR1", "rudder"].map(func(p: String) -> Node: return h.parts[p]), Rect2(0.03, 0.03, 0.94, 0.94))
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0]); print("icon drawn"); get_tree().quit()
