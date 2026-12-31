class_name Hangar extends Node
## The hangar: walk round the aircraft, take it apart, cut it open and ask any part for its name.
## It has its own small world and its own simulation, so a flight in progress waits untouched behind it.
signal closed
const START := {"yaw": 2.45, "pitch": -0.16, "dist": 13.0, "at": Vector3(0, 1.1, 0.6)}
const ENGINE := ["crank", "cam", "cam2", "pinion", "gear", "hub", "wheel1", "wheel2", "bankA", "bankB", "case", "blower", "intake"]
const HOUSING := ["bankA", "bankB", "case", "blower", "intake"]
const TIMES := [1.0, 0.1, 0.01, 0.002]
const CABLES := ["Elevator cable, up, left", "Elevator cable, up, right", "Elevator cable, down, left", "Elevator cable, down, right", "Rudder cable, left", "Rudder cable, right", "Aileron cable, left", "Aileron cable, right", "Elevator trim cable", "Rudder trim cable", "Aileron trim cable"]
## name, parts of the outside, parts of the inside, shown at the start
const GROUPS := [
	["Skin and paint", ["body", "nose", "wingL", "wingR", "tailL", "tailR", "fin", "ailL", "ailR", "flapL", "flapR", "elevL", "elevR", "rudder", "radflap", "bays", "baydoorL", "baydoorR", "gearTdoors"], [], true],
	["Canopy", ["hood", "glass"], [], true], ["Propeller", ["spin", "blades"], ["hub"], true],
	["Landing gear", ["gearL", "gearR", "gearT"], [], true], ["Gear, by load", [], ["ug_"], false],
	["Pilot", ["pilot", "head"], [], true], ["Seat and rear armour", ["seat"], [], true], ["Cockpit", [], [], true],
	["Frame", [], ["frame", "tail"], true], ["Skin, by load", [], ["skinload", "tailskin"], false], ["Rivets", [], [], false],
	["Engine", [], ENGINE, true], ["Engine mount", [], ["mount"], true], ["Carburettor duct", [], ["airduct"], true], ["Radiator duct", [], ["coolduct"], true],
	["Pipes and wires", [], ["pipes"], true], ["Tanks", [], ["tanks", "tankL", "tankR"], true], ["Guns and equipment", [], ["gear_"], true], ["Control cables", [], ["cables", "ecrank", "ehorn", "rcrank", "erod", "rrod"], true], ["Armour", [], [], true]]
## how far each part moves when the aircraft is taken apart, in metres
const APART := {"nose": [0, 1.7, -0.6], "spin": [0, 0, -2.6], "blades": [0, 0, -2.6], "disc": [0, 0, -2.6], "seat": [0, 1.0, 1.1], "hood": [0, 1.5, 0.3], "glass": [0, 1.5, 0.3], "body": [0, 2.6, 0], "radflap": [0, -0.35, 0.8], "fin": [0, 2.9, 0.5], "rudder": [0, 2.9, 1.1], "elevL": [-1.0, 0, 1.0], "elevR": [1.0, 0, 1.0], "tailL": [-1.0, 0, 0.3], "tailR": [1.0, 0, 0.3],
	"hub": [0, 0, -1.9], "pinion": [0, -0.5, -1.2], "gear": [0, 0, -1.5], "case": [0, -0.9, -0.5], "crank": [0, 0, -0.5], "bankA": [0.75, 0.6, -0.5], "bankB": [-0.75, 0.6, -0.5], "cam": [0.95, 1.05, -0.5], "cam2": [-0.95, 1.05, -0.5], "intake": [0, 1.2, -0.5], "blower": [0, -0.2, 0.1], "wheel1": [0, 0.55, -0.1], "wheel2": [0, 0.55, 0.15], "mount": [0, -1.3, -0.1], "airduct": [0, -1.0, -1.3],
	"pipes": [0, -0.55, 0], "coolduct": [0, -0.75, 0.35], "tanks": [0, 0.8, 0], "tankL": [-0.2, -0.6, -0.5], "tankR": [0.2, -0.6, -0.5], "gear_": [0, -0.2, 0], "skinload": [0, 1.2, 0], "tailskin": [0, 1.2, 0]}
const OUTER := {"body": "Fuselage skin with scoop", "nose": "Engine cowling", "spin": "Spinner", "blades": "Propeller blades, Hamilton Standard 6547A-6", "hood": "Sliding canopy frame", "glass": "Windscreen and canopy glass", "radflap": "Radiator exit door", "bays": "Wheel wells", "gearTdoors": "Tail wheel doors", "seat": "Pilot's seat with armour plate, head rest and harness", "pilot": "Pilot", "head": "Pilot's head"}
static var _index := [] ## every named part: title, source, part, surface, number
static var _uv := {} ## mesh and surface -> texture places and corners
var game: Node
var sim := FlightSim.new()
var model: AircraftModel
var works: Inside
var port: SubViewport
var frame_ui: SubViewportContainer
var cam := Camera3D.new()
var eye := START.duplicate()
var want := START.duplicate()
var shown := {}
var rest := {}
var cutters: Array[ShaderMaterial] = []
var cut := 0.0
var cut_way := 0
var skin_mode := 0
var apart := 0.0
var lifted := 0.0 ## 0 on its wheels, 1 level on stands
var by_hand := false ## the joystick and pedals move the surfaces, one to one
var travel: Label
var ctl := {"gear": 1.0, "flap": 0.0, "roll": 0.0, "pitch": 0.0, "yaw": 0.0}
var running := false
var throttle := 0.12
var time := 0
var skin_box: OptionButton
var by_load := false
var see_block := false
var chosen := {}
var glow := MeshInstance3D.new()
var was_paused := false
var moved := 0.0
var list: ItemList
var find: LineEdit
var label: RichTextLabel
var toggles := {}
var ready_at := 0

