class_name DataView extends Control
## The data overlay: the real sums of this moment with their numbers filled in, for the aircraft that is followed.
## Page 1 air and forces, 2 engine and structure, 3 what the computer pilot sees and decides. Values come from the simulation, 12 times a second.
var game: Node
var page := 0
var ph := {}
var sy := {}
var mi := {}
var bd := {}
var t := 0.0
var hist := {} ## name -> values, for the small graphs
const W := 650.0

func setup(g: Node) -> void: game = g; set_anchors_and_offsets_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_IGNORE; draw.connect(_paint)
func next() -> void: page = (page + 1) % 4; hist.clear(); t = 9
func tick(dt: float) -> void:
	visible = page > 0 and game.flying and not game.menu.visible and not game.map.visible and not game.photo; if not visible or game.planes.is_empty(): return
	t += dt; if t > 1.0 / 12: t = 0; take()
	queue_redraw()
func take() -> void:
	var id: int = game.own; ph = game.sim.physics(id); sy = game.sim.systems(id); mi = game.sim.mind(id); bd = game.sim.body(id)
	for q in [["ps", ph.get("ps", 0.0)], ["g", game.r.get("g", 1.0)], ["hp", game.r.get("hp", 0.0)], ["range", mi.get("range", 0.0)], ["energy", ph.get("energy", 0.0)]]:
		var a: PackedFloat32Array = hist.get(q[0], PackedFloat32Array()); a.append(q[1]); if a.size() > 150: a = a.slice(a.size() - 150)
		hist[q[0]] = a

