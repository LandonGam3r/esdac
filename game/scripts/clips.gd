class_name Clips extends Node3D
## Films the flight for the Discord presence. A second small camera flies 10 seconds in the past, so its director
## already knows that a kill or a loop is coming and can stand in the right place. The past is drawn with its own
## aircraft on a layer that the player's camera cannot see. See docs/07-live-clips.md.
signal ready_to_show(url: String, text: String, seconds: float, under: String, small: String, closed: int) ## closed: when its last picture was filmed (Time.get_ticks_msec)
var pace := 12.0 ## pictures a second, fewer while the game itself runs slowly
const DELAY := 10.0
const SHORT := 7.0 ## the shortest clip. Discord gave up (LandonGam3r, 2027-01-02) in battles where one followed another after 2 to 5 seconds, not where they were large
const LONGEST := 15.0
const NOW := 2 ## layer of the aircraft and effects the player sees
const THEN := 4 ## layer of the past
const KEPT := 12 ## clips kept in the log folder
const GOOD := {"kill": 10.0, "down": 9.0, "lost": 6.0, "hit": 3.0, "move": 4.0, "turn": 1.5, "layer": 4.0} ## from 4 on it is a highlight
var g: Node
var past := [] ## one entry for each picture, oldest first
var news := [] ## time, kind, who, by whom, text
var ghosts := []
var debris := {}
var t := 0.0
var next := 0.0
var vp: SubViewport
var eye: Camera3D
var sky_vp: SubViewport
var march: ShaderMaterial
var air: ShaderMaterial
var puffs: ShaderMaterial
var tracers: MultiMesh
var strip: Label
var title: Label ## what happens, written in the picture: words beside it would run ahead of it
var say := ["", -99.0]
var sheet: ColorRect ## the land of the map, when the player looked at it
var top: Control ## drawn over the picture: the pilot's body, or what stands on the map
var on_top := {}
var clip := {} ## the clip being filmed
var shot := {}
var last_shot := ""
var built := -1
var level := 0 ## how far the picture is cut back for a slow graphics card
var cost := 0.0 ## graphics card time of one picture, ms
var drawn := 0
var direct := true ## read pictures back without making the graphics card wait
var jobs := []
var made := 0
var sent := 0
var said := "" ## the last result, for the lab
var last_size := 0
var quality := 0.42
var rng := RandomNumberGenerator.new()
var _move := -1
var quick := true ## the first clip of a flight is short, so that it shows soon

func setup(game: Node) -> void: g = game; RenderingServer.frame_post_draw.connect(_drawn)
func active() -> bool: return g.cfg.d.clips > 0 and (g.cfg.d.clip_keep or can_send())
func can_send() -> bool: return g.cfg.d.clip_host != "" 
static func mark(n: Node, bits: int) -> void:
	if n is VisualInstance3D: n.layers = bits
	for c in n.get_children(): mark(c, bits)

## Everything on Discord comes from one film that runs 10 seconds behind the flight. Highlights: footage at the chosen quality, and moving telemetry cards in between. Continuous: footage only, always light,
## because Discord in a browser or on a phone stops at a long row of large clips (LandonGam3r, 2026-12-31 to 2027-01-02)
var calm := false ## light: 192 dots, 8 pictures a second
var face: SubViewport ## where the cards are drawn: flat, without a world
var cards: Cards
## The small picture is filmed along with every clip, and both travel as one file: one upload, one place in the storage. The server hands them out apart. An older server does not say that it can, and gets no small one
var corner: SubViewport
var tiny: Cards
var pairs := false
var trace := []
var turn := 0
var under := ""
var under_t := -9.0
const CARD := 15.0 ## seconds of one card; a highlight that comes up cuts it short
func live() -> bool: return g.cfg.d.clips > 0 and can_send()
func size() -> int: return 192 if calm else [320 if level == 0 else 256, 256, 192][g.cfg.d.clip_size]
## the small view is made new for another size. It has no glow: that left white blocks in a picture this small, and costs time
func _view() -> void:
	if vp: vp.queue_free()
	vp = SubViewport.new(); vp.render_target_update_mode = SubViewport.UPDATE_DISABLED; vp.positional_shadow_atlas_size = 0; add_child(vp); eye = Camera3D.new(); eye.near = 0.3; eye.far = 150000; eye.cull_mask = 0xFFFFF & ~NOW; eye.environment = g.world.env.duplicate(); eye.environment.glow_enabled = false; vp.add_child(eye); eye.make_current()
	sky_vp = SubViewport.new(); sky_vp.use_hdr_2d = true; sky_vp.transparent_bg = true; sky_vp.disable_3d = true; sky_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED; vp.add_child(sky_vp); march = g.world.march.duplicate(); var cr := ColorRect.new(); cr.set_anchors_preset(Control.PRESET_FULL_RECT); cr.material = march; sky_vp.add_child(cr); if air: air.set_shader_parameter("cloud_tex", sky_vp.get_texture())
	sheet = ColorRect.new(); sheet.material = g.map.mat.duplicate(); sheet.visible = false; vp.add_child(sheet); top = Control.new(); top.draw.connect(_paint_top); vp.add_child(top)
	strip = Label.new(); strip.add_theme_color_override("font_color", Color.WHITE); strip.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8)); strip.add_theme_constant_override("outline_size", 5); strip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; vp.add_child(strip); title = strip.duplicate(); title.add_theme_color_override("font_color", Cards.WARM); vp.add_child(title)
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true); fit()

