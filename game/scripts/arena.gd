class_name Arena extends Control
## A battle between computer pilots, to watch and to take apart: follow anybody, any camera, slow motion, replay, and the sums behind it.
var game: Node
var pan := PanelContainer.new()
var box := VBoxContainer.new()
var rows := {} ## id -> button
var tools_ := {}
var auto := false ## the director chooses whom and how to show
var t_auto := 0.0
var still := false ## time stands still, the camera does not
var over := 0.0
var t_list := 0.0
# the free camera
var at := Vector3.ZERO ## world place, or the distance to the followed aircraft when it travels along
var turn := Vector2.ZERO
var along := true
const RULE := "They fly with what they learned up to this moment. Their ratings don't change here."

func setup(g: Node) -> void:
	game = g; set_anchors_and_offsets_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_IGNORE; visible = false; theme = g.menu.theme
	var st := StyleBoxFlat.new(); st.bg_color = Color(0.04, 0.05, 0.06, 0.62); st.set_corner_radius_all(6); st.set_content_margin_all(8); pan.add_theme_stylebox_override("panel", st); add_child(pan); pan.position = Vector2(24, 24); pan.add_child(box); box.add_theme_constant_override("separation", 3)

func on() -> bool: return game.mode == "arena" and game.flying
func reset() -> void:
	visible = false; still = false; over = 0; at = Vector3(0, 4, 16); turn = Vector2(0, -0.15); along = true; rows.clear()
	for c in box.get_children(): c.queue_free()

func _button(t: String, f: Callable, parent: Control, tip := "") -> Button:
	var b := Button.new(); b.text = t; b.focus_mode = Control.FOCUS_NONE; b.add_theme_font_size_override("font_size", 15); b.tooltip_text = tip; b.pressed.connect(f); parent.add_child(b); return b
func build() -> void:
	visible = true
	for p in game.planes:
		var b := _button("", game.follow.bind(p.id), box, "Follow this pilot"); b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.custom_minimum_size = Vector2(400, 0); rows[p.id] = b
	var h := HBoxContainer.new(); box.add_child(h); var c: Controls = game.controls
	tools_.view = _button("View", game.act.bind("view"), h, "Next camera (%s). 1 to 5 choose one directly" % c.names_for("view")); tools_.layer = _button("Inside", game.act.bind("cutaway"), h, "Look inside (%s)" % c.names_for("cutaway")); tools_.data = _button("Data", game.act.bind("data"), h, "The sums of this moment (%s)" % c.names_for("data")); tools_.auto = _button("Director", func() -> void: auto = not auto; t_auto = 0, h, "Let the camera choose by itself")
	var k := HBoxContainer.new(); box.add_child(k); _button("Slower", game.act.bind("slower"), k); tools_.still = _button("Halt", game.act.bind("pause"), k); _button("Faster", game.act.bind("faster"), k); _button("Replay", game.act.bind("replay"), k); _button("New battle", game.act.bind("restart"), k); list()

func name_of(id: int) -> String: return game.crew[id].who.name if game.crew.has(id) else "Pilot %d" % (id + 1)
func list() -> void:
	for id in rows:
		var p: Dictionary = game.planes[id]; var s: Vector3 = game.sim.score(id); var m: Dictionary = game.sim.mind(id); var state := "down" if p.dead else "fainted" if not game.sim.awake(id) else str(m.get("mode", "")).to_lower()
		var b: Button = rows[id]; b.text = "%s %s%s   %s   %d hits%s" % ["▶" if id == game.own else "   ", name_of(id), " (%d)" % roundi(game.crew[id].who.elo) if game.crew.has(id) else "", state, int(s.z), ", %d shot down" % int(s.x) if s.x > 0 else ""]
		var c := Color(0.62, 0.62, 0.62) if p.dead else Color(1, 0.62, 0.52) if p.team else Color(0.65, 0.85, 1); for q in ["font_color", "font_hover_color", "font_pressed_color"]: b.add_theme_color_override(q, c)
	if tools_.has("view"): tools_.view.text = "View: " + game.VIEWS[game.view]; tools_.layer.text = "Inside: " + (Inside.NAMES[game.cutaway] if game.cutaway else "off"); tools_.data.text = "Data: " + ["off", "air", "machine", "mind"][game.data.page]; tools_.auto.text = "Director: " + ("on" if auto else "off"); tools_.still.text = "Go on" if still or game.halted else "Halt"

