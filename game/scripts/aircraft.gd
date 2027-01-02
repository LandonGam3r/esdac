class_name AircraftModel extends Node3D
## The visible aircraft: assembles the parts, moves them, tears them off and drives the cockpit. kind 0: P-51D, 1: Bf 109 K-4.
const NAMES := ["P-51D", "Bf 109 K-4"]
const HALF := [5.517, 4.962] ## half the span
var kind := 0
const LEG_IN := 0.117 ## how far the shock struts are in where the model is drawn: tools/models/p51_shape.py
const TAIL_IN := 0.060
const CG := Vector3(0, 0.356, 0) ## the reference line runs this far above the centre of gravity (cgBelow in data/p51d.js)
const COCKPIT := Vector3(0, -0.21, 0.19) ## same as CKP in tools/models/p51_shape.py
static var _mats := {}
static var _rig := {}
static var _rig4 := {}
const SEAT4 := Vector3(0, -0.122, 0.28) ## how far the pilot of the K-4 sits from where he sits in the P-51
static var _ck := {}
var parts := {}
var frame := Node3D.new() ## everything that is drawn, moved so that the centre of gravity is at the origin
var inner: Node3D ## the internal parts, built when first looked at
var inner_mats: Array[StandardMaterial3D] = []
var panel_dead := false
var cockpit: Node3D
var inside := false
var spin := 0.0
var broken := {}
var gyro_mats: Array[ShaderMaterial] = []
var disc_mat: ShaderMaterial
var glass_mat: ShaderMaterial
var needles := {}
var sight: MeshInstance3D
const HIDE_INSIDE := ["head", "pilot"]
const SHOW_LOD := ["gearLdummy"]

static func mats() -> Dictionary:
	if not _mats.is_empty(): return _mats
	var sk: Shader = load("res://shaders/skin.gdshader")
	for k in [["wing", 356.0, Vector2(4096, 4096)], ["fus", 413.0, Vector2(4096, 3072)]]:
		var m := ShaderMaterial.new(); m.shader = sk; m.set_shader_parameter("alb", load("res://textures/p51_%s_a.png" % k[0])); m.set_shader_parameter("nrm", load("res://textures/p51_%s_n.png" % k[0])); m.set_shader_parameter("orm", load("res://textures/p51_%s_o.png" % k[0])); m.set_shader_parameter("px_per_m", k[1]); m.set_shader_parameter("sheet", k[2]); _mats[k[0]] = m
	var s := func(n: String, c: Color, r: float, me: float, two := false) -> void: var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = r; m.metallic = me; m.cull_mode = BaseMaterial3D.CULL_DISABLED if two else BaseMaterial3D.CULL_BACK; _mats[n] = m
	s.call("spinner", Color(0.80, 0.58, 0.07), 0.34, 0.0); s.call("dark", Color(0.03, 0.03, 0.032), 0.8, 0.0, true); s.call("mesh", Color(0.09, 0.085, 0.08), 0.6, 0.7, true); s.call("rib", Color(0.30, 0.33, 0.16), 0.7, 0.2, true); s.call("exhaust", Color(0.33, 0.25, 0.20), 0.55, 0.85, true); s.call("gun", Color(0.16, 0.16, 0.17), 0.35, 0.9); s.call("steel", Color(0.72, 0.72, 0.74), 0.22, 1.0); s.call("frame", Color(0.62, 0.62, 0.62), 0.42, 0.9); s.call("gearpaint", Color(0.55, 0.56, 0.55), 0.45, 0.6, true); var ty := ShaderMaterial.new(); ty.shader = load("res://shaders/tyre.gdshader"); _mats["tyre"] = ty; s.call("hub", Color(0.60, 0.60, 0.58), 0.45, 0.8, true); s.call("bay", Color(0.22, 0.25, 0.12), 0.75, 0.1, true); s.call("leather", Color(0.20, 0.115, 0.06), 0.65, 0.0); s.call("skin", Color(0.70, 0.48, 0.38), 0.6, 0.0); s.call("mask", Color(0.10, 0.11, 0.09), 0.6, 0.0); s.call("jacket", Color(0.24, 0.17, 0.10), 0.7, 0.0); s.call("cloth", Color(0.20, 0.19, 0.11), 0.9, 0.0); s.call("vest", Color(0.72, 0.46, 0.04), 0.75, 0.0); s.call("scarf", Color(0.72, 0.69, 0.60), 0.8, 0.0); s.call("web", Color(0.50, 0.47, 0.34), 0.85, 0.0, true); s.call("lens", Color(0.03, 0.05, 0.04), 0.06, 0.0); s.call("blade", Color(0.05, 0.05, 0.052), 0.38, 0.1, true)
	var bl := ShaderMaterial.new(); bl.shader = Shader.new(); bl.shader.code = "shader_type spatial; render_mode cull_disabled; void fragment() { ALBEDO = UV.y > 0.925 ? vec3(0.55, 0.33, 0.02) : vec3(0.014); ROUGHNESS = 0.42; }"; _mats["blade"] = bl
	for q in [["ck", "cockpit_a", "cockpit_n", 0.62], ["plac", "cockpit_p", "", 0.55]]:
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/cabin.gdshader"); for z in [["paint", Color.WHITE], ["sheet", load("res://textures/%s.png" % q[1])], ["rough", q[3]], ["fill", 1.6], ["low", -0.28], ["top", 0.50]]: m.set_shader_parameter(z[0], z[1])
		if q[2]: m.set_shader_parameter("bump", load("res://textures/%s.png" % q[2])); m.set_shader_parameter("bumps", 0.8)
		_mats[q[0]] = m
	var pn: ShaderMaterial = _mats["ck"].duplicate(); pn.set_shader_parameter("rough", 0.55); pn.set_shader_parameter("fill", 2.1); _mats["panel"] = pn; var gl: ShaderMaterial = pn.duplicate(); gl.set_shader_parameter("fill", 2.9); _mats["glow"] = gl # needles and figures were painted to shine a little
	var dg := StandardMaterial3D.new(); dg.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; dg.albedo_color = Color(0.02, 0.02, 0.02, 0.07); dg.roughness = 0.08; dg.metallic_specular = 0.5; _mats["dialglass"] = dg
	var sg := StandardMaterial3D.new(); sg.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; sg.albedo_color = Color(0.6, 0.75, 0.68, 0.055); sg.roughness = 0.05; sg.cull_mode = BaseMaterial3D.CULL_DISABLED; _mats["sightglass"] = sg
	_rig = JSON.parse_string(FileAccess.get_file_as_string("res://models/p51_rig.json")); _ck = JSON.parse_string(FileAccess.get_file_as_string("res://models/cockpit_rig.json"))
	_mats4(); return _mats

