class_name Together extends Node
## Flying with others. The network itself is in native/core/net.hpp; this keeps the picture, the names and the menu in step with it.
const LINES := [[0.0, 0.0, 0.0], [0.04, 0.005, 0.01], [0.10, 0.012, 0.05], [0.20, 0.03, 0.10]] ## one way, spread, part lost
const LINE_NAMES := ["As it is", "Good internet (40 ms)", "Poor (100 ms, 5% lost)", "Terrible (200 ms, 10% lost)"]
enum { OFF, JOINING, IN, OUT }
var game: Node
var on := false
var stage := OFF
var st := {}
var known := {} ## aircraft -> [number in the network, life, name] as last seen
var box: VBoxContainer ## the list of flights in the menu
var listed := ""
var look_t := 0.0
var show_t := 0.0
var code := "" ## of the flight we host
var seek := "" ## the invite we are looking for
var seek_t := 0.0
var hand_t := 0.0

func side() -> int: return clampi(game.cfg.d.net_side, 0, 1)
## Sides start 9 km apart, facing each other
func home(slot: int) -> Array: var s := 1.0 if side() == 0 else -1.0; return [(slot % 8 - 3.5) * 160.0, 3000.0 + slot % 8 * 40.0, 4500.0 * s, 155.0, 0.0 if side() == 0 else PI]

func _begin() -> void: known.clear(); game.start("online"); game.sim.record(false); game.sim.set_unlimited_ammo(false); line()
func line() -> void: var q: Array = LINES[clampi(game.cfg.d.net_line, 0, 3)]; game.sim.net_line(q[0], q[1], q[2])
func practice() -> void:
	_begin(); game.sim.net_practice(game.cfg.d.net_name, SKILLS[clampi(game.cfg.d.skill, 0, 3)]); on = true; stage = IN; if not game.book.now.is_empty(): game.book.now.mode = "practice"
	game.hud.say("One opponent, 5 km ahead. He flies behind a simulated line.", 7); game.note("multiplayer: practice, line %s" % LINE_NAMES[game.cfg.d.net_line])
const SKILLS := [0.15, 0.45, 0.75, 1.0]
func host() -> void:
	_begin(); on = game.sim.net_host(game.cfg.d.net_name, side(), 8); stage = IN
	if not on: _fail("This PC could not open the connection. Is another copy of the game hosting already?"); return
	code = Invite.make(); game.sim.net_code(code); game.hud.say("Your flight is open. Invite code: %s" % code, 12); game.note("multiplayer: hosting")
func join(to: Variant) -> void:
	_begin(); on = game.sim.net_join(to, game.cfg.d.net_name, side()); stage = JOINING
	if not on: _fail("That PC could not be found. Check the name or address."); return
	game.hud.say("Connecting...", 5); game.note("multiplayer: joining")
## an invite came in, typed or from a link
func invited(c: String) -> void:
	c = Invite.clean(c); if c == "": game.menu.warning = "An invite code has 8 letters and figures."; game.menu.open("together"); game.menu.warning = ""; return
	if on: leave()
	if game.flying: game.flying = false; game.paused = false; game.setup_scene("demo")
	seek = c; seek_t = 0.0; game.menu.open("together")
func leave() -> void: game.sim.net_leave(); code = ""; on = false; stage = OFF; known.clear()
func _fail(why: String) -> void:
	leave(); game.note("multiplayer ended: " + why); game.flying = false; game.paused = false; game.setup_scene("demo"); game.menu.warning = why; game.menu.open("together"); game.menu.warning = ""

func respawn() -> void:
	var h := home(maxi(0, int(st.get("me", 0)))); game.sim.net_respawn(h[0], h[1], h[2], h[3], h[4]); game.over = 0; game.hunter = -1; game.gear = false; game.flap = 0; game.wep = false; game.autopilot = false; game.controls.reset(0.9); game.hud.msgs.clear(); revive(game.planes[0]); game.set_view(0); game.chase = game.sim.basis(0)
func revive(a: Dictionary) -> void: a.dead = false; a.gone = false; a.wreck = false; a.t = {}; a.model.visible = true; a.model.restore(); a.model.damage(game.sim.sections(a.id), 0.0); a.model.parts["body"].set_instance_shader_parameter("hurt", 0.0)

func tick(dt: float) -> void:
	hand_t += dt
	if hand_t > 1.0:
		hand_t = 0; var h := Invite.take() if game.test.is_empty() else ""; if h: DisplayServer.window_request_attention(); invited(h); return
	if seek and not on:
		var was := seek_t; seek_t += dt; if was == 0.0 or floorf(was * 2) != floorf(seek_t * 2): var k: int = game.sim.net_seek(seek); if k >= 0: seek = ""; join(k); return
		if seek_t > 5.0: seek = ""; game.menu.warning = "No flight with that code answers on your network. Joining over the internet comes in a later version."; if game.menu.page == "together": game.menu.open("together"); game.menu.warning = ""
	if not on: _look(dt); return
	st = game.sim.net_state()
	if not st.on: on = false; return # another flight was started
	for n in game.sim.net_notes():
		if n.kind == 0: game.hud.say("%s has joined." % n.text, 5); game.note("multiplayer: someone joined, %d here" % st.players)
		elif n.kind == 1: game.hud.say(n.text, 5); game.note("multiplayer: someone left, %d here" % st.players)
	if st.stage == OUT: _fail(st.why); return
	if st.stage == IN and stage == JOINING: stage = IN; respawn(); game.see_sky(); game.hud.say("You are in. %d here." % st.planes, 6); game.note("multiplayer: joined, delay %d ms" % roundi(st.rtt * 1000))
	stage = st.stage; var here := {}
	for q in game.sim.net_planes():
		if q.mine: known[0] = [q.net, q.life, q.name]; game.planes[0]["name"] = q.name; continue
		here[q.id] = true; var foe := 1 if q.team != side() else 0
		while game.planes.size() <= q.id: _model(game.planes.size(), foe)
		var a: Dictionary = game.planes[q.id]; var k: Array = known.get(q.id, [-1, -1, ""])
		if k[0] != q.net or k[2] != q.name: # a place that somebody else had before
			if a.team != foe: a.model.queue_free(); a.model = _dress(foe); a.team = foe
			a["name"] = q.name
		if k != [q.net, q.life, q.name]: known[q.id] = [q.net, q.life, q.name]; revive(a)
	for a in game.planes: if a.id > 0 and not here.has(a.id) and not a.gone: a.gone = true; a.dead = true; a.model.visible = false; known.erase(a.id)
	if game.target_id < 0 or game.target_id < game.planes.size() and game.planes[game.target_id].dead: game.next_target()
	show_t += dt
	if show_t > 30: show_t = 0; game.note("multiplayer: %d aircraft, there and back %d ms, lost %.1f%%, corrections %.0f cm, %d up %d down kbit/s" % [st.planes, roundi(st.rtt * 1000), st.loss * 100, st.wrong * 100, roundi(st.up), roundi(st.down)])