func _build() -> void:
	_view()
	air = g.world.air.duplicate(); air.set_shader_parameter("cloud_tex", sky_vp.get_texture()); var q := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(2, 2); q.mesh = qm; q.material_override = air; q.custom_aabb = AABB(Vector3.ONE * -1e6, Vector3.ONE * 2e6); q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; q.extra_cull_margin = 16384; q.layers = THEN; add_child(q)
	# smoke is written once and moves by itself on the graphics card, so the same smoke with an earlier clock is the smoke of the past
	puffs = g.fx.pm.duplicate(); var mi := MultiMeshInstance3D.new(); mi.multimesh = g.fx.puffs; mi.material_override = puffs; mi.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5); mi.extra_cull_margin = 16384; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.layers = THEN; add_child(mi)
	tracers = g.fx._mm(300, g.fx.tracers.mesh.material); mark(g.fx, NOW); g.fx.get_child(g.fx.get_child_count() - 1).layers = THEN
	fit()

func fit() -> void:
	var n := size(); built = level; vp.size = Vector2i(n, n); sky_vp.size = Vector2i(n, n) / 2; vp.msaa_3d = [Viewport.MSAA_2X, Viewport.MSAA_2X, Viewport.MSAA_DISABLED][level]; march.set_shader_parameter("steps", [30, 24, 20][level]); strip.add_theme_font_size_override("font_size", n / 18); strip.position = Vector2(0, n * 0.915); strip.size = Vector2(n, n * 0.07); title.add_theme_font_size_override("font_size", n / 16); title.position = Vector2(0, n * 0.02); title.size = Vector2(n, n * 0.08); sheet.size = Vector2(n, n); top.size = Vector2(n, n)

## a new flight, or a jump in time: the past is gone
func forget() -> void:
	if clip: _close() # what was filmed so far is still shown
	say = ["", -99.0]; trace.clear(); under_t = -9.0; past.clear(); news.clear(); clip = {}; shot = {}; _move = -1; quick = true
	for a in ghosts: a.queue_free()
	for k in debris: debris[k].queue_free()
	ghosts.clear(); debris.clear()
	if tracers: tracers.visible_instance_count = 0

func event(kind: String, who: int, by: int, text := "") -> void:
	if not active() or not g.flying: return
	if kind == "hit" and news and news[-1][1] == "hit" and news[-1][2] == who and t - news[-1][0] < 1.5: return
	news.append([t, kind, who, by, text])

## called once for every picture of the game that moves time
## The camera runs on the clock of the wall, not of the flight: slow motion, a halted replay and the replay itself are filmed as the player sees them
var passed := 0.0 ## time of the flight since the last picture
var leap := false
func jump() -> void: leap = true ## the flight continues at another moment
func tick(flight: float, dt: float) -> void:
	if not active():
		if past: forget()
		return
	t += dt; passed += flight; if t < next: return
	next = maxf(next + 1.0 / minf(pace, [12.0, 10.0, 8.0][g.cfg.d.clip_size]), t); if vp == null: _build()
	var mv: Dictionary = g.sim.moves(); var k: int = mv.count[mv.kind] * 100 + mv.kind if mv.kind > 0 else 0
	if _move >= 0 and k != _move and mv.kind > 0 and mv.age < 1.0: event("turn" if "turn" in mv.name.to_lower() else "move", 0, -1, mv.name)
	_move = k; past.append(_look()); news = news.filter(func(e: Array) -> bool: return e[0] > t - DELAY - LONGEST - 6.0)
	if past[0].t > t - DELAY: return
	while past.size() > 1 and past[1].t <= t - DELAY: past[1].dt += past[0].dt; past[1].jump = past[1].jump or past[0].jump; past.pop_front()
	_film(past[0]); past.pop_front()