static func title(part: String) -> String:
	if OUTER.has(part): return OUTER[part]
	for q in [["wingL", "Left wing skin, section %d"], ["wingR", "Right wing skin, section %d"], ["tailL", "Left tailplane skin, section %d"], ["tailR", "Right tailplane skin, section %d"], ["fin", "Fin skin, section %d"]]:
		if part.begins_with(q[0]) and part.trim_prefix(q[0]).is_valid_int(): return q[1] % (int(part.trim_prefix(q[0])) + 1)
	var side := "Left " if part.ends_with("L") else "Right " if part.ends_with("R") else "Tail "; var base := part.left(-1)
	return {"ail": side + "aileron", "flap": side + "flap", "elev": side + "elevator", "baydoor": side + "inner wheel door", "gear": side + "landing gear leg", "leg": side + "shock strut piston", "wheel": side + "wheel and tyre", "lkU": side + "upper torque link", "lkD": side + "lower torque link"}.get(base, "Rudder" if part == "rudder" else part)

static func source(e: int) -> String:
	if e < 648: return "drawings 73-00001 and 102-00002, sizes from the manual"
	if e < 792: return "drawing 102-00006, fuselage lines"
	if e < 1130: return "tail drawings and manual figures 108 to 112"
	return "manual figure 165, catalogue figure 9" if e < 1144 else "manual p.123 to 146, catalogue figures 15 to 19"

## what one triangle belongs to
static func name_of(part: String, surf: String, id: int) -> Array:
	match surf:
		"stress": return [_big(Hud._element(id)), source(id)]
		"flow": return [("Pipe: " if part == "pipes" else "Air: ") + Inside.CIRCUITS[id] if id != 10 else "Electrical wiring", "manual figures 84 to 303; route by eye" if part == "pipes" else "manual figure 164 and drawings 102-00007, 102-00008"]
		"cable": return [CABLES[id], "manual figures 104 to 112"]
		"liquid": return [{"tankL": "Left wing fuel tank, 92 US gal", "tankR": "Right wing fuel tank, 92 US gal"}.get(part, {0: "Coolant header tank", 1: "Coolant header tank", 2: "Aftercooler header tank", 3: "Aftercooler header tank", 4: "Oil tank", 5: "Oil tank", 6: "Fuselage fuel tank, 85 US gal", 7: "Hydraulic tank", 8: "Hydraulic tank"}.get(id, "Tank")), "manual p.238 to 256"]
	var n: Array = Inside.rig.names[id] if id < Inside.rig.names.size() else ["Part", ""]; var t: String = n[0]
	if part in ["bankA", "bankB"] and t == "Cylinder block and head": t += ", right bank" if part == "bankA" else ", left bank"
	if part == "wheel1" or part == "wheel2": t += ", first stage" if part == "wheel1" else ", second stage"
	if part == "valveI" or part == "valveE": t = "Intake valve" if part == "valveI" else "Exhaust valve"
	return [t, n[1]]
static func _big(s: String) -> String: return s.left(1).to_upper() + s.substr(1)

static func corners(mesh: Mesh, s: int) -> Array:
	var k := "%d/%d" % [mesh.get_instance_id(), s]
	if not _uv.has(k): var a := mesh.surface_get_arrays(s); var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] else PackedInt32Array(range(a[Mesh.ARRAY_VERTEX].size())); _uv[k] = [a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_NORMAL], a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] else PackedVector2Array(), ix, mesh]
	return _uv[k]

