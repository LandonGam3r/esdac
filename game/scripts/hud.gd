class_name Hud extends Control
## Text and markers over the picture. In the cockpit the instruments do the work.
var game: Node
var font := SystemFont.new()
var msgs := []
var frame_ms := 0.0
var show_help := false
const HELP := [["W S A D or arrows", "Stick"], ["Q  E", "Rudder"], ["R  X", "Throttle up, down"], ["Space or left mouse", "Fire"], ["Right mouse drag, hat", "Look around (middle: centre)"], ["F (hold)", "Eyes on the enemy"], ["N", "Next enemy"], ["Z (hold)", "Zoom"], ["1 2 3 4, Tab", "Cockpit, chase, fly-by, target view"], ["G", "Landing gear"], ["V  C", "Flaps down, up"], ["B", "Brakes"], ["T", "War emergency power"], ["H", "Flight help on or off"], ["L", "Autopilot"], ["K", "Trim for this moment"], ["F2  F3", "Markers, gunsight lead"], ["F4", "Look inside your aircraft"], ["U", "Metric or imperial"], ["P, Esc", "Pause, menu"], ["Backspace", "Start again"], ["F11  F12", "Full screen, save a picture"]]

func _ready() -> void: font.font_names = ["Bahnschrift", "Segoe UI", "DejaVu Sans"]; set_anchors_and_offsets_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_IGNORE
func say(t: String, secs := 4.0) -> void:
	for m in msgs: if m[0] == t: m[1] = secs; return
	msgs.append([t, secs]); if msgs.size() > 5: msgs.pop_front()
func tick(dt: float) -> void:
	for m in msgs: m[1] -= dt
	msgs = msgs.filter(func(m: Array) -> bool: return m[1] > 0); queue_redraw()
func t(p: Vector2, s: String, size := 20, c := Color(1, 1, 1, 0.94), al := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	draw_string_outline(font, p, s, al, w, size, 5, Color(0, 0, 0, 0.45)); draw_string(font, p, s, al, w, size, c)

func _draw() -> void:
	if game == null or not game.flying or not game.r.has("ias"): return
	var r: Dictionary = game.r; var met: bool = game.cfg.d.units == "metric"; var y := size.y - 30.0
	if game.view != 0 or show_help:
		var sp := "%d km/h" % roundi(r.ias * 3.6) if met else "%d mph" % roundi(r.ias / 0.44704); var al := "%d m" % roundi(r.alt) if met else "%d ft" % (roundi(r.alt / 3.048) * 10)
		var hd := roundi(fposmod(rad_to_deg(r.heading), 360)) % 360; var x := 34.0
		for q in [["Speed", sp], ["Altitude", al], ["Heading", "%03d°" % hd], ["Power", "%d%%%s" % [roundi(r.throttle * 100), " WEP" if r.wep else ""]], ["Load", "%.1f g" % r.g], ["Rounds", str(game.sim.ammo(0))]]: t(Vector2(x, y - 26), q[0], 15, Color(1, 1, 1, 0.72)); t(Vector2(x, y), q[1], 24); x += 148
	var st := []; if game.gear: st.append("Gear down")
	if game.flap > 0.01: st.append("Flaps %d°" % roundi(game.flap * 47))
	if game.controls.brake > 0.1: st.append("Brakes")
	if game.autopilot: st.append("Autopilot")
	if not game.cfg.d.assist: st.append("Flight help off")
	t(Vector2(0, y), "   ".join(st), 18, Color(1, 0.93, 0.75, 0.95), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 34)
	var my := 84.0
	for m in msgs: t(Vector2(0, my), m[0], 24, Color(1, 1, 1, clampf(m[1], 0, 1)), HORIZONTAL_ALIGNMENT_CENTER, size.x); my += 34
	if game.enemies_left >= 0: t(Vector2(34, 44), "Enemies left: %d    Shot down: %d    Hits: %d of %d" % [game.enemies_left, game.kills, game.my_hits, game.my_shots], 18)
	t(Vector2(0, 40), "%.0f fps" % (1000.0 / maxf(frame_ms, 0.1)), 15, Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 34)
	var cam: Camera3D = game.cam
	if game.cfg.d.markers and not game.photo:
		for a in game.planes:
			if a.id == 0 or a.gone: continue
			var p: Vector3 = a.model.global_position; var d := p.distance_to(cam.global_position); if d > 12000 or cam.is_position_behind(p): continue
			var s := cam.unproject_position(p); var c := Color(1, 0.42, 0.34) if a.team != 0 else Color(0.55, 0.80, 1.0); if a.dead: c = Color(0.8, 0.8, 0.8, 0.6)
			var h := clampf(9.0 / d * size.y, 9, 60); c.a = clampf((d - 60) / 100, 0, 0.9); var tl := s - Vector2(h, h); var k := h * 0.5
			for q in [[Vector2(0, 0), Vector2(1, 0), Vector2(0, 1)], [Vector2(2 * h, 0), Vector2(-1, 0), Vector2(0, 1)], [Vector2(0, 2 * h), Vector2(1, 0), Vector2(0, -1)], [Vector2(2 * h, 2 * h), Vector2(-1, 0), Vector2(0, -1)]]: draw_line(tl + q[0], tl + q[0] + q[1] * k, c, 1.6, true); draw_line(tl + q[0], tl + q[0] + q[2] * k, c, 1.6, true)
			var ds := ("%.1f km" % (d / 1000) if d >= 1000 else "%d m" % (roundi(d / 10) * 10)) if met else ("%.1f mi" % (d / 1609.34) if d >= 1609 else "%d yd" % (roundi(d / 9.144) * 10)); t(s + Vector2(-60, h + 18), ds, 14, c, HORIZONTAL_ALIGNMENT_CENTER, 120)
	if game.cfg.d.lead and game.target_id > 0:
		var v: Vector3 = game.sim.lead_point(0, game.target_id)
		if v.length() < 1100:
			var g: Vector3 = cam.global_position + v
			if not cam.is_position_behind(g): draw_arc(cam.unproject_position(g), 7, 0, TAU, 24, Color(1, 0.9, 0.3, 0.95), 2.0, true)
	if game.cutaway:
		var y0 := 130.0; t(Vector2(34, y0), "Damage", 22, Color(1, 0.85, 0.5)); var any := false; var h: PackedFloat32Array = game.dmg.parts
		for i in h.size():
			if h[i] < 0.98: any = true; y0 += 26; t(Vector2(34, y0), "%s: %s" % [AircraftModel.part_name(i), "failed" if h[i] <= 0 else "%d%%" % roundi(h[i] * 100)], 18, Color(1, 0.45, 0.35) if h[i] <= 0 else Color(1, 0.9, 0.75))
		if not any: t(Vector2(34, y0 + 28), "Everything works", 18)
	if show_help:
		var b := Rect2(size.x / 2 - 330, 70, 660, 30 * HELP.size() + 40); draw_rect(b, Color(0.05, 0.06, 0.05, 0.84)); for i in HELP.size(): t(b.position + Vector2(30, 42 + i * 30), HELP[i][0], 19, Color(1, 0.85, 0.5)); t(b.position + Vector2(300, 42 + i * 30), HELP[i][1], 19)