func _look() -> Dictionary:
	var o := {"t": t, "own": g.own, "now": g.fx.now, "p": [], "dt": passed, "tempo": g.tempo, "again": g.sim.replay_on(), "jump": leap, "r": [g.r.ias, g.r.alt, g.r.g, g.r.agl, g.r.firing, g.r.tas, g.r.rpm]}
	passed = 0.0; leap = false
	if t - under_t > 1.0: under_t = t; under = Presence.under(g)
	o["under"] = under; o["stays"] = Presence.stays(g); o["att"] = [g.r.get("roll", 0.0), g.r.get("pitch", 0.0), g.r.get("heading", 0.0)]; o["kills"] = g.kills; o["boost"] = g.r.get("map", 0.0)
	if g.cfg.d.clips == 1: o["sys"] = g.sim.systems(g.own); o["body"] = g.sim.body(g.own); o["kind"] = g.planes[g.own].model.kind; o["team"] = g.planes.map(func(a: Dictionary) -> int: return a.team)
	if g.cfg.d.clips == 1:
		o["ph"] = g.sim.physics(g.own); o["thr"] = g.r.get("throttle", 0.0); var q_: PackedFloat64Array = g.sim.position(g.own); var sk: Dictionary = g.sim.sky(); if sk.get("on", false): o["wind"] = g.sim.wind_at(q_[0], q_[1], q_[2]); o["scene"] = sk.kind; o["sky"] = sk; o["air"] = g.sim.air_at(q_[1]); o["low"] = g.sim.air_at(q_[1] - g.r.agl)
		o["stress"] = g.sim.stress_map(g.own); o["ground"] = g.r.get("on_ground", false); o["score"] = g.sim.score(g.own); o["sides"] = [0, 1].map(func(t_: int) -> int: return g.planes.filter(func(a: Dictionary) -> bool: return a.team == t_ and not a.dead).size())
		if g.mode == "arena": o["mind"] = g.sim.mind(g.own); o["who"] = g.arena.name_of(g.own)
		elif g.mode == "fight" and g.crew.has(g.target_id) and g.crew[g.target_id].team == 1 and not g.planes[g.target_id].dead: var w: Dictionary = g.crew[g.target_id].who; o["foe"] = {"id": g.target_id, "name": w.name, "elo": w.elo, "won": w.won, "fights": w.fights, "beat": w.beat, "fell": w.fell, "hits": int(g.sim.score(g.target_id).z)}
	for a in g.planes:
		var id: int = a.id; var q: PackedFloat64Array = g.sim.position(id); var dm: Dictionary = g.dmg if id == g.own and g.dmg else g.sim.damage(id)
		o.p.append([Vector3(q[0], q[1], q[2]), g.sim.basis(id), g.sim.velocity(id), g.sim.surfaces(id), g.sim.sections(id) if dm.hits > 0 or a.dead else PackedFloat32Array(), g.sim.torn(id), dm.hits, dm.fire, a.gone, a.dead])
	if g.cutaway in [1, 2, 3]: o["layer"] = [g.cutaway, Inside.take(g.sim, g.own, g.cutaway), g.r, g.dmg.parts]
	elif g.cutaway == 4: o["layer"] = [4, g.sim.air_state(g.own)]
	elif g.cutaway == 5: o["layer"] = [5, g.body, g.r.g]
	if g.map.visible: o["map"] = g.map.moment()
	o.b = g.sim.bullets(true).slice(0, 900); o.w = []
	for w in g.fx.wreck: o.w.append([w[0].get_instance_id(), w[1], w[0].basis])
	for w in g.fx.wreck:
		var id: int = w[0].get_instance_id(); if not debris.has(id): var c: Node3D = w[0].duplicate(); c.visible = false; add_child(c); mark(c, THEN); debris[id] = c
	return o

## ---- the director
func _ahead(from: float, to: float) -> Array: return news.filter(func(e: Array) -> bool: return e[0] >= from and e[0] <= to)
func _at(time: float) -> Dictionary: ## the known picture nearest to a time
	var a := 0; var b := past.size() - 1
	while a < b:
		var m := (a + b) / 2
		if past[m].t < time: a = m + 1
		else: b = m
	return past[a]
func _film(s: Dictionary) -> void:
	var lay := _layer(s); trace.append([s.t, s.r[2], s.r[0], s.r[1]]); while trace[0][0] < s.t - 21.0: trace.pop_front()
	if clip and clip.card != "" and s.t - clip.from >= SHORT and _big(s, 5.0): _close() # what comes up now deserves the camera
	if clip.is_empty():
		var big := _big(s, DELAY - 0.3); var stream: bool = g.cfg.d.clips == 2
		var card := ""; if not stream and big.is_empty() and not lay and not s.has("map"):
			var fit_ := Cards.fitting(s) if s.has("sys") else []; if fit_.is_empty() or not (s.r[5] > 2.0 or s.r[6] > 30.0 or "start" in fit_): return
			if "start" in fit_: fit_ = ["start", "electrics", "start", "cylinders"] if s.r[6] > 300.0 else ["start", "electrics"]
			elif "glide" in fit_ and turn % 2: fit_ = ["glide"]
			card = fit_[turn % fit_.size()]; turn += 1
		if stream and big.is_empty() and not (s.r[5] > 2.0 or s.r[6] > 30.0 or lay): return # everything, except a cold aircraft standing still
		calm = (stream or card != "") and can_send()
		if card: _card(s, card); return
		if built != level or vp.size.x != size(): _view()
		clip = {"from": s.t, "end": s.t + (8.0 if quick else LONGEST) if stream else clampf(big[-1][0] + 4.5, s.t + SHORT, s.t + LONGEST), "n": 0, "ms": PackedInt32Array(), "pics": [], "size": size(), "last": s.t, "left": 0, "closed": false, "lock": Mutex.new(), "text": "", "best": 0.0, "card": "", "due": s.t, "vp": vp, "under": s.get("stays", "")}; shot = {}; quick = false; say = [s.get("under", ""), s.t + 1.2]
	if clip.card: _show(s); return
	if g.cfg.d.clips == 1: # a second kill makes it longer
		for e in _ahead(s.t, s.t + 6.0): if GOOD[e[1]] >= 4.0: clip.end = maxf(clip.end, minf(e[0] + 4.5, clip.from + LONGEST))
	for e in _ahead(s.t - 0.1, s.t): if GOOD[e[1]] > clip.best and _words(e) != "": clip.best = GOOD[e[1]]; clip.text = _words(e)
	for e in _ahead(s.t - 0.1, s.t + 0.4): if GOOD[e[1]] >= 1.5 and _words(e) != "" and _words(e) != say[0]: say = [_words(e), s.t + 2.6]
	if s.again and clip.text == "": clip.text = "Watching a replay"
	if s.has("map") and clip.text == "": clip.text = "Looking at the map: " + MapView.LAYERS[s.map.layer].to_lower()
	if lay and clip.text == "": clip.text = "Inside: " + Inside.NAMES[lay]
	if shot.is_empty() or s.t >= shot.until or shot.get("layer", 0) != lay: shot = _choose(s)
	if _due(s): _place(s); _aim(s); _over(s); _draw(s); _small(s)
	if s.t >= clip.end: _close()