func _paint() -> void:
	if ph.is_empty(): return
	var met: bool = game.cfg.d.units == "metric"; var h: Hud = game.hud; var x := size.x - W - 20; var y := 70.0; var lines := []; var r: Dictionary = game.r
	var kn := func(v: float) -> String: return "%.1f kN" % (v / 1000) if met else "%s lbf" % Presence.commas(roundi(v / 4.44822))
	var sp := func(v: float) -> String: return "%.0f m/s" % v
	match page:
		1:
			lines = [["Air and forces", ""], ["Dynamic pressure", "½ρV² = ½ · %.3f · %.0f² = %.0f N/m²" % [ph.rho, ph.V, ph.q]], ["Lift of the wing", "q · S · CL = %.0f · %.1f · %.3f = %s" % [ph.q, ph.area, ph.CL, kn.call(ph.lift)]], ["Drag", "q · S · CD = %.0f · 22.3 · %.4f = %s" % [ph.q, ph.CD, kn.call(ph.drag)]], ["Pull", "propeller %s + exhaust %s" % [kn.call(ph.thrust), kn.call(ph.jet)]], ["Weight", "m · g = %.0f · 9.81 = %s" % [ph.mass, kn.call(ph.weight)]], ["Tail", "%s %s" % [kn.call(absf(ph.tail)), "up" if ph.tail > 0 else "down"]], ["Load", "lift and tail against weight: %.2f g, at most %.1f g at this speed" % [r.g, ph.top_g]],
				["Spare power", "(pull − drag) · V / weight = %+.1f m/s of climb" % ph.ps, "ps"], ["Energy height", "h + V²/2g = %.0f m" % ph.energy, "energy"], ["Turn", "%.1f° a second, radius %s" % [rad_to_deg(ph.turn), "%.0f m" % ph.radius if ph.radius < 20000 else "almost straight"]], ["Angles", "to the air %.1f° up, %.1f° sideways; flow %s" % [rad_to_deg(ph.alpha), rad_to_deg(ph.beta), "attached" if ph.attached > 0.85 else "breaking away (%d%% left)" % roundi(ph.attached * 100)]], ["Rates", "roll %.0f, pitch %.0f, yaw %.0f degrees a second" % [rad_to_deg(ph.p), rad_to_deg(ph.pitch_rate), rad_to_deg(ph.r)]], ["Mach, Reynolds", "Mach %.3f, Reynolds %.1f million" % [ph.mach, ph.reynolds / 1e6]]]
		2:
			lines = [["Engine and structure", ""], ["Power", "torque · speed = %.0f Nm · %.0f rpm = %.0f hp" % [sy.brake_hp * 745.7 / maxf(1, r.rpm * TAU / 60), r.rpm, sy.brake_hp], "hp"], ["Manifold", "%.1f inHg, supercharger in %s gear" % [r.map, "high" if r.blower else "low"]], ["In the cylinders", "highest pressure %.0f lb/sq in (%.0f bar), head %.0f °C" % [sy.peak_psi, sy.peak_psi * 0.0689, sy.head_c]], ["Air taken in", "%.2f kg/s" % sy.air_flow], ["Propeller", "pull · V / power = %.0f%%; blades at %.0f°" % [ph.prop_eff * 100, rad_to_deg(sy.blade) if absf(sy.blade) < 3 else sy.blade]], ["Gyroscope", "%.0f Nm against the turn" % ph.gyro], ["Coolant", "%.0f °C at %.0f gal/min, boils at %.0f °C" % [sy.cool_c, sy.cool_flow, sy.boil_c]], ["Oil", "%.0f lb/sq in, %.0f °C, %.0f gal/min" % [sy.oil_psi, sy.oil_c, sy.oil_flow]], ["Fuel", "%.0f gallons an hour" % sy.fuel_flow], ["Structure", "hardest worked element at %.0f%% of its strength" % (sy.g_worst * 100)], ["Load", "%.2f g" % r.g, "g"],
				["Pilot", "heart %d, at the eyes %d mmHg, oxygen %d%%" % [roundi(bd.pulse), roundi(bd.eyes), roundi(bd.sat * 100)]], ["Solved", "240 times a second, with 20 lifting sections"]]
		3:
			if mi.is_empty(): lines = [["The pilot's mind", ""], ["", "You are flying this one yourself. Watch a battle between computer pilots to see how they decide."]]
			else:
				var tg: int = mi.target; var nm: String = game.arena.name_of(tg) if tg >= 0 and game.mode == "arena" else ("you" if tg == 0 else game.crew[tg].who.name if game.crew.has(tg) else "aircraft %d" % tg) if tg >= 0 else "nobody"; var T: PackedFloat32Array = mi.tips; var v: Vector3 = mi.want; var miss := rad_to_deg((game.sim.basis(game.own) * Vector3.FORWARD).angle_to(v)) if v.length() > 0.1 else 0.0
				lines = [["What he decides", ""], ["Doing", "%s%s" % [mi.mode, ". " + mi.rule if mi.rule else ""]], ["Watching", nm]]
				if tg >= 0: lines.append_array([["Distance", "%.0f m, closing at %.0f m/s" % [mi.range, mi.closing], "range"], ["Angles", "%.0f° off his nose; sees the other's %s (%.0f°)" % [rad_to_deg(mi.off), "tail" if mi.aspect < 0.8 else "side" if mi.aspect < 2.3 else "nose", rad_to_deg(mi.aspect)]], ["Energy", "%+.0f m of height against the other" % mi.energy], ["Bullet needs", "%.2f s to get there, so he aims ahead" % mi.flight if mi.range < 1100 else "too far to shoot"]])
				lines.append_array([["Wants", "to turn %.1f° and pull at most %.1f g, throttle %d%%" % [miss, mi.g_max, roundi(mi.throttle * 100)]], ["Trigger", "FIRE" if mi.fire else "waits"], ["Pull-out needs", "%.0f m; he has %.0f m" % [mi.need, r.agl]], ["Character", "quick %d%%, steady %d%%, takes g %d%%, today %s" % [roundi(mi.quick * 100), roundi(mi.steady * 100), roundi(mi.tough * 100), "bold" if mi.bold > 0.33 else "careful" if mi.bold < -0.33 else "calm"]]])
				if mi.learned: lines.append(["Learned brain adds", "side %+.2f, up %+.2f, throttle %+.2f, g %+.2f, trigger %+.2f" % [T[0], T[1], T[2], T[3], T[4]]])
	var hh := 40.0 + 27.0 * (lines.size() - 1) + (112 if page == 1 else 14); draw_rect(Rect2(x - 14, y - 32, W + 20, hh), Color(0.03, 0.05, 0.06, 0.62)); h_text(Vector2(x, y), lines[0][0] + ("" if game.own == 0 and game.mode != "arena" else ": " + game.arena.name_of(game.own)), 21, Color(1, 0.85, 0.5)); y += 29
	for i in range(1, lines.size()):
		var q: Array = lines[i]; h_text(Vector2(x, y), q[0], 15, Color(1, 1, 1, 0.65)); h_text(Vector2(x + 168, y), q[1], 15, Color(1, 0.45, 0.35) if q[1] == "FIRE" else Color.WHITE); if q.size() > 2: _graph(q[2], Rect2(x + W - 92, y - 14, 88, 18))
		y += 27
	if page == 1: _controls(x, y)
	if page == 3 and not mi.is_empty(): _sightline()
	if page == 1: _arrows()

