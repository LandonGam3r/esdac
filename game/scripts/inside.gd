class_name Inside extends Node3D
## The inside of your aircraft, moving with the simulation: engine, pipes, tanks, metal frame and rivets.
const OFF := 0
const SYSTEMS := 1
const STRESS := 2
const ENGINE := 3
const NAMES := ["", "Systems", "Stress", "Engine"]
const FIRE := [0, 240, 480, 120, 600, 360, 420, 660, 180, 540, 300, 60] ## crank angle at which each cylinder fires; 0-5 right bank, 6-11 left bank
const CIRCUITS := ["coolant hot", "coolant cooled", "aftercooler hot", "aftercooler cooled", "oil to engine", "oil from engine", "fuel", "hydraulic pressure", "hydraulic return", "oxygen"]
const TANKS := {"tankL": 0, "tankR": 1}
static var rig := {}
static var riv := PackedFloat32Array()
var view := OFF
var m := {} ## part name -> MeshInstance3D
var mat := {}
var pistons := []
var rods := []
var gas := []
var gas_mats := []
var valves := [] ## node, cylinder, exhaust, resting place, direction
var rivets: MultiMeshInstance3D
var data := ImageTexture.new()
var ang := 0.0 ## the crank angle that is shown, much slower than the real one
var run := PackedFloat32Array()
var slowed := 100.0
var truth := false ## in slow motion the crank is shown at its real angle
var levels := []
var dark: MeshInstance3D ## dims the landscape behind the picture

static func bank(c: int) -> float: return PI / 6 if c < 6 else -PI / 6
static func dir(b: float) -> Vector3: return Vector3(sin(b), cos(b), 0)

func setup() -> void:
	if rig.is_empty(): rig = JSON.parse_string(FileAccess.get_file_as_string("res://models/inside_rig.json")); riv = FileAccess.get_file_as_bytes("res://models/inside_rivets.bin").to_float32_array()
	run.resize(10); run.fill(0); _materials()
	for f in ResourceLoader.list_directory("res://models"):
		if not (f.begins_with("inside_") and f.ends_with(".res")): continue
		var n := f.trim_prefix("inside_").trim_suffix(".res"); if n in ["piston", "rod", "valveI", "valveE", "gas"]: continue
		var i := _mesh(n); add_child(i); m[n] = i
	m.crank.position.y = rig.cranky; m.pinion.position = Vector3(0, rig.cranky, rig.gearz); m.gear.position = Vector3(0, rig.propy, rig.gearz)
	for w in ["wheel1", "wheel2"]: var p: Array = rig[w]; m[w].position = Vector3(p[0], p[1], p[2])
	var cb := m.cam as MeshInstance3D; cb.position = Vector3(0, rig.cranky, 0) + dir(PI / 6) * (rig.deck + 0.118); var c2 := _mesh("cam"); add_child(c2); m["cam2"] = c2; c2.position = Vector3(0, rig.cranky, 0) + dir(-PI / 6) * (rig.deck + 0.118)
	for c in 12:
		var z: float = rig.cylz[c % 6]; var up := dir(bank(c)); var tilt := Basis(Vector3.BACK, -bank(c)); var sd := 1.0 if c < 6 else -1.0
		var p := _mesh("piston"); p.basis = tilt; p.position.z = z; add_child(p); pistons.append(p); var r := _mesh("rod"); add_child(r); rods.append(r)
		var g := _mesh("gas"); g.basis = tilt; add_child(g); gas.append(g); var gm := StandardMaterial3D.new(); gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; gm.cull_mode = BaseMaterial3D.CULL_DISABLED; g.material_override = gm; gas_mats.append(gm)
		for k in 4: var ex := k >= 2; var v := _mesh("valveE" if ex else "valveI"); v.basis = tilt; add_child(v); valves.append([v, c, ex, Vector3(0, rig.cranky, z) + up * rig.deck + tilt * Vector3(sd * (0.029 if ex else -0.030), 0, -0.030 if k % 2 else 0.030), up])
	var dome := SphereMesh.new(); dome.radius = 0.0034; dome.height = 0.0034; dome.is_hemisphere = true; dome.radial_segments = 6; dome.rings = 1; var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = dome; var n := riv.size() / 7; mm.instance_count = n; var buf := PackedFloat32Array(); buf.resize(n * 16)
	for i in n:
		var o := i * 7; var y := Vector3(riv[o + 3], riv[o + 4], riv[o + 5]); var x := y.cross(Vector3.BACK).normalized(); var zz := x.cross(y); var q := i * 16
		buf[q] = x.x; buf[q + 1] = y.x; buf[q + 2] = zz.x; buf[q + 3] = riv[o]; buf[q + 4] = x.y; buf[q + 5] = y.y; buf[q + 6] = zz.y; buf[q + 7] = riv[o + 1]; buf[q + 8] = x.z; buf[q + 9] = y.z; buf[q + 10] = zz.z; buf[q + 11] = riv[o + 2]; buf[q + 12] = riv[o + 6] + 0.5; buf[q + 13] = fposmod(sin(i * 12.9898) * 43758.5453, 1.0) * 0.98
	dark = MeshInstance3D.new(); var sp := SphereMesh.new(); sp.radius = 75; sp.height = 150; sp.radial_segments = 24; sp.rings = 12; dark.mesh = sp; var dk := ShaderMaterial.new(); dk.shader = Shader.new(); dk.render_priority = -100; dk.shader.code = "shader_type spatial; render_mode unshaded, cull_front, blend_mix, depth_draw_never, shadows_disabled, fog_disabled; void fragment(){ ALBEDO = vec3(0.012, 0.016, 0.022); ALPHA = 0.88; }"; dark.material_override = dk; dark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(dark)
	mm.buffer = buf; rivets = MultiMeshInstance3D.new(); rivets.multimesh = mm; rivets.material_override = mat.rivet; rivets.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(rivets); show_view(OFF)