func _big(s: Dictionary, far := 5.0) -> Array: return _ahead(s.t, s.t + far).filter(func(e: Array) -> bool: return GOOD[e[1]] >= 4.0 or e[1] == "hit" and (e[2] == s.own or e[3] == s.own))
func _close() -> void:
	var both := clip; clip = {}; if both.has("mini"): _end(both.mini)
	_end(both)
func _end(c: Dictionary) -> void: c["shut"] = Time.get_ticks_msec(); c.lock.lock(); c.closed = true; var full: bool = c.left == 0; c.lock.unlock(); if full: _pack(c)
func _due(s: Dictionary) -> bool: ## a light film takes 8 pictures a second out of the 12
	if not calm: return true
	if s.t < clip.due - 0.01: return false
	clip.due = maxf(clip.due + 0.125, s.t - 0.1); return true

func _small(s: Dictionary) -> void:
	if not pairs: return
	if corner == null:
		corner = SubViewport.new(); corner.disable_3d = true; corner.size = Vector2i(72, 72); corner.msaa_2d = Viewport.MSAA_4X; corner.render_target_update_mode = SubViewport.UPDATE_DISABLED; add_child(corner); tiny = Cards.new(); tiny.size = Vector2(72, 72); tiny.kind = "mini"; tiny.font = g.hud.font; corner.add_child(tiny)
	if not clip.has("mini"):
		if clip.n > 1: return # begun before the server answered
		clip["mini"] = {"from": s.t, "n": 0, "ms": PackedInt32Array(), "pics": [], "size": 72, "last": s.t, "left": 0, "closed": false, "lock": Mutex.new(), "text": "", "card": "mini", "vp": corner, "under": "", "of": clip}
	var m: Dictionary = clip.mini; if m.n and s.t - m.last < 0.12: return
	tiny.s = s; tiny.queue_redraw(); var c := clip; clip = m; _draw(s); clip = c

## a card: the same past, as moving instruments
func _card(s: Dictionary, kind: String) -> void:
	if face == null:
		face = SubViewport.new(); face.disable_3d = true; face.size = Vector2i(192, 192); face.msaa_2d = Viewport.MSAA_4X; face.render_target_update_mode = SubViewport.UPDATE_DISABLED; add_child(face); cards = Cards.new(); cards.size = Vector2(192, 192); cards.font = g.hud.font; face.add_child(cards)
	clip = {"from": s.t, "end": s.t + (SHORT if quick else CARD), "n": 0, "ms": PackedInt32Array(), "pics": [], "size": 192, "last": s.t, "left": 0, "closed": false, "lock": Mutex.new(), "text": Cards.TITLE.get(kind, ""), "best": 0.0, "card": kind, "due": s.t, "vp": face, "under": s.get("stays", "")}; quick = false; _show(s)
func _show(s: Dictionary) -> void:
	if _due(s): cards.kind = clip.card; cards.s = s; cards.trace = trace; cards.metric = g.cfg.d.units == "metric"; cards.queue_redraw(); _draw(s); _small(s)
	if s.t >= clip.end: _close()

func _name(id: int) -> String: return "you" if id == 0 and g.mode != "arena" else g.crew[id].who.name if g.crew.has(id) else "an enemy" if id < g.planes.size() and g.planes[id].team else "a friend"
func _words(e: Array) -> String:
	match e[1]:
		"kill": return "Shot down %s" % _name(e[2]) if g.mode != "arena" else "%s shoots down %s" % [_name(e[3]), _name(e[2])]
		"down": return ("Shot down by %s" % _name(e[3]) if e[3] > 0 else "Crashed") if e[2] == 0 and g.mode != "arena" else "%s goes down" % _name(e[2]).capitalize()
		"move", "turn": return e[4] if g.mode != "arena" else "%s: %s" % [_name(e[2]), e[4].to_lower()]
		"lost", "layer": return e[4]
	return ""

static func _layer(s: Dictionary) -> int: return s.layer[0] if s.has("layer") else 0