# ---------------------------------------------------------------- building it
func open(g: Node) -> void:
	game = g; was_paused = g.paused; g.paused = true; g.menu.visible = false; g.hud.visible = false; g.get_viewport().disable_3d = true
	var layer := CanvasLayer.new(); layer.layer = 3; add_child(layer); frame_ui = SubViewportContainer.new(); frame_ui.stretch = true; frame_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); frame_ui.gui_input.connect(_mouse); layer.add_child(frame_ui)
	port = SubViewport.new(); port.own_world_3d = true; port.msaa_3d = Viewport.MSAA_4X if g.cfg.d.quality > 0 else Viewport.MSAA_2X; port.handle_input_locally = false; frame_ui.add_child(port); _room(); port.add_child(cam); cam.fov = 38; cam.make_current()
	sim.reset(); sim.add_plane(0); _engine(false); model = AircraftModel.new(); port.add_child(model); model.setup(true); model._build_inner(); works = Inside.new(); model.works = works; model.frame.add_child(works); works.setup(); works.all = true; works.view = Inside.SYSTEMS; works.visible = true; works.dark.visible = false
	for m: String in works.m: works.m[m].visible = true
	model.inner.visible = true; model.frame.move_child(works, -1)
	for p: String in model.parts: if model.parts[p].get_parent() == model.frame: rest[model.parts[p]] = model.parts[p].position
	for m: String in works.m: rest[works.m[m]] = works.m[m].position
	for a in [works.pistons, works.rods, works.valves, works.gas]: for q in a: rest[q] = q.position
	_cutters(); var gm := StandardMaterial3D.new(); gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; gm.albedo_color = Color(1.0, 0.60, 0.05, 0.42); gm.cull_mode = BaseMaterial3D.CULL_DISABLED; gm.render_priority = 40
	var far: StandardMaterial3D = gm.duplicate(); far.no_depth_test = true; far.albedo_color = Color(1.0, 0.70, 0.15, 0.20); gm.next_pass = far; glow.material_override = gm; glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; port.add_child(glow)
	for q in GROUPS: shown[q[0]] = q[3]
	_panel(layer); ready_at = Time.get_ticks_msec(); draw(0.0)

func _room() -> void:
	var we := WorldEnvironment.new(); var e := Environment.new(); we.environment = e; var sky := Sky.new(); var pm := ProceduralSkyMaterial.new(); pm.sky_top_color = Color(0.62, 0.65, 0.68); pm.sky_horizon_color = Color(0.30, 0.31, 0.32); pm.ground_horizon_color = Color(0.22, 0.22, 0.22); pm.ground_bottom_color = Color(0.12, 0.12, 0.12); pm.sun_angle_max = 0; sky.sky_material = pm; e.sky = sky
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.085, 0.09, 0.095); e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; e.ambient_light_energy = 0.55; e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY; e.tonemap_mode = Environment.TONE_MAPPER_ACES; e.ssao_enabled = game.cfg.d.quality > 1; port.add_child(we)
	for q in [[Vector3(-58, 160, 0), 0.85, true], [Vector3(-25, -30, 0), 0.32, false], [Vector3(35, 200, 0), 0.14, false]]: var l := DirectionalLight3D.new(); l.rotation_degrees = q[0]; l.light_energy = q[1]; l.shadow_enabled = q[2]; l.directional_shadow_max_distance = 40; port.add_child(l)
	var fl := MeshInstance3D.new(); var pl := PlaneMesh.new(); pl.size = Vector2(60, 60); fl.mesh = pl; var sm := ShaderMaterial.new(); sm.shader = Shader.new(); sm.shader.code = "shader_type spatial; varying vec3 w; float h(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); } float n(vec2 p){ vec2 i = floor(p), f = fract(p); f *= f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1.0, 0.0)), f.x), mix(h(i + vec2(0.0, 1.0)), h(i + 1.0), f.x), f.y); } void vertex(){ w = VERTEX; } void fragment(){ vec2 g = abs(fract(w.xz / 3.0 + 0.5) - 0.5) * 3.0; float j = 1.0 - smoothstep(0.008, 0.02, min(g.x, g.y)); float s = n(w.xz * 1.7) * 0.5 + n(w.xz * 9.0) * 0.3 + n(w.xz * 60.0) * 0.2; float d = length(w.xz); vec3 c = vec3(0.085, 0.085, 0.082) * (0.75 + 0.5 * s) * (1.0 - 0.55 * j); ALBEDO = mix(c, vec3(0.012, 0.0125, 0.013), smoothstep(8.0, 26.0, d)); ROUGHNESS = mix(0.45, 0.8, s); SPECULAR = 0.4 * (1.0 - smoothstep(8.0, 24.0, d)); }"; fl.material_override = sm; port.add_child(fl)

## the outside gets materials that can be cut by a plane
func _cutters() -> void:
	var made := {}
	for p: String in model.parts:
		if p in ["disc", "sight"] or model.cockpit.is_ancestor_of(model.parts[p]): continue
		for m: MeshInstance3D in Cutter.meshes(model.parts[p]):
			if m.name != p: continue # a leg also holds its wheel
			for s in m.mesh.get_surface_count():
				var a := m.get_surface_override_material(s); if a == null: continue
				if not made.has(a): made[a] = Cutter.of(a, "dot(wp, cutn)", 1.2); if made[a]: made[a].shader.code = made[a].shader.code.replace("uniform float cutz", "uniform vec3 cutn = vec3(0.0, 0.0, 1.0); uniform float cutz").replace("cutz - 0.16", "cutz - 0.018"); made[a].render_priority = a.render_priority; cutters.append(made[a])
				if made[a]: m.set_surface_override_material(s, made[a])

