class_name Switches extends PanelContainer
## The switches and levers for starting the engine, as in the real cockpit (manual AN 01-60JE-2, p.76 of the scan).
## The bits are the same as Sw in native/core/start.hpp.
const BATT := 1
const GENR := 2
const MAGR := 4
const MAGL := 8
const FUEL := 16
const BOOST := 32
const PRIME := 64
const CRANK := 128
const MIXRUN := 256
const MIXRICH := 512
const HORNOFF := 1024
const RUNNING := BATT | GENR | MAGR | MAGL | FUEL | BOOST | MIXRUN
var game: Node
var b := {}
var said: Label
var read: Label
var lit := StyleBoxFlat.new() ## a switch that is on
var dim: StyleBoxFlat
var busy := false ## while the buttons are being set, not pressed
var shown := -1
var named := {}
var was := -1 ## whose switches these are now
## the DB 605 injects its fuel and mixes by itself: what stands here as Mixture is its quick-stop lever. It has no horn
func _whose(k: int) -> void:
	was = k; named.Mixture.text = "Stop lever" if k else "Mixture"; var q: Array = b.Mixture[1]; q[0][0].text = "Stop" if k else "Cut-off"; q[2][0].visible = k == 0; b[HORNOFF].visible = k == 0

func setup(g: Node) -> void:
	game = g; visible = false; set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT); grow_vertical = GROW_DIRECTION_BEGIN; offset_left = 30; offset_bottom = -92; offset_top = -92
	lit.bg_color = Color(0.93, 0.68, 0.23); lit.set_corner_radius_all(4); lit.content_margin_left = 8; lit.content_margin_right = 8; lit.content_margin_top = 4; lit.content_margin_bottom = 4; dim = lit.duplicate(); dim.bg_color = Color(0.16, 0.18, 0.17)
	var s := StyleBoxFlat.new(); s.bg_color = Color(0.045, 0.055, 0.05, 0.88); s.set_corner_radius_all(6); s.set_content_margin_all(14); add_theme_stylebox_override("panel", s); var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 8); add_child(v)
	read = Label.new(); read.add_theme_font_size_override("font_size", 18); v.add_child(read); var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 8); v.add_child(h); var h2 := HBoxContainer.new(); h2.add_theme_constant_override("separation", 8); v.add_child(h2)
	_flip(h, "Battery", BATT); _flip(h, "Generator", GENR); _flip(h, "Fuel", FUEL); _flip(h, "Booster pump", BOOST); _hold(h, "Prime (hold)", PRIME); _hold(h, "Starter (hold)", CRANK)
	_group(h2, "Ignition", ["Off", "Right", "Left", "Both"], [0, MAGR, MAGL, MAGR | MAGL]); _group(h2, "Mixture", ["Cut-off", "Run", "Emergency"], [0, MIXRUN, MIXRICH]); _flip(h2, "Silence horn", HORNOFF)
	said = Label.new(); said.add_theme_font_size_override("font_size", 16); said.modulate = Color(1, 0.88, 0.6); v.add_child(said)

func _btn(p: Node, t: String) -> Button:
	var q := Button.new(); q.text = t; q.focus_mode = FOCUS_NONE; q.toggle_mode = true
	for k in ["pressed", "hover_pressed"]: q.add_theme_stylebox_override(k, lit)
	for k in ["normal", "hover"]: q.add_theme_stylebox_override(k, dim)
	q.add_theme_color_override("font_pressed_color", Color(0.08, 0.06, 0.02)); q.add_theme_color_override("font_hover_pressed_color", Color(0.08, 0.06, 0.02)); p.add_child(q); return q
func _put(clear: int, on: int) -> void:
	if busy or game.sim.replay_on(): return
	var s: int = game.sim.switches(0); game.sim.set_switches(0, (s & ~clear) | on); game.snd.click()
func _flip(p: Node, t: String, bit: int) -> void: var q := _btn(p, t); b[bit] = q; q.toggled.connect(func(on: bool) -> void: _put(bit, bit if on else 0))
func _hold(p: Node, t: String, bit: int) -> void: var q := _btn(p, t); q.toggle_mode = false; q.button_down.connect(func() -> void: _put(bit, bit)); q.button_up.connect(func() -> void: _put(bit, 0))
func _group(p: Node, t: String, names: Array, vals: Array) -> void:
	var l := Label.new(); l.text = t; p.add_child(l); var all := 0; for x in vals: all |= x
	var set_ := []; for i in names.size(): var q := _btn(p, names[i]); set_.append([q, vals[i]]); q.pressed.connect(func() -> void: _put(all, vals[i]))
	b[t] = [all, set_]; named[t] = l

func over() -> bool: return visible and get_global_rect().has_point(get_global_mouse_position())

## what to do next, for someone who starts by hand
static func advice(s: Dictionary, sw: int, rpm: float) -> String:
	if s.lit > 0.6: return "Running. Warm up at 1300 rpm until the oil warms; oil pressure must pass 50 within 30 seconds." if s.oil_c < 40 else "Running and warm."
	if not s.batt_ok: return "The battery is broken."
	if not sw & BATT: return "Battery on. The generator can go on too."
	if not sw & FUEL: return "Fuel on."
	if not sw & BOOST: return "Booster pump on: 12 to 14 lb/sq in."
	if sw & (MIXRUN | MIXRICH) and rpm < 150: return "Mixture to cut-off while the engine is not firing, or it floods."
	if s.wet > 2.6: return "Flooded. Keep the starter turning with the mixture in cut-off."
	if s.wet < 0.5 and rpm < 150: return "Prime: three to four seconds when cold, one when hot."
	if sw & (MAGL | MAGR) != MAGL | MAGR: return "Ignition on Both."
	if not sw & (MIXRUN | MIXRICH) and rpm > 180: return "It fires: mixture to Run."
	return "Hold the starter. When it fires, mixture to Run."

func tick() -> void:
	if not visible: return
	if not game.flying or game.menu.visible or game.photo: visible = false; return
	var sw: int = game.sim.switches(0); var s: Dictionary = game.sim.systems(0); var met: bool = game.cfg.d.units == "metric"; var psi := func(v: float) -> String: return "%.1f bar" % (v * 0.0689476) if met else "%.0f lb/sq in" % v
	read.text = "%.0f V    %+.0f A    Fuel %s    Oil %s, %.0f °C    Coolant %.0f °C    %.0f rpm    Blades %.0f°" % [s.volts, s.batt_amps, psi.call(s.fuel_psi), psi.call(s.oil_psi), s.oil_c, s.cool_c, game.r.rpm, s.blade]
	var type: int = game.sim.kind_of(0); if type != was: _whose(type)
	var auto: String = game.sim.engine_says(); said.text = "Automatic start: " + auto if auto and not auto.begins_with("Mixture to idle") else auto if auto else advice(s, sw, game.r.rpm)
	if type: said.text = said.text.replace("mixture to cut-off", "stop lever to Stop").replace("Mixture to cut-off", "Stop lever to Stop").replace("mixture in cut-off", "stop lever on Stop").replace("mixture to run", "stop lever to Run").replace("mixture to Run", "stop lever to Run").replace("Mixture to idle cut-off", "Stop lever to Stop").replace("12 to 14 lb/sq in", "about 11 lb/sq in")
	if sw == shown: return
	shown = sw; busy = true
	for k in b:
		if k is int: b[k].button_pressed = sw & k != 0
		else: for q in b[k][1]: q[0].button_pressed = sw & b[k][0] == q[1]
	busy = false