static func _mats4() -> void:
	_rig4 = JSON.parse_string(FileAccess.get_file_as_string("res://models/k4_rig.json")); var sh: Shader = load("res://shaders/k4skin.gdshader")
	for q in [["paint109", -1], ["fillet109", 4], ["spin109", 5], ["frame109", 6], ["blade109", 7]]: var m := ShaderMaterial.new(); m.shader = sh; m.set_shader_parameter("zone_of", q[1]); _mats[q[0]] = m
	for q in [["rlm66", Color(0.215, 0.222, 0.235), 0.7, 0.0], ["rlm66b", Color(0.27, 0.278, 0.292), 0.6, 0.05], ["rlm02", Color(0.42, 0.44, 0.38), 0.65, 0.05], ["red109", Color(0.62, 0.10, 0.07), 0.5, 0.0], ["yellow109", Color(0.80, 0.62, 0.10), 0.55, 0.0], ["green109", Color(0.15, 0.42, 0.20), 0.5, 0.0], ["blue109", Color(0.14, 0.27, 0.50), 0.5, 0.0], ["brass109", Color(0.62, 0.50, 0.26), 0.35, 0.8], ["white109", Color(0.78, 0.77, 0.70), 0.7, 0.0], ["glass109", Color(0.30, 0.34, 0.42), 0.15, 0.0]]: var m := StandardMaterial3D.new(); m.albedo_color = q[1]; m.roughness = q[2]; m.metallic = q[3]; m.cull_mode = BaseMaterial3D.CULL_DISABLED; _mats[q[0]] = m
	for n in ["rlm66", "rlm66b", "rlm02", "red109", "yellow109", "green109", "blue109", "brass109", "white109"]: var o: StandardMaterial3D = _mats[n]; var m := ShaderMaterial.new(); m.shader = load("res://shaders/cabin.gdshader"); m.set_shader_parameter("paint", o.albedo_color); m.set_shader_parameter("rough", o.roughness); m.set_shader_parameter("metal", o.metallic); _mats[n] = m
	for q in [["seat109", Color(0.30, 0.245, 0.20), 0.7, 0.0], ["black109", Color(0.11, 0.11, 0.115), 0.6, 0.0], ["bare109", Color(0.55, 0.56, 0.57), 0.35, 0.35], ["hose109", Color(0.20, 0.215, 0.19), 0.8, 0.0]]:
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/cabin.gdshader")
		for z in [["paint", q[1]], ["rough", q[2]], ["metal", q[3]]]: m.set_shader_parameter(z[0], z[1])
		_mats[q[0]] = m
	var d := StandardMaterial3D.new(); d.albedo_texture = load("res://textures/k4_dials.png"); d.roughness = 0.35; d.emission_enabled = true; d.emission_texture = d.albedo_texture; d.emission_energy_multiplier = 0.10; d.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC; _mats["dials109"] = d
	var n := StandardMaterial3D.new(); n.albedo_color = Color(0.86, 0.84, 0.74); n.emission_enabled = true; n.emission = Color(0.10, 0.10, 0.08); n.cull_mode = BaseMaterial3D.CULL_DISABLED; _mats["needle109"] = n

static func v3(a: Array) -> Vector3: return Vector3(a[0], a[1], a[2])

func _add(parent: Node3D, file: String, part: String, rig: Dictionary) -> MeshInstance3D:
	var mesh: Mesh = load("res://models/%s_%s.res" % [file, part]); var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.name = part; var M := mats()
	for i in mesh.get_surface_count():
		var n: String = mesh.surface_get_name(i); var mt: Material = glass_mat if n == "glass" else disc_mat if n == "disc" else M.get(n)
		if mt: mi.set_surface_override_material(i, mt)
	if rig.has(part) and rig[part].has("p"): var piv := Node3D.new(); piv.position = v3(rig[part].p); piv.set_meta("rest", piv.position); piv.set_meta("axis", v3(rig[part].a).normalized()); mi.position = -piv.position; piv.add_child(mi); parent.add_child(piv); parts[part] = piv
	else: parent.add_child(mi); parts[part] = mi
	mi.set_meta("mi", true); return mi