func _panel(layer: CanvasLayer) -> void:
	var side := PanelContainer.new(); side.theme = game.menu.theme; var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.055, 0.065, 0.055, 0.88); sb.set_content_margin_all(18); side.add_theme_stylebox_override("panel", sb); side.custom_minimum_size.x = 430; layer.add_child(side); side.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	var sc := ScrollContainer.new(); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; side.add_child(sc); var box := VBoxContainer.new(); box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; box.add_theme_constant_override("separation", 5); sc.add_child(box)
	var text := func(t: String, size: int, dim := 1.0) -> Label: var l := Label.new(); l.text = t; l.add_theme_font_size_override("font_size", size); l.modulate.a = dim; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; box.add_child(l); return l
	var line := func(t: String) -> HBoxContainer: var h := HBoxContainer.new(); var l := Label.new(); l.text = t; l.custom_minimum_size.x = 145; l.add_theme_font_size_override("font_size", 17); h.add_child(l); box.add_child(h); return h
	var slide := func(t: String, a: float, b: float, v: float, f: Callable) -> void: var s := HSlider.new(); s.min_value = a; s.max_value = b; s.step = (b - a) / 200.0; s.value = v; s.size_flags_horizontal = Control.SIZE_EXPAND_FILL; s.size_flags_vertical = Control.SIZE_SHRINK_CENTER; s.value_changed.connect(f); line.call(t).add_child(s)
	var choose := func(t: String, opts: Array, f: Callable) -> void:
		var o := OptionButton.new(); o.size_flags_horizontal = Control.SIZE_EXPAND_FILL; o.add_theme_font_size_override("font_size", 17)
		for x in opts: o.add_item(x)
		o.item_selected.connect(f); line.call(t).add_child(o)
		if t == "Skin": skin_box = o
	var tick := func(t: String, on: bool, f: Callable, par: Node) -> CheckBox:
		var c := CheckBox.new(); for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]: c.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		c.text = t; c.add_theme_color_override("checkbox_unchecked_color", Color(1, 1, 1, 0.75)); c.button_pressed = on; c.add_theme_font_size_override("font_size", 16); c.toggled.connect(f); par.add_child(c); return c
	text.call("Hangar", 32); text.call("Drag to look round, right button to move, wheel to come closer. Click a part for its name, double-click to go to it.", 16, 0.75)
	var bk := Button.new(); bk.text = "Back"; bk.pressed.connect(close); box.add_child(bk)
	text.call("Look inside", 21); choose.call("Skin", ["Painted", "See-through", "Off"], func(i: int) -> void: skin_mode = i)
	slide.call("Cut it open", 0.0, 1.0, 0.0, func(v: float) -> void: cut = v); choose.call("Cut from", ["The nose", "The left", "The top"], func(i: int) -> void: cut_way = i); slide.call("Take it apart", 0.0, 1.0, 0.0, func(v: float) -> void: apart = v)
	tick.call("Colour the metal by its load", false, func(b: bool) -> void: by_load = b, box); tick.call("See through the engine block", false, func(b: bool) -> void: see_block = b, box)
	text.call("Move it", 21); slide.call("Landing gear", 0.0, 1.0, 1.0, func(v: float) -> void: ctl.gear = v); slide.call("Flaps", 0.0, 1.0, 0.0, func(v: float) -> void: ctl.flap = v); slide.call("Stick, sideways", -1.0, 1.0, 0.0, func(v: float) -> void: ctl.roll = v); slide.call("Stick, back", -1.0, 1.0, 0.0, func(v: float) -> void: ctl.pitch = v); slide.call("Rudder", -1.0, 1.0, 0.0, func(v: float) -> void: ctl.yaw = v)
	tick.call("My joystick and pedals move them", false, func(b: bool) -> void: by_hand = b, box); travel = text.call("", 16, 0.85)
	var en := Button.new(); en.text = "Run the engine"; en.pressed.connect(func() -> void: _engine(not running); en.text = "Stop the engine" if running else "Run the engine"); box.add_child(en); slide.call("Throttle", 0.0, 0.4, throttle, func(v: float) -> void: throttle = v); choose.call("Time", ["Real", "10 times slower", "100 times slower", "500 times slower"], func(i: int) -> void: time = i)
	text.call("Show", 21); var gr := GridContainer.new(); gr.columns = 2; box.add_child(gr); for q in GROUPS: toggles[q[0]] = tick.call(q[0], q[3], func(b: bool) -> void: shown[q[0]] = b, gr)
	text.call("Find a part", 21); find = LineEdit.new(); find.placeholder_text = "piston, spar, radiator..."; find.text_changed.connect(func(_t: String) -> void: _fill()); box.add_child(find); list = ItemList.new(); list.custom_minimum_size.y = 300; list.add_theme_font_size_override("font_size", 16); list.item_selected.connect(func(i: int) -> void: select(_index[list.get_item_metadata(i)], true)); box.add_child(list)
	label = RichTextLabel.new(); label.theme = game.menu.theme; label.bbcode_enabled = true; label.fit_content = true; label.mouse_filter = Control.MOUSE_FILTER_IGNORE; label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; layer.add_child(label); label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE); label.offset_left = 470; label.offset_right = -30; label.offset_top = -130; label.offset_bottom = -20
	label.add_theme_constant_override("outline_size", 6); label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7)); index(); _fill()

func close() -> void:
	game.paused = was_paused; game.get_viewport().disable_3d = false; game.hud.visible = true; closed.emit(); queue_free()

func _engine(on: bool) -> void:
	running = on; sim.place(0, 0, sim.ground(0, 0) + 1.40, 0, 0, 0, 0.237, true); if not on: sim.cold(0, 15.0)
	sim.set_detail(0, true); sim.set_levers(0, throttle if on else 0.0, false, 0, true, 1.0, false, 3000); for i in 60: sim.advance(0.05)

