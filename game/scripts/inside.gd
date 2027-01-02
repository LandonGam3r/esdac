class_name Inside extends Node3D
## The inside of your aircraft, moving with the simulation: engine, pipes, tanks, metal frame and rivets.
const OFF := 0
const SYSTEMS := 1
const STRESS := 2
const ENGINE := 3
const NAMES := ["", "Systems", "Stress", "Engine", "Airflow", "Pilot"]
const FIRE := [0, 240, 480, 120, 600, 360, 420, 660, 180, 540, 300, 60] ## crank angle at which each cylinder fires; 0-5 right bank, 6-11 left bank
const CIRCUITS := ["coolant hot", "coolant cooled", "aftercooler hot", "aftercooler cooled", "oil to engine", "oil from engine", "fuel", "hydraulic pressure", "hydraulic return", "oxygen", "electricity", "carburettor air", "cooling air", "warm air"]
const GPM := 6.309e-5 ## US gallons a minute to cubic metres a second
const TANKS := {"tankL": 0, "tankR": 1}
static var rig := {}
var view := OFF
var all := false ## the hangar shows every layer at once and decides itself what is visible
var m := {} ## part name -> MeshInstance3D
var mat := {}
var pistons := []
var rods := []
var gas := []
var gas_mats := []
var valves := []
var rivets: MultiMeshInstance3D
var data := ImageTexture.new()
const SAMPLES := 12
var moving: Array[ShaderMaterial] = []
var ang := 0.0 ## the real crank angle at the end of this picture
var sweep := 0.0 ## how far the crank turned while the picture was taken, in degrees
var moment := 0.0
var run := PackedFloat32Array()
const TURNED := ["bankA", "bankB", "case", "blower", "intake"]
var levels := []
var dark: MeshInstance3D ## dims the landscape behind the picture

var kind := 0 ## 0 P-51D, 1 Bf 109 K-4: whose engine and frame
var rg := {} ## places and sizes of this engine
var eng: Node3D ## holds the engine. The DB 605 hangs upside down: the same cranktrain, turned half round about the crankshaft
static var _rigs := {}
func _path(n: String) -> String: return ("res://models/k4works_%s.res" if kind else "res://models/inside_%s.res") % n
static func bank(c: int) -> float: return PI / 6 if c < 6 else -PI / 6
static func dir(b: float) -> Vector3: return Vector3(sin(b), cos(b), 0)