func setup(player: bool, nose := Color(1, 1, 1), type := 0) -> void:
	kind = type; if kind == 1: _setup4(player, nose); return
	mats(); frame.position = CG; add_child(frame); glass_mat = ShaderMaterial.new(); glass_mat.shader = load("res://shaders/glass.gdshader"); glass_mat.render_priority = 20; disc_mat = ShaderMaterial.new(); disc_mat.shader = load("res://shaders/disc.gdshader"); disc_mat.render_priority = 10
	for f in ResourceLoader.list_directory("res://models"):
		if f.begins_with("p51_") and f.ends_with(".res"):
			var p := f.trim_prefix("p51_").trim_suffix(".res"); var m := _add(frame, "p51", p, _rig); if nose != Color(1, 1, 1): m.set_instance_shader_parameter("nose", nose)
	if nose != Color(1, 1, 1): var sp: StandardMaterial3D = mats()["spinner"].duplicate(); sp.albedo_color = nose; var smi: MeshInstance3D = parts["spin"].get_child(0); smi.set_surface_override_material(0, sp)
	for q in [["legL", "gearL"], ["legR", "gearR"], ["legT", "gearT"], ["lkUL", "gearL"], ["lkUR", "gearR"], ["lkDL", "legL"], ["lkDR", "legR"], ["wheelL", "legL"], ["wheelR", "legR"]]: # each hangs on the one before it
		var c: Node3D = parts[q[0]]; c.get_parent().remove_child(c); c.position = c.get_meta("rest") - parts[q[1]].get_meta("rest"); c.set_meta("home", c.position); parts[q[1]].add_child(c)
	parts["disc"].get_child(0).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var st := _add(frame, "cockpit", "seat", {}); st.position = COCKPIT; st.visibility_range_end = 150.0 # seen from outside and from inside
	for i in st.mesh.get_surface_count(): st.set_surface_override_material(i, mats()["ck"])
	if player: _cockpit()

const IN4 := ["dials", "horizon", "lever", "pedalL", "pedalR", "reviglass"] ## only drawn for the one who looks from inside
func _setup4(player: bool, nose: Color) -> void:
	mats(); frame.position = Vector3.ZERO; add_child(frame); glass_mat = ShaderMaterial.new(); glass_mat.shader = load("res://shaders/glass.gdshader"); glass_mat.render_priority = 20; disc_mat = ShaderMaterial.new(); disc_mat.shader = load("res://shaders/disc.gdshader"); disc_mat.render_priority = 10; disc_mat.set_shader_parameter("blades", 3.0); disc_mat.set_shader_parameter("band", 0.0)
	for f in ResourceLoader.list_directory("res://models"):
		if not (f.begins_with("k4_") and f.ends_with(".res")): continue
		var p := f.trim_prefix("k4_").trim_suffix(".res"); if p in IN4 or p.begins_with("n_"): continue
		var m := _add(frame, "k4", p, _rig4); m.set_instance_shader_parameter("zone", 1 if p.begins_with("wing") or p.begins_with("ail") or p.begins_with("flap") or p.begins_with("slat") or p.begins_with("rad") else 2 if p.begins_with("tail") or p.begins_with("elev") else 3 if p.begins_with("fin") or p == "rudder" else 0); m.set_instance_shader_parameter("nose", nose)
	for n in ["L", "R"]: var c: Node3D = parts["wheel" + n]; var g: Node3D = parts["gear" + n]; c.get_parent().remove_child(c); c.position = c.get_meta("rest") - g.get_meta("rest"); g.add_child(c)
	parts["disc"].get_child(0).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for p in ["pilot", "head"]: _add(frame, "p51", p, _rig); parts[p].position += SEAT4
	var body_: MeshInstance3D = parts["pilot"]; var whole: Mesh = body_.mesh; var alone := ArrayMesh.new() # the figure comes from the P-51; the tub round his seat stays there
	for i in whole.get_surface_count(): if not whole.surface_get_name(i) in ["bay", "dark"]: alone.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, whole.surface_get_arrays(i)); alone.surface_set_name(alone.get_surface_count() - 1, whole.surface_get_name(i)); alone.surface_set_material(alone.get_surface_count() - 1, mats().get(whole.surface_get_name(i)))
	body_.mesh = alone; for i in alone.get_surface_count(): body_.set_surface_override_material(i, mats().get(alone.surface_get_name(i))) # by name: two surfaces fewer, so the old numbers no longer fit
	for p in ["slatL", "slatR"]: parts[p].set_meta("rest", parts[p].position)
	if parts.has("frames"): parts.frames.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF # bars of 2 cm are thinner than the shadow map can hold: they only speckle themselves
	if player: _cockpit()

func _cockpit4() -> void:
	cockpit = Node3D.new(); frame.add_child(cockpit)
	for f in ResourceLoader.list_directory("res://models"):
		var p := f.trim_prefix("k4_").trim_suffix(".res"); if f.begins_with("k4_") and f.ends_with(".res") and (p in IN4 or p.begins_with("n_")):
			var m := _add(cockpit, "k4", p, _rig4); if p == "horizon": var g := ShaderMaterial.new(); g.shader = load("res://shaders/horizon.gdshader"); m.set_surface_override_material(0, g); gyro_mats.append(g)
			if p == "reviglass": m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sight = MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(0.086, 0.132); sight.mesh = q; var sm := ShaderMaterial.new(); sm.render_priority = 30; sm.shader = load("res://shaders/gunsight.gdshader"); sm.set_shader_parameter("fixed_ring", 0.05); sm.set_shader_parameter("mode", 0)
	sight.material_override = sm; sight.position = v3(_rig4.revi); sight.rotation.x = deg_to_rad(31.0); cockpit.add_child(sight); cockpit.visible = false
	for k in _rig4: if k.begins_with("n_"): needles[k.trim_prefix("n_")] = _rig4[k]