func _choose(s: Dictionary) -> Dictionary:
	var left: float = clip.end - s.t; var o := {"t0": s.t, "until": s.t + rng.randf_range(3.6, 5.2), "who": s.own, "other": -1, "side": 1.0 if rng.randf() < 0.5 else -1.0, "turn": rng.randf_range(0, TAU)}; var alive := func(i: int) -> bool: return i >= 0 and i < s.p.size() and not s.p[i][8]
	if _layer(s): o["layer"] = _layer(s); o.until = s.t + 7.5; o.turn = -PI / 2 + o.side * rng.randf_range(0.5, 1.2); o.kind = "engine" if o.layer == Inside.ENGINE else "pilot" if o.layer == 5 else "inside"; last_shot = o.kind; return o
	var kinds := ["flyby", "orbit", "wing", "tail", "flyby"]; var e := _ahead(s.t + 0.3, s.t + 5.5); e.sort_custom(func(a: Array, b: Array) -> bool: return GOOD[a[1]] > GOOD[b[1]])
	if e and alive.call(e[0][2]):
		var k: Array = e[0]; o.until = maxf(s.t + 3.2, k[0] + 2.2); o.who = k[2]
		if k[3] >= 0 and k[3] != k[2] and alive.call(k[3]) and s.p[k[3]][0].distance_to(s.p[k[2]][0]) < 1200: o.other = k[3]; kinds = ["hunter", "hunted"]
		elif k[1] in ["move", "turn"]: kinds = ["orbit", "beside", "wing"]
		else: kinds = ["beside", "orbit"]
	else:
		var near := -1; var d := 700.0
		for i in s.p.size(): var q: float = s.p[i][0].distance_to(s.p[s.own][0]) if i != s.own else 1e9; if alive.call(i) and not s.p[i][9] and q < d: d = q; near = i
		if near >= 0: o.other = near; kinds = ["hunter", "flyby", "wing", "hunted"]
		if s.r[5] < 12: kinds = ["orbit"]
	if o.who == s.own and s.p[s.own][8]: kinds = ["orbit"]
	if left - (o.until - s.t) < 2.5: o.until = clip.end + 1.0
	if kinds.size() > 1: kinds = kinds.filter(func(k: String) -> bool: return k != last_shot)
	o.kind = kinds[rng.randi() % kinds.size()]; last_shot = o.kind; o.until = minf(o.until, s.t + DELAY) if o.until < clip.end else o.until
	if o.kind == "flyby": # stand where it will pass
		var m := _at(minf(s.t + (o.until - s.t) * 0.5, s.t + 3.0)); var p: Array = m.p[o.who]; var side: Vector3 = p[2].cross(Vector3.UP).normalized() * o.side; o.spot = p[0] + side * rng.randf_range(13, 22) + Vector3.UP * rng.randf_range(-5, 5)
	return o

func _aim(s: Dictionary) -> void:
	var a: Array = s.p[shot.who]; var p: Vector3 = a[0]; var b: Basis = a[1]; var v: Vector3 = a[2]; var at := p; var see := p; var up := Vector3.UP; var f := 48.0; var age: float = s.t - shot.t0; var fwd := v.normalized() if v.length() > 5 else -b.z
	match shot.kind:
		"flyby": at = shot.spot; f = clampf(rad_to_deg(2.0 * atan(9.0 / maxf(at.distance_to(p), 6.0))), 7, 62)
		"orbit": var w: float = shot.turn + age * 0.22 * shot.side; at = p + Vector3(cos(w), 0.22, sin(w)) * 16.0
		"beside": var sd := fwd.cross(Vector3.UP).normalized(); at = p + sd * shot.side * 15.0 + fwd * (7.0 - age * 2.5) + Vector3.UP * 2.0
		"wing": at = p + b * Vector3(5.0 * shot.side, 1.15, 2.6); see = p + b * Vector3(-0.6 * shot.side, 0.35, -1.6); up = b.y; f = 68
		"tail": at = p + b * Vector3(0.9 * shot.side, 2.3, 8.6); see = p + b * Vector3(0, 0.6, -6); up = b.y; f = 58
		"inside": var w: float = shot.turn + age * 0.16 * shot.side; at = p + b * Vector3(cos(w) * 10.5, 3.6, sin(w) * 10.5); up = b.y; f = 52
		"pilot": var w: float = shot.turn + age * 0.14 * shot.side; see = p + b * (g.planes[shot.who].model.eye() - Vector3(0, 0.27, 0.11)); at = see + b * Vector3(cos(w) * 3.0, 0.9, sin(w) * 3.0); up = b.y; f = 46
		"engine": var w: float = shot.turn + age * 0.14 * shot.side; see = p + b * g.planes[shot.who].model.engine_at(); at = see + b * Vector3(cos(w) * 2.5, 0.75, sin(w) * 2.5); up = b.y; f = 56
		"hunter", "hunted":
			var h: Vector3 = s.p[shot.other][0]; var to := (p - h).normalized(); if shot.kind == "hunted": to = -to
			var from := h if shot.kind == "hunter" else p; var sd := to.cross(Vector3.UP).normalized(); at = from - to * 21.0 + Vector3.UP * 4.2 + sd * 4.0 * shot.side; see = from + to * maxf(18.0, h.distance_to(p) * 0.55); f = 46
	at.y = maxf(at.y, g.sim.ground(at.x, at.z) + 1.5); if see.distance_to(at) < 0.1: see = at + Vector3.FORWARD
	eye.near = 0.05 if shot.kind in ["engine", "pilot"] else 0.3; eye.fov = f; var dir := (see - at).normalized(); if absf(dir.dot(up)) > 0.995: up = b.z
	eye.global_transform = Transform3D(Basis.looking_at(dir, up), g.world.local(at.x, at.y, at.z)); shot["at"] = at; var th := tan(deg_to_rad(f) / 2.0); march.set_shader_parameter("tan_fov", Vector2(th, th)); march.set_shader_parameter("cam", at); march.set_shader_parameter("view", eye.global_basis.orthonormalized()); air.set_shader_parameter("cam_h", maxf(2.0, at.y))
	var c: float = g.world.cloud_cover; march.set_shader_parameter("cover", c); air.set_shader_parameter("clouds", c > 0.02); march.set_shader_parameter("drift", g.world.march.get_shader_parameter("drift")); march.set_shader_parameter("frame", drawn)
	var vel: Vector3 = v if shot.kind != "flyby" else Vector3.ZERO; var o: Vector2 = g.world.origin; var n: int = s.b.size() / 3; tracers.visible_instance_count = n
	for i in n: var q: Vector3 = s.b[i * 3]; var t_: Vector3 = s.b[i * 3 + 2]; tracers.set_instance_transform(i, Transform3D(Basis(s.b[i * 3 + 1] - vel, Vector3(t_.x, Effects.streak(s.b[i * 3 + 1], v, vel, t_.x), 0), Vector3.ZERO), Vector3(q.x - o.x, q.y, q.z - o.y)))