# ---------------------------------------------------------------- every picture
func _process(dt: float) -> void:
	if model: draw(minf(dt, 0.1))

func group_of(part: String, inner: bool) -> String:
	for q in GROUPS: for n: String in q[2 if inner else 1]: if part == n or part.begins_with(n) and (n == "ug_" or not inner and part.trim_prefix(n).is_valid_int()): return q[0]
	return "Engine" if inner else "Landing gear"

func shift(part: String) -> Vector3:
	var a: Array = APART.get(part, []); var v := Vector3(a[0], a[1], a[2]) if a else Vector3.ZERO
	for s in ["L", "R"]:
		var k := -1.0 if s == "L" else 1.0; var n := part.trim_prefix("wing" + s)
		if n != part and n.is_valid_int(): v = Vector3(k * (0.8 + 0.22 * int(n)), 1.25, 0)
		if part == "ail" + s: v = Vector3(k * 1.9, 1.25, 0.6)
		if part == "flap" + s: v = Vector3(k * 1.1, 1.25, 0.6)
	if part.begins_with("fin"): v = Vector3(0, 2.9, 0.5)
	if part.begins_with("tail") and part.length() == 6: v = Vector3((-1.0 if part[4] == "L" else 1.0) * (0.9 + 0.3 * int(part[5])), 0, 0.3)
	return v * smoothstep(0.0, 1.0, apart)

func draw(dt: float) -> void:
	if by_hand and dt > 0: var c: Controls = game.controls; c.update(dt); ctl.roll = c.roll; ctl.pitch = c.pitch; ctl.yaw = c.yaw
	if travel: travel.text = "Ailerons %+.1f°, elevator %+.1f°, rudder %+.1f°" % [ctl.roll * 15.0, ctl.pitch * (30.0 if ctl.pitch > 0 else 20.0), ctl.yaw * 30.0]
	var tempo: float = TIMES[time]; sim.set_controls(0, ctl.roll, ctl.pitch, ctl.yaw, false); sim.set_levers(0, throttle if running else 0.0, false, ctl.flap, true, 1.0, false, 3000); sim.advance(dt * tempo)
	var r := sim.readings(0); var sf := sim.surfaces(0); lifted = move_toward(lifted, 1.0 if ctl.gear < 0.999 or apart > 0.02 else 0.0, dt * 0.8); var up := smoothstep(0.0, 1.0, lifted)
	sf[0] = ctl.roll; sf[1] = ctl.pitch; sf[2] = ctl.yaw; sf[3] = ctl.flap; sf[4] = ctl.gear
	if lifted > 0.0: for i in 3: sf[6 + i] = lerpf(sf[6 + i], 0.0, minf(1.0, up * 3.0)); sf[12 + i] = 0.0 if up > 0.03 else sf[12 + i]
	var high: float = r.get("agl", 1.4); model.transform = Transform3D(Basis(Vector3.RIGHT, lerpf(r.pitch, 0.0, up)), Vector3(0, lerpf(high, 2.25 + 1.0 * apart, up), 0))
	for n: Node3D in rest: n.position = rest[n]
	model.pose(sf, dt * tempo); model.parts.disc.visible = false; if running: model.parts.blades.visible = true; model.turn("blades", -model.spin)
	for p: String in model.parts: if rest.has(model.parts[p]): model.parts[p].position += shift(p)
	var d := Inside.take(sim, 0, Inside.SYSTEMS); d["tr"] = sim.traces(0); d.ctl = sf; works.apply(d, r, dt * tempo, dt * tempo)
	for m: String in works.m: if not m.begins_with("ug_"): works.m[m].position += shift(m)
	for q in works.gas: q.visible = see_block and running and shown["Engine"] and apart < 0.02 and not shut()
	var pull := smoothstep(0.0, 1.0, apart); var bore := func(c: int) -> Vector3: return Inside.dir(Inside.bank(c)) * 0.35 * pull + Vector3(0, 0, -0.5 * pull)
	for i in 6: works.pistons[i].position += Vector3(0, 0.12, -0.5) * pull; works.rods[i].position += Vector3(0, 0.0, -0.5) * pull
	for i in works.valves.size(): works.valves[i].position += bore.call((i / 4) % 2 * 6) * 2.2
	_show(up); _cut(); _camera(dt); _glow()
	if label and chosen: label.text = _tell()

## nothing of the inside can be seen: the skin is on, whole and painted
func shut() -> bool: return shown["Skin and paint"] and skin_mode == 0 and cut <= 0.0 and apart < 0.02