## where the pilot's eye is, in the axes of the aircraft
func eye() -> Vector3: return v3(_rig4.eye) if kind == 1 else CG + COCKPIT + Vector3(0, 0.888, 0.56)
func centre() -> Vector3: return Vector3(0, 0.05, 0) if kind == 1 else CG ## the middle of the aircraft
func engine_at() -> Vector3: return Vector3(0, -0.05, -1.25) if kind == 1 else CG + Vector3(0, 0.10, -1.95)
func name_of(i: int) -> String: var L: Array = inner_data(kind).parts; return L[i].name if i >= 0 and i < L.size() else ""
func index_of(id: String) -> int:
	var L: Array = inner_data(kind).parts
	for i in L.size(): if L[i].id == id: return i
	return -1

func _cockpit() -> void:
	if kind == 1: _cockpit4(); return
	cockpit = Node3D.new(); cockpit.position = COCKPIT; frame.add_child(cockpit)
	for f in ResourceLoader.list_directory("res://models"):
		if f.begins_with("cockpit_") and f.ends_with(".res") and f != "cockpit_seat.res":
			var p := f.trim_prefix("cockpit_").trim_suffix(".res"); var m := _add(cockpit, "cockpit", p, _ck)
			if p == "dials":
				for i in m.mesh.get_surface_count(): var g := ShaderMaterial.new(); g.shader = load("res://shaders/gyro.gdshader"); g.set_shader_parameter("mode", 0 if m.mesh.surface_get_name(i) == "gyro_h" else 1); m.set_surface_override_material(i, g); gyro_mats.append(g)
			if p in ["dialglass", "sightglass"]: m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# the sight picture floats far ahead, seen only through the glass
	sight = MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(0.128, 0.104); sight.mesh = q; var sm := ShaderMaterial.new(); sm.render_priority = 30
	sm.shader = load("res://shaders/gunsight.gdshader")
	sight.material_override = sm; sight.position = Vector3(0, 0.884, -0.0935); sight.rotation.x = deg_to_rad(31.0); cockpit.add_child(sight); cockpit.visible = false
	for k in _ck: if k.begins_with("n_"): needles[k.trim_prefix("n_")] = _ck[k]

## the dot of the gyro sight (radians), the ring of diamonds (radians from the dot to their points), 0 fixed, 1 both, 2 gyro alone
func aim(lead: Vector2, ring: float, mode: int) -> void:
	if kind == 1: return # the Revi 16B is a fixed ring and cross
	var m: ShaderMaterial = sight.material_override; m.set_shader_parameter("lead", lead); m.set_shader_parameter("ring", ring); m.set_shader_parameter("mode", mode)

func set_inside(on: bool) -> void:
	inside = on; if cockpit: cockpit.visible = on
	for p in HIDE_INSIDE: if parts.has(p): parts[p].visible = not on
	glass_mat.set_shader_parameter("inside", 1.0 if on else 0.0); disc_mat.set_shader_parameter("alpha", 0.62 if on else 1.0)

func turn(p: String, a: float) -> void:
	var n: Node3D = parts.get(p); if n and n.has_meta("axis"): n.basis = Basis(n.get_meta("axis"), a)

var last_sweep := 0.0
var roll := 0.0
## the pilot looks at something (in the axes of the aircraft; zero: straight ahead), or his head falls forward when he is out
var gaze := Vector2.ZERO
func watch(at: Vector3, awake: bool, dt: float) -> void:
	var w := Vector2.ZERO; if at.length() > 0.1: var d := at.normalized(); w = Vector2(clampf(atan2(-d.x, -d.z), -1.35, 1.35), clampf(asin(clampf(d.y, -1, 1)), -0.45, 0.95))
	if not awake: w = Vector2(0.25, -0.85)
	gaze = gaze.lerp(w, 1.0 - exp(-dt * (5.0 if awake else 2.5))); parts.head.basis = Basis(Vector3.UP, gaze.x) * Basis(Vector3.RIGHT, gaze.y) * Basis(Vector3.BACK, 0.0 if awake else 0.25 * absf(gaze.y))

func pose(sf: PackedFloat32Array, dt: float, speed := 0.0, tempo := 1.0) -> void: ## aileron, elevator, rudder, flap, gear, rpm
	if kind == 1: _pose4(sf, dt, speed); return
	turn("ailL", sf[0] * 0.2618); turn("ailR", -sf[0] * 0.2618); for f in ["flapL", "flapR"]: turn(f, sf[3] * 0.82)
	var e := -sf[1] * (0.5236 if sf[1] > 0 else 0.3491); turn("elevL", e); turn("elevR", e); turn("rudder", sf[2] * 0.5236)
	turn("gearL", (1.0 - sf[4]) * _rig.gearL.up); turn("gearR", (1.0 - sf[4]) * _rig.gearR.up); turn("gearT", (1.0 - sf[4]) * 1.5); for p in ["gearL", "gearR", "gearT"]: parts[p].visible = sf[4] > 0.02 and not broken.has(p)
	for p in ["bays", "baydoorL", "baydoorR", "gearTdoors"]: if parts.has(p): parts[p].visible = sf[4] > 0.02
	var ajar := smoothstep(0.0, 0.14, sf[4]) * (1.0 - smoothstep(0.86, 1.0, sf[4])) * 1.45; turn("baydoorL", ajar); turn("baydoorR", ajar) # open only while the wheels pass (manual p.139)
	var three := sf.size() > 11; for i in 3: # shock struts, torque links and what is broken
		var n: String = ["L", "R", "T"][i]; var push_ := (sf[6 + i] if three else LEG_IN if i < 2 else TAIL_IN) - (LEG_IN if i < 2 else TAIL_IN); var leg: Node3D = parts["leg" + n]
		if i < 2: leg.position = leg.get_meta("home") + leg.get_meta("axis") * push_ * 1.034; var fold := asin(clampf((0.220 - push_) / 0.356, -1, 1)); turn("lkU" + n, fold); turn("lkD" + n, -fold)
		else: var ax: Vector3 = leg.get_meta("axis"); leg.position = leg.get_meta("home") - ax * push_; leg.basis = Basis(ax, sf[2] * 0.105)
		if three and sf[9 + i] > 1.5: parts["gear" + n].visible = false
		if sf.size() > 15 and is_inside_tree(): # the tyre flattens where it meets the ground
			var wheel: Node3D = parts["wheel" + n if i < 2 else "legT"]; var hub := wheel.global_position if i < 2 else (parts["legT"] as Node3D).to_global(v3(_rig.tail_hub) - v3(_rig.legT.p)); var low := hub.y - (0.349 if i < 2 else 0.159) + sf[12 + i] if sf[12 + i] > 0.001 else -1e6
			for mi in ([wheel] if wheel is MeshInstance3D else wheel.find_children("*", "MeshInstance3D", false, false)): (mi as MeshInstance3D).set_instance_shader_parameter("ground", low)
	if sf.size() > 15: turn("radflap", (sf[15] - 0.1) * 0.30)
	spin = fposmod(spin + sf[5] * 0.479 / 60.0 * TAU * dt, TAU * 100.0); var sweep := sf[5] * 0.479 / 60.0 * TAU * dt; if dt <= 0.0: sweep = last_sweep
	last_sweep = sweep; var blur := sweep > 0.03; turn("spin", -spin); parts["blades"].visible = not blur and not broken.has("nose"); parts["disc"].visible = blur and not broken.has("nose") and layer_ != Inside.ENGINE; if not blur: turn("blades", -spin)
	disc_mat.set_shader_parameter("spin", -spin); disc_mat.set_shader_parameter("sweep", sweep); if speed > 0.0: for w in ["wheelL", "wheelR"]: roll = fposmod(roll + speed / 0.343 * dt * 0.5, TAU); parts[w].basis = Basis(Vector3.RIGHT, -roll)