## put the aircraft, smoke and wreckage of that moment in the world
func _place(s: Dictionary) -> void:
	while ghosts.size() < s.p.size():
		var m := AircraftModel.new(); add_child(m); m.setup(false, Color(1, 1, 1) if g.planes[ghosts.size()].team == 0 else Color(0.62, 0.05, 0.03), g.planes[ghosts.size()].model.kind); mark(m, THEN); m.set_meta("sc", PackedFloat32Array()); ghosts.append(m)
	for i in s.p.size():
		var a: Array = s.p[i]; var m: AircraftModel = ghosts[i]; m.visible = not a[8]
		if s.jump: m.restore(); m.set_meta("sc", PackedFloat32Array()); m.set_meta("layer", -1)
		if a[8]: continue
		m.basis = a[1]; m.position = g.world.local(a[0].x, a[0].y, a[0].z); m.pose(a[3], s.dt)
		if i == s.own or m.get_meta("layer", 0) > 0:
			var lay := _layer(s) if i == s.own else 0; if m.get_meta("layer", 0) != lay: m.set_meta("layer", lay); m.cutaway(lay); mark(m, THEN)
			if lay == Inside.ENGINE: m.parts["disc"].visible = false # it would cut through a picture this close
			if lay in [1, 2, 3]: m.show_parts(s.layer[3]); if m.works: m.works.apply(s.layer[1], s.layer[2], s.dt, s.tempo / 60.0)
		if a[5] != m.torn: m.tear(a[5]); mark(m, THEN)
		if a[4] and a[4] != m.get_meta("sc"): m.set_meta("sc", a[4]); m.damage(a[4], clampf(a[7] * 0.6, 0, 1)); m.parts["body"].set_instance_shader_parameter("hurt", clampf(a[6] * 0.012, 0, 0.5))
	puffs.set_shader_parameter("now", s.now); puffs.set_shader_parameter("world_origin", g.world.origin); var here := {}
	for w in s.w: here[w[0]] = true; var c: Node3D = debris.get(w[0]); if c: c.visible = true; c.basis = w[2]; c.position = g.world.local(w[1].x, w[1].y, w[1].z)
	for id in debris.keys(): if not here.has(id) and debris[id].visible: debris[id].queue_free(); debris.erase(id)
	title.text = say[0]; title.modulate.a = clampf((say[1] + 1.0 - s.t) * 2.0, 0.0, 1.0)
	var metric: bool = g.cfg.d.units == "metric"; strip.text = ("Replay   " if s.again else "") + ("1/%d speed   " % roundi(1.0 / s.tempo) if s.tempo < 1.0 else "") + (Inside.NAMES[_layer(s)] + "   " if _layer(s) else "") + "%s   %s   %.1f g" % [Presence.speed(s.r[0], metric), Presence.height(s.r[1], metric), s.r[2]]

## what lies over the picture: the air of that moment, the pilot's body, or the map
func _over(s: Dictionary) -> void:
	var lay := _layer(s); on_top = {}
	if lay == 4 and s.layer[1]: var m: AircraftModel = ghosts[s.own]; var at: Vector3 = m.flow.global_transform.affine_inverse() * eye.global_position; m.flow.show_flow(g.sim.air_lines(s.layer[1].duplicate(), at), at); mark(m.flow, THEN)
	if lay == 5 and s.layer[1]: on_top = {"body": s.layer[1], "g": s.layer[2]}
	sheet.visible = s.has("map")
	if s.has("map"):
		var k: MapView = g.map; on_top = {"map": s.map}; var m: ShaderMaterial = sheet.material
		for q in ["cover", "drift", "air_tex", "air_box"]: m.set_shader_parameter(q, k.mat.get_shader_parameter(q))
		m.set_shader_parameter("centre", s.map.at); m.set_shader_parameter("span", Vector2(s.map.span, s.map.span)); m.set_shader_parameter("layer", s.map.layer)
	top.queue_redraw()
func _paint_top() -> void:
	var n := float(vp.size.x); var f: Font = g.hud.font
	if on_top.has("map"): MapView.small(top, on_top.map, n, f); return
	if not on_top.has("body"): return
	var b: Dictionary = on_top.body; var k := n / 320.0; top.draw_rect(Rect2(6 * k, 8 * k, 308 * k, 122 * k), Color(0.03, 0.05, 0.06, 0.5)); Hud.figure(top, b, Vector2(40, 26) * k, 0.45 * k); var y := 28.0 * k
	for q in [["Heart", "%d a minute" % roundi(b.pulse), b.pulse > 140], ["At the eyes", "%d mmHg" % roundi(b.eyes), b.eyes < 50], ["Oxygen", "%d%%" % roundi(b.sat * 100), b.sat < 0.88], ["Load", "%.1f g" % on_top.g, false]]:
		top.draw_string(f, Vector2(84 * k, y), q[0], HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * k), Color(1, 1, 1, 0.7)); top.draw_string(f, Vector2(184 * k, y), q[1], HORIZONTAL_ALIGNMENT_LEFT, -1, int(16 * k), Color(1, 0.5, 0.4) if q[2] else Color.WHITE); y += 21 * k
	if not b.alive: return
	var P := PackedVector2Array(); var ph := fposmod(b.beat, 1.0) # one heartbeat across the panel, bright where the heart is now
	for i in 81: var x := i / 80.0; P.append(Vector2((84 + x * 220) * k, y + 12 * k - 18 * k * (exp(-pow((x - 0.30) / 0.018, 2)) - 0.22 * exp(-pow((x - 0.345) / 0.02, 2)) + 0.14 * exp(-pow((x - 0.16) / 0.035, 2)) + 0.24 * exp(-pow((x - 0.58) / 0.055, 2)))))
	top.draw_polyline(P, Color(0.45, 1.0, 0.6, 0.6), 1.5 * k, true); top.draw_circle(P[clampi(int(ph * 80), 0, 80)], 3.5 * k, Color(0.7, 1.0, 0.8))