func _mesh(n: String) -> MeshInstance3D:
	var i := MeshInstance3D.new(); i.mesh = load("res://models/inside_%s.res" % n); i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for s in i.mesh.get_surface_count():
		var k: String = i.mesh.surface_get_name(s); if TANKS.has(n): k = n
		elif n == "skinload": k = "skinload"
		i.set_surface_override_material(s, mat.get(k))
	return i

func _materials() -> void:
	var s := func(n: String, r: float, me: float) -> void: var q := StandardMaterial3D.new(); q.vertex_color_use_as_albedo = true; q.vertex_color_is_srgb = true; q.roughness = r; q.metallic = me; q.emission_enabled = true; q.emission = Color(0.035, 0.037, 0.04); mat[n] = q
	s.call("metal", 0.32, 0.85); s.call("metal2", 0.35, 0.8); mat.metal2.cull_mode = BaseMaterial3D.CULL_DISABLED; s.call("cast", 0.62, 0.35); s.call("cover", 0.35, 0.2); s.call("pipe", 0.5, 0.6); mat.pipe.cull_mode = BaseMaterial3D.CULL_DISABLED
	for n in ["stress", "skinload"]: var q := ShaderMaterial.new(); q.shader = load("res://shaders/stress.gdshader") if n == "stress" else _alpha(); q.set_shader_parameter("data", data); mat[n] = q
	mat.skinload.set_shader_parameter("skin", 1.0); var rv := ShaderMaterial.new(); rv.shader = load("res://shaders/rivet.gdshader"); rv.set_shader_parameter("data", data); mat["rivet"] = rv; var fl := ShaderMaterial.new(); fl.shader = load("res://shaders/flow.gdshader"); mat["flow"] = fl
	for n in ["liquid", "tankL", "tankR"]: var q := ShaderMaterial.new(); q.shader = load("res://shaders/liquid.gdshader"); q.render_priority = 2; mat[n] = q
	var gh := ShaderMaterial.new(); gh.shader = Shader.new(); gh.render_priority = 3; gh.shader.code = "shader_type spatial; render_mode cull_back, depth_draw_never, blend_mix, shadows_disabled; void fragment(){ float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2); ALBEDO = mix(vec3(0.55, 0.66, 0.78), COLOR.rgb, 0.3); EMISSION = vec3(0.10, 0.13, 0.17) * f; ALPHA = 0.035 + 0.34 * f; ROUGHNESS = 0.3; }"; mat["ghost"] = gh