func _show(_up: float) -> void:
	var closed_up := shut()
	for p: String in model.parts:
		var n: Node3D = model.parts[p]; if n.get_parent() != model.frame or p == "disc": continue
		var on: bool = shown[group_of(p, false)]; if group_of(p, false) == "Skin and paint": on = on and skin_mode < 2 and not (p in ["bays", "baydoorL", "baydoorR", "gearTdoors"] and ctl.gear < 0.02)
		if p.begins_with("gear") and group_of(p, false) == "Landing gear": on = on and ctl.gear > 0.02
		n.visible = on
		if group_of(p, false) == "Skin and paint": for m: MeshInstance3D in Cutter.meshes(n): m.material_override = works.mat.ghost if skin_mode == 1 else null; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if skin_mode == 1 or cut > 0.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	model.cockpit.visible = shown["Cockpit"]; model.sight.visible = false; model.inner.visible = shown["Armour"]; var P: Array = AircraftModel.inner_data().parts; var C: Array = AircraftModel.inner_data().cells
	for k in model.inner.get_child_count(): model.inner.get_child(k).visible = P[C[k].p].sys in ["armour", "glass"] or P[C[k].p].sys == "sight" and not shown["Cockpit"]
	for m: String in works.m: works.m[m].visible = shown[group_of(m, true)] and (not closed_up or m.begins_with("ug_") or m == "skinload" or m == "tailskin") and not (m.begins_with("ug_gear") and ctl.gear < 0.02)
	for a in [works.pistons, works.rods, works.valves]: for q in a: q.visible = shown["Engine"] and not closed_up
	for n in HOUSING: works.m[n].material_override = works.mat.ghost if see_block else null
	works.rivets.visible = shown["Rivets"]; for k in ["stress", "mount"]: works.mat[k].set_shader_parameter("show", 1.0 if by_load else 0.0)

func _plane() -> Array: ## direction and place of the cut; what lies beyond it is gone
	var ax: Vector3 = [Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0)][cut_way]; var far: float = [3.6, 5.8, 2.0][cut_way]; var near: float = [-6.6, -5.8, -1.6][cut_way]; var n := model.global_basis * ax
	return [n, n.dot(model.global_position) + lerpf(far, near, cut) if cut > 0.0 else 1000.0]
func _cut() -> void:
	var c := _plane(); for q in cutters: q.set_shader_parameter("cutn", c[0]); q.set_shader_parameter("cutz", c[1])

# ---------------------------------------------------------------- looking and pointing
func _camera(dt: float) -> void:
	var k := 1.0 - exp(-dt * 11.0) if dt > 0.0 else 1.0; eye.yaw = lerpf(eye.yaw, want.yaw, k); eye.pitch = lerpf(eye.pitch, want.pitch, k); eye.dist = exp(lerpf(log(eye.dist), log(want.dist), k)); eye.at = eye.at.lerp(want.at, k)
	var b := Basis(Vector3.UP, eye.yaw) * Basis(Vector3.RIGHT, eye.pitch); cam.transform = Transform3D(b, eye.at + b.z * eye.dist); cam.position.y = maxf(cam.position.y, 0.06); cam.near = clampf(eye.dist * 0.03, 0.01, 0.2); cam.far = 120; cam.h_offset = -0.23 * eye.dist * tan(deg_to_rad(cam.fov / 2)) # the panel covers the left

func _mouse(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		if e.button_mask & MOUSE_BUTTON_MASK_LEFT: moved += e.relative.length(); want.yaw -= e.relative.x * 0.006; want.pitch = clampf(want.pitch - e.relative.y * 0.006, -1.5, 1.45)
		elif e.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE): var s: float = want.dist * 0.0009; want.at -= cam.global_basis.x * e.relative.x * s - cam.global_basis.y * e.relative.y * s; want.at = want.at.clamp(Vector3(-9, -0.2, -8), Vector3(9, 6.5, 9))
	elif e is InputEventMouseButton:
		if e.pressed and e.button_index == MOUSE_BUTTON_LEFT: moved = 0.0; if find: find.release_focus()
		if e.pressed and e.double_click and e.button_index == MOUSE_BUTTON_LEFT and chosen: focus()
		elif not e.pressed and e.button_index == MOUSE_BUTTON_LEFT and moved < 6.0: point(e.position)
		elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]: want.dist = clampf(want.dist * (0.86 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.16), 0.12, 24.0)

## where the simulation puts a moving engine part: the same sums as moving.gdshader
func _kin(q: MultiMeshInstance3D, i: int) -> Transform3D:
	var mt: ShaderMaterial = q.material_override; var a := deg_to_rad(works.ang); var w := q.multimesh.get_instance_custom_data(i * Inside.SAMPLES); var t := Transform3D(); var kind: int = mt.get_shader_parameter("kind"); var R: float = Inside.rig.throw; var L: float = Inside.rig.rod
	if kind == 0: t.basis = Basis(Vector3.BACK, a * mt.get_shader_parameter("ratio") + mt.get_shader_parameter("phase"))
	else:
		var ph := a - w.g; var b := w.b; var up := Inside.dir(b); var y := R * cos(ph) + sqrt(L * L - R * R * sin(ph) * sin(ph)); var pin := Inside.dir(b - ph) * R
		if kind == 1: var dv := (up * y - pin).normalized(); t = Transform3D(Basis(Vector3(dv.y, -dv.x, 0), dv, Vector3.BACK), pin)
		else: t = Transform3D(Basis(Vector3.BACK, -b), up * y if kind == 2 else Vector3.ZERO)
	return q.global_transform * t

