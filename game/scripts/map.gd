class_name MapView extends Control
## The map: land, aircraft and layers of the weather. Objectives can become another layer later: see LAYERS and `extra`.
const LAYERS := ["Land", "Rising air", "Wind", "Clouds"]
const HEIGHTS := [10, 300, 1000, 2000, 3000, 5000, 7000]
var game: Node
var land := ColorRect.new()
var mat := ShaderMaterial.new()
var over := Control.new()
var bar := HBoxContainer.new()
var layer := 0:
	set(v): layer = v; if picker: picker.select(v)
var picker: OptionButton
var heights: OptionButton
var alt := 3
var span := 16000.0 ## metres from top to bottom
var at := Vector2.ZERO
var follow := true
var field := PackedFloat32Array() ## arrows
var t_air := 9.0
var t_field := 9.0
var air_img: ImageTexture
var trail := PackedVector2Array()
var extra := [] ## what others want to draw: {at: Vector2, text, color}
const N := 64

func setup(g: Node) -> void:
	game = g; set_anchors_and_offsets_preset(PRESET_FULL_RECT); visible = false; mouse_filter = MOUSE_FILTER_STOP; mat.shader = load("res://shaders/map.gdshader")
	for k in ["height_tex", "cover_tex", "line_tex", "half_size", "map_size"]: mat.set_shader_parameter(k, g.world.land.get_shader_parameter(k))
	mat.set_shader_parameter("cloudmap", g.world.march.get_shader_parameter("cloudmap")); land.material = mat; land.set_anchors_and_offsets_preset(PRESET_FULL_RECT); land.mouse_filter = MOUSE_FILTER_IGNORE; add_child(land); over.set_anchors_and_offsets_preset(PRESET_FULL_RECT); over.mouse_filter = MOUSE_FILTER_IGNORE; over.draw.connect(_paint); add_child(over)
	bar.theme = g.menu.theme; var back := StyleBoxFlat.new(); back.bg_color = Color(0.05, 0.07, 0.08, 0.86); back.set_corner_radius_all(6); back.set_content_margin_all(6); var pan := PanelContainer.new(); pan.add_theme_stylebox_override("panel", back); add_child(pan); pan.add_child(bar); pan.set_anchors_and_offsets_preset(PRESET_CENTER_TOP); pan.offset_top = 14; pan.grow_horizontal = GROW_DIRECTION_BOTH; bar.add_theme_constant_override("separation", 8)
	var o := OptionButton.new(); for l in LAYERS: o.add_item(l)
	o.item_selected.connect(func(i: int) -> void: layer = i; t_air = 9; t_field = 9; if i == 1 and alt > 3: alt = 1; heights.select(1)); picker = o; bar.add_child(o); var h := OptionButton.new(); for x in HEIGHTS: h.add_item("Wind at %d m" % x if x > 10 else "Wind at the ground")
	heights = h; h.select(alt); h.item_selected.connect(func(i: int) -> void: alt = i; t_air = 9; t_field = 9); bar.add_child(h); var b := Button.new(); b.text = "Centre on me"; b.pressed.connect(func() -> void: follow = true); bar.add_child(b); var x := Button.new(); x.text = "Close"; x.pressed.connect(toggle); bar.add_child(x)
	for q in bar.get_children(): q.focus_mode = Control.FOCUS_NONE

func toggle() -> void: visible = not visible; t_air = 9; t_field = 9; if visible: follow = true
func reset() -> void: visible = false; game.hud.visible = true; trail.clear(); extra.clear()

func tick(dt: float) -> void:
	if not game.flying or game.planes.is_empty(): visible = false; return
	var p: PackedFloat64Array = game.sim.position(game.own); var me := Vector2(p[0], p[2]); if trail and trail[-1].distance_to(me) > 2000: trail.clear() # another place at once: a replay or a new start
	if trail.is_empty() or trail[-1].distance_to(me) > 60: trail.append(me); if trail.size() > 3000: trail = trail.slice(1000)
	game.hud.visible = not visible
	if not visible: return
	if follow: at = me
	var w := Vector2(span * size.x / maxf(size.y, 1), span); mat.set_shader_parameter("centre", at); mat.set_shader_parameter("span", w); mat.set_shader_parameter("layer", layer); mat.set_shader_parameter("cover", game.world.cloud_cover); mat.set_shader_parameter("drift", game.world.drift)
	t_air += dt; t_field += dt
	if layer in [1, 2] and t_air > 0.5:
		t_air = 0; var step := w.x / (N - 1); var c := at - Vector2(w.x, w.x) / 2; var g: PackedFloat32Array = game.sim.wind_grid(c.x, c.y, step, N, HEIGHTS[alt], alt < 2); var im := Image.create_from_data(N, N, false, Image.FORMAT_RGBF, g.to_byte_array()); if air_img: air_img.update(im)
		else: air_img = ImageTexture.create_from_image(im)
		mat.set_shader_parameter("air_tex", air_img); mat.set_shader_parameter("air_box", Vector4(c.x - step / 2, c.y - step / 2, step * N, 0))
	over.queue_redraw()