func _pose4(sf: PackedFloat32Array, dt: float, speed: float) -> void: # travels: handbook part 4, figure 26
	var a: float = sf[0]; turn("ailL", a * (0.1978 if a > 0 else 0.3956)); turn("ailR", -a * (0.3956 if a > 0 else 0.1978)); for f in ["flapL", "flapR"]: turn(f, sf[3] * 0.698)
	var e := -sf[1] * (0.4712 if sf[1] > 0 else 0.4189); turn("elevL", e); turn("elevR", e); turn("rudder", sf[2] * 0.5585); var three := sf.size() > 11
	for i in 3: # the legs fold outwards, the tail wheel backwards
		var n: String = "gear" + ["L", "R", "T"][i]; var g: Node3D = parts[n]; turn(n, (1.0 - sf[4]) * (_rig4[n].up if i < 2 else -1.25)); g.visible = sf[4] > 0.02 and not broken.has(n) and not (three and sf[9 + i] > 1.5) or i < 2 and not broken.has(n) and not (three and sf[9 + i] > 1.5)
		var push_: float = (sf[6 + i] if three else 0.05) - 0.05; g.position = g.get_meta("rest") - (v3(_rig4[n].leg) if i < 2 else Vector3.DOWN) * push_ * smoothstep(0.9, 1.0, sf[4])
		if sf.size() > 15 and is_inside_tree():
			var w: Node3D = parts["wheel" + ["L", "R"][i]] if i < 2 else g; var hub := w.global_position if i < 2 else g.to_global(Vector3(0, -0.157, 0.15)); var low := hub.y - (0.329 if i < 2 else 0.172) + sf[12 + i] if sf[12 + i] > 0.001 else -1e6
			for mi in w.find_children("*", "MeshInstance3D", false, false): (mi as MeshInstance3D).set_instance_shader_parameter("ground", low)
	if sf.size() > 15: turn("radL", sf[15] * 0.42); turn("radR", sf[15] * 0.42)
	if sf.size() > 17: for i in 2: var n: String = ["slatL", "slatR"][i]; parts[n].position = parts[n].get_meta("rest") + Vector3(0, -0.045, -0.075) * sf[16 + i]
	var sweep: float = sf[5] * 0.5935 / 60.0 * TAU * dt; spin = fposmod(spin + sweep, TAU * 100.0); if dt <= 0.0: sweep = last_sweep
	last_sweep = sweep; var blur := sweep > 0.03; turn("spin", -spin); parts["blades"].visible = not blur and not broken.has("nose"); parts["disc"].visible = blur and not broken.has("nose") and layer_ != Inside.ENGINE; if not blur: turn("blades", -spin)
	disc_mat.set_shader_parameter("spin", -spin); disc_mat.set_shader_parameter("sweep", sweep); if speed > 0.0: for w in ["wheelL", "wheelR"]: roll = fposmod(roll + speed / 0.325 * dt * 0.5, TAU); turn(w, -roll)

## skin state from the simulation: 14 wing, 4 tailplane, 2 fin sections; -1 means torn off
func damage(sc: PackedFloat32Array, soot: float) -> void:
	for i in 20:
		var p := ("wingL%d" % i) if i < 7 else ("wingR%d" % (i - 7)) if i < 14 else ("tail%s%d" % ["L" if i < 16 else "R", i % 2]) if i < 18 else "fin%d" % (i - 18); var n: Node3D = parts.get(p); if n == null: continue
		if sc[i] < 0: if n.visible: n.visible = false; broken[p] = true
		else: n.visible = true; (n as MeshInstance3D).set_instance_shader_parameter("hurt", 1.0 - sc[i]); (n as MeshInstance3D).set_instance_shader_parameter("soot", soot if i % 7 < 3 and i < 14 else 0.0)
	for s in ["L", "R"]: parts["ail" + s].visible = not broken.has("wing%s5" % s); parts["flap" + s].visible = not broken.has("wing%s2" % s); parts["elev" + s].visible = not broken.has("tail%s0" % s); if broken.has("wing%s2" % s): broken["gear" + s] = true
	if kind == 1: for s in ["L", "R"]: parts["slat" + s].visible = not broken.has("wing%s5" % s); parts["rad" + s].visible = not broken.has("wing%s1" % s)
	parts["rudder"].visible = not broken.has("fin0"); if sc.size() > 20: _nose(sc[20] >= 0)
	_ends()