## everything that can be pointed at now: part, mesh, place, inside or outside
func things() -> Array:
	var o := []
	for p: String in model.parts:
		if p in ["disc", "sight"] or model.cockpit.is_ancestor_of(model.parts[p]): continue
		if skin_mode == 1 and group_of(p, false) == "Skin and paint": continue
		for m: MeshInstance3D in Cutter.meshes(model.parts[p]): if m.is_visible_in_tree() and m.name == p: o.append([p, m.mesh, m.global_transform, false])
	for n: String in works.m:
		var q: Node3D = works.m[n]; if not q.is_visible_in_tree() or see_block and n in HOUSING: continue
		o.append([n, q.mesh, q.global_transform, true] if q is MeshInstance3D else ["cam" if n == "cam2" else n, q.multimesh.mesh, _kin(q, 0), true])
	for a in [["piston", works.pistons], ["rod", works.rods]]: for q in a[1]: if q.is_visible_in_tree(): for i in 2: o.append([a[0], q.multimesh.mesh, _kin(q, i), true])
	for k in works.valves.size(): var q: MultiMeshInstance3D = works.valves[k]; if q.is_visible_in_tree(): o.append(["valveE" if k % 4 >= 2 else "valveI", q.multimesh.mesh, _kin(q, 0), true])
	for k in model.inner.get_child_count(): var q: MeshInstance3D = model.inner.get_child(k); if q.is_visible_in_tree(): o.append(["cell%d" % k, q.mesh, q.global_transform, true])
	return o

func point(at: Vector2) -> void:
	var from := cam.project_ray_origin(at); var dir := cam.project_ray_normal(at); var best := 1e9; var hit := {}; var pl := _plane()
	for t in things():
		var inv: Transform3D = t[2].affine_inverse(); var a: Vector3 = inv * from; var v: Vector3 = (inv.basis * dir); var L := v.length(); if not (t[1] as Mesh).get_aabb().grow(0.01).intersects_ray(a, v / L): continue
		var tm: TriangleMesh = t[1].generate_triangle_mesh(); if tm == null: continue
		var k := 0.0
		for tries in 10: # behind what was cut away
			var h := tm.intersect_ray(a + v * k, v / L); if h.is_empty(): break
			var far: float = (h.position - a).length() / L; k = far + 0.0005
			if not t[3] and pl[0].dot(from + dir * far) > pl[1]: continue
			if far < best: best = far; hit = {"t": t, "face": h.face_index}
			break
	if hit.is_empty(): chosen = {}; glow.mesh = null; label.text = ""; return
	var m: Mesh = hit.t[1]; var f: int = hit.face; var s := 0
	while s < m.get_surface_count() - 1 and f >= corners(m, s)[3].size() / 3: f -= corners(m, s)[3].size() / 3; s += 1
	select(entry(hit.t[0], m, s, corners(m, s)[2][corners(m, s)[3][f * 3]].x if hit.t[3] and corners(m, s)[2] else 0.0, hit.t[3]), false, hit.t)

static func entry(part: String, mesh: Mesh, s: int, u: float, inner: bool) -> Dictionary:
	if part.begins_with("cell"): return {"title": AircraftModel.part_name(int(AircraftModel.inner_data().cells[int(part.trim_prefix("cell"))].p)), "from": "manual figures 295 to 303", "part": part, "surf": "", "id": -1}
	if not inner: return {"title": title(part), "from": "factory line drawings and the manual, see docs/04", "part": part, "surf": "", "id": -1}
	var k: String = mesh.surface_get_name(s); var nm := name_of(part, k, int(u)); return {"title": nm[0], "from": nm[1], "part": part, "surf": k, "id": int(u)}

## mark a part; from the list the camera goes there too
func select(e: Dictionary, go: bool, thing := []) -> void:
	chosen = e
	if go:
		var inner: bool = e.surf != ""; var g := group_of(e.part, inner) if not e.part.begins_with("cell") else "Armour"; shown[g] = true; if toggles.has(g): toggles[g].set_pressed_no_signal(true)
		if not inner and skin_mode and g == "Skin and paint": skin_mode = 0
		if (inner or e.part.begins_with("cell")) and shut(): skin_mode = 1
		skin_box.select(skin_mode)
		_show(0.0)
	if thing.is_empty(): for t in things(): if t[0] == e.part: thing = t; break
	if thing.is_empty(): glow.mesh = null; return
	chosen["nth"] = things().filter(func(t: Array) -> bool: return t[0] == e.part).map(func(t: Array) -> Vector3: return t[2].origin).find(thing[2].origin)
	var P := PackedVector3Array(); var N := PackedVector3Array(); var m: Mesh = thing[1]
	for s in m.get_surface_count():
		if e.surf != "" and m.surface_get_name(s) != e.surf: continue
		var c := corners(m, s); var ix: PackedInt32Array = c[3]; var vs: PackedVector3Array = c[0]; var ns: PackedVector3Array = c[1]; var uv: PackedVector2Array = c[2]; var all: bool = e.id < 0
		for i in range(0, ix.size(), 3): if all or int(uv[ix[i]].x) == e.id: for j in 3: P.append(vs[ix[i + j]] + ns[ix[i + j]] * 0.0012); N.append(ns[ix[i + j]])
	if P.is_empty(): glow.mesh = null; return
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = P; a[Mesh.ARRAY_NORMAL] = N; var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); glow.mesh = am; glow.global_transform = thing[2]; label.text = _tell(); if go: focus()

