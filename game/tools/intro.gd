extends Node3D
## Draws the frames of the moving intro from the models as they are now, so a better model gives a better intro: the airframe goes together element by
## element, then the engine, systems and pilot, then the skin closes over it. It fires, and the view runs down to one bullet at true scale.
## Argument: folder. tools/intro.py adds the name and makes the GIF; both read the beats from phases.json. Run by tools/logo.sh.
const BEATS := {"frame": 20, "engine": 16, "systems": 14, "skin": 20, "alive": 7, "fire": 7, "dive": 13, "round": 24, "name": 22}
const EDGE := "void fragment() { float wz = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).z; if (wz > cutz) discard;"
var ghost: AircraftModel
var whole: AircraftModel
var edged: Array[ShaderMaterial] = []
var glows := []
var drops := [] ## node, rest, from where, first frame, frames
var n := 0
static func ease_out(t: float) -> float: return 1.0 - pow(1.0 - clampf(t, 0, 1), 3.0)

func edge_of(m: Material) -> Material: ## the same material, cut off behind a plane that moves along the aircraft
	if m is ShaderMaterial and m in edged: return m
	var o := ShaderMaterial.new(); o.shader = Shader.new(); var code := ""
	if m is ShaderMaterial and "void fragment() {" in m.shader.code: code = m.shader.code; for u in m.shader.get_shader_uniform_list(): o.set_meta(u.name, m.get_shader_parameter(u.name))
	elif m is StandardMaterial3D: code = "shader_type spatial; render_mode %s; uniform vec4 c : source_color; uniform float r; uniform float me; void fragment() { ALBEDO = c.rgb; ROUGHNESS = r; METALLIC = me; }" % ("cull_disabled" if m.cull_mode == BaseMaterial3D.CULL_DISABLED else "cull_back"); o.set_meta("c", m.albedo_color); o.set_meta("r", m.roughness); o.set_meta("me", m.metallic)
	else: return m
	var at := code.rfind("}"); code = code.substr(0, at) + " EMISSION += vec3(0.25, 0.75, 1.0) * 2.2 * smoothstep(cutz - 0.16, cutz, wz); }"
	o.shader.code = code.replace("void fragment() {", "uniform float cutz = 100.0; " + EDGE); for k in o.get_meta_list(): o.set_shader_parameter(k, o.get_meta(k))
	edged.append(o); return o
func meshes(p: Node) -> Array: return [p] if p is MeshInstance3D else p.find_children("*", "MeshInstance3D", true, false)
func drop(q: Node3D, from: Vector3, start: int, frames := 6) -> void: drops.append([q, q.position, from, start, frames]); q.visible = false