## ribs and spars go with the wing that broke off
func _ends() -> void:
	if bones == null: return
	var e := [9.0, 9.0]
	for k in 2: for i in range(6, -1, -1): if broken.has("wing%s%d" % ["LR"[k], i]): e[k] = i * HALF[kind] / 7.0
	bones.set_instance_shader_parameter("ends", Vector2(e[0], e[1]))

## engine, propeller and cowling leave together
func _nose(on: bool) -> void:
	if on == (not broken.has("nose")): return
	for p in ["nose", "spin", "blades", "disc"]:
		parts[p].visible = on
		if on: broken.erase(p)
		else: broken[p] = true

func restore() -> void:
	broken.clear(); tear(PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])); for p in parts: parts[p].visible = true
	set_inside(inside)

## a loose copy of the parts that just came off
func debris(what: int, side: int, from: int) -> Node3D:
	var o := Node3D.new(); var names := []; var s := "L" if side < 0 else "R"
	if what == 3: names = ["nose", "spin", "blades"]; side = 0
	if what == 4: names = ["gearT" if from == 1 else "gear" + s]
	var root: String = ["wing" + s, "tail" + s, "fin", "nose", "gear"][what]
	for i in range(from, 7 if what == 0 else 0 if what >= 3 else 2): names.append("%s%d" % [root, i])
	if what == 0 and from <= 5: names.append("ail" + s); if kind == 1: names.append("slat" + s)
	if what == 0 and from <= 2: names.append("flap" + s); if kind == 1: names.append("rad" + s)
	if what == 1 and from == 0: names.append("elev" + s)
	if what == 2 and from == 0: names.append("rudder")
	for n in names:
		if not broken.has(n): var c: Node3D = parts[n].duplicate(); c.visible = true; c.position += frame.position; o.add_child(c)
	return o

func needle(n: String, v: float) -> void: var r = needles.get(n); if r != null: turn("n_" + n, deg_to_rad(r.a0 + (clampf(v, r.v0, r.v1) - r.v0) / (r.v1 - r.v0) * (r.a1 - r.a0)))

func instruments(r: Dictionary, d: Dictionary, st: Dictionary, dt: float) -> void:
	if not inside: return
	if kind == 1: _instruments4(r, d, st); return
	if d.has("parts"): panel_dead = d.parts[part_index("panel")] <= 0; sight.visible = d.parts[part_index("sight")] > 0 and d.get("volts", 28.0) > 14
	if panel_dead: return # the needles stay where the bullet left them
	var ft: float = r.alt / 0.3048; needle("ias", r.ias / 0.44704); needle("alt100", fposmod(ft / 100.0, 10.0)); needle("alt1k", fposmod(ft / 1000.0, 10.0)); needle("alt10k", fposmod(ft / 10000.0, 10.0)); needle("vsi", r.climb / 0.3048 * 60.0 / 1000.0); needle("map", r.map); needle("rpm", r.rpm); needle("coolant", r.coolant); needle("carb", d.sys.air_c[0] + 8.0); needle("gmeter", r.g); needle("suction", 5.0 if r.rpm > 900 else r.rpm / 180.0); needle("fuel", minf(r.fuel_l, r.fuel_r) / 2.72); needle("oxy", d.sys.o2_psi); needle("oilt", r.oil); needle("oilp", d.sys.oil_psi); needle("fuelp", d.sys.fuel_psi)
	var tr: float = 9.81 * tan(clampf(r.roll, -1.3, 1.3)) / maxf(r.tas, 30.0) if r.tas > 25 else 0.0; needle("turn", clampf(tr / 0.0524, -1.6, 1.6)); var b: Node3D = parts["ball"]; b.position.x = b.get_meta("rest").x + clampf(-r.gside * 0.09, -0.020, 0.020)
	var t := Time.get_time_dict_from_system(); needle("hour", fposmod(t.hour + t.minute / 60.0, 12.0)); needle("minute", t.minute / 5.0); needle("sec", t.second / 5.0)
	gyro_mats[0].set_shader_parameter("pitch", r.pitch); gyro_mats[0].set_shader_parameter("roll", r.roll); gyro_mats[1].set_shader_parameter("heading", r.heading)
	turn("l_throttle", 0.55 - st.throttle * 1.1); turn("l_prop", 0.5 - (st.rpm - 1600.0) / 1400.0); turn("l_mix", -0.2); turn("l_flap", 0.5 - st.flap * 1.1); turn("l_gear", 0.0 if st.gear else 0.7); var sk: Node3D = parts["stick"]; sk.basis = Basis(Vector3.RIGHT, st.stick.y * 0.28) * Basis(Vector3.BACK, -st.stick.x * 0.25); parts["pedalL"].position.z = st.stick.z * 0.07; parts["pedalR"].position.z = -st.stick.z * 0.07