## ---- from picture to file
var drawing := [] ## pictures asked for, not drawn yet
func _drawn() -> void:
	if drawing.is_empty(): return
	var all := drawing; drawing = []; var seen := {} # of each small screen the newest picture is the one that stands on it
	for i in range(all.size() - 1, -1, -1):
		var o: Array = all[i]; if seen.has(o[0].vp): _encode(o[0], o[1], null)
		else: seen[o[0].vp] = true; _grab(o[0], o[1])

func _draw(s: Dictionary) -> void:
	drawn += 1; var c := clip; var i: int = c.n; c.n += 1; c.pics.append(null); c.ms.append(clampi(roundi((s.t - c.last) * 1000.0), 20, 400) if i else int(1000.0 / pace)); c.last = s.t; c.left += 1
	if c.card == "": sky_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	c.vp.render_target_update_mode = SubViewport.UPDATE_ONCE; drawing.append([c, i])
	while drawing.size() > 6: var o: Array = drawing.pop_front(); _encode(o[0], o[1], null) # the window is not being drawn: leave the picture out, keep the clip
	if c.card: return
	var ms := RenderingServer.viewport_get_measured_render_time_gpu(vp.get_viewport_rid()); if ms > 0: cost = lerpf(cost, ms, 0.06) if cost > 0 else ms
	if drawn % 90 == 0 and cost > 7.0 and level < 2: level += 1; cost = 0.0

func _grab(c: Dictionary, i: int) -> void:
	var n: int = c.size; var rd := RenderingServer.get_rendering_device()
	if direct and rd:
		var tex := RenderingServer.texture_get_rd_texture(c.vp.get_texture().get_rid())
		if tex.is_valid() and rd.texture_get_format(tex).format == RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM:
			if rd.texture_get_data_async(tex, 0, _got.bind(c, i, n)) == OK: return
		direct = false
	_encode(c, i, c.vp.get_texture().get_image())

func _got(d: PackedByteArray, c: Dictionary, i: int, n: int) -> void: _encode(c, i, Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, d) if d.size() == n * n * 4 else null)

func _encode(c: Dictionary, i: int, im: Image) -> void:
	for id in jobs.duplicate():
		if WorkerThreadPool.is_task_completed(id): WorkerThreadPool.wait_for_task_completion(id); jobs.erase(id)
	jobs.append(WorkerThreadPool.add_task(_squeeze.bind(c, i, im, quality)))

func _squeeze(c: Dictionary, i: int, im: Image, q: float) -> void: ## on another processor core
	var d := PackedByteArray()
	if im and not im.is_empty(): im.convert(Image.FORMAT_RGB8); d = im.save_webp_to_buffer(true, q)
	c.lock.lock(); c.pics[i] = d; c.left -= 1; var full: bool = c.closed and c.left == 0; c.lock.unlock()
	if full: _pack.call_deferred(c)

func _pack(c: Dictionary) -> void:
	var long := 0.0; for x in c.ms: long += x / 1000.0
	if long < 2.5:
		if c.card == "mini": c["out"] = PackedByteArray(); _pair(c.of)
		return
	jobs.append(WorkerThreadPool.add_task(_join.bind(c, long)))

func _join(c: Dictionary, long: float) -> void: _done.call_deferred(MovingPicture.join(c.pics, c.ms, Vector2i(c.size, c.size)), c.text if c.text else "A moment ago", long, c.under, c)

func _done(d: PackedByteArray, text: String, long: float, under_ := "", c := {}) -> void:
	if c.get("card", "") == "mini": c["out"] = d; _pair(c.of); return
	if d.is_empty(): said = "The last clip could not be made."; return
	made += 1; last_size = d.size(); if last_size > 800000: quality = maxf(0.25, quality - 0.08)
	said = "Last clip: %.0f seconds, %d KB. %s" % [long, last_size / 1024, text]; g.note("clip %d: %s, %.1f s, %d KB, card %.1f ms a picture, level %d" % [made, text, long, last_size / 1024, cost, level])
	if g.cfg.d.clip_keep:
		DirAccess.make_dir_recursive_absolute("user://clips"); var f := FileAccess.open("user://clips/clip-%s.webp" % Time.get_datetime_string_from_system().replace(":", "-"), FileAccess.WRITE); if f: f.store_buffer(d); f.close()
		var l := Array(DirAccess.get_files_at("user://clips")).filter(func(n: String) -> bool: return n.begins_with("clip-") and n.ends_with(".webp")); l.sort()
		for n in l.slice(0, maxi(0, l.size() - KEPT)): DirAccess.remove_absolute("user://clips/" + n)
	if can_send(): c["out"] = d; c["say"] = [text, long, under_]; _pair(c)