## the stress shader draws opaque metal; the skin needs the same colours but see-through
static func _alpha() -> Shader: var s := Shader.new(); s.code = load("res://shaders/stress.gdshader").code.replace("render_mode cull_disabled,", "render_mode cull_disabled, blend_mix, depth_draw_never,"); return s

func show_view(v: int) -> void:
	view = v; visible = v != OFF; var eng := ["crank", "cam", "cam2", "pinion", "gear", "wheel1", "wheel2", "bankA", "bankB", "case", "blower", "intake"]
	for n in m: m[n].visible = v == ENGINE and n in eng or v == SYSTEMS and not n in ["frame", "skinload"] or v == STRESS and n in ["frame", "skinload"]
	if m.is_empty(): return
	for a in [pistons, rods]: for q in a: q.visible = v == ENGINE or v == SYSTEMS
	for q in gas: q.visible = v == ENGINE
	for q in valves: q[0].visible = v == ENGINE
	rivets.visible = v == STRESS
	for n in ["bankA", "bankB", "case", "blower", "intake"]: m[n].material_override = mat.ghost if v == ENGINE else null

static func heat(t: float, a: float, b: float) -> Color: var x := clampf((t - a) / (b - a), 0, 1); return Color(0.10, 0.42, 0.95).lerp(Color(0.20, 0.80, 0.50), x * 2) if x < 0.5 else Color(0.20, 0.80, 0.50).lerp(Color(1.0, 0.22, 0.06), x * 2 - 1)