func focus() -> void:
	if glow.mesh == null: return
	var b := glow.global_transform * glow.mesh.get_aabb(); want.at = b.get_center(); want.dist = clampf(b.size.length() * 2.1, 0.25, 15.0)

func _glow() -> void:
	if glow.mesh == null: return
	var same := things().filter(func(t: Array) -> bool: return t[0] == chosen.part); var n: int = chosen.get("nth", 0); glow.visible = n >= 0 and n < same.size(); if glow.visible: glow.global_transform = same[n][2]

func _tell() -> String:
	if chosen.is_empty(): return ""
	var t := "[font_size=28][color=#ffd27a]%s[/color][/font_size]\n" % chosen.title; var s: Dictionary = sim.systems(0)
	if chosen.surf == "stress": var st := sim.stress(0); var n := st.size() / 2; if chosen.id < n: t += "Now carrying %.1f%% of what it can bear.  " % (st[chosen.id] * 100.0)
	if chosen.surf == "flow" and chosen.part == "pipes": t += {0: "%.0f °C, %.0f gallons a minute.  " % [s.cool_c, s.cool_flow], 1: "%.0f °C, %.0f gallons a minute.  " % [s.cool_in_c, s.cool_flow], 4: "%.0f °C, %.0f psi.  " % [s.oil_c, s.oil_psi], 5: "%.0f °C.  " % (s.oil_c + 28), 6: "%.0f psi.  " % s.fuel_psi, 7: "%.0f psi.  " % s.hyd_psi, 9: "%.0f psi.  " % s.o2_psi, 10: "%.1f volts.  " % s.volts}.get(chosen.id, "")
	return t + ("[font_size=17][color=#c9ced2]Source: %s[/color][/font_size]" % chosen.from if chosen.from else "")

# ---------------------------------------------------------------- the list of parts
func index() -> void:
	if _index: return
	var seen := {}; var put := func(e: Dictionary) -> void: if not seen.has(e.title): seen[e.title] = 1; _index.append(e)
	for p: String in model.parts: if not p in ["disc", "sight"] and not model.cockpit.is_ancestor_of(model.parts[p]): put.call(entry(p, null, 0, 0, false))
	var L := []; for n: String in works.m: L.append(["cam" if n == "cam2" else n, works.m[n].mesh if works.m[n] is MeshInstance3D else works.m[n].multimesh.mesh])
	for q in [["piston", works.pistons[0]], ["rod", works.rods[0]], ["valveI", works.valves[0]], ["valveE", works.valves[2]]]: L.append([q[0], q[1].multimesh.mesh])
	for q in L: for s in (q[1] as Mesh).get_surface_count():
		var ids := {}; var c := corners(q[1], s); if c[2].is_empty(): continue
		for i in range(0, c[3].size(), 3): ids[int(c[2][c[3][i]].x)] = 1
		for id in ids: put.call(entry(q[0], q[1], s, id, true))
	var C: Array = AircraftModel.inner_data().cells; for k in C.size(): if AircraftModel.inner_data().parts[C[k].p].sys in ["armour", "glass"]: put.call(entry("cell%d" % k, null, 0, 0, true))
	_index.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.title.naturalnocasecmp_to(b.title) < 0)

func _fill() -> void:
	list.clear(); var w := find.text.to_lower().split(" ", false)
	for i in _index.size():
		var t: String = _index[i].title.to_lower(); var ok := true; for x in w: ok = ok and x in t
		if ok: var k := list.add_item(_index[i].title); list.set_item_metadata(k, i)
	find.placeholder_text = "Search in %d parts" % _index.size()

## for Discord
func subject() -> String: return chosen.get("title", "")

## for the tests and pictures: the panel's choices by name
func rehearse(t: Dictionary) -> void:
	skin_mode = int(t.get("skin", "0")); cut = float(t.get("cutopen", "0")); cut_way = int(t.get("way", "0")); apart = float(t.get("apart", "0")); see_block = t.has("block"); by_load = t.has("load"); time = int(t.get("time", "0"))
	for k: String in ctl: if t.has(k): ctl[k] = float(t[k])
	for k in ["yaw", "pitch", "dist"]: if t.has("c" + k): want[k] = deg_to_rad(float(t["c" + k])) if k != "dist" else float(t.cdist)
	if t.has("cat"): var q: PackedStringArray = t.cat.split(","); want.at = Vector3(float(q[0]), float(q[1]), float(q[2]))
	if t.has("engine"): _engine(true)
	if t.has("hide"): for q in GROUPS: for h in t.hide.split(","): if q[0].to_lower().begins_with(h): shown[q[0]] = false; toggles[q[0]].set_pressed_no_signal(false)
	if ctl.gear < 1 or apart > 0: lifted = 1.0
	draw(0.0)
	if t.has("part"): for e in _index: if e.title.to_lower().begins_with(t.part.replace("_", " ").to_lower()): select(e, true); eye = want.duplicate(); break
	draw(0.0)