## the clip goes out when its small picture is ready too
func _pair(c: Dictionary) -> void:
	if not c.has("out") or not c.has("say") or c.has("mini") and not c.mini.has("out"): return
	var d: PackedByteArray = c.out; var small: PackedByteArray = c.mini.out if c.has("mini") else PackedByteArray(); var n := d.size()
	if small.size() > 0: d = join_pair(d, small)
	_offer(d, c.say[0], c.say[1], c.say[2], n if small.size() > 0 else 0, c.get("shut", 0))
static func join_pair(a: PackedByteArray, b: PackedByteArray) -> PackedByteArray: ## both files, then "ESD2" and the length of the first
	var o := a.duplicate(); o.append_array(b); o.append_array("ESD2".to_ascii_buffer()); var z := PackedByteArray(); z.resize(4); z.encode_u32(0, a.size()); o.append_array(z); return o

## one clip travels at a time. When the line is slower than the clips, the waiting one is replaced by the newer: Discord always gets the latest, never a queue
var busy := false
var waiting := []
var skipped := 0
func _offer(d: PackedByteArray, text: String, long: float, under_ := "", first := 0, shut := 0) -> void:
	var c := [d, text, long, Time.get_ticks_msec(), made, under_, first, shut if shut else Time.get_ticks_msec()] # first: length of the clip itself when a small picture follows it
	if busy: skipped += 1 if waiting else 0; waiting = c; return
	_go(c)
func _go(c: Array) -> void: busy = true; var t0 := Time.get_ticks_msec(); send(c[0], _arrived.bind(c, t0))
func _arrived(ok: bool, url: String, c: Array, t0: int) -> void:
	var now := Time.get_ticks_msec()
	if ok: g.note("clip %d sent: waited %.1f s, upload %.1f s, %d KB, skipped so far %d. Its first picture is now %.0f s old" % [c[4], (t0 - c[3]) / 1000.0, (now - t0) / 1000.0, c[0].size() / 1024, skipped, DELAY + c[2] + (now - c[3]) / 1000.0]); _look_back(url, c)
	else: _next()
func _next() -> void:
	busy = false
	if waiting: var w := waiting; waiting = []; _go(w)

## fetch the clip once, as a viewer would, before anybody is told where it is
func _look_back(url: String, c: Array) -> void:
	var q := HTTPRequest.new(); q.timeout = 4.0; q.use_threads = true; q.max_redirects = 0; add_child(q); var t0 := Time.get_ticks_msec()
	q.request_completed.connect(func(res: int, code: int, _h: PackedStringArray, b: PackedByteArray) -> void:
		q.queue_free(); var whole: bool = res == HTTPRequest.RESULT_SUCCESS and code == 200 and b.size() == (c[6] if c[6] else c[0].size())
		g.note("clip %d looked up as a viewer: %s, %d ms" % [c[4], "whole" if whole else "NOT whole (result %d, code %d, %d of %d bytes)" % [res, code, b.size(), c[0].size()], Time.get_ticks_msec() - t0])
		if code != 404: ready_to_show.emit(url, c[1], c[2], c[5], url.replace(".webp", ".s.webp") if c[6] else "", c[7])
		_next())
	if q.request(url) != OK: q.queue_free(); ready_to_show.emit(url, c[1], c[2], c[5], "", c[7]); _next()

## the key is made by the game itself; the first game that sends a clip owns the server
func key() -> String:
	if g.cfg.d.clip_key == "": g.cfg.d.clip_key = new_key(); g.cfg.save_file()
	return g.cfg.d.clip_key
static func new_key() -> String: return Crypto.new().generate_random_bytes(24).hex_encode()
## after: called with whether it worked, and the address
func send(d: PackedByteArray, after: Callable) -> void:
	var q := HTTPRequest.new(); q.timeout = 20.0; q.use_threads = true; q.max_redirects = 0; add_child(q); var url: String = "%s/c/%x%s.webp" % [g.cfg.d.clip_host, int(Time.get_unix_time_from_system()), Crypto.new().generate_random_bytes(8).hex_encode()]; var t0 := Time.get_ticks_msec()
	q.request_completed.connect(_answered.bind(q, d.size(), t0, after, url))
	if q.request_raw(url, ["Content-Type: image/webp", "Authorization: Bearer " + key()], HTTPClient.METHOD_PUT, d) != OK: q.queue_free(); said = "That address does not work."; after.call(false, url)

func _answered(res: int, code: int, h_: PackedStringArray, _b: PackedByteArray, q: HTTPRequest, bytes: int, t0: int, after: Callable, url: String) -> void:
	q.queue_free(); var ok := res == HTTPRequest.RESULT_SUCCESS and code == 201; if ok: sent += 1; pairs = Array(h_).any(func(x: String) -> bool: return x.to_lower().begins_with("x-film: 2"))
	if ok: said = "Sent %d KB in %.1f seconds." % [bytes / 1024, (Time.get_ticks_msec() - t0) / 1000.0]
	elif res != HTTPRequest.RESULT_SUCCESS: said = "The clip server cannot be reached. Check the address."
	else: said = {401: "This clip server belongs to another game key. docs/MAINTENANCE.md says how to reset it.", 404: "There is a server, but not the clip server.", 429: "Today's free uploads are used up.", 503: "The clip server has no storage named CLIPS yet."}.get(code, "The clip server answered with %d." % code)
	if not ok: g.note("clip upload: " + said)
	after.call(ok, url)

func stop() -> void: for id in jobs: WorkerThreadPool.wait_for_task_completion(id)