## with a layer open its numbers take the corner; then only the followed pilot and the buttons stay, at the bottom
func _fit() -> void:
	var small: bool = game.cutaway > 0
	for id in rows: rows[id].visible = not small or id == game.own
	pan.size = Vector2.ZERO; pan.position = Vector2(24, 24) if not small else Vector2(24, size.y - (200 if game.sim.replay_on() else 80) - pan.get_combined_minimum_size().y)

## the nearest living enemy of an aircraft, or -1
func foe(id: int) -> int:
	var best := 1e9; var o := -1; var me: Dictionary = game.planes[id]; var m: Dictionary = game.sim.mind(id)
	if m.get("target", -1) >= 0 and not game.planes[m.target].dead: return m.target
	for p in game.planes: if p.team != me.team and not p.dead: var d: float = p.model.position.distance_to(me.model.position); if d < best: best = d; o = p.id
	return o

func tick(dt: float) -> void:
	if not on(): visible = false; return
	visible = not game.menu.visible and not game.photo and not game.map.visible; _fit(); t_list += dt; if t_list > 0.15: t_list = 0; list(); game.target_id = foe(game.own)
	if auto and not still and not game.halted: _direct(dt * maxf(game.tempo, 0.25))
	if game.sim.replay_on() or still: return
	var left := [0, 0]
	for p in game.planes: if not p.dead: left[p.team] += 1
	if left[0] == 0 or left[1] == 0:
		if over == 0: game.hud.say("%s wins." % ("Nobody" if left[0] + left[1] == 0 else "The blue side" if left[0] else "The red side"), 8)
		over += dt * game.tempo; if over > 14.0 and game.cfg.d.arena_loop: game.start("arena")

## who is worth looking at, and from where
func _direct(dt: float) -> void:
	t_auto -= dt; if t_auto > 0 and not (game.planes[game.own].gone and t_auto > 2.5): return
	var best := -1.0; var who: int = game.own; var close := false
	for p in game.planes:
		if p.gone: continue
		var m: Dictionary = game.sim.mind(p.id); var w: float = game.rng.randf() * 1.2; if m.get("fire", false): w += 6
		if m.get("code", 0) == 1 and m.get("target", -1) >= 0: w += clampf(3.0 - m.range / 400.0, 0, 3) + clampf(1.5 - m.off, 0, 1.5)
		if p.dead: w = 1.0 + (2.0 if game.sim.damage(p.id).fire > 0 else 0.0)
		if w > best: best = w; who = p.id; close = m.get("range", 9e9) < 900
	if who != game.own: game.follow(who)
	var v: Array = [1, 3, 3, 2, 0] if close else [1, 2, 1]; if game.planes[who].dead: v = [1, 2]
	v = v.filter(func(x: int) -> bool: return x != game.view); game.set_view(v[game.rng.randi() % v.size()]); game.controls.look = Vector2(game.rng.randf_range(-0.7, 0.7), game.rng.randf_range(-0.15, 0.2)) if game.view == 1 else Vector2.ZERO; t_auto = game.rng.randf_range(5, 8)

## the free camera: drag to turn, W A S D to move, Q and E down and up, Shift faster, L to stand still or travel along
func enter_free(p: Vector3) -> void:
	var c: Camera3D = game.cam; var e := c.global_basis.get_euler(); turn = Vector2(e.y, clampf(e.x, -1.5, 1.5)); var w := c.global_position + Vector3(game.world.origin.x, 0, game.world.origin.y); at = w - p if along else w; if along and (at.length() < 3 or at.length() > 400): turn = Vector2(0, -0.15); at = Vector3(0, 4, 16)
func fly(dt: float, p: Vector3) -> Transform3D:
	turn += game.controls.look; game.controls.look = Vector2.ZERO; turn.y = clampf(turn.y, -1.5, 1.5); var b := Basis(Vector3.UP, turn.x) * Basis(Vector3.RIGHT, turn.y); var k := func(a: Key, c: Key) -> float: return float(Input.is_physical_key_pressed(a)) - float(Input.is_physical_key_pressed(c))
	var v: Vector3 = b * Vector3(k.call(KEY_D, KEY_A), 0, k.call(KEY_S, KEY_W)) + Vector3.UP * k.call(KEY_E, KEY_Q); at += v * dt * (game.chase_d * 1.2) * (8.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 1.0)
	if along: at = at.limit_length(6000)
	return Transform3D(b, p + at if along else at)
func toggle_along(p: Vector3) -> void: at = at + p if along else at - p; along = not along; game.hud.say("The camera travels along" if along else "The camera stands still", 2)
