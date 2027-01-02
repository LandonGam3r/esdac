class_name Hud extends Control
## Text and markers over the picture. In the cockpit the instruments do the work.
var game: Node
var font := SystemFont.new()
var msgs := []
var frame_ms := 0.0
var show_help := false
const NOTES := [["Joystick hat", "Look around"], ["Mouse wheel", "Closer, further"], ["Esc", "Menu"]]

func _ready() -> void: font.font_names = ["Bahnschrift", "Segoe UI", "DejaVu Sans"]; set_anchors_and_offsets_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_IGNORE
func say(t: String, secs := 4.0) -> void:
	for m in msgs: if m[0] == t: m[1] = secs; return
	msgs.append([t, secs]); if msgs.size() > 5: msgs.pop_front()
func tick(dt: float) -> void:
	for m in msgs: m[1] -= dt
	msgs = msgs.filter(func(m: Array) -> bool: return m[1] > 0); queue_redraw()
func t(p: Vector2, s: String, size := 20, c := Color(1, 1, 1, 0.94), al := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	draw_string_outline(font, p, s, al, w, size, 5, Color(0, 0, 0, 0.45)); draw_string(font, p, s, al, w, size, c)

func sy_(_r: Dictionary) -> bool: return not game.planes.is_empty() and game.planes[game.own].model.kind == 1
func _draw() -> void:
	if game == null or not game.flying or not game.r.has("ias"): return
	var r: Dictionary = game.r; var met: bool = game.cfg.d.units == "metric"; var y := size.y - 30.0
	if game.view != 0 or show_help:
		var sp := "%d km/h" % roundi(r.ias * 3.6) if met else "%d mph" % roundi(r.ias / 0.44704); var al := "%d m" % roundi(r.alt) if met else "%d ft" % (roundi(r.alt / 3.048) * 10)
		var hd := roundi(fposmod(rad_to_deg(r.heading), 360)) % 360; var x := 34.0
		for q in [["Speed", sp], ["Altitude", al], ["Heading", "%03d°" % hd], ["Power", "%d%%%s" % [roundi(r.throttle * 100), " WEP" if r.wep else ""]], ["Engine", "%d rpm" % (roundi(r.rpm / 10.0) * 10)], ["Manifold", "%.2f ata" % (r.map * 0.03453) if sy_(r) else "%d inHg" % roundi(r.map)], ["Load", "%.1f g" % r.g], ["Rounds", str(game.sim.ammo(game.own))] if not sy_(r) else ["MG, cannon", "%d, %d" % [game.sim.shells(game.own).x, game.sim.shells(game.own).y]]]: t(Vector2(x, y - 26), q[0], 15, Color(1, 1, 1, 0.72)); t(Vector2(x, y), q[1], 24); x += 148
	var st := []; if game.gear: st.append("Gear down")
	if game.tempo < 1.0: st.append("Time 1/%d" % roundi(1.0 / game.tempo))
	if game.flap > 0.01: st.append("Flaps %d°" % roundi(game.flap * (40 if sy_(r) else 47)))
	var sy: Dictionary = game.sim.systems(game.own); var mine: bool = game.mode != "arena"
	if mine and sy.heavy > 0 and not game.r.on_ground: st.append("Stick at his limit, %d lb" % roundi(sy.heavy))
	if mine and sy.g_worst > 0.8 and not game.r.on_ground: st.append("THE AIRFRAME IS NEAR ITS LIMIT")
	if mine and sy.horn: st.append("WHEELS ARE UP")
	if sy.mw >= 0 and r.wep: st.append("MW 50: %d l" % roundi(sy.mw) if sy.mw > 0.5 else "MW 50 EMPTY: throttle back")
	if sy.torn: st.append("NO ENGINE")
	elif sy.loose > 0.3: st.append("ENGINE LOOSE: fly gently")
	if mine and game.controls.brake > 0.1 or game.parked: st.append("Brakes")
	if game.body and game.body.get("bleeds", 0.0) > 0.02 and not game.planes[game.own].dead: st.append("You are bleeding" if mine else "He is bleeding")
	if game.autopilot: st.append("Autopilot")
	if mine and game.cfg.d.assist != 1: st.append("Flight help off" if not game.cfg.d.assist else "Light flight help")
	t(Vector2(0, y), "   ".join(st), 18, Color(1, 0.93, 0.75, 0.95), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 34)
	var my := 84.0 if mine and not game.data.page else size.y * 0.60
	for m in msgs: t(Vector2(0, my), m[0], 24, Color(1, 1, 1, clampf(m[1], 0, 1)), HORIZONTAL_ALIGNMENT_CENTER, size.x); my += 34
	if game.enemies_left >= 0: t(Vector2(34, 44), "Enemies left: %d    Shot down: %d    Hits: %d of %d" % [game.enemies_left, game.kills, game.my_hits, game.my_shots], 18)
	if game.others.on: t(Vector2(34, 44), "%s    Shot down: %d    Hits: %d of %d" % [game.others.says(), game.kills, game.my_hits, game.my_shots], 16)
	t(Vector2(0, 40), "%.0f fps" % (1000.0 / maxf(frame_ms, 0.1)), 15, Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 34)
	var cam: Camera3D = game.cam
	if game.cfg.d.markers and not game.photo:
		for a in game.planes:
			if a.id == game.own and (mine or game.view != 4) or a.gone: continue
			var p: Vector3 = a.model.global_position; var d := p.distance_to(cam.global_position); if d > 12000 or cam.is_position_behind(p): continue
			var s := cam.unproject_position(p); var c := Color(1, 0.42, 0.34) if a.team != 0 else Color(0.55, 0.80, 1.0); if a.dead: c = Color(0.8, 0.8, 0.8, 0.6)
			var h := clampf(9.0 / d * size.y, 9, 60); c.a = clampf((d - 60) / 100, 0, 0.9); var tl := s - Vector2(h, h); var k := h * 0.5
			for q in [[Vector2(0, 0), Vector2(1, 0), Vector2(0, 1)], [Vector2(2 * h, 0), Vector2(-1, 0), Vector2(0, 1)], [Vector2(0, 2 * h), Vector2(1, 0), Vector2(0, -1)], [Vector2(2 * h, 2 * h), Vector2(-1, 0), Vector2(0, -1)]]: draw_line(tl + q[0], tl + q[0] + q[1] * k, c, 1.6, true); draw_line(tl + q[0], tl + q[0] + q[2] * k, c, 1.6, true)
			var ds := ("%.1f km" % (d / 1000) if d >= 1000 else "%d m" % (roundi(d / 10) * 10)) if met else ("%.1f mi" % (d / 1609.34) if d >= 1609 else "%d yd" % (roundi(d / 9.144) * 10)); t(s + Vector2(-60, h + 18), ds, 14, c, HORIZONTAL_ALIGNMENT_CENTER, 120)
			if a.get("name", ""): t(s + Vector2(-110, -h - 8), a.name, 14, c, HORIZONTAL_ALIGNMENT_CENTER, 220)
			elif game.crew.has(a.id): t(s + Vector2(-110, -h - 8), game.crew[a.id].who.name, 14, c, HORIZONTAL_ALIGNMENT_CENTER, 220)
	if game.cfg.d.lead and game.target_id >= 0:
		var v: Vector3 = game.sim.lead_point(game.own, game.target_id)
		if v.length() < 1100:
			var g: Vector3 = cam.global_position + v
			if not cam.is_position_behind(g): draw_arc(cam.unproject_position(g), 7, 0, TAU, 24, Color(1, 0.9, 0.3, 0.95), 2.0, true)
	if game.cutaway: _inside(met)
	if game.cutaway == 1:
		var y0 := 520.0 if mine else 130.0; var x0 := 34.0 if mine else 640.0; t(Vector2(x0, y0), "Damage", 22, Color(1, 0.85, 0.5)); var any := false; var h: PackedFloat32Array = game.dmg.parts
		for i in h.size():
			if h[i] < 0.98: any = true; y0 += 26; t(Vector2(x0, y0), "%s: %s" % [game.planes[game.own].model.name_of(i), "failed" if h[i] <= 0 else "%d%%" % roundi(h[i] * 100)], 18, Color(1, 0.45, 0.35) if h[i] <= 0 else Color(1, 0.9, 0.75))
		if not any: t(Vector2(x0, y0 + 28), "Everything works", 18)
	if show_help:
		var L := []; for q in Controls.ACTIONS: L.append([game.controls.names_for(q[1]), q[2]])
		L.append_array(NOTES); var half := ceili(L.size() / 2.0); var b := Rect2(size.x / 2 - 520, 60, 1040, 25 * half + 34); draw_rect(b, Color(0.05, 0.06, 0.05, 0.86))
		for i in L.size(): var p := b.position + Vector2(26 + (i / half) * 512, 34 + (i % half) * 25); t(p, L[i][0], 16, Color(1, 0.85, 0.5)); t(p + Vector2(215, 0), L[i][1], 16)

static func figure(ci: CanvasItem, b: Dictionary, o: Vector2, k: float) -> void: ## his body, k times its usual size
	var c := func(i: int) -> Color: return Color(0.80, 0.86, 0.84, 0.9).lerp(Color(0.95, 0.10, 0.05), clampf(b.wounds[i] * 1.3, 0, 1)) if b.alive else Color(0.35, 0.35, 0.35)
	ci.draw_circle(o + Vector2(0, 2) * k, 19 * k, c.call(0)); ci.draw_line(o + Vector2(0, 40) * k, o + Vector2(0, 72) * k, c.call(1), 46 * k); ci.draw_line(o + Vector2(0, 76) * k, o + Vector2(0, 108) * k, c.call(2), 40 * k)
	for q in [[-31, -48, 36, 112, 3], [31, 48, 36, 112, 4]]: ci.draw_line(o + Vector2(q[0], 32) * k, o + Vector2(q[1], 104) * k, c.call(q[4]), 12 * k)
	ci.draw_line(o + Vector2(-12, 114) * k, o + Vector2(-17, 220) * k, c.call(5), 17 * k); ci.draw_line(o + Vector2(12, 114) * k, o + Vector2(17, 220) * k, c.call(6), 17 * k)
	for i in 7: if b.bleeding[i] > 0.03: var at: Vector2 = o + [Vector2(0, 20), Vector2(8, 56), Vector2(-6, 92), Vector2(-42, 74), Vector2(42, 74), Vector2(-15, 170), Vector2(15, 170)][i] * k; for n in 3: var f := fposmod(Time.get_ticks_msec() / 900.0 + n / 3.0, 1.0); ci.draw_circle(at + Vector2(0, f * 26) * k, (1.5 + 3.0 * b.bleeding[i]) * k, Color(0.8, 0, 0, 1 - f))

## the pilot himself: where he is hurt, how his heart beats, what arrives at his eyes and brain
var pulse := PackedFloat32Array()
func _pilot() -> void:
	var b: Dictionary = game.body; if b.is_empty(): return
	draw_rect(Rect2(20, 100, 640, 330), Color(0.03, 0.05, 0.06, 0.45)); var y := 130.0; t(Vector2(34, y), "Pilot", 24, Color(1, 0.85, 0.5)); figure(self, b, Vector2(110, 176), 1.0)
	var x := 214.0; y = 160; var line := func(yy: float, n: String, v: String, bad := false) -> void: t(Vector2(x, yy), n, 16, Color(1, 1, 1, 0.7)); t(Vector2(x + 170, yy), v, 17, Color(1, 0.5, 0.4) if bad else Color.WHITE)
	for q in [["Heart", "%d beats a minute" % roundi(b.pulse), b.pulse > 140], ["Pressure at the heart", "%d mmHg" % roundi(b.heart), b.heart < 90], ["At the eyes", "%d mmHg" % roundi(b.eyes), b.eyes < 50], ["Oxygen in the blood", "%d%%" % roundi(b.sat * 100), b.sat < 0.88], ["Breath", "%d a minute%s" % [roundi(b.breath), ", held against the load" if b.strain > 0.4 else ""], false], ["Blood", "%.1f of 5.2 litres%s" % [b.blood, ", losing %d ml a minute" % roundi(b.bleeds * 1000) if b.bleeds > 0.01 else ""], b.lost > 0.15], ["Strength", "arms %d%%, legs %d%% and %d%%" % [roundi(b.grip[0] * 100), roundi(b.grip[1] * 100), roundi(b.grip[2] * 100)], b.grip[0] < 0.6], ["Mind", "unconscious" if not b.awake else "clear" if b.mind > 0.9 else "slow: %d%%" % roundi(b.mind * 100), b.mind < 0.7]]: line.call(y, q[0], q[1], q[2]); y += 24
	# the heartbeat as a trace, and the pressure at the eyes against the lines where colour and sight go
	var ph := fposmod(b.beat, 1.0); var e := exp(-pow((ph - 0.30) / 0.018, 2)) - 0.22 * exp(-pow((ph - 0.345) / 0.02, 2)) + 0.14 * exp(-pow((ph - 0.16) / 0.035, 2)) + 0.24 * exp(-pow((ph - 0.58) / 0.055, 2)) if b.alive else 0.0
	pulse.append(e); if pulse.size() > 240: pulse = pulse.slice(pulse.size() - 240)
	var P := PackedVector2Array(); for i in pulse.size(): P.append(Vector2(x + i * 1.5, y + 34 - pulse[i] * 34))
	if P.size() > 2: draw_polyline(P, Color(0.45, 1.0, 0.6, 0.9), 1.8, true)
	y += 58; var w := 360.0; draw_rect(Rect2(x, y, w, 12), Color(0, 0, 0, 0.5)); draw_rect(Rect2(x, y, w * clampf(b.eyes / 140.0, 0, 1), 12), Color(0.9, 0.25, 0.15) if b.eyes < 20 else Color(1, 0.75, 0.3) if b.eyes < 50 else Color(0.4, 0.8, 0.6))
	for q in [[20.0, "sight goes"], [50.0, "colour goes"], [98.0, "at rest"]]: draw_line(Vector2(x + w * q[0] / 140.0, y - 3), Vector2(x + w * q[0] / 140.0, y + 15), Color.WHITE, 1.5); t(Vector2(x + w * q[0] / 140.0 + 4, y + 29), q[1], 13, Color(1, 1, 1, 0.75))

## the numbers behind the picture, as the real gauges would give them
func _inside(met: bool) -> void:
	var s: Dictionary = game.dmg.get("sys", {}); if s.is_empty(): return
	if game.cutaway == 5: _pilot(); return
	var r: Dictionary = game.r; var L := []; var bar := func(psi: float) -> String: return "%.1f bar" % (psi * 0.0689476) if met else "%.0f lb/sq in" % psi
	var w: Inside = game.planes[game.own].model.works
	match game.cutaway:
		1: L = [["Coolant", "%.0f °C in, %.0f °C out" % [s.cool_in_c, s.cool_c]], ["", "%s, boils at %.0f °C" % [bar.call(s.cool_psi), s.boil_c]], ["", "%.0f gal/min, tank %d%%" % [s.cool_flow, roundi(s.cool_level * 100)]], (["MW 50", "%d l left%s" % [roundi(s.mw), ", spraying" if s.spray else ""]] if s.mw >= 0 else ["Aftercooler", "%.0f °C, mixture %.0f to %.0f °C" % [s.after_c, s.air_c[2], s.air_c[3]]]), ["Oil", "%s, %.0f °C" % [bar.call(s.oil_psi), s.oil_c]], ["", "%.0f gal/min, tank %d%%" % [s.oil_flow, roundi(s.oil_level * 100)]], ["Fuel", "%s, %.0f gal/hour" % [bar.call(s.fuel_psi), s.fuel_flow]], ["Hydraulics", "%s, fluid %d%%" % [bar.call(s.hyd_psi), roundi(s.hyd_level * 100)]], ["Oxygen", bar.call(s.o2_psi)], ["Electricity", "%.1f V, generator %.0f A, battery %d%%" % [s.volts, s.amps, roundi(s.batt * 100)]], ["Propeller", "blades at %.0f°, between 23° and 65°" % s.blade]]
		2: L = [["Load", "%.1f g" % r.g], ["Hardest worked", _element(s.worst_at)], ["", "%d%% of its strength" % roundi(s.g_worst * 100)]]
		3: L = [["Speed", "%.0f rpm, %s" % [r.rpm, "real speed. - slows time down" if game.tempo == 1.0 else "time 1/%d" % roundi(1.0 / game.tempo)]], ["Power", "%.0f hp from the gas, %.0f hp at the shaft" % [s.indicated_hp, s.brake_hp]], ["Peak pressure", bar.call(s.peak_psi)], ["Air", "%.2f kg a second" % s.air_flow], ["Manifold", "%.1f inHg, %.0f °C" % [r.map, s.air_c[3]]], ["Blower", "%.0f, then %.0f inHg, %s gear" % [s.air_inhg[1], s.air_inhg[2], "high" if r.blower else "low"]], ["Cylinder heads", "%.0f °C" % s.head_c], ["Bearings", "%.0f °C, %d%% sound" % [s.bearing_c, roundi(s.bearing * 100)]]]
		4:
			var f: Airflow = game.planes[game.own].model.flow; if f == null or f.last.is_empty(): return
			var d := f.last; var spd := func(v: float) -> String: return "%d km/h" % roundi(v * 3.6) if met else "%d mph" % roundi(v / 0.44704)
			var kg := func(n: float) -> String: return "%d kg" % (roundi(n / 98.07) * 10) if met else "%d lb" % (roundi(n / 44.48) * 10)
			var wd: Vector3 = d.wind; L = [["Lift of the wing", "%s, %.1f times the weight" % [kg.call(d.lift), d.lift / maxf(d.weight, 1)]], ["Weight", kg.call(d.weight)], ["Pull less drag", kg.call(d.along)], ["Angle to the air", "%.1f° up, %.1f° sideways" % [rad_to_deg(d.alpha), rad_to_deg(d.beta)]], ["Flow", "attached everywhere" if d.attached > 0.85 else "breaking away: %d%% held at the worst place" % roundi(d.attached * 100)], ["Air", "%.3f kg/m³, Mach %.2f" % [d.rho, d.mach]], ["Wind", "%s from %03d°, %s %.1f m/s" % [spd.call(Vector2(wd.x, wd.z).length()), roundi(fposmod(rad_to_deg(atan2(-wd.x, wd.z)), 360)) % 360, "rising" if wd.y >= 0 else "sinking", absf(wd.y)]]]
	draw_rect(Rect2(20, 100, 700 if game.cutaway == 4 else 560, 44 + 27 * L.size() + (84 if game.cutaway == 3 else 50 if game.cutaway in [2, 4] else 0)), Color(0.03, 0.05, 0.06, 0.40))
	var y := 130.0; t(Vector2(34, y), Inside.NAMES[game.cutaway], 24, Color(1, 0.85, 0.5)); y += 34
	for l in L: t(Vector2(34, y), l[0], 17, Color(1, 1, 1, 0.7)); t(Vector2(178, y), l[1], 18); y += 27
	if game.cutaway == 3:
		var c: PackedFloat32Array = game.sim.cylinders(game.own); y += 8; t(Vector2(34, y), "Cylinders", 17, Color(1, 1, 1, 0.7))
		for i in 12: var p := Vector2(178 + (i % 6) * 40, y - 14 + (i / 6) * 28); var v := c[i * 4]; draw_rect(Rect2(p, Vector2(34, 22)), Color(0.9, 0.15, 0.08).lerp(Color(0.25, 0.62, 0.42), v)); t(p + Vector2(0, 16), "%d%s" % [i % 6 + 1, "A" if i < 6 else "B"], 13, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 34)
	if game.cutaway == 4: y += 6; t(Vector2(34, y), "Lines: yellow where the air is slow and presses, blue where it is fast and sucks.", 15); t(Vector2(34, y + 22), "Blue arrows: lift of each part, red where the flow breaks away. White: weight. Green: wind.", 15)
	if game.cutaway == 2:
		y += 10; for i in 60: var x := i / 59.0; draw_rect(Rect2(34 + i * 5, y, 5, 12), _ramp(x))
		t(Vector2(34, y + 32), "no load", 14); t(Vector2(34, y + 32), "at its limit", 14, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, 300)

static func _ramp(x: float) -> Color: x = sqrt(x); var a := Color(0.10, 0.17, 0.34); var b := Color(0.05, 0.50, 0.42); var c := Color(0.95, 0.75, 0.10); var d := Color(1.0, 0.10, 0.02); return a.lerp(b, x / 0.45) if x < 0.45 else b.lerp(c, (x - 0.45) / 0.30) if x < 0.75 else c.lerp(d, (x - 0.75) / 0.25)
static func _element(e: int) -> String:
	if e < 648: var k := e % 18; return "%s wing, %s, bay %d" % ["left" if e < 324 else "right", ["upper main spar cap", "lower main spar cap", "upper rear spar cap", "lower rear spar cap", "main spar web", "rear spar web", "upper nose skin", "upper middle skin", "upper aft skin", "lower nose skin", "lower middle skin", "lower aft skin", "upper rivets, main spar", "upper rivets, stringer", "upper rivets, rear spar", "lower rivets, main spar", "lower rivets, stringer", "lower rivets, rear spar"][k], (e % 324) / 18 + 1]
	if e >= 1144: var q := e - 1144; return "landing gear, " + (["tail wheel strut", "tail wheel fork", "tail wheel lock"][q - 12] if q >= 12 else "%s %s" % ["left" if q < 6 else "right", ["cylinder", "piston and fork", "torque links", "axle", "pivot casting", "down-lock"][q % 6]])
	if e >= 1130: var q := e - 1130; return "engine mount, %s %s" % ["left" if q % 2 == 0 else "right", ["beam at the engine", "beam to the firewall", "strut", "front rubber bushing", "rear rubber bushing", "upper bolt", "lower bolt"][q / 2]]
	if e >= 1122: return "tail, " + ["left elevator, middle hinge", "left elevator, outer hinge", "right elevator, middle hinge", "right elevator, outer hinge", "elevator horn", "rudder, lower hinge", "rudder, centre hinge", "rudder, upper hinge"][e - 1122]
	if e >= 792:
		var b := (e - 792) / 15; var fin := b >= 16; var u: Array = ["right", "left"] if fin else ["upper", "lower"]
		return "%s, %s, bay %d" % ["fin" if fin else "left tailplane" if b < 8 else "right tailplane", [u[0] + " front spar cap", u[1] + " front spar cap", u[0] + " rear spar cap", u[1] + " rear spar cap", "front spar web", "rear spar web", u[0] + " nose skin", u[0] + " skin", u[1] + " nose skin", u[1] + " skin", u[0] + " rivets", u[1] + " rivets", "rudder tube" if fin else "elevator tube", u[0] + " fabric", u[1] + " fabric"][(e - 792) % 15], (b - 16 if fin else b % 8) + 1]
	var q := e - 648; return "fuselage, %s, bay %d" % [["upper left longeron", "upper right longeron", "lower left longeron", "lower right longeron", "top skin", "right skin", "bottom skin", "left skin", "upper left rivets", "upper right rivets", "lower left rivets", "lower right rivets"][q % 12], q / 12 + 1]