## the map in a clip: what was on it at that moment, without the bar and the texts
func moment() -> Dictionary:
	var o := {"at": at, "span": span, "layer": layer, "trail": trail.slice(maxi(0, trail.size() - 400)), "p": []}
	for m in game.planes: if not (m.gone or m.dead): var p: PackedFloat64Array = game.sim.position(m.id); o.p.append([Vector2(p[0], p[2]), game.sim.readings(m.id).heading, 2 if m.id == game.own else m.team])
	return o
static func small(ci: CanvasItem, o: Dictionary, n: float, font: Font) -> void:
	var k: float = n / o.span; var f := func(v: Vector2) -> Vector2: return Vector2(n, n) / 2 + (v - o.at) * k
	ci.draw_line(f.call(Vector2(0, 900)), f.call(Vector2(0, -900)), Color(0.1, 0.1, 0.1), maxf(2, 45 * k)); var q := PackedVector2Array()
	for v in o.trail: q.append(f.call(v))
	if q.size() > 1: ci.draw_polyline(q, Color(0.75, 0.05, 0.35, 0.8), 1.6, true)
	for p in o.p: var c: Vector2 = f.call(p[0]); var d := Vector2(sin(p[1]), -cos(p[1])); var s := Vector2(-d.y, d.x); var col: Color = [Color(0.05, 0.30, 0.85), Color(0.85, 0.10, 0.05), Color(0.75, 0.05, 0.35)][p[2]]; ci.draw_line(c - d * 7, c + d * 8, col, 3, true); ci.draw_line(c + d * 2 - s * 9, c + d * 2 + s * 9, col, 3, true); ci.draw_line(c - d * 6 - s * 4, c - d * 6 + s * 4, col, 2, true)
	ci.draw_string_outline(font, Vector2(8, n * 0.075), "Map: " + LAYERS[o.layer].to_lower(), HORIZONTAL_ALIGNMENT_LEFT, -1, int(n / 18), 5, Color(0, 0, 0, 0.7)); ci.draw_string(font, Vector2(8, n * 0.075), "Map: " + LAYERS[o.layer].to_lower(), HORIZONTAL_ALIGNMENT_LEFT, -1, int(n / 18), Color.WHITE)

## the way flown, and once at its end the aircraft as it is now
func track() -> PackedVector2Array:
	var q := PackedVector2Array(); var now: PackedFloat64Array = game.sim.position(game.own)
	for v in trail: q.append(to_map(v)) # on its own line: what follows a loop on one line is part of the loop
	q.append(to_map(Vector2(now[0], now[2]))); return q

