class_name Cards extends Control
## Moving telemetry for Discord: what the instruments did in the same past that the clips show. Flat drawing, so it costs the graphics card next to nothing.
const KINDS := ["instruments", "load", "engine", "around", "pilot"]
const TITLE := {"instruments": "Instruments", "load": "Load on the airframe", "engine": "Engine", "around": "Around the aircraft", "pilot": "The pilot"}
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
			"load", "instruments": return m.r[5] > 15.0
		return not m.get("sys", {}).is_empty())

func words(t: String, at: Vector2, px: float, c := Color.WHITE, mid := true) -> void:
	var n := maxi(6, int(px * k)); var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x if mid else 0.0; draw_string(font, at * k - Vector2(w / 2, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, n, c)
func seg(a: Vector2, b: Vector2, c: Color, w := 2.0) -> void: draw_line(a * k, b * k, c, w * k, true)
func ring(c: Vector2, r: float, a: float, b: float, col: Color, w := 3.0) -> void: draw_arc(c * k, r * k, a, b, 48, col, w * k, true)
func number(title: String, v: String, unit: String, at: Vector2, c := Color.WHITE) -> void: words(v, at, 27 if v.length() < 4 else 21, c); words(title + (" " + unit if unit else ""), at + Vector2(0, 13), 11, Color(1, 1, 1, 0.62))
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
	k = size.x / 192.0; draw_rect(Rect2(Vector2.ZERO, size), BACK); call("_" + kind)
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
	var v := _speed(); var h := _height(); number("km/h" if metric else "mph", v[0], "", Vector2(32, 172)); number("g", "%.1f" % s.r[2], "", Vector2(96, 172), RED if s.r[2] > 6 else Color.WHITE); number("m" if metric else "ft", h[0], "", Vector2(157, 172))
func _load() -> void:
	var w: float = s.sys.get("g_worst", 0.0) if s.get("sys", {}) else 0.0; var c := Vector2(96, 62); var up := Vector2(-sin(s.att[0]), -cos(s.att[0])); var side := Vector2(-up.y, up.x); var col := LINE.lerp(RED, smoothstep(0.55, 0.95, w)); var P := PackedVector2Array()
	for i in 17: var x := (i - 8) / 8.0; P.append((c + side * x * 42 + up * (x * x * (2.5 + clampf(s.r[2], -4, 10) * 1.3) - 1)) * k) # the wings bend with the load
	draw_polyline(P, col, 5 * k, true); draw_circle(c * k, 7 * k, col); seg(c, c + up * 16, col, 3.5); seg(c + up * 9 - side * 14, c + up * 9 + side * 14, col, 2.5)
	words("%.1f g" % s.r[2], Vector2(52, 124), 30); words("%d%%" % roundi(w * 100), Vector2(142, 124), 30, col); words("of its limit", Vector2(142, 137), 11, Color(1, 1, 1, 0.62)); var box := Rect2(10, 144, 172, 40); draw_rect(Rect2(box.position * k, box.size * k), Color(1, 1, 1, 0.06)); seg(Vector2(10, 177), Vector2(182, 177), Color(1, 1, 1, 0.25), 1); plot(box, 1, -1.5, 8.0, WARM)
func _engine() -> void:
	var q: Dictionary = s.sys; var one: bool = s.kind == 1; dial(Vector2(50, 70), 38, s.r[6], 0, 3600, 2900 if one else 3050, "rpm", "%d" % (roundi(s.r[6] / 10.0) * 10))
	if one: var ata: float = s.boost / 28.96; dial(Vector2(142, 70), 38, ata, 0.4, 2.0, 1.82, "ata", "%.2f" % ata)
	else: dial(Vector2(142, 70), 38, s.boost, 10, 75, 67.5, "inHg", "%d" % roundi(s.boost))
	bar(134, "Power", q.brake_hp, 0, 2000 if one else 1720, "%d hp" % maxi(0, roundi(q.brake_hp)), false); bar(154, "Coolant", q.cool_c, 20, 130, "%d °C" % roundi(q.cool_c), q.cool_c > 118); bar(174, "Oil", q.oil_c, 20, 130, "%d °C" % roundi(q.oil_c), q.oil_c > 105)
func _around() -> void:
	var c := Vector2(96, 102); var me: Array = s.p[s.own]; var far := 400.0
	for a in s.p: if not a[9] and not a[8]: far = maxf(far, Vector2(a[0].x - me[0].x, a[0].z - me[0].z).length() * 1.15)
	far = minf(far, 6000.0); var step_ := 200.0 if far < 900 else 500.0 if far < 2200 else 1000.0 if far < 4500 else 2000.0; var f: Vector3 = -me[1].z; var turn := atan2(f.x, -f.z); var z := 80.0 / far
	for i in range(1, 6): if i * step_ * z < 84: ring(c, i * step_ * z, 0, TAU, Color(1, 1, 1, 0.16), 1); if i == 1: words("%s" % Presence.height(step_, metric), c + Vector2(0, -step_ * z - 3), 10, Color(1, 1, 1, 0.5))
	for i in s.p.size():
		var a: Array = s.p[i]; if a[8]: continue
		var p := Vector2(a[0].x - me[0].x, a[0].z - me[0].z).rotated(-turn) * z; if p.length() > 86: p = p.normalized() * 86
		var h: Vector3 = -a[1].z; var n := Vector2(h.x, h.z).rotated(-turn).normalized(); var t := Vector2(-n.y, n.x); var col := Color(1, 1, 1, 0.3) if a[9] else Color.WHITE if i == s.own else LINE if s.team[i] == s.team[s.own] else RED; var q := c + p; var b := 8.0 if i == s.own else 7.0
		draw_colored_polygon(PackedVector2Array([(q + n * b) * k, (q - n * b * 0.7 + t * b * 0.65) * k, (q - n * b * 0.3) * k, (q - n * b * 0.7 - t * b * 0.65) * k]), col)
		if i != s.own and not a[9]: var dh: float = a[0].y - me[0].y; if absf(dh) > 60: words("▲" if dh > 0 else "▼", q + Vector2(0, -9), 9, col)
func _pilot() -> void:
	var b: Dictionary = s.body; Hud.figure(self, b, Vector2(34, 28) * k, 0.52 * k); var y := 46.0
	for q in [["Heart", "%d" % roundi(b.pulse), b.pulse > 140], ["At the eyes", "%d" % roundi(b.eyes), b.eyes < 50], ["Oxygen", "%d%%" % roundi(b.sat * 100), b.sat < 0.88], ["Load", "%.1f g" % s.r[2], s.r[2] > 6]]: words(q[0], Vector2(74, y), 12, Color(1, 1, 1, 0.65), false); words(q[1], Vector2(146, y), 15, RED if q[2] else Color.WHITE, false); y += 21
	if not b.alive: return
	var P := PackedVector2Array(); var ph := fposmod(b.beat, 1.0)
	for i in 81: var x := i / 80.0; P.append(Vector2(8 + x * 176, 168 - 30 * (exp(-pow((x - 0.30) / 0.018, 2)) - 0.22 * exp(-pow((x - 0.345) / 0.02, 2)) + 0.14 * exp(-pow((x - 0.16) / 0.035, 2)) + 0.24 * exp(-pow((x - 0.58) / 0.055, 2)))) * k)
	draw_polyline(P, Color(0.45, 1.0, 0.6, 0.6), 2 * k, true); draw_circle(P[clampi(int(ph * 80), 0, 80)], 4.5 * k, Color(0.7, 1.0, 0.8))
