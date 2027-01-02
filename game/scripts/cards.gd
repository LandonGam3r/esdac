class_name Cards extends Control
## Moving telemetry for Discord: what the instruments did in the same past that the clips show. Flat drawing, so it costs the graphics card next to nothing.
## The corner at the bottom right stays empty on every card: Discord lays its small picture there (from about 134 of 192 units)
const KINDS := ["instruments", "duel", "load", "forces", "engine", "around", "energy", "pilot", "mind", "controls", "cylinders", "systems", "weather"]
const TITLE := {"instruments": "Instruments", "load": "Load on the airframe", "engine": "Engine", "around": "Around the aircraft", "pilot": "The pilot", "forces": "Forces", "energy": "Energy", "controls": "Hands and feet", "cylinders": "In the cylinders", "systems": "Systems", "weather": "The air here", "duel": "The opponent", "mind": "What he decides"}
const BACK := Color(0.035, 0.055, 0.075)
const LINE := Color(0.25, 0.68, 0.80)
const WARM := Color(0.96, 0.66, 0.16)
const RED := Color(1.0, 0.36, 0.28)
var kind := ""
var s := {} ## the moment that is drawn: Clips._look
var trace := [] ## time, g, speed, height, airframe load, pulse of the last seconds
var metric := true
var font: Font
var k := 1.0 ## size of a unit; the card is 192 units wide

## which cards make sense for this moment
static func fitting(m: Dictionary) -> Array:
	return KINDS.filter(func(q: String) -> bool:
		match q:
			"pilot": return not m.get("body", {}).is_empty() and m.r[5] > 30.0
			"around": return m.p.size() > 1
			"load", "instruments", "forces", "energy", "controls": return m.r[5] > 15.0 and not m.get("ph", {}).is_empty()
			"duel": return not m.get("foe", {}).is_empty()
			"mind": return not m.get("mind", {}).is_empty()
			"weather": return m.has("wind") and m.r[5] > 15.0
			"cylinders": return m.r[6] > 300.0
		return not m.get("sys", {}).is_empty())