func _instruments4(r: Dictionary, d: Dictionary, st: Dictionary) -> void:
	if d.has("parts"): sight.visible = d.get("volts", 28.0) > 14 and d.parts[maxi(0, index_of("sight"))] > 0; var k := index_of("panel"); panel_dead = k >= 0 and d.parts[k] <= 0
	if panel_dead: return
	var y: Dictionary = d.sys; needle("ias", r.ias * 3.6); needle("vario", r.climb); needle("altf", fposmod(r.alt / 1000.0, 1.0)); needle("altk", fposmod(r.alt / 1000.0, 10.0)); needle("comp", fposmod(rad_to_deg(r.heading), 360.0)); needle("fuelp", y.fuel_psi * 0.0703); needle("oilp", y.oil_psi * 0.0703); needle("cool", r.coolant); needle("oilt", r.oil); needle("rpm", r.rpm)
	needle("pitch", clampf((rad_to_deg(y.blade) - 20.0) / 50.0, 0, 1)); needle("boost", r.map * 0.03453); needle("fuel", (r.fuel_l + r.fuel_r) / 0.74); needle("mw", 0.6 if y.spray else 0.0); var t := Time.get_time_dict_from_system(); needle("hour", fposmod(t.hour + t.minute / 60.0, 12.0)); needle("minute", t.minute / 5.0)
	var tr: float = 9.81 * tan(clampf(r.roll, -1.3, 1.3)) / maxf(r.tas, 30.0) if r.tas > 25 else 0.0; var g := gyro_mats[0]; g.set_shader_parameter("pitch", r.pitch); g.set_shader_parameter("roll", r.roll); g.set_shader_parameter("turn", clampf(tr / 0.105, -1, 1)); g.set_shader_parameter("slip", clampf(-r.gside * 4.0, -1, 1))
	turn("lever", 0.45 - st.throttle * 0.9); parts["stick"].basis = Basis(Vector3.RIGHT, st.stick.y * 0.24) * Basis(Vector3.BACK, -st.stick.x * 0.22); parts["pedalL"].position.z = st.stick.z * 0.06; parts["pedalR"].position.z = -st.stick.z * 0.06

static var _inner := [{}, {}]
static func inner_data(type := 0) -> Dictionary:
	if _inner[type].is_empty(): _inner[type] = JSON.parse_string(FileAccess.get_file_as_string("res://models/%s_parts.json" % ["p51", "bf109"][type]))
	return _inner[type]
static func part_name(i: int) -> String: var L: Array = inner_data().parts; return L[i].name if i >= 0 and i < L.size() else ""
static var _index := {}
static func part_index(id: String) -> int:
	if _index.is_empty():
		var L: Array = inner_data().parts
		for i in L.size(): _index[L[i].id] = i
	return _index[id]

const TINT := {"armour": Color(0.45, 0.47, 0.50), "glass": Color(0.55, 0.85, 0.85), "gear": Color(0.55, 0.55, 0.58), "block": Color(0.40, 0.41, 0.43), "bank": Color(0.16, 0.16, 0.18), "blower": Color(0.50, 0.50, 0.46), "carb": Color(0.62, 0.52, 0.30), "mount": Color(0.35, 0.42, 0.22), "coolant": Color(0.20, 0.75, 0.45), "oil": Color(0.55, 0.36, 0.12), "fuel": Color(0.90, 0.62, 0.15), "fuel_empty": Color(0.45, 0.38, 0.24), "fuel_line": Color(0.95, 0.70, 0.20), "pilot": Color(0.80, 0.55, 0.42), "panel": Color(0.10, 0.10, 0.11), "sight": Color(0.12, 0.12, 0.13), "elevator": Color(0.30, 0.65, 1.0), "rudder": Color(0.70, 0.50, 1.0), "aileron": Color(0.30, 0.90, 0.95), "gun": Color(0.15, 0.15, 0.17), "ammo": Color(0.78, 0.62, 0.25), "spar": Color(0.62, 0.66, 0.45), "spar2": Color(0.52, 0.56, 0.38), "longeron": Color(0.55, 0.60, 0.42), "hydraulic": Color(0.75, 0.25, 0.45), "radio": Color(0.22, 0.24, 0.26), "battery": Color(0.18, 0.18, 0.20), "oxygen": Color(0.85, 0.85, 0.35), "mw": Color(0.35, 0.60, 0.95), "ammo30": Color(0.90, 0.45, 0.20)}

func _build_inner() -> void:
	inner = Node3D.new(); add_child(inner); var D := inner_data(kind); var box := BoxMesh.new(); box.size = Vector3.ONE; var rod := CylinderMesh.new(); rod.top_radius = 1; rod.bottom_radius = 1; rod.height = 1; rod.radial_segments = 10; rod.rings = 1
	for p in D.parts: var m := StandardMaterial3D.new(); m.albedo_color = TINT.get(p.sys, Color.GRAY); m.roughness = 0.5; m.metallic = 0.3 if p.sys in ["armour", "gun", "block", "gear"] else 0.0; m.emission_enabled = true; m.emission = m.albedo_color * 0.25; inner_mats.append(m)
	for c in D.cells: # body axes (forward, right, down) to the engine's (right, up, back)
		var mi := MeshInstance3D.new(); mi.material_override = inner_mats[c.p]; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; var a := Vector3(c.a[1], -c.a[2], -c.a[0])
		if c.line:
			var b := Vector3(c.b[1], -c.b[2], -c.b[0]); var y := (b - a).normalized(); var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.UP).normalized(); var r: float = maxf(c.s[0], 0.012); mi.mesh = rod; mi.transform = Transform3D(Basis(x * r, y * a.distance_to(b), x.cross(y) * r), (a + b) / 2)
		else: mi.mesh = box; mi.transform = Transform3D(Basis(Vector3(1, -c.s[2], -c.s[0]) * c.b[1] * 2, Vector3(0, 1, c.s[1]) * c.b[2] * 2, Vector3(0, 0, 1) * c.b[0] * 2), a)
		inner.add_child(mi)