func setup() -> void:
	if not _rigs.has(kind): _rigs[kind] = [JSON.parse_string(FileAccess.get_file_as_string("res://models/k4works_rig.json" if kind else "res://models/inside_rig.json")), FileAccess.get_file_as_bytes("res://models/k4works_rivets.bin" if kind else "res://models/inside_rivets.bin").to_float32_array()]
	rg = _rigs[kind][0]; var riv: PackedFloat32Array = _rigs[kind][1]; if kind == 0: rig = rg
	eng = Node3D.new(); add_child(eng); if rg.has("flip"): eng.transform = Transform3D(Basis(Vector3.BACK, PI), Vector3(0, 2.0 * rg.cranky, 0))
	run.resize(14); run.fill(0); _materials()
	for f in ResourceLoader.list_directory("res://models"):
		if not (f.begins_with("k4works_" if kind else "inside_") and f.ends_with(".res")): continue
		var n := f.trim_prefix("k4works_" if kind else "inside_").trim_suffix(".res"); if n in ["piston", "rod", "valveI", "valveE", "gas"]: continue
		var i := _mesh(n); (eng if n in TURNED else self).add_child(i); m[n] = i; if rg.get("cranks", {}).has(n): i.position = AircraftModel.v3(rg.cranks[n])
	var O := Vector3(0, rg.cranky, 0); for n in ["crank", "pinion", "gear", "hub", "wheel1", "wheel2", "cam"]: if m.has(n): m[n].queue_free(); m.erase(n)
	var gr: float = rg.get("gear", -0.477)
	m.crank = _moving("crank", 0, [Vector4.ZERO], O, 1.0, -PI / 6); m.pinion = _moving("pinion", 0, [Vector4.ZERO], Vector3(0, rg.cranky, rg.gearz), 1.0, 0.0); m.gear = _moving("gear", 0, [Vector4.ZERO], Vector3(0, rg.propy, rg.gearz), gr, 0.0)
	m.hub = _moving("hub", 0, [Vector4.ZERO], Vector3(0, rg.propy, 0), gr, 0.0); m.hub.multimesh.custom_aabb = AABB(Vector3(-0.4, -0.4, -4.5), Vector3(0.8, 0.8, 4.0))
	for w in ["wheel1", "wheel2"]:
		if not rg.has(w): continue
		var p: Array = rg[w]; m[w] = _moving(w, 0, [Vector4.ZERO], Vector3(p[0], p[1], p[2]), rg.get("spin", 5.8), 0.0); if kind: m[w].basis = Basis(Vector3.UP, PI / 2)
	m.cam = _moving("cam", 0, [Vector4.ZERO], O + dir(PI / 6) * (rg.deck + 0.118), 0.5, -PI); m.cam2 = _moving("cam", 0, [Vector4.ZERO], O + dir(-PI / 6) * (rg.deck + 0.118), 0.5, -deg_to_rad(210) - PI)
	for side in 6: # the parts of the cylinders, by place along the crankshaft
		var z := O + Vector3(0, 0, rg.cylz[side]); var two := [Vector4(0, deg_to_rad(FIRE[side]), bank(side), side), Vector4(0, deg_to_rad(FIRE[side + 6]), bank(side + 6), side + 6)]
		pistons.append(_moving("piston", 2, two, z)); rods.append(_moving("rod", 1, two, z))
		for c in 2:
			var k := side + c * 6; var tilt := Basis(Vector3.BACK, -bank(k)); var sd := 1.0 if c == 0 else -1.0; var me := [two[c]]
			for v in 4: var ex := v >= 2; valves.append(_moving("valveE" if ex else "valveI", 3, me, z + dir(bank(k)) * rg.deck + tilt * Vector3(sd * (0.029 if ex else -0.030), 0, -0.030 if v % 2 else 0.030), 1.0, 0.0, Vector2(108, 372) if ex else Vector2(329, 592)))
	for c in 12:
		var g := _mesh("gas"); g.basis = Basis(Vector3.BACK, -bank(c)); eng.add_child(g); gas.append(g); var gm := StandardMaterial3D.new(); gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; gm.cull_mode = BaseMaterial3D.CULL_DISABLED; g.material_override = gm; gas_mats.append(gm)
	var dome := SphereMesh.new(); dome.radius = 0.0034; dome.height = 0.0034; dome.is_hemisphere = true; dome.radial_segments = 6; dome.rings = 1; var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = dome; var n := riv.size() / 7; mm.instance_count = n; var buf := PackedFloat32Array(); buf.resize(n * 16)
	for i in n:
		var o := i * 7; var y := Vector3(riv[o + 3], riv[o + 4], riv[o + 5]); var x := y.cross(Vector3.BACK).normalized(); var zz := x.cross(y); var q := i * 16
		buf[q] = x.x; buf[q + 1] = y.x; buf[q + 2] = zz.x; buf[q + 3] = riv[o]; buf[q + 4] = x.y; buf[q + 5] = y.y; buf[q + 6] = zz.y; buf[q + 7] = riv[o + 1]; buf[q + 8] = x.z; buf[q + 9] = y.z; buf[q + 10] = zz.z; buf[q + 11] = riv[o + 2]; buf[q + 12] = riv[o + 6] + 0.5; buf[q + 13] = fposmod(sin(i * 12.9898) * 43758.5453, 1.0) * 0.98
	dark = MeshInstance3D.new(); var sp := SphereMesh.new(); sp.radius = 75; sp.height = 150; sp.radial_segments = 24; sp.rings = 12; dark.mesh = sp; var dk := ShaderMaterial.new(); dk.shader = Shader.new(); dk.render_priority = -100; dk.shader.code = "shader_type spatial; render_mode unshaded, cull_front, blend_mix, depth_draw_never, shadows_disabled, fog_disabled; void fragment(){ ALBEDO = vec3(0.012, 0.016, 0.022); ALPHA = 0.88; }"; dark.material_override = dk; dark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(dark)
	mm.buffer = buf; rivets = MultiMeshInstance3D.new(); rivets.multimesh = mm; rivets.material_override = mat.rivet; rivets.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(rivets); show_view(OFF)

## a part drawn at SAMPLES moments of each picture; the shader moves it
func _moving(n: String, kind: int, who: Array, at: Vector3, ratio := 1.0, phase := 0.0, opens := Vector2.ZERO) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = load(_path(n)); mm.instance_count = SAMPLES * who.size(); mm.custom_aabb = AABB(Vector3(-0.8, -0.8, -1.2), Vector3(1.6, 1.6, 2.4))
	for i in mm.instance_count: var w: Vector4 = who[i / SAMPLES]; mm.set_instance_transform(i, Transform3D()); mm.set_instance_custom_data(i, Color(i % SAMPLES, w.y, w.z, w.w))
	var q := ShaderMaterial.new(); q.shader = load("res://shaders/moving.gdshader"); for kv in [["kind", kind], ["ratio", ratio], ["phase", phase], ["arm", rg.throw], ["rod", rg.rod], ["opens", opens]]: q.set_shader_parameter(kv[0], kv[1])
	moving.append(q); var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.material_override = q; o.position = at; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; eng.add_child(o); return o