func _dress(foe: int) -> AircraftModel: var m := AircraftModel.new(); game.add_child(m); m.setup(false, Color(1, 1, 1) if foe == 0 else Color(0.62, 0.05, 0.03)); Clips.mark(m, Clips.NOW); return m
func _model(id: int, foe: int) -> void: game.planes.append({"id": id, "team": foe, "model": _dress(foe), "dead": false, "gone": false, "t": {}, "burn": 0.0, "wreck": false, "name": ""})

func says() -> String: ## one line for the display
	if stage == JOINING: return "Connecting..."
	return "%s  ·  %d here  ·  there and back %d ms  ·  lost %d%%  ·  corrections %d cm" % ["Practice line" if st.get("practice") else "Hosting" if st.get("hosting") else "Connected", st.get("players", 1) if st.get("hosting") else st.get("planes", 1), roundi(st.get("rtt", 0.0) * 1000), roundi(st.get("loss", 0.0) * 100), roundi(st.get("wrong", 0.0) * 100)]

## ---- the menu page
func page(m: Menu) -> void:
	m.head("Multiplayer"); if m.warning: m.note(m.warning).modulate = Color(1, 0.85, 0.5)
	if on: m.note(says()); if code: m.note("Invite code: %s. Friends on your network can type it, or use the Join button on your Discord profile." % code)
	if on: m.btn("Continue", game.resume); m.btn("Leave this flight", func() -> void: leave(); game.flying = false; game.paused = false; game.setup_scene("demo"); m.open("main")); m.gap()
	m.note("First version, for the home network. Everyone flies on his own PC, so your own controls never wait for the line.")
	var e := LineEdit.new(); e.max_length = 24; e.text = game.cfg.d.net_name; e.placeholder_text = "Pilot"; e.size_flags_horizontal = Control.SIZE_EXPAND_FILL; e.text_changed.connect(func(s: String) -> void: game.cfg.d.net_name = s); m.row("Your name").add_child(e); m.pick("Side", "net_side", ["White", "Red"]); m.gap(4)
	m.btn("Practice: one opponent over a simulated line", practice); m.pick("Make the line worse", "net_line", LINE_NAMES); m.note("Works for practice and for real flights. The opponent's skill is the one set under Dogfight."); m.gap(4)
	m.btn("Host a flight", host); m.note("Up to 8 players. Windows may ask once if the game may use your private network."); m.gap(4)
	m.head("Flights on your home network", 22); box = VBoxContainer.new(); m.box.add_child(box); listed = "?"; look_t = 1.0; _list([])
	var ih := m.row("Or an invite code"); var ic := LineEdit.new(); ic.max_length = 8; ic.placeholder_text = "8 letters"; ic.text = seek; ic.size_flags_horizontal = Control.SIZE_EXPAND_FILL; ih.add_child(ic); m.btn("Join", func() -> void: invited(ic.text), ih)
	var h := m.row("Or type its name"); var a := LineEdit.new(); a.placeholder_text = "name or address of the PC"; a.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(a); m.btn("Join", func() -> void: if a.text.strip_edges(): join(a.text), h); m.gap()
	m.check("Join button on my Discord profile", "net_invite"); m.check("Let Join links on web pages open this game", "join_links"); m.note("The second one adds one entry to your own Windows settings, and removes it when you turn it off. Neither shows an address; the button carries only the invite code."); m.gap(4)
	m.note("Privacy: no account, and the game never saves or shows an IP address. On a direct connection like this one the PCs do need each other's address to talk. The traffic is not encrypted yet, so use it only on a network you trust."); m.btn("Back", m.open.bind("main"))
func _list(f: Array) -> void:
	var now := str(f); if now == listed or not is_instance_valid(box): return
	listed = now; for c in box.get_children(): c.queue_free()
	if f.is_empty(): var l := Label.new(); l.text = "Looking..."; l.modulate.a = 0.7; l.add_theme_font_size_override("font_size", 17); box.add_child(l)
	var had := {}
	for q in f: if not had.has(q.text): had[q.text] = 1; game.menu.btn("Join " + q.text, join.bind(q.id), box)
func _look(dt: float) -> void:
	if not game.menu.visible or game.menu.page != "together" or game.flying: return
	look_t += dt; if look_t > 1.0: look_t = 0; game.sim.net_find()
	_list(game.sim.net_found())