func to_map(v: Vector2) -> Vector2: return size / 2 + (v - at) * size.y / span
func _paint() -> void:
	var f: Font = game.hud.font; var tx := func(p: Vector2, s: String, z := 15, c := Color.BLACK, al := HORIZONTAL_ALIGNMENT_LEFT, wd := -1.0) -> void: over.draw_string_outline(f, p, s, al, wd, z, 5, Color(1, 1, 1, 0.75) if c.get_luminance() < 0.5 else Color(0, 0, 0, 0.6)); over.draw_string(f, p, s, al, wd, z, c)
	var km := 1000.0 if span < 9000 else 5000.0; var k := size.y / span; var a := at - size / 2 / k; var b := at + size / 2 / k; var gx := ceilf(a.x / km) * km
	while gx < b.x: over.draw_line(Vector2(to_map(Vector2(gx, 0)).x, 0), Vector2(to_map(Vector2(gx, 0)).x, size.y), Color(0, 0, 0, 0.13), 1); gx += km
	var gy := ceilf(a.y / km) * km
	while gy < b.y: over.draw_line(Vector2(0, to_map(Vector2(0, gy)).y), Vector2(size.x, to_map(Vector2(0, gy)).y), Color(0, 0, 0, 0.13), 1); gy += km
	var rw := [to_map(Vector2(0, 900)), to_map(Vector2(0, -900))]; over.draw_line(rw[0], rw[1], Color(0.1, 0.1, 0.1), maxf(3, 45 * k)); over.draw_line(rw[0], rw[1], Color(0.92, 0.92, 0.92), maxf(1, 4 * k)); tx.call(rw[0] + Vector2(10, 4), "Airfield")
	if layer in [1, 2, 3]: _wind(tx)
	if trail.size() > 1: over.draw_polyline(track(), Color(0.75, 0.05, 0.35, 0.75), 2.0, true)
	for e in extra: over.draw_circle(to_map(e.at), 7, e.get("color", Color.ORANGE)); tx.call(to_map(e.at) + Vector2(12, 5), e.text)
	for m in game.planes:
		if m.gone or m.dead: continue
		var p: PackedFloat64Array = game.sim.position(m.id); var h: float = game.sim.readings(m.id).heading; var c := to_map(Vector2(p[0], p[2])); var d := Vector2(sin(h), -cos(h)); var s := Vector2(-d.y, d.x); var col := Color(0.75, 0.05, 0.35) if m.id == game.own else Color(0.85, 0.10, 0.05) if m.team else Color(0.05, 0.30, 0.85)
		over.draw_line(c - d * 11, c + d * 13, col, 4, true); over.draw_line(c + d * 3 - s * 15, c + d * 3 + s * 15, col, 4, true); over.draw_line(c - d * 10 - s * 6, c - d * 10 + s * 6, col, 3, true); if m.id != game.own or game.mode == "arena": tx.call(c + Vector2(17, 5), "%s%s" % [m.name + ", " if m.get("name", "") else game.arena.name_of(m.id) + ", " if game.crew.has(m.id) else "", _h(p[1])], 14, col)
	var bk := 1000.0 if span < 9000 else 5000.0; over.draw_line(Vector2(30, size.y - 34), Vector2(30 + bk * k, size.y - 34), Color.BLACK, 4); tx.call(Vector2(30, size.y - 42), "%d km" % (bk / 1000)); var me: PackedFloat64Array = game.sim.position(game.own); var w: Vector3 = game.sim.wind_at(me[0], me[1], me[2]); var met: bool = game.cfg.d.units == "metric"; var sk: Dictionary = game.sim.sky()
	var spd := func(v: float) -> String: return "%d km/h" % roundi(v * 3.6) if met else "%d mph" % roundi(v / 0.44704)
	tx.call(Vector2(0, size.y - 34), "%s   ·   wind where you are: %s from %03d°%s   ·   you: %s" % [KINDS[clampi(int(sk.get("kind", -1)) + 1, 0, 4)], spd.call(Vector2(w.x, w.z).length()), roundi(fposmod(rad_to_deg(atan2(-w.x, w.z)), 360)) % 360, ", air %s %.1f m/s" % ["rising" if w.y > 0 else "sinking", absf(w.y)] if absf(w.y) > 0.3 else "", _h(me[1])], 17, Color.BLACK, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	if layer == 1: tx.call(Vector2(30, size.y - 90), "Orange: rising air. Blue: sinking. Full colour at 3 m/s.", 15)
	if layer == 2: tx.call(Vector2(30, size.y - 90), "Blue: calm. Green 8, yellow 18, red 35 m/s.", 15)
const KINDS := ["Still or steady air", "Calm morning", "Summer afternoon", "Fresh wind", "Rough front"]
func _h(y: float) -> String: return "%d m" % (roundi(y / 10) * 10) if game.cfg.d.units == "metric" else "%d ft" % (roundi(y / 30.48) * 100)

## short lines that run with the wind, so that you see which way and how fast
func _wind(tx: Callable) -> void:
	var k := size.y / span; var nx := 22; var step := size.x / k / nx; var c := Vector2(floorf((at.x - size.x / 2 / k) / step) * step, floorf((at.y - size.y / 2 / k) / step) * step); var g: PackedFloat32Array = game.sim.wind_grid(c.x, c.y, step, nx + 2, HEIGHTS[alt], alt < 2); var t := Time.get_ticks_msec() / 1000.0
	for j in nx + 2:
		for i in nx + 2:
			var n := (j * (nx + 2) + i) * 3; var v := Vector2(g[n], g[n + 1]); var s := v.length(); if s < 0.3: continue
			var p := to_map(c + Vector2(i + (0.5 if j % 2 else 0.0), j) * step); if p.y > size.y + 40: continue
			var d := v / s; var ph := fposmod(t * (0.10 + s * 0.02) + sin(i * 12.9 + j * 78.2) * 43.7, 1.0); var l := 12.0 + minf(s, 40.0) * 0.8; var q := p + d * (ph - 0.5) * 46.0; var al := sin(ph * PI); over.draw_line(q - d * l / 2, q + d * l / 2, Color(0.05, 0.08, 0.25, 0.75 * al), 2.0, true); var e := Vector2(-d.y, d.x); over.draw_polyline(PackedVector2Array([q + d * l / 2 - d * 6 + e * 4, q + d * l / 2, q + d * l / 2 - d * 6 - e * 4]), Color(0.05, 0.08, 0.25, 0.75 * al), 2.0, true)

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]: span = clampf(span * (0.85 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.18), 2500, 60000); t_air = 9
	elif e is InputEventMouseMotion and e.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT): follow = false; at = (at - e.relative * span / size.y).clamp(Vector2(-30000, -30000), Vector2(30000, 30000)); t_air = 9
	accept_event()