func _mesh(n: String) -> MeshInstance3D:
	var i := MeshInstance3D.new(); i.mesh = load(_path(n)); i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for s in i.mesh.get_surface_count():
		var k: String = i.mesh.surface_get_name(s); if TANKS.has(n): k = n
		elif n in ["skinload", "tailskin"]: k = "skinload"
		elif (n == "mount" or n.begins_with("ug_")) and k == "stress": k = "mount"
		i.set_surface_override_material(s, mat.get(k))
	return i

func _materials() -> void:
	var s := func(n: String, r: float, me: float) -> void: var q := StandardMaterial3D.new(); q.vertex_color_use_as_albedo = true; q.vertex_color_is_srgb = true; q.roughness = r; q.metallic = me; q.emission_enabled = true; q.emission = Color(0.035, 0.037, 0.04); mat[n] = q
	s.call("metal", 0.32, 0.85); s.call("metal2", 0.35, 0.8); mat.metal2.cull_mode = BaseMaterial3D.CULL_DISABLED; s.call("cast", 0.62, 0.35); s.call("cover", 0.35, 0.2); s.call("pipe", 0.5, 0.6); mat.pipe.cull_mode = BaseMaterial3D.CULL_DISABLED
	for n in ["stress", "skinload"]: var q := ShaderMaterial.new(); q.shader = load("res://shaders/stress.gdshader") if n == "stress" else _alpha(); q.set_shader_parameter("data", data); mat[n] = q
	mat.skinload.set_shader_parameter("skin", 1.0); var rv := ShaderMaterial.new(); rv.shader = load("res://shaders/rivet.gdshader"); rv.set_shader_parameter("data", data); mat["rivet"] = rv; var mo := ShaderMaterial.new(); mo.shader = mat.stress.shader; mo.set_shader_parameter("data", data); mat["mount"] = mo; var cb := ShaderMaterial.new(); cb.shader = load("res://shaders/cable.gdshader"); mat["cable"] = cb; var fl := ShaderMaterial.new(); fl.shader = load("res://shaders/flow.gdshader"); mat["flow"] = fl
	for n in ["liquid", "tankL", "tankR"]: var q := ShaderMaterial.new(); q.shader = load("res://shaders/liquid.gdshader"); q.render_priority = 2; mat[n] = q
	var gh := ShaderMaterial.new(); gh.shader = Shader.new(); gh.render_priority = 3; gh.shader.code = "shader_type spatial; render_mode cull_back, depth_draw_never, blend_mix, shadows_disabled; void fragment(){ float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2); ALBEDO = mix(vec3(0.55, 0.66, 0.78), COLOR.rgb, 0.3); EMISSION = vec3(0.10, 0.13, 0.17) * f; ALPHA = 0.035 + 0.34 * f; ROUGHNESS = 0.3; }"; mat["ghost"] = gh

## the stress shader draws opaque metal; the skin needs the same colours but see-through
static func _alpha() -> Shader: var s := Shader.new(); s.code = load("res://shaders/stress.gdshader").code.replace("render_mode cull_disabled,", "render_mode cull_disabled, blend_mix, depth_draw_never,"); return s

var torn := false ## the engine is gone, mount and all
func _no_engine() -> void:
	for n in ["crank", "cam", "cam2", "pinion", "gear", "hub", "wheel1", "wheel2", "bankA", "bankB", "case", "blower", "intake", "mount", "airduct"]: if m.has(n): m[n].visible = false
	for a in [pistons, rods, gas, valves]: for q in a: q.visible = false

func show_view(v: int) -> void:
	if v > ENGINE: v = OFF
	view = v; visible = v != OFF; var eng := ["crank", "cam", "cam2", "pinion", "gear", "hub", "wheel1", "wheel2", "bankA", "bankB", "case", "blower", "intake", "cannon", "bearer"]
	for n in m: m[n].visible = v == ENGINE and n in eng or v == SYSTEMS and not n in ["frame", "skinload", "tail", "tailskin"] or v == STRESS and n in ["frame", "skinload", "tail", "tailskin", "mount"] or v == STRESS and n.begins_with("ug_") or v == SYSTEMS and n.begins_with("ug_")
	if m.is_empty(): return
	for a in [pistons, rods]: for q in a: q.visible = v == ENGINE or v == SYSTEMS
	for q in gas: q.visible = v == ENGINE
	for q in valves: q.visible = v == ENGINE
	rivets.visible = v == STRESS; mat.mount.set_shader_parameter("show", 1.0 if v == STRESS else 0.0); torn = false
	for n in ["bankA", "bankB", "case", "blower", "intake"]: m[n].material_override = mat.ghost if v == ENGINE else null