func h_text(p: Vector2, s: String, z: int, c: Color) -> void: var f: Font = game.hud.font; draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, z, 4, Color(0, 0, 0, 0.5)); draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, z, c)
func _graph(k: String, b: Rect2) -> void:
	var a: PackedFloat32Array = hist.get(k, PackedFloat32Array()); if a.size() < 3: return
	var lo := a[0]; var hi := a[0]
	for v in a: lo = minf(lo, v); hi = maxf(hi, v)
	if hi - lo < 1e-3: hi = lo + 1
	var P := PackedVector2Array(); for i in a.size(): P.append(b.position + Vector2(b.size.x * i / 149.0, b.size.y * (1 - (a[i] - lo) / (hi - lo))))
	draw_polyline(P, Color(0.5, 0.95, 0.7, 0.9), 1.4, true)

## what is asked, what the arm can hold, and what the surface does
func _controls(x: float, y: float) -> void:
	var c: PackedFloat32Array = ph.controls; var st: Vector3 = ph.stick
	for i in 3:
		var yy := y + i * 26; var bx := x + 168; var w := 220.0; h_text(Vector2(x, yy), ["Ailerons", "Elevator", "Rudder"][i], 15, Color(1, 1, 1, 0.65)); draw_rect(Rect2(bx, yy - 11, w, 10), Color(0, 0, 0, 0.5)); var hold := clampf(c[i * 4 + 2], 0, 1); draw_rect(Rect2(bx + w / 2 * (1 - hold), yy - 11, w * hold, 10), Color(1, 1, 1, 0.16)) # the light part: what an arm or leg can hold at this speed
		var d := clampf(c[i * 4 + 1], -1, 1) * w / 2; draw_rect(Rect2(bx + w / 2 + minf(d, 0), yy - 11, absf(d), 10), Color(0.4, 0.8, 1.0)); if ph.mode != 1: draw_circle(Vector2(bx + w / 2 + clampf(st[i], -1, 1) * w / 2, yy - 6), 4, Color(1, 0.8, 0.25))
		h_text(Vector2(bx + w + 12, yy), "%+.1f°%s" % [c[i * 4 + 3], (", %d lb" % roundi(ph.pounds[i * 2])) + ("" if hold > 0.99 else " of %d, no further than %d%%" % [roundi(ph.pounds[i * 2 + 1]), roundi(hold * 100)])], 15, Color.WHITE)

## forces drawn on the aircraft itself
func _arrows() -> void:
	if game.view == 0: return
	var cam: Camera3D = game.cam; var m: AircraftModel = game.planes[game.own].model; var o := m.global_position; if cam.is_position_behind(o): return
	var b := m.global_basis; var v: Vector3 = game.sim.velocity(game.own); var f := v.normalized(); var up := (b.y - f * b.y.dot(f)).normalized(); var k := 0.00009
	for q in [["lift", up * ph.lift * k, Color(0.35, 0.8, 1)], ["weight", Vector3.DOWN * ph.weight * k, Color.WHITE], ["pull", f * (ph.thrust + ph.jet) * k * 3, Color(0.5, 1, 0.5)], ["drag", -f * ph.drag * k * 3, Color(1, 0.5, 0.35)]]:
		var e: Vector3 = o + q[1]; if cam.is_position_behind(e) or q[1].length() < 0.3: continue
		var a := cam.unproject_position(o); var c := cam.unproject_position(e); draw_line(a, c, q[2], 3, true); var d := (c - a).normalized(); var s := Vector2(-d.y, d.x); draw_colored_polygon(PackedVector2Array([c + d * 9, c - d * 3 + s * 6, c - d * 3 - s * 6]), q[2]); h_text(c + d * 14 + Vector2(6, 5), q[0], 14, q[2])

## from the pilot to where he wants to go, and to whom he watches
func _sightline() -> void:
	var cam: Camera3D = game.cam; var o: Vector3 = game.planes[game.own].model.global_position; var tg: int = mi.target
	if game.view != 0 and not cam.is_position_behind(o):
		var e := o + (mi.want as Vector3) * 60.0; if not cam.is_position_behind(e): draw_dashed_line(cam.unproject_position(o), cam.unproject_position(e), Color(1, 0.85, 0.3, 0.9), 2, 8); h_text(cam.unproject_position(e) + Vector2(8, 4), "wants to go here", 14, Color(1, 0.85, 0.3))
	if tg >= 0 and not game.planes[tg].gone:
		var q: Vector3 = game.planes[tg].model.global_position; if not cam.is_position_behind(q): var p := cam.unproject_position(q); draw_arc(p, 16, 0, TAU, 28, Color(1, 0.4, 0.3), 2, true); if game.view != 0 and not cam.is_position_behind(o): draw_line(cam.unproject_position(o), p, Color(1, 0.4, 0.3, 0.45), 1.5, true)