func _ready() -> void:
	var out := OS.get_cmdline_user_args()[0]; var only := OS.get_cmdline_user_args()[1].split(",") if OS.get_cmdline_user_args().size() > 1 else PackedStringArray()
	var at := {}; var total := 0
	for k in BEATS: at[k] = total; total += BEATS[k]
	var js := FileAccess.open(out + "/phases.json", FileAccess.WRITE); js.store_string(JSON.stringify({"at": at, "total": total})); js.close()
	var env := WorldEnvironment.new(); var e := Environment.new(); env.environment = e; e.background_mode = Environment.BG_COLOR; e.background_color = Color.BLACK; e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.75, 0.82, 0.95); e.ambient_light_energy = 0.55; e.tonemap_mode = Environment.TONE_MAPPER_ACES; e.tonemap_exposure = 0.75
	var sky := Sky.new(); var pm := ProceduralSkyMaterial.new(); pm.sky_top_color = Color(0.30, 0.42, 0.62); pm.sky_horizon_color = Color(0.95, 0.93, 0.88); pm.ground_horizon_color = Color(0.55, 0.50, 0.44); pm.ground_bottom_color = Color(0.10, 0.10, 0.11); sky.sky_material = pm; e.sky = sky; e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY; add_child(env)
	var suns := []; for q in [[Vector3(-50, 35, 0), 1.6], [Vector3(-20, -140, 0), 0.8]]: var l := DirectionalLight3D.new(); suns.append(l); l.rotation_degrees = q[0]; l.light_energy = q[1]; add_child(l)
	get_viewport().msaa_3d = Viewport.MSAA_4X; var sim := FlightSim.new(); sim.reset(); sim.add_plane(0); sim.place(0, 0, 3000, 0, 175, 0, 0, false); sim.set_detail(0, true); sim.set_levers(0, 1, true, 0, false, 0, false, 3000)
	for i in 80: sim.advance(0.05)
	sim.set_controls(0, 0, 0.8, 0, true); for i in 18: sim.advance(0.05)
	# ---- the inside, under a faint outline
	ghost = AircraftModel.new(); add_child(ghost); ghost.setup(true); ghost.pose(sim.surfaces(0), 0.0004); ghost.cutaway(Inside.SYSTEMS); var w: Inside = ghost.works
	for v in [Inside.STRESS, Inside.SYSTEMS, Inside.ENGINE]: w.show_view(v); w.update(sim, 0, sim.readings(0), 0.00001)
	for k in w.m: w.m[k].visible = false; w.m[k].material_override = null
	for list in [w.pistons, w.rods, w.gas, w.valves]: for q in list: q.visible = false
	w.dark.visible = false; w.m["frame"].visible = true; w.rivets.visible = true; var real := sim.stress(0); var N := real.size() / 2; var E0: int = at.engine; var S0: int = at.systems
	for q in [["crank", Vector3(0, 0, -3.4), 0], ["gear", Vector3(0, 0, -3.0), 2], ["pinion", Vector3(0, 0, -3.2), 2], ["case", Vector3(0, -2.4, 0), 2], ["mount", Vector3(0, -2.6, 0), 1], ["bankA", Vector3(1.3, 2.2, 0), 6], ["bankB", Vector3(-1.3, 2.2, 0), 7], ["cam", Vector3(1.4, 2.4, 0), 8], ["cam2", Vector3(-1.4, 2.4, 0), 9], ["blower", Vector3(0, 2.2, 1.6), 9], ["wheel1", Vector3(0, 2.2, 1.6), 9], ["wheel2", Vector3(0, 2.2, 1.6), 9], ["intake", Vector3(0, 2.6, 0), 10]]: if w.m.has(q[0]): drop(w.m[q[0]], q[1], E0 + q[2])
	for i in 6: for q in [w.pistons[i], w.rods[i]]: drop(q, Vector3(0, 2.4, 0), E0 + 3 + i / 2)
	for q in [["tanks", Vector3(0, 3.0, 0), 2], ["tankL", Vector3(-1.4, 2.6, 0), 3], ["tankR", Vector3(1.4, 2.6, 0), 4], ["gear_", Vector3(0, -2.8, 0), 5]]: if w.m.has(q[0]): drop(w.m[q[0]], q[1], S0 + q[2])
	for s in w.m["pipes"].mesh.get_surface_count(): w.m["pipes"].set_surface_override_material(s, edge_of(w.m["pipes"].get_active_material(s)))
	var pipes: Array[ShaderMaterial] = edged.duplicate(); edged.clear(); var P: Array = AircraftModel.inner_data().parts; var C: Array = AircraftModel.inner_data().cells
	ghost.inner.visible = true
	for k in ghost.inner.get_child_count(): var c: Node3D = ghost.inner.get_child(k); if P[C[k].p].sys in ["armour", "glass", "panel", "sight", "radio", "battery"]: drop(c, Vector3(0, 2.6, 0), S0 + 5 + k % 4)
	for q in [["pilot", Vector3(0, 2.6, 0), 8], ["head", Vector3(0, 2.6, 0), 8]]: drop(ghost.parts[q[0]], q[1], S0 + q[2], 5)
	ghost.parts["disc"].visible = false; ghost.parts["blades"].visible = false
	# ---- the finished aircraft, which closes over it from the nose
	whole = AircraftModel.new(); add_child(whole); whole.setup(false); whole.pose(sim.surfaces(0), 0.0004); whole.visible = false
	for p in whole.parts: if not p in ["disc", "blades"]: for mi in meshes(whole.parts[p]): for s in mi.mesh.get_surface_count(): mi.set_surface_override_material(s, edge_of(mi.get_active_material(s)))
	# ---- one round, and what surrounds it
	var tip := Vector3(AircraftModel.CG.x, 0, 0); var gun := Vector3(-87.091 * 0.0254, 0.356 - 0.47, -1.05); tip = gun + Vector3(0, 0, -2.6)
	var shot := Round50.new(); shot.position = tip; add_child(shot); shot.visible = false; var cone := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0; cm.bottom_radius = 0.145; cm.height = 0.33; cm.radial_segments = 96; cm.cap_bottom = false; cone.mesh = cm; cone.rotation.x = -PI / 2; cone.position = Vector3(0, 0, -0.0335 + 0.165); shot.add_child(cone)
	var sm := ShaderMaterial.new(); sm.shader = Shader.new(); sm.shader.code = "shader_type spatial; render_mode unshaded, blend_add, cull_disabled, depth_draw_never; uniform float k = 0.0; void fragment(){ float f = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 9.0); ALBEDO = vec3(0.35, 0.65, 1.0) * f * clamp(1.0 - UV.y * 1.6, 0.0, 1.0) * 0.55 * k; }"; cone.material_override = sm
	for i in 6: # muzzle flash and the rounds that are under way
		var g := Vector3([-79.1, -87.1, -95.1, 79.1, 87.1, 95.1][i] * 0.0254, 0, -1.05); g.y = 0.356 - 0.6731 + absf(g.x) * tan(deg_to_rad(5.0)); var f := MeshInstance3D.new(); var fm := CylinderMesh.new(); fm.bottom_radius = 0.10; fm.top_radius = 0.0; fm.height = 0.85; fm.cap_bottom = false; f.mesh = fm; f.rotation.x = -PI / 2; f.position = g + Vector3(0, 0, -0.45); var ft := ShaderMaterial.new(); ft.shader = Shader.new(); ft.shader.code = "shader_type spatial; render_mode unshaded, blend_add, cull_disabled, depth_draw_never; void fragment(){ float f = abs(dot(normalize(NORMAL), VIEW)); ALBEDO = mix(vec3(1.0, 0.35, 0.08), vec3(1.0, 0.9, 0.6), f * UV.y) * (0.25 + 1.6 * f) * smoothstep(0.0, 0.5, UV.y); }"; f.material_override = ft; add_child(f)
		var t: MeshInstance3D = f.duplicate(); var tm := CylinderMesh.new(); tm.top_radius = 0.012; tm.bottom_radius = 0.022; tm.height = 1.3; t.mesh = tm; add_child(t); glows.append([f, t, g]); f.visible = false; t.visible = false
		if i == 1: gun = g; tip = g + Vector3(0, 0, -2.6); shot.position = tip
	var cam := Camera3D.new(); cam.near = 0.01; cam.far = 400; cam.fov = 26; add_child(cam); cam.make_current(); var home := Vector3(-13.6, 12.9, -18.4).normalized(); var mid := AircraftModel.CG + Vector3(0, -1.15, 0.45); mid += Basis().looking_at(-home).x * 0.42; var F0: int = at.fire; var D0: int = at.dive; var R0: int = at.round; var N0: int = at.name; var blade := 0.0
	# ---- draw
	for i in total:
		n = i; var tf := float(i) / BEATS.frame; var buf := PackedFloat32Array(); buf.resize(N * 2) # 1: the airframe, element by element from the middle outwards
		for q in N:
			var t := 0.0; if q < 648: var b := (q % 324) / 18; var k := q % 18; t = 0.62 * b / 18.0 + (0.0 if k < 4 else 0.07 if k < 6 else 0.14 if k < 12 else 0.24)
			else: var b := (q - 648) / 12; var k := (q - 648) % 12; t = 0.05 + 0.60 * b / 12.0 + (0.0 if k < 4 else 0.12 if k < 8 else 0.22)
			var age := (tf - t * 0.95) / 0.10; buf[q] = lerpf(1.02, real[q], clampf(age - 0.6, 0, 1)); buf[N + q] = -1.0 if age <= 0 else clampf(age, 0, 1)
		w.data_from(buf); var inner_on: bool = i < at.alive
		for d in drops: var t := ease_out(float(i - d[3] + 1) / d[4]); d[0].visible = i >= d[3] and inner_on; d[0].position = d[1] + d[2] * (1.0 - t)
		w.m["pipes"].visible = i >= S0 and inner_on; for q in pipes: q.set_shader_parameter("cutz", lerpf(-3.6, 6.5, float(i - S0 + 1) / 8.0) if i < S0 + 8 else 100.0)
		var ts := float(i - at.skin + 1) / BEATS.skin; whole.visible = i >= at.skin; ghost.visible = inner_on; for q in edged: q.set_shader_parameter("cutz", lerpf(-3.7, 6.6, ts) if ts < 1 else 100.0) # 2: the skin
		var front := lerpf(-3.7, 6.6, ts); for p in ["hood", "glass"]: whole.parts[p].visible = front > 2.4
		blade += 0.0 if i < at.skin + 2 else 0.35 if i < at.alive else 0.62 if i < N0 else 0.0; for m in [whole]: m.parts["blades"].visible = i >= at.skin; m.parts["disc"].visible = false; m.turn("blades", -blade);
		for q in 2: suns[q].light_energy = lerpf([1.6, 0.8][q], [0.62, 0.40][q], clampf(ts * 1.5, 0, 1))
		var c0 := mid + home * 23.8; var look := mid; var back := 0.0 # 3: the camera
		if i >= D0 and i < N0:
			var t := clampf(float(i - D0 + 1) / BEATS.dive, 0, 1); var s := t * t * (3 - 2 * t); var r := float(i - R0) / BEATS.round if i >= R0 else 0.0; var dir := home.lerp(Vector3(-0.74, 0.24, -0.62 + 0.22 * r).normalized(), s).normalized(); var dist := exp(lerpf(log(23.8), log(0.172), s)); look = mid.lerp(tip, minf(1.0, s * 1.9)); c0 = look + dir * dist; back = s * s * s
		cam.transform = Transform3D(Basis(), c0).looking_at(look, Vector3.UP); cam.near = maxf(0.004, c0.distance_to(look) * 0.05); var side := Basis().looking_at(look - c0) if back > 0 else Basis(); var away: Vector3 = (tip + side * Vector3(3.0, 3.1, -27.0) - AircraftModel.CG) * back; whole.position = away # it stays in the picture, far behind
		for j in 6: # 4: guns
			var k := i - F0; var on := k >= 0 and i < R0 - 4 and (k + j) % 2 == 0; var f: MeshInstance3D = glows[j][0]; var t: MeshInstance3D = glows[j][1]; f.visible = on; f.scale = Vector3.ONE * (0.8 + 0.5 * fposmod(sin(i * 7.1 + j * 3.3) * 43.7, 1.0)); f.position = glows[j][2] + Vector3(0, 0, -0.42) + away; t.visible = k >= 1 and i < R0 - 6 and j != 1; t.position = glows[j][2] + Vector3(0, 0, -2.0 - 3.4 * fposmod(k + j * 0.37, 2.6) ) + away * 0.6
		shot.visible = i >= D0 and i < N0; var rr := float(i - R0) / BEATS.round; shot.rotation.z = 2.2 - (i - R0 - 14) * 0.07; shot.cut(clampf((rr - 0.22) / 0.40, 0, 1)); sm.set_shader_parameter("k", clampf(float(i - D0 - 7) / 5.0, 0, 1))
		if i >= N0 - 3 and i < N0: shot.position = tip + (c0 - tip) * 0.30 * (i - N0 + 4) # it goes past the camera
		if only.size() and not str(i) in only: continue
		await get_tree().process_frame; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s/f%03d.png" % [out, i]); print("intro frame ", i)
	get_tree().quit()
