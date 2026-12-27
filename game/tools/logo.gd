extends Node3D
## Draws the project's logo from the real model: everything inside the aircraft, with the forces of this version's own test load.
## Every version gets its own angle, load and accent colour, from its number. Run by tools/logo.sh; arguments: out file, version.
## With a folder instead of a file it draws the frames of the intro: a roll towards the camera, then a slow turn. tools/intro.py makes the GIF from them
const ACCENT := [Color(0.95, 0.70, 0.16), Color(0.30, 0.78, 0.90), Color(0.95, 0.42, 0.25), Color(0.55, 0.85, 0.40), Color(0.85, 0.50, 0.90), Color(0.40, 0.62, 1.0)]
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var out := a[0]; var ver := a[1]; var n := 0; for x in ver.split("."): n = n * 7 + int(x)
	var accent: Color = ACCENT[n % ACCENT.size()]; var yaw: float = [146.0, -146.0, 152.0, -140.0, -150.0][n % 5]; var pitch: float = [-24.0, -30.0, -20.0][n % 3]; var g: float = [0.75, 0.9, 0.6, 1.0][n % 4]
	var env := WorldEnvironment.new(); var e := Environment.new(); env.environment = e; e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.055, 0.085, 0.13); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.75, 0.82, 0.95); e.ambient_light_energy = 0.7; e.tonemap_mode = Environment.TONE_MAPPER_ACES; e.tonemap_exposure = 0.62; add_child(env)
	for q in [[Vector3(-50, 35, 0), 1.6], [Vector3(-20, -140, 0), 0.8]]: var l := DirectionalLight3D.new(); l.rotation_degrees = q[0]; l.light_energy = q[1]; add_child(l)
	get_viewport().msaa_3d = Viewport.MSAA_4X; var sim := FlightSim.new(); sim.reset(); sim.add_plane(0); sim.place(0, 0, 3000, 0, 175, 0, 0, false); sim.set_detail(0, true); sim.set_levers(0, 1, true, 0, false, 0, false, 3000)
	for i in 80: sim.advance(0.05)
	sim.set_controls(0, 0, g, 0, true); for i in 18: sim.advance(0.05)
	var m := AircraftModel.new(); add_child(m); m.setup(true); m.pose(sim.surfaces(0), 0.0004); m.cutaway(Inside.SYSTEMS); var w: Inside = m.works
	for v in [Inside.STRESS, Inside.SYSTEMS, Inside.ENGINE]: w.show_view(v); w.update(sim, 0, sim.readings(0), 0.00001)
	for k in w.m: w.m[k].visible = true
	for list in [w.pistons, w.rods, w.gas, w.valves]: for q in list: q.visible = true
	m.parts["blades"].visible = true; w.rivets.visible = true; w.dark.visible = false; m.show_parts(sim.damage(0).parts)
	var P: Array = AircraftModel.inner_data().parts; var C: Array = AircraftModel.inner_data().cells
	for k in m.inner.get_child_count(): m.inner.get_child(k).visible = not P[C[k].p].sys in ["block", "bank", "blower", "carb", "mount", "coolant", "oil", "fuel", "fuel_line"]
	var cam := Camera3D.new(); cam.near = 0.05; cam.fov = 26; add_child(cam); cam.make_current(); var off := Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.RIGHT, deg_to_rad(pitch)); cam.transform = Transform3D(off * Basis(Vector3.BACK, deg_to_rad(10.0 if yaw > 0 else -10.0)), AircraftModel.CG + Vector3(0, 0, 0.2) + off * Vector3(-0.3, 0.0, 26.8))
	if not out.ends_with(".png"):
		e.background_color = Color.BLACK; var home := cam.transform; var N := 46; var R := 16.0
		for i in N:
			var t := clampf(i / R, 0, 1); var q := 1.0 - pow(1.0 - t, 3.0); var turn := TAU * (q - 1.0) - deg_to_rad(maxf(0, i - R) * 0.25)
			m.transform = Transform3D(Basis.IDENTITY, AircraftModel.CG) * Transform3D(Basis(Vector3.BACK, turn), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -AircraftModel.CG)
			cam.transform = home.translated_local(Vector3(7.0 * (1.0 - q), 4.0 * (1.0 - q), 95.0 * pow(1.0 - t, 2.2))); m.parts["blades"].rotate_object_local(Vector3.BACK, 0.42)
			for k in 2: await get_tree().process_frame
			await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s/f%02d.png" % [out, i]); print("logo frame ", i)
		get_tree().quit(); return
	var l := CanvasLayer.new(); add_child(l); var c := Control.new(); c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); l.add_child(c); var f := SystemFont.new(); f.font_names = ["Montserrat", "Barlow Condensed", "DejaVu Sans Condensed", "DejaVu Sans"]; f.font_weight = 800
	c.draw.connect(func() -> void:
		var s := c.size; c.draw_rect(Rect2(Vector2(26, 26), s - Vector2(52, 52)), Color(accent, 0.85), false, 5.0)
		for i in 21: var x := 60.0 + (s.x - 120) * i / 20.0; c.draw_line(Vector2(x, 26), Vector2(x, 26 + (24 if i % 5 == 0 else 13)), Color(accent, 0.85), 3.0) # stations, as on a drawing
		c.draw_string(f, Vector2(0, s.y - 112), "E.S.D.A.C.", HORIZONTAL_ALIGNMENT_CENTER, s.x, 138, Color.WHITE); c.draw_string(f, Vector2(0, s.y - 58), "%s   P-51D   %.1f g" % [ver, sim.readings(0).g], HORIZONTAL_ALIGNMENT_CENTER, s.x, 46, accent))
	for i in 4: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out); print("logo ", out); get_tree().quit()