static func heat(t: float, a: float, b: float) -> Color: var x := clampf((t - a) / (b - a), 0, 1); return Color(0.10, 0.42, 0.95).lerp(Color(0.20, 0.80, 0.50), x * 2) if x < 0.5 else Color(0.20, 0.80, 0.50).lerp(Color(1.0, 0.22, 0.06), x * 2 - 1)

func update(sim: FlightSim, id: int, r: Dictionary, dt: float, want := false, tempo := 1.0) -> void:
	if view != OFF or want: apply(take(sim, id, STRESS if want else view), r, dt, dt, want)

## everything a layer shows of one moment, so that a clip can show it again later
static func take(sim: FlightSim, id: int, v: int) -> Dictionary:
	var d := {"sys": sim.systems(id)}
	if v == STRESS or v == SYSTEMS: d["stress"] = sim.stress(id); d["ctl"] = sim.surfaces(id)
	if v == SYSTEMS: d["cables"] = sim.cables(id)
	if v == SYSTEMS or v == ENGINE: d["cyl"] = sim.cylinders(id)
	if v == ENGINE: d["tr"] = sim.traces(id)
	return d

## open: how long the picture is exposed, in seconds of the flight
func apply(d: Dictionary, r: Dictionary, dt: float, open: float, want := false) -> void:
	if d.has("stress"):
		data_from(d.stress); var c: PackedFloat32Array = d.ctl
		for q in [mat.stress, mat.skinload]: q.set_shader_parameter("turned", Vector2(-c[1] * (0.52 if c[1] > 0 else 0.35), c[2] * 0.5)); q.set_shader_parameter("elev_at", Vector2(rg.elev[1], rg.elev[2])); q.set_shader_parameter("rud_at", rg.rud[2]); q.set_shader_parameter("tail", 792)
	var skin: AircraftModel = get_parent().get_parent()
	if d.has("stress"): # the undercarriage, laid over the moving parts of the aircraft
		for n: String in m:
			if n.begins_with("ug_") and n != "ug_cast": var p: Node3D = skin.parts.get(n.substr(3)); m[n].visible = p != null and d.ctl[9 + (0 if n.ends_with("L") else 1 if n.ends_with("R") else 2)] < 1.5; m[n].transform = skin.frame.global_transform.affine_inverse() * (p.get_child(0) as Node3D).global_transform if p else Transform3D()
	if d.sys.torn != torn and not all: show_view(view); torn = d.sys.torn; if torn: _no_engine()
	if d.has("cables"):
		var cb: PackedFloat32Array = d.cables; mat.cable.set_shader_parameter("go", cb.slice(0, 11)); mat.cable.set_shader_parameter("cut", cb.slice(11, 22))
		if kind == 0: m.ecrank.rotation.x = -d.ctl[1] * 0.55; m.ehorn.rotation.x = -d.ctl[1] * (0.52 if d.ctl[1] > 0 else 0.35); m.rcrank.rotation.y = d.ctl[2] * 0.5; m.erod.position.z = d.ctl[1] * 0.045; m.rrod.position.z = -d.ctl[2] * 0.036
	if view != SYSTEMS and view != ENGINE: return
	var s: Dictionary = d.sys; var turned: float = r.rpm * 6.0 * open; if dt > 0.0: sweep = turned; moment = fposmod(moment + 0.754877, 1.0)
	ang = fposmod(s.theta, 720.0) if not want else ang; var th := deg_to_rad(ang); var n := 1 if sweep < 1.5 else clampi(int(sweep / 6.0) + 3, 3, SAMPLES); var hp: PackedFloat32Array = d.cyl; var well := PackedFloat32Array(); for c in 12: well.append(clampf(hp[c * 4], 0, 1))
	for q in moving: q.set_shader_parameter("crank", th); q.set_shader_parameter("sweep", deg_to_rad(sweep)); q.set_shader_parameter("samples", n); q.set_shader_parameter("moment", moment); q.set_shader_parameter("health", well)
	if view == ENGINE or all and d.has("tr"): # the gas in each cylinder, averaged over the same moment
		var L: float = rg.rod; var R: float = rg.throw; var tr: PackedFloat32Array = d.tr; var O := Vector3(0, rg.cranky, 0); var m0 := maxi(1, mini(8, n))
		for c in 12:
			var up := dir(bank(c)); var p := 0.0; var t := 0.0; var crown := 0.0
			for i in m0: var ph := th - deg_to_rad(FIRE[c]) - deg_to_rad(sweep) * (i + 0.5) / m0; var k := (c * 180 + mini(179, int(fposmod(rad_to_deg(ph), 720.0) / 4))) * 2; p += tr[k] / m0; t += tr[k + 1] / m0; crown += (R * cos(ph) + sqrt(L * L - R * R * sin(ph) * sin(ph)) + rg.crown) / m0
			var g: MeshInstance3D = gas[c]; g.position = O + Vector3(0, 0, rg.cylz[c % 6]) + up * crown; g.scale = Vector3(1, maxf(0.002, rg.deck - crown), 1)
			var hot := clampf((t - 700.0) / 1900.0, 0, 1); var gm: StandardMaterial3D = gas_mats[c]; gm.albedo_color = Color(0.25, 0.5, 0.9).lerp(Color(1.0, 0.35, 0.05), smoothstep(0.0, 0.35, hot)).lerp(Color(1.0, 0.86, 0.5), smoothstep(0.35, 1.0, hot)) * (1.0 + hot * 1.6); gm.albedo_color.a = clampf(0.10 + 0.25 * pow(maxf(p, 0.0) / 300.0, 0.5) + 0.45 * hot, 0.05, 0.92) if r.rpm > 30 else 0.0
	if view == SYSTEMS:
		var f: ShaderMaterial = mat.flow; var v := [s.cool_flow * GPM / 0.00245, s.cool_flow * GPM / 0.00245, s.after_flow * GPM / 0.00073, s.after_flow * GPM / 0.00073, s.oil_flow * GPM / 0.00095, s.oil_flow * GPM / 0.00095, s.fuel_flow / 60.0 * GPM / 0.00051, s.hyd_flow * GPM / 0.00015, s.hyd_flow * GPM / 0.00015, 0.4 if r.alt > 3000 else 0.0, clampf(sqrt(absf(s.batt_amps) + s.amps) * 0.09, 0.0, 1.6) if s.volts > 1 else 0.0, s.air_flow / 0.030, r.tas * 0.10 * s.flap + 0.02, r.tas * 0.16 * s.flap + 0.02]; var sm := PackedFloat32Array() # metres a second: flow divided by the size of the pipe
		for i in 14: var go: float = v[i] * dt * 5.0; run[i] = fposmod(run[i] + go, 1.0); sm.append(clampf(go, 0.0, 1.0))
		if dt > 0.0: f.set_shader_parameter("smear", sm)
		var tint := PackedColorArray([heat(s.cool_c, 20, 125), heat(s.cool_in_c, 20, 125), heat(s.after_c + 18, 0, 90), heat(s.after_c, 0, 90), heat(s.oil_c, 10, 105), heat(s.oil_c + 28, 10, 125), Color(0.95, 0.66, 0.12), Color(0.95, 0.20, 0.42), Color(0.55, 0.25, 0.36), Color(0.88, 0.88, 0.30), Color(0.45, 0.88, 1.0), heat(s.air_c[0], -50, 60).lerp(Color(0.8, 0.9, 1.0), 0.5), Color(0.50, 0.75, 1.0), heat(s.cool_c, 20, 125)])
		f.set_shader_parameter("tint", tint); f.set_shader_parameter("run", run); f.set_shader_parameter("full", PackedFloat32Array([s.cool_level, s.cool_level, s.after_level, s.after_level, minf(1, s.oil_psi / 60.0), s.oil_level, clampf(s.fuel_psi / 12.0, 0, 1), clampf(s.hyd_psi / 800.0, 0, 1), s.hyd_level, clampf(s.o2_psi / 100.0, 0, 1), clampf(s.volts / 24.0, 0, 1), clampf(s.air_flow / 0.3, 0, 1), 0.8, 0.8]))
		for q in [["liquid", 0.0], ["tankL", r.fuel_l / 245.0], ["tankR", r.fuel_r / 245.0]]: mat[q[0]].set_shader_parameter("tints", tint); mat[q[0]].set_shader_parameter("levels", PackedFloat32Array([s.cool_level, s.cool_level, s.after_level, s.after_level, s.oil_level, s.oil_level, q[1], s.hyd_level, s.hyd_level, 1.0]))

func data_from(st: PackedFloat32Array) -> void:
	var img := Image.create_from_data(st.size() / 2, 2, false, Image.FORMAT_RF, st.to_byte_array())
	if data.get_width() != img.get_width(): data.set_image(img)
	else: data.update(img)