func words(t: String, at: Vector2, px: float, c := Color.WHITE, mid := true) -> void:
	var n := maxi(6, int(px * k)); var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x if mid else 0.0; draw_string(font, at * k - Vector2(w / 2, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, n, c)
func seg(a: Vector2, b: Vector2, c: Color, w := 2.0) -> void: draw_line(a * k, b * k, c, w * k, true)
func ring(c: Vector2, r: float, a: float, b: float, col: Color, w := 3.0) -> void: draw_arc(c * k, r * k, a, b, 48, col, w * k, true)
static func heat(x: float) -> Color: return LINE.lerp(WARM, x * 2.0) if x < 0.5 else WARM.lerp(RED, x * 2.0 - 1.0) ## blue, amber, red
func number(title: String, v: String, unit: String, at: Vector2, c := Color.WHITE) -> void: words(v, at, 25 if v.length() < 4 else 19, c); words(title + (" " + unit if unit else ""), at + Vector2(0, 13), 11, Color(1, 1, 1, 0.62))
## a dial from -135 to +135 degrees, straight up in the middle
func dial(c: Vector2, r: float, v: float, lo: float, hi: float, red: float, title: String, text: String) -> void:
	var at := func(x: float) -> float: return -PI * 1.25 + clampf((x - lo) / (hi - lo), 0, 1) * PI * 1.5
	ring(c, r, at.call(lo), at.call(hi), Color(1, 1, 1, 0.18), 4); ring(c, r, at.call(lo), at.call(v), RED if v > red else LINE, 4); if red < hi: ring(c, r + 4.5, at.call(red), at.call(hi), RED, 2)
	for i in 7: var d := Vector2.from_angle(at.call(lo + (hi - lo) * i / 6.0)); seg(c + d * (r - 7), c + d * (r - 3), Color(1, 1, 1, 0.6), 1.5)
	var n := Vector2.from_angle(at.call(v)); seg(c - n * r * 0.15, c + n * (r - 9), Color.WHITE, 3); draw_circle(c * k, 4.0 * k, Color.WHITE); words(text, c + Vector2(0, r * 0.62), 20); words(title, c + Vector2(0, r * 0.62 + 13), 11, Color(1, 1, 1, 0.62))
func bar(y: float, title: String, v: float, lo: float, hi: float, text: String, bad: bool) -> void:
	words(title, Vector2(10, y), 12, Color(1, 1, 1, 0.7), false); var x0 := 66.0; var w := 74.0; draw_rect(Rect2(x0 * k, (y - 8) * k, w * k, 7 * k), Color(1, 1, 1, 0.13)); draw_rect(Rect2(x0 * k, (y - 8) * k, w * k * clampf((v - lo) / (hi - lo), 0, 1), 7 * k), RED if bad else LINE); words(text, Vector2(145, y), 11.5, RED if bad else Color.WHITE, false)
func plot(box: Rect2, i: int, lo: float, hi: float, c: Color) -> void:
	var P := PackedVector2Array(); var now: float = s.t
	for q in trace: var x: float = 1.0 - (now - q[0]) / 20.0; if x >= 0: P.append((box.position + Vector2(x * box.size.x, box.size.y * (1.0 - clampf((q[i] - lo) / (hi - lo), 0, 1)))) * k)
	if P.size() > 1: draw_polyline(P, c, 2.0 * k, true); draw_circle(P[-1], 3.2 * k, c)

func _draw() -> void:
	if kind == "" or s.is_empty(): return
	k = size.x / 192.0; if kind == "mini": _mini(); return
	draw_rect(Rect2(Vector2.ZERO, size), BACK); call("_" + kind)
	words(TITLE[kind] + ("" if s.tempo == 1.0 else ", %d times slower" % roundi(1.0 / s.tempo)), Vector2(96, 15), 12, WARM)

func _speed() -> Array: var v: String = Presence.speed(s.r[0], metric); return [v.get_slice(" ", 0), v.get_slice(" ", 1)]
func _height() -> Array: var v: String = Presence.height(s.r[1], metric); return [v.get_slice(" ", 0), v.get_slice(" ", 1)]
func _instruments() -> void:
	var c := Vector2(96, 82); var R := 60.0; var roll: float = s.att[0]; var pitch: float = s.att[1]; var up := Vector2(sin(-roll), -cos(-roll)) * -1.0; up = Vector2(-sin(roll), -cos(roll)); var side := Vector2(-up.y, up.x); var d := clampf(pitch * 52.0, -R * 0.96, R * 0.96); var m := c - up * d; var half := sqrt(maxf(0.0, R * R - d * d))
	draw_circle(c * k, R * k, Color(0.16, 0.42, 0.66)); var P := PackedVector2Array(); var a0 := (m + side * half - c).angle(); var a1 := (m - side * half - c).angle(); var sweep := fposmod(a1 - a0, TAU); if Vector2.from_angle(a0 + sweep / 2).dot(up) > 0: sweep -= TAU
	for i in 41: P.append((c + Vector2.from_angle(a0 + sweep * i / 40.0) * R) * k)
	if half > 1.0: draw_colored_polygon(P, Color(0.36, 0.26, 0.14)); seg(m - side * half, m + side * half, Color.WHITE, 2)
	for q in [-40, -20, 20, 40]: var y := c - up * (pitch - deg_to_rad(q)) * 52.0; if y.distance_to(c) < R * 0.72: seg(y - side * 11, y + side * 11, Color(1, 1, 1, 0.75), 1.5)
	ring(c, R, 0, TAU, Color(1, 1, 1, 0.8), 2); seg(c - Vector2(30, 0), c - Vector2(10, 0), WARM, 3.5); seg(c + Vector2(10, 0), c + Vector2(30, 0), WARM, 3.5); draw_circle(c * k, 3 * k, WARM)
	var v := _speed(); var h := _height(); number("km/h" if metric else "mph", v[0], "", Vector2(34, 172)); number("m" if metric else "ft", h[0], "", Vector2(98, 172)); words("%.1f g" % s.r[2], Vector2(21, 42), 15, RED if s.r[2] > 6 else Color.WHITE); words("%03d°" % posmod(roundi(rad_to_deg(s.att[2])), 360), Vector2(170, 124), 13, WARM)
func _load() -> void:
	var w: float = s.sys.get("g_worst", 0.0) if s.get("sys", {}) else 0.0; var c := Vector2(96, 62); var up := Vector2(-sin(s.att[0]), -cos(s.att[0])); var side := Vector2(-up.y, up.x); var col := heat(smoothstep(0.50, 0.95, w)); var P := PackedVector2Array()
	for i in 17: var x := (i - 8) / 8.0; P.append((c + side * x * 42 + up * (x * x * (2.5 + clampf(s.r[2], -4, 10) * 1.3) - 1)) * k) # the wings bend with the load
	draw_polyline(P, col, 5 * k, true); draw_circle(c * k, 7 * k, col); seg(c, c + up * 16, col, 3.5); seg(c + up * 9 - side * 14, c + up * 9 + side * 14, col, 2.5)
	words("%.1f g" % s.r[2], Vector2(52, 124), 30); words("%d%%" % roundi(w * 100), Vector2(142, 124), 30, col); words("of its limit", Vector2(142, 137), 11, Color(1, 1, 1, 0.62)); var box := Rect2(10, 144, 122, 40); draw_rect(Rect2(box.position * k, box.size * k), Color(1, 1, 1, 0.06)); seg(Vector2(10, 177), Vector2(132, 177), Color(1, 1, 1, 0.25), 1); plot(box, 1, -1.5, 8.0, WARM)
func _engine() -> void:
	var q: Dictionary = s.sys; var one: bool = s.kind == 1; dial(Vector2(50, 66), 36, s.r[6], 0, 3600, 2900 if one else 3050, "rpm", "%d" % (roundi(s.r[6] / 10.0) * 10))
	if one: var ata: float = s.boost / 28.96; dial(Vector2(142, 66), 36, ata, 0.4, 2.0, 1.82, "ata", "%.2f" % ata)
	else: dial(Vector2(142, 66), 36, s.boost, 10, 75, 67.5, "inHg", "%d" % roundi(s.boost))
	bar(128, "Power", q.brake_hp, 0, 2000 if one else 1720, "%d hp" % maxi(0, roundi(q.brake_hp)), false)
	for z in [["Coolant", "%d°" % roundi(q.cool_c), q.cool_c > 118], ["Oil", "%d°" % roundi(q.oil_c), q.oil_c > 105], ["Oil psi", "%d" % roundi(q.oil_psi), q.oil_psi < 50]]: var x: float = 26.0 + 42.0 * ["Coolant", "Oil", "Oil psi"].find(z[0]); words(z[1], Vector2(x, 162), 19, RED if z[2] else Color.WHITE); words(z[0], Vector2(x, 176), 10.5, Color(1, 1, 1, 0.62))
func _around() -> void:
	var c := Vector2(90, 98); var me: Array = s.p[s.own]; var far := 400.0
	for a in s.p: if not a[9] and not a[8]: far = maxf(far, Vector2(a[0].x - me[0].x, a[0].z - me[0].z).length() * 1.15)
	far = minf(far, 6000.0); var step_ := 200.0 if far < 900 else 500.0 if far < 2200 else 1000.0 if far < 4500 else 2000.0; var f: Vector3 = -me[1].z; var turn := atan2(f.x, -f.z); var z := 74.0 / far
	for i in range(1, 6): if i * step_ * z < 78: ring(c, i * step_ * z, 0, TAU, Color(1, 1, 1, 0.16), 1); if i == 1: words("%s" % Presence.height(step_, metric), c + Vector2(0, -step_ * z - 3), 10, Color(1, 1, 1, 0.5))
	for i in s.p.size():
		var a: Array = s.p[i]; if a[8]: continue
		var p := Vector2(a[0].x - me[0].x, a[0].z - me[0].z).rotated(-turn) * z; if p.length() > 80: p = p.normalized() * 80
		var h: Vector3 = -a[1].z; var n := Vector2(h.x, h.z).rotated(-turn).normalized(); var t := Vector2(-n.y, n.x); var col := Color(1, 1, 1, 0.3) if a[9] else Color.WHITE if i == s.own else LINE if s.team[i] == s.team[s.own] else RED; var q := c + p; var b := 8.0 if i == s.own else 7.0
		draw_colored_polygon(PackedVector2Array([(q + n * b) * k, (q - n * b * 0.7 + t * b * 0.65) * k, (q - n * b * 0.3) * k, (q - n * b * 0.7 - t * b * 0.65) * k]), col)
		if i != s.own and not a[9]: var dh: float = a[0].y - me[0].y; if absf(dh) > 60: words("▲" if dh > 0 else "▼", q + Vector2(0, -9), 9, col)
func _pilot() -> void:
	var b: Dictionary = s.body; Hud.figure(self, b, Vector2(34, 28) * k, 0.45 * k); var y := 46.0
	for q in [["Heart", "%d" % roundi(b.pulse), b.pulse > 140], ["At the eyes", "%d" % roundi(b.eyes), b.eyes < 50], ["Oxygen", "%d%%" % roundi(b.sat * 100), b.sat < 0.88], ["Load", "%.1f g" % s.r[2], s.r[2] > 6]]: words(q[0], Vector2(74, y), 12, Color(1, 1, 1, 0.65), false); words(q[1], Vector2(146, y), 15, RED if q[2] else Color.WHITE, false); y += 21
	if not b.alive: return
	var P := PackedVector2Array(); var ph := fposmod(b.beat, 1.0)
	for i in 81: var x := i / 80.0; P.append(Vector2(8 + x * 124, 168 - 30 * (exp(-pow((x - 0.30) / 0.018, 2)) - 0.22 * exp(-pow((x - 0.345) / 0.02, 2)) + 0.14 * exp(-pow((x - 0.16) / 0.035, 2)) + 0.24 * exp(-pow((x - 0.58) / 0.055, 2)))) * k)
	draw_polyline(P, Color(0.45, 1.0, 0.6, 0.6), 2 * k, true); draw_circle(P[clampi(int(ph * 80), 0, 80)], 4.5 * k, Color(0.7, 1.0, 0.8))

## ---- more of the numbers that the data overlay shows, as pictures
func kn(v: float) -> String: return "%.1f kN" % (v / 1000.0) if metric else "%s lb" % Presence.commas(roundi(v / 4.44822 / 10.0) * 10)
func arrow(a: Vector2, d: Vector2, c: Color, w := 4.0) -> void:
	if d.length() < 2.0: return
	var b := a + d; var n := d.normalized(); var t := Vector2(-n.y, n.x); seg(a, b - n * 6, c, w); draw_colored_polygon(PackedVector2Array([b * k, (b - n * 9 + t * 5) * k, (b - n * 9 - t * 5) * k]), c)
func side_view(c: Vector2, pitch: float, z := 1.0) -> void: ## the aircraft from its left side
	var P := PackedVector2Array(); for q in [[-30, 1], [-26, -4], [-8, -6], [-2, -11], [7, -10], [14, -5], [30, -3], [34, -14], [39, -14], [37, 1], [10, 5], [-22, 6]]: P.append((c + Vector2(q[0], q[1]).rotated(-pitch) * z) * k)
	draw_colored_polygon(P, Color(0.75, 0.80, 0.84))
func _forces() -> void:
	var q: Dictionary = s.ph; var c := Vector2(96, 84); var z: float = 62.0 / maxf(maxf(absf(q.lift), q.weight), 2e4); var pi_: float = s.att[1]; var fwd := Vector2(-cos(pi_), -sin(pi_)); var up := Vector2(-sin(pi_) * -1.0, -cos(pi_)); up = Vector2(fwd.y * -1.0, fwd.x) # lift stands on the path, weight hangs straight down
	if up.y > 0: up = -up
	side_view(c, -pi_); arrow(c + up * 8, up * q.lift * z, LINE); arrow(c + Vector2(0, 7), Vector2(0, 1) * q.weight * z * 0.9, WARM); arrow(c + fwd * 32, fwd * clampf((q.thrust + q.jet) * z * 2.5, 3, 50), Color(0.5, 0.95, 0.6)); arrow(c - fwd * 38, -fwd * clampf(q.drag * z * 2.5, 3, 50), RED)
	var i := 0; for w in [["Lift", q.lift, LINE], ["Weight", q.weight, WARM], ["Pull", q.thrust + q.jet, Color(0.5, 0.95, 0.6)], ["Drag", q.drag, RED]]: var at := Vector2(8 + 64 * (i % 2), 160 + 22 * (i / 2)); words(w[0], at - Vector2(0, 10), 10, w[2], false); words(kn(w[1]), at, 12.5, Color.WHITE, false); i += 1
func _energy() -> void:
	var q: Dictionary = s.ph; var up_: bool = q.ps >= 0; words(("%+.0f m/s" % q.ps) if metric else ("%+d ft/min" % (roundi(q.ps * 196.85 / 50.0) * 50)), Vector2(96, 46), 25, Color(0.5, 0.95, 0.6) if up_ else RED); words("gaining energy" if up_ else "spending energy", Vector2(96, 60), 11, Color(1, 1, 1, 0.62))
	var box := Rect2(10, 70, 172, 56); draw_rect(Rect2(box.position * k, box.size * k), Color(1, 1, 1, 0.06)); var lo := 1e9; var hi := -1e9; var l2 := 1e9; var h2 := -1e9
	for w in trace: lo = minf(lo, w[3]); hi = maxf(hi, w[3]); l2 = minf(l2, w[2]); h2 = maxf(h2, w[2])
	plot(box, 3, lo - 20, maxf(hi, lo + 100) + 20, LINE); plot(box, 2, l2 - 3, maxf(h2, l2 + 15) + 3, WARM); words("height", Vector2(14, 138), 11, LINE, false); words("speed", Vector2(56, 138), 11, WARM, false)
	words("Energy height", Vector2(10, 158), 11, Color(1, 1, 1, 0.62), false); words(Presence.height(q.energy, metric), Vector2(10, 174), 15, Color.WHITE, false); words("Turn", Vector2(92, 158), 11, Color(1, 1, 1, 0.62), false); words("%.0f°/s" % rad_to_deg(q.turn), Vector2(92, 174), 15, Color.WHITE, false)
func _controls() -> void:
	var q: Dictionary = s.ph; var c: PackedFloat32Array = q.controls; var o := Vector2(58, 80); var R := 44.0; draw_rect(Rect2((o - Vector2(R, R)) * k, Vector2(R, R) * 2 * k), Color(1, 1, 1, 0.07)); var hx := clampf(c[2], 0.05, 1); var hy := clampf(c[6], 0.05, 1); draw_rect(Rect2((o - Vector2(R * hx, R * hy)) * k, Vector2(R * hx, R * hy) * 2 * k), Color(1, 1, 1, 0.09)) # the lighter field: what an arm can hold at this speed
	seg(o - Vector2(R, 0), o + Vector2(R, 0), Color(1, 1, 1, 0.2), 1); seg(o - Vector2(0, R), o + Vector2(0, R), Color(1, 1, 1, 0.2), 1); var d := o + Vector2(clampf(c[1], -1, 1), clampf(c[5], -1, 1)) * R; seg(o, d, LINE, 2.5); draw_circle(d * k, 6.5 * k, WARM)
	var y := 150.0; var x := clampf(c[9], -1, 1); draw_rect(Rect2(14 * k, (y - 5) * k, 88 * k, 8 * k), Color(1, 1, 1, 0.09)); draw_rect(Rect2((58 + minf(x, 0) * 44) * k, (y - 5) * k, absf(x) * 44 * k, 8 * k), WARM); words("pedals", Vector2(58, y + 17), 11, Color(1, 1, 1, 0.62))
	var i := 0; for w in [["Ailerons", "%+.0f°, %d lb" % [c[3], roundi(q.pounds[0])], c[2] < 0.97], ["Elevator", "%+.0f°, %d lb" % [c[7], roundi(q.pounds[2])], c[6] < 0.97], ["Rudder", "%+.0f°, %d lb" % [c[11], roundi(q.pounds[4])], c[10] < 0.97], ["Throttle", "%d%%" % roundi(s.thr * 100), false]]: words(w[0], Vector2(112, 42 + i * 25), 10.5, Color(1, 1, 1, 0.62), false); words(w[1], Vector2(112, 55 + i * 25), 13.5, WARM if w[2] else Color.WHITE, false); i += 1
func _cylinders() -> void:
	var q: Dictionary = s.sys; var th: float = fposmod(s.t * clampf(s.r[6] / 2600.0, 0.3, 1.3) * 300.0, 720.0) # slowed down a hundred times or so: at true speed the eye would see nothing
	var order := [0, 7, 4, 9, 2, 11, 5, 6, 1, 10, 3, 8] # both engines fire evenly, one cylinder every 60 degrees
	for i in 12:
		var bank := i / 6; var x := 22.0 + (i % 6) * 29.5; var y := 40.0 + bank * 52.0; var a := fposmod(th - order.find(i) * 60.0, 720.0); var fire := exp(-a / 46.0) if a < 180 else 0.0; var pis := 0.5 - 0.5 * cos(deg_to_rad(a)); draw_rect(Rect2((x - 10) * k, (y - 12) * k, 20 * k, 38 * k), Color(1, 1, 1, 0.08)); draw_rect(Rect2((x - 10) * k, (y - 12) * k, 20 * k, (4 + 22 * pis) * k), Color(0.15, 0.25, 0.35).lerp(Color(1.0, 0.62, 0.2), fire)); draw_rect(Rect2((x - 9) * k, (y - 8 + 22 * pis) * k, 18 * k, 8 * k), Color(0.72, 0.76, 0.8))
	number("bar", "%d" % roundi(q.peak_psi * 0.06895) if metric else "%d" % roundi(q.peak_psi), "", Vector2(30, 158)) if metric else number("psi", "%d" % roundi(q.peak_psi), "", Vector2(30, 158)); number("strokes/s", "%d" % roundi(s.r[6] / 10.0), "", Vector2(98, 158)); words("blades %d°" % roundi(q.blade), Vector2(44, 184), 11, WARM)
func _systems() -> void:
	var q: Dictionary = s.sys; var y := 36.0; var one: bool = s.kind == 1; var L := [["Coolant", q.cool_level, "%d%%" % roundi(q.cool_level * 100), q.cool_level < 0.6], ["Oil", q.oil_level, "%d%%" % roundi(q.oil_level * 100), q.oil_level < 0.5], ["Bearings", q.bearing_c / 200.0, "%d°" % roundi(q.bearing_c), q.bearing_c > 165], ["Heads", q.head_c / 340.0, "%d°" % roundi(q.head_c), q.head_c > 310], ["Battery", q.volts / 32.0, "%.0f V" % q.volts, q.volts < 23]]
	L.append(["MW 50", q.mw / 75.0, "%d L" % roundi(q.mw), q.mw < 8] if one else ["Hydraulic", q.hyd_psi / 1200.0, "%d" % roundi(q.hyd_psi), q.hyd_psi < 300])
	for w in L: words(w[0], Vector2(10, y), 12, Color(1, 1, 1, 0.7), false); draw_rect(Rect2(70 * k, (y - 8) * k, 70 * k, 7 * k), Color(1, 1, 1, 0.13)); draw_rect(Rect2(70 * k, (y - 8) * k, 70 * k * clampf(w[1], 0, 1), 7 * k), RED if w[3] else LINE); words(w[2], Vector2(146, y), 12.5, RED if w[3] else Color.WHITE, false); y += 19.5
	words("Fuel use", Vector2(10, 160), 11, Color(1, 1, 1, 0.62), false); words("%d L/h" % roundi(q.fuel_flow * 3.785) if metric else "%d gal/h" % roundi(q.fuel_flow), Vector2(10, 176), 13, Color.WHITE, false); words("Air", Vector2(84, 160), 11, Color(1, 1, 1, 0.62), false); words("%.2f kg/s" % q.air_flow, Vector2(80, 176), 13, Color.WHITE, false)
func _weather() -> void:
	var w: Vector3 = s.wind; var c := Vector2(62, 88); ring(c, 46, 0, TAU, Color(1, 1, 1, 0.3), 1.5); var v := Vector2(w.x, w.z); var hd: float = s.att[2]; var d := v.rotated(-hd) # seen from above, nose up
	side_top(c, 0.62); if v.length() > 0.3: var n := d.normalized(); for j in 3: var o := Vector2(-n.y, n.x) * (j - 1) * 26 - n * 40 + n * fposmod(s.t * 22.0 + j * 31, 80.0); arrow(o + c - n * 9, n * 18, LINE, 2.5)
	words(MapView.KINDS[clampi(s.scene + 1, 0, MapView.KINDS.size() - 1)], Vector2(62, 152), 13); var i := 0
	for q in [["Wind", Presence.speed(v.length(), metric)], ["From", Presence.compass(atan2(-v.x, v.y))], ["Air goes", ("%+.1f m/s" % w.y)], ["Mach", "%.2f" % s.ph.get("mach", 0.0)]]: words(q[0], Vector2(122, 42 + i * 24), 10.5, Color(1, 1, 1, 0.62), false); words(q[1], Vector2(122, 55 + i * 24), 14, Color.WHITE, false); i += 1
	words("Density %.2f kg/m³" % s.ph.get("rho", 1.2), Vector2(66, 174), 11.5, Color(1, 1, 1, 0.75))
func side_top(c: Vector2, z: float) -> void: ## the aircraft from above
	var P := PackedVector2Array(); for q in [[0, -30], [4, -22], [5, -9], [38, -3], [38, 3], [5, 6], [3, 24], [13, 28], [13, 33], [0, 32], [-13, 33], [-13, 28], [-3, 24], [-5, 6], [-38, 3], [-38, -3], [-5, -9], [-4, -22]]: P.append((c + Vector2(q[0], q[1]) * z) * k)
	draw_colored_polygon(P, Color(0.75, 0.80, 0.84))
func _duel() -> void:
	var e: Dictionary = s.foe; words(e.name, Vector2(96, 40), 17); words("rated %d, %d of %d won" % [roundi(e.elo), e.won, e.fights], Vector2(96, 54), 11, Color(1, 1, 1, 0.65)); var c := Vector2(64, 108); ring(c, 38, 0, TAU, Color(1, 1, 1, 0.25), 1.5); ring(c, 12, 0, TAU, Color(1, 1, 1, 0.15), 1); var a: float = s.p[e.id][0].x - s.p[s.own][0].x; var to: Vector3 = (s.p[s.own][1] as Basis).inverse() * (s.p[e.id][0] - s.p[s.own][0]); var off := Vector3.FORWARD.angle_to(to); var dir := Vector2(to.x, -to.y).normalized(); var at := c + dir * 38.0 * clampf(off / PI, 0, 1) # as the pilot sees it: the middle is straight ahead, the edge straight behind
	draw_circle(c * k, 2.5 * k, Color.WHITE); draw_circle(at * k, 6 * k, RED); words("ahead" if off < 0.5 else "behind" if off > 2.4 else "aside", Vector2(64, 160), 11, Color(1, 1, 1, 0.62)); var rg := to.length(); var i := 0
	for q in [["Distance", "%d m" % (roundi(rg / 10) * 10) if metric else "%d yd" % (roundi(rg / 0.9144 / 10) * 10)], ["Higher" if s.p[e.id][0].y > s.p[s.own][0].y else "Lower", Presence.height(absf(s.p[e.id][0].y - s.p[s.own][0].y), metric)], ["Hits on him", "%d" % e.hits]]: words(q[0], Vector2(116, 76 + i * 25), 10.5, Color(1, 1, 1, 0.62), false); words(q[1], Vector2(116, 90 + i * 25), 14.5, Color.WHITE, false); i += 1
	words("You %d, he %d before" % [e.fell, e.beat], Vector2(64, 178), 11.5, WARM)
func _mind() -> void:
	var m: Dictionary = s.mind; words(s.who, Vector2(96, 32), 12, Color(1, 1, 1, 0.7)); words(m.mode, Vector2(96, 53), 17, RED if m.fire else Color.WHITE); words(m.rule if m.rule else "FIRING" if m.fire else "waits for his shot" if m.target >= 0 and m.range < 900 else "looks for a position", Vector2(96, 68), 11, RED if m.fire else Color(1, 1, 1, 0.65)); var c := Vector2(58, 118); ring(c, 36, 0, TAU, Color(1, 1, 1, 0.2), 1.5); side_top(c, 0.5); var w: Vector3 = (s.p[s.own][1] as Basis).inverse() * (m.want as Vector3); var d := Vector2(w.x, w.z); if d.length() > 0.05: arrow(c + d.normalized() * 20, d.normalized() * 20, WARM, 3)
	words("wants to go", Vector2(58, 168), 11, WARM); var i := 0
	for q in [["Range", "%d m" % roundi(m.range) if metric else "%d yd" % roundi(m.range / 0.9144)], ["Closing", "%+d m/s" % roundi(m.closing)], ["Energy", "%+d m" % roundi(m.energy)]] if m.target >= 0 else [["Throttle", "%d%%" % roundi(m.throttle * 100)], ["At most", "%.1f g" % m.g_max]]: words(q[0], Vector2(112, 86 + i * 25), 10.5, Color(1, 1, 1, 0.62), false); words(q[1], Vector2(112, 100 + i * 25), 14, Color.WHITE, false); i += 1

## ---- the small picture in the corner: read at a glance. The aircraft from behind, a ring that fills with the load, a dot for every one shot down
func _mini() -> void:
	var c := Vector2(96, 96); var g_: float = s.r[2]; var col := heat(smoothstep(3.0, 7.0, absf(g_))); draw_rect(Rect2(Vector2.ZERO, size), BACK); draw_arc(c * k, 82 * k, 0, TAU, 64, Color(1, 1, 1, 0.16), 18 * k, true); var a := clampf(g_ / 8.0, -0.5, 1.0) * TAU; draw_arc(c * k, 82 * k, -PI / 2, -PI / 2 + a, 64, col, 18 * k, true)
	var up := Vector2(-sin(s.att[0]), -cos(s.att[0])); var sd := Vector2(-up.y, up.x); seg(c - sd * 58 - up * 2, c + sd * 58 - up * 2, Color.WHITE, 15); draw_circle(c * k, 19 * k, Color.WHITE); seg(c, c + up * 44, Color.WHITE, 12); seg(c + up * 20 - sd * 25, c + up * 20 + sd * 25, Color.WHITE, 9)
	var n: int = s.get("kills", 0); for i in mini(n, 5): draw_circle((c + Vector2.from_angle(PI / 2 + (i - (mini(n, 5) - 1) / 2.0) * 0.36) * 56) * k, 9 * k, WARM)