func update(sim: FlightSim, id: int, r: Dictionary, dt: float, want := false, tempo := 1.0) -> void:
	if view == OFF and not want: return
	if view == STRESS or want: data_from(sim.stress(id))
	if view != SYSTEMS and view != ENGINE: return
	var s := sim.systems(id); var rpm: float = r.rpm; var turn := 0.0 if rpm < 30 else 30.0 * sqrt(rpm / 3000.0); slowed = rpm / maxf(turn, 0.01); truth = tempo <= 0.0334; ang = s.theta if truth else fposmod(ang + turn * 6.0 * minf(dt / maxf(tempo, 0.001), 0.1), 720.0 * 100); var th := deg_to_rad(ang)
	m.crank.rotation.z = th - PI / 6; m.pinion.rotation.z = th; m.gear.rotation.z = -th * 0.477; m.cam.rotation.z = th / 2 - PI; m.cam2.rotation.z = (th - deg_to_rad(420)) / 2 - PI; m.wheel1.rotation.z = th * 5.8; m.wheel2.rotation.z = th * 5.8
	var L: float = rig.rod; var R: float = rig.throw; var tr := sim.traces(id) if view == ENGINE else PackedFloat32Array(); var hp := sim.cylinders(id); var O := Vector3(0, rig.cranky, 0)
	for c in 12:
		var ph := th - deg_to_rad(FIRE[c]); var up := dir(bank(c)); var z := Vector3(0, 0, rig.cylz[c % 6]); var y := R * cos(ph) + sqrt(L * L - R * R * sin(ph) * sin(ph)); var pin := O + z + dir(bank(c) - ph) * R; var top := O + z + up * y; pistons[c].position = top; var ay := (top - pin).normalized(); rods[c].transform = Transform3D(Basis(ay.cross(Vector3.BACK), ay, Vector3.BACK), pin)
		if view == ENGINE:
			var a := fposmod(rad_to_deg(ph), 720.0); var k := (c * 180 + mini(179, int(a / 4))) * 2; var crown: float = y + rig.crown; var g: MeshInstance3D = gas[c]; g.position = O + z + up * crown; g.scale = Vector3(1, maxf(0.002, rig.deck - crown), 1)
			var p := tr[k]; var t := tr[k + 1]; var hot := clampf((t - 700.0) / 1900.0, 0, 1); var gm: StandardMaterial3D = gas_mats[c]; gm.albedo_color = Color(0.25, 0.5, 0.9).lerp(Color(1.0, 0.35, 0.05), smoothstep(0.0, 0.35, hot)).lerp(Color(1.0, 0.86, 0.5), smoothstep(0.35, 1.0, hot)) * (1.0 + hot * 1.6); gm.albedo_color.a = clampf(0.10 + 0.25 * pow(p / 300.0, 0.5) + 0.45 * hot, 0.05, 0.92) if rpm > 30 else 0.0
			if hp[c * 4] < 0.98: pistons[c].material_override = _hurt(hp[c * 4])
	for v in valves: var a := fposmod(rad_to_deg(th) - FIRE[v[1]], 720.0); v[0].position = v[3] - v[4] * 0.0149 * lift(a, 108.0, 372.0) if v[2] else v[3] - v[4] * 0.0149 * lift(a, 329.0, 592.0)
	if view == SYSTEMS:
		var f: ShaderMaterial = mat.flow; var sp := [s.cool_flow * 0.026, s.cool_flow * 0.026, s.after_flow * 0.085, s.after_flow * 0.085, s.oil_flow * 0.05, s.oil_flow * 0.05, s.fuel_flow / 60.0 * 0.12, s.hyd_flow * 0.5, s.hyd_flow * 0.5, 0.4 if r.alt > 3000 else 0.0]; for i in 10: run[i] = fposmod(run[i] + sp[i] * dt * 1.25, 1.0)
		var tint := PackedColorArray([heat(s.cool_c, 20, 125), heat(s.cool_in_c, 20, 125), heat(s.after_c + 18, 0, 90), heat(s.after_c, 0, 90), heat(s.oil_c, 10, 105), heat(s.oil_c + 28, 10, 125), Color(0.95, 0.66, 0.12), Color(0.95, 0.20, 0.42), Color(0.55, 0.25, 0.36), Color(0.88, 0.88, 0.30)])
		f.set_shader_parameter("tint", tint); f.set_shader_parameter("run", run); f.set_shader_parameter("full", PackedFloat32Array([s.cool_level, s.cool_level, s.after_level, s.after_level, minf(1, s.oil_psi / 60.0), s.oil_level, clampf(s.fuel_psi / 12.0, 0, 1), clampf(s.hyd_psi / 800.0, 0, 1), s.hyd_level, clampf(s.o2_psi / 100.0, 0, 1)]))
		for q in [["liquid", 0.0], ["tankL", r.fuel_l / 245.0], ["tankR", r.fuel_r / 245.0]]: mat[q[0]].set_shader_parameter("tints", tint); mat[q[0]].set_shader_parameter("levels", PackedFloat32Array([s.cool_level, s.cool_level, s.after_level, s.after_level, s.oil_level, s.oil_level, q[1], s.hyd_level, s.hyd_level, 1.0]))

static func lift(a: float, o: float, c: float) -> float:
	if a < o or a > c: return 0.0
	var s := sin(PI * (a - o) / (c - o)); return s * s * (1.6 - 0.6 * s * s)
static var _red := {}
static func _hurt(w: float) -> StandardMaterial3D:
	var k := int(w * 4); if not _red.has(k): var q := StandardMaterial3D.new(); q.albedo_color = Color(0.8, 0.06, 0.03).lerp(Color(0.8, 0.5, 0.4), w); q.emission_enabled = true; q.emission = Color(0.8, 0.05, 0.02) * (1.0 - w); q.roughness = 0.4; _red[k] = q
	return _red[k]

func data_from(st: PackedFloat32Array) -> void:
	var img := Image.create_from_data(st.size() / 2, 2, false, Image.FORMAT_RF, st.to_byte_array())
	if data.get_width() != img.get_width(): data.set_image(img)
	else: data.update(img)