static var _ghost: ShaderMaterial
const ALSO := ["armour", "glass", "panel", "sight"] ## simple shapes shown among the detailed systems
var works: Inside ## engine, pipes and frame in detail
## look inside: 0 off, 1 systems, 2 stress in the frame, 3 the engine by itself
var flow: Airflow
var layer_ := 0
func cutaway(v: int) -> void:
	layer_ = v
	if v == 4 and flow == null: flow = Airflow.new(); frame.add_child(flow)
	if flow: flow.visible = v == 4
	if v == 4: v = 0 # the aircraft keeps its skin; the air round it is drawn
	if v and inner == null: _build_inner()
	if v and works == null: works = Inside.new(); works.kind = kind; frame.add_child(works); works.setup()
	if works: works.show_view(v)
	if inner:
		inner.visible = v == Inside.SYSTEMS; var P: Array = inner_data(kind).parts; var C: Array = inner_data(kind).cells
		for k in inner.get_child_count(): inner.get_child(k).visible = P[C[k].p].sys in ALSO or kind == 1 and not P[C[k].p].sys in DRAWN
	if _ghost == null: _ghost = ShaderMaterial.new(); _ghost.shader = Shader.new(); _ghost.render_priority = 5; _ghost.shader.code = "shader_type spatial; render_mode unshaded, cull_back, depth_draw_never, blend_mix, shadows_disabled; void fragment(){ float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5); ALBEDO = vec3(0.75, 0.88, 1.0); ALPHA = 0.03 + 0.30 * f; }"
	for p in parts:
		if p == "seat": parts[p].visible = not v or v in [Inside.SYSTEMS, 5]
		if p in ["pilot", "head", "disc", "blades"]: parts[p].visible = (not v or v in [Inside.SYSTEMS, 5]) and not (inside and p in HIDE_INSIDE) and p in ["pilot", "head"] or not v and p == "disc"
		for m in ([parts[p]] if parts[p] is MeshInstance3D else parts[p].find_children("*", "MeshInstance3D", true, false)):
			if m != sight and not p in ["pilot", "head", "seat", "disc"]: m.material_override = _ghost if v else null; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if v or p == "disc" else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

var torn := PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
var torn_mat: ShaderMaterial
var bones: MeshInstance3D
static var _bone: ShaderMaterial
const DRAWN := ["gear", "block", "bank", "blower", "carb", "mount", "gun", "ammo30", "spar", "spar2", "longeron", "leg", "tyre"] ## parts of the K-4 that the inside shows as real shapes
## skin strips that were carried away: cut them out of the picture and show the ribs and spars underneath
func tear(t: PackedInt32Array) -> void:
	if t == torn or t.size() < 12: return
	torn = t; if torn_mat == null:
		torn_mat = mats()["paint109" if kind == 1 else "wing"].duplicate(); torn_mat.set_shader_parameter("peel", true)
		for p in parts: if p.begins_with("wing"): for m in ([parts[p]] if parts[p] is MeshInstance3D else parts[p].find_children("*", "MeshInstance3D", true, false)): for i in m.mesh.get_surface_count(): if m.mesh.surface_get_name(i) == ("paint109" if kind == 1 else "wing"): m.set_surface_override_material(i, torn_mat)
		if _bone == null: _bone = ShaderMaterial.new(); _bone.shader = Shader.new(); _bone.shader.code = "shader_type spatial; render_mode cull_disabled; instance uniform vec2 ends = vec2(9.0); varying float x; varying flat int el; void vertex(){ x = VERTEX.x; el = int(UV.x); } void fragment(){ if (el < 648 && (x < -ends.x || x > ends.y)) discard; ALBEDO = vec3(0.33, 0.37, 0.15); ROUGHNESS = 0.6; METALLIC = 0.3; }"
		bones = MeshInstance3D.new(); bones.mesh = load("res://models/%s_frame.res" % ["inside", "k4in"][kind]); bones.material_override = _bone; bones.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; frame.add_child(bones); bones.visibility_range_end = 400.0; _ends()
	torn_mat.set_shader_parameter("torn", torn)

## a loose piece of wing skin
static func scrap(size: Vector2) -> Node3D:
	var o := MeshInstance3D.new(); var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var N := 6; var P := []
	for j in N + 1: for i in N + 1: var u := i / float(N) - 0.5; var v := j / float(N) - 0.5; var edge := 0.12 if i in [0, N] or j in [0, N] else 0.0; P.append(Vector3((u + randf_range(-edge, edge) * 0.4) * size.x, 0.22 * size.y * (u * u * 2.0 + v * v * v * 4.0) + randf_range(-0.01, 0.01), (v + randf_range(-edge, edge) * 0.4) * size.y))
	for j in N: for i in N: var a := j * (N + 1) + i; for k in [a, a + 1, a + N + 2, a, a + N + 2, a + N + 1]: st.add_vertex(P[k])
	st.generate_normals(); o.mesh = st.commit(); var m := StandardMaterial3D.new(); m.albedo_color = Color(0.66, 0.67, 0.69); m.metallic = 0.9; m.roughness = 0.35; m.cull_mode = BaseMaterial3D.CULL_DISABLED; o.material_override = m; return o

func show_parts(health: PackedFloat32Array) -> void:
	for i in inner_mats.size(): var h := health[i]; var c: Color = TINT.get(inner_data(kind).parts[i].sys, Color.GRAY); inner_mats[i].albedo_color = c.lerp(Color(0.9, 0.05, 0.02), 1.0 - h); inner_mats[i].emission = c * 0.25 if h > 0.98 else Color(1, 0.08, 0.02) * (2.6 if h <= 0 else 1.2 * (1.0 - h))
