class_name Menu extends Control
var game: Node
var cfg: Settings
var pages := {}
var box: VBoxContainer
var live := []
var page := ""
var sc: ScrollContainer
var warning := ""

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT); var th := Theme.new(); var f := SystemFont.new(); f.font_names = ["Bahnschrift", "Segoe UI", "DejaVu Sans"]; th.default_font = f; th.default_font_size = 21
	var sb := func(c: Color, l := 0) -> StyleBoxFlat: var s := StyleBoxFlat.new(); s.bg_color = c; s.set_corner_radius_all(3); s.content_margin_left = 16; s.content_margin_right = 16; s.content_margin_top = 8; s.content_margin_bottom = 8; s.border_width_left = l; s.border_color = Color(0.93, 0.70, 0.16); return s
	for t in ["Button", "OptionButton"]: th.set_stylebox("normal", t, sb.call(Color(1, 1, 1, 0.07))); th.set_stylebox("hover", t, sb.call(Color(1, 1, 1, 0.16), 4)); th.set_stylebox("pressed", t, sb.call(Color(0.93, 0.70, 0.16, 0.35), 4)); th.set_stylebox("focus", t, sb.call(Color(1, 1, 1, 0.10), 4)); th.set_stylebox("disabled", t, sb.call(Color(1, 1, 1, 0.03)))
	theme = th; var side := PanelContainer.new(); side.add_theme_stylebox_override("panel", sb.call(Color(0.055, 0.065, 0.055, 0.90))); side.custom_minimum_size.x = 640; add_child(side); side.set_anchors_and_offsets_preset(PRESET_LEFT_WIDE)
	sc = ScrollContainer.new(); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; side.add_child(sc); var mg := MarginContainer.new(); for m in ["left", "right", "top", "bottom"]: mg.add_theme_constant_override("margin_" + m, 26)
	mg.size_flags_horizontal = SIZE_EXPAND_FILL; sc.add_child(mg); box = VBoxContainer.new(); box.add_theme_constant_override("separation", 9); mg.add_child(box)

func open(p: String, wait_for := "") -> void:
	page = p; visible = true; live.clear(); game.controls.listening = wait_for
	for c in box.get_children(): c.queue_free()
	call("_" + p)

func head(t: String, size := 34) -> void: var l := Label.new(); l.text = t; l.add_theme_font_size_override("font_size", size); box.add_child(l)
func note(t: String) -> Label: var l := Label.new(); l.text = t; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.add_theme_font_size_override("font_size", 17); l.modulate.a = 0.78; box.add_child(l); return l
func btn(t: String, f: Callable, par: Node = null) -> Button: var b := Button.new(); b.text = t; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.pressed.connect(f); (par if par else box).add_child(b); return b
func gap(h := 10) -> void: var c := Control.new(); c.custom_minimum_size.y = h; box.add_child(c)
func row(t: String) -> HBoxContainer: var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 10); var l := Label.new(); l.text = t; l.custom_minimum_size.x = 218; h.add_child(l); box.add_child(h); return h
func pick(t: String, key: String, opts: Array, vals: Array = [], again := false) -> void:
	var o := OptionButton.new(); o.size_flags_horizontal = SIZE_EXPAND_FILL
	for s in opts: o.add_item(s)
	o.select(cfg.d[key] if vals.is_empty() else maxi(0, vals.find(cfg.d[key]))); o.item_selected.connect(func(i: int) -> void: cfg.d[key] = i if vals.is_empty() else vals[i]; game.apply(); if again: open(page)); row(t).add_child(o)
func check(t: String, key: String) -> void: var c := CheckButton.new(); c.button_pressed = cfg.d[key]; c.toggled.connect(func(b: bool) -> void: cfg.d[key] = b; game.apply()); row(t).add_child(c)
func slide(t: String, a: float, b: float, get_v: Callable, set_v: Callable) -> void: var s := HSlider.new(); s.min_value = a; s.max_value = b; s.step = (b - a) / 100.0; s.value = get_v.call(); s.size_flags_horizontal = SIZE_EXPAND_FILL; s.size_flags_vertical = SIZE_SHRINK_CENTER; s.value_changed.connect(func(v: float) -> void: set_v.call(v); game.apply()); row(t).add_child(s)

func _main() -> void:
	head(game.TITLE, 40); note("AI Research Application  ·  combat, physics and engineering simulation  ·  version %s" % ProjectSettings.get_setting("application/config/version")); if warning: note(warning).modulate = Color(1, 0.85, 0.5)
	gap()
	if game.flying: btn("Continue", game.resume); (btn("Leave this flight", func() -> void: game.others.leave(); game.flying = false; game.paused = false; game.setup_scene("demo"); open("main")) if game.others.on else btn("Replay of this flight", func() -> void: game.resume(); game.open_replay())); gap(4)
	pick("Your aircraft", "plane", AircraftModel.NAMES); btn("Take off from the airfield", game.start.bind("runway")); btn("Start with a cold engine (P-51D)", game.start.bind("cold")); btn("Free flight at 6,500 ft", game.start.bind("free")); btn("Dogfight", open.bind("fight")); btn("AI battle: watch the pilots fight", open.bind("battle")); btn("Hangar: inspect the P-51D", game.enter_hangar); btn("Multiplayer", open.bind("together")); btn("Your record and the leaderboard", open.bind("profile")); gap()
	btn("Joystick and controls", open.bind("sticks")); btn("Settings", open.bind("options")); btn("Discord lab", open.bind("discord")); btn("Keys", open.bind("keys")); gap(); btn("Quit", game.quit); gap()
	var ds: Array = game.controls.devs; note("Connected: " + ", ".join(ds.map(func(d: Dictionary) -> String: return d.name)) + ". Check them under Joystick and controls before your first flight." if ds else "No joystick found. Plug it in and it appears by itself.")

func _together() -> void: game.others.page(self)
func _fight() -> void:
	head("Dogfight"); note("Everyone obeys the same physics as you."); pick("You and your friends fly", "plane", AircraftModel.NAMES); pick("The enemy flies", "foe", AircraftModel.NAMES)
	if game.has_squad: pick("Pilots", "pilots", ["Written rules", "Learning pilots"], [], true)
	if cfg.d.pilots == 1 and game.has_squad: note("Each fight picks pilots at random from the squadron. They have a name, a record and a skill of their own, and choose for themselves how hard to fly."); btn("Look at the squadron", open.bind("squadron"))
	else: pick("Skill", "skill", ["Rookie", "Regular", "Veteran", "Ace"]); note("These pilots decide by rules that don't change.")
	pick("Enemies", "enemies", ["1", "2", "3", "4", "6"]); pick("Friends with you", "allies", ["None", "1", "2", "3"]); check("Unlimited ammunition", "unlimited"); gap(); btn("Start", game.start.bind("fight")); btn("Back", open.bind("main"))

func _battle() -> void:
	head("AI battle"); note("Computer pilots fight each other and you look over their shoulders: follow anybody, free camera, slow motion, replay, every layer inside, and the sums behind it.")
	if game.has_squad: var s: Dictionary = game.squad.stats(); note("They fly with everything learned up to this moment: %s training fights, %d lessons kept. Their ratings don't change here." % [Presence.commas(int(s.fights)), s.kept]); pick("Pilots", "arena_pick", ["Anybody", "The best rated"])
	pick("White team flies", "arena_a", AircraftModel.NAMES); pick("Red team flies", "arena_b", AircraftModel.NAMES); pick("On each side", "arena_side", ["1", "2", "3", "4"], [1, 2, 3, 4]); pick("Height", "arena_height", ["2,000 ft", "5,000 ft", "10,000 ft", "20,000 ft"]); pick("Weather", "weather", ["Steady", "Calm morning", "Summer afternoon", "Fresh wind", "Rough front"]); check("Start the next battle by itself", "arena_loop"); gap(); btn("Start", game.start.bind("arena")); if game.has_squad: btn("Look at the squadron", open.bind("squadron"))
	btn("Back", open.bind("main"))

## the player's own page: what he flew and how he stands among the pilots of the squadron
func _profile() -> void:
	var b: Dictionary = game.book.d; var best: Dictionary = b.best; var M: bool = game.cfg.d.units == "metric"; head(game.cfg.d.net_name if game.cfg.d.net_name else "Pilot"); note("Last flown: %s. This record stays on your computer." % Logbook.when(b.last))
	var g := GridContainer.new(); g.columns = 4; g.add_theme_constant_override("h_separation", 18); box.add_child(g); var cell := func(t: String, dim := false) -> void: var l := Label.new(); l.text = t; l.add_theme_font_size_override("font_size", 17); l.modulate.a = 0.6 if dim else 1.0; g.add_child(l)
	var v := func(x: float) -> String: return "%d km/h" % roundi(x * 3.6) if M else "%d mph" % roundi(x / 0.44704)
	var h := func(x: float) -> String: return "%s m" % Presence.commas(roundi(x)) if M else "%s ft" % Presence.commas(roundi(x / 0.3048))
	for q in [["Sorties", str(b.sorties)], ["In the air", Logbook.hours(b.seconds)], ["Shot down", str(b.kills)], ["Lost", str(b.lost)], ["Landings", str(b.landings)], ["Rounds on target", "%.1f%%" % (100.0 * b.hits / b.shots) if b.shots else "-"], ["Rating", str(roundi(b.rating)) if b.duels else "-"], ["Duels won", "%d of %d" % [b.won, b.duels]], ["Highest", h.call(best.height)], ["Fastest", v.call(best.speed)], ["Most load", "%.1f g" % best.g], ["Softest landing", "%.1f m/s" % best.softest if best.softest > 0 else "-"], ["Best sortie", "%d shot down" % best.kills], ["Passed out", str(b.faints)]]: cell.call(q[0], true); cell.call(q[1])
	gap(6); head("Leaderboard", 26); var rows: Array = [{"name": "You", "elo": b.rating, "won": b.won, "fights": b.duels, "me": true}] if b.duels else []; if game.has_squad: rows.append_array(game.squad.pilots())
	rows.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p.elo > q.elo); var t := GridContainer.new(); t.columns = 5; t.add_theme_constant_override("h_separation", 18); box.add_child(t); g = t
	var put := func(s: String, me := false, dim := false) -> void: var l := Label.new(); l.text = s; l.add_theme_font_size_override("font_size", 17); l.modulate = Color(1, 0.8, 0.3) if me else Color(1, 1, 1, 0.6 if dim else 1.0); t.add_child(l)
	for s in ["", "Pilot", "Rating", "Won", "Fights"]: put.call(s, false, true)
	for i in rows.size():
		if i < 10 or rows[i].get("me", false): for s in [str(i + 1), rows[i].name, str(roundi(rows[i].elo)), str(rows[i].won), str(rows[i].fights)]: put.call(s, rows[i].get("me", false))
	note("You enter the list after your first decided fight against a pilot of the squadron. A list for all players comes with multiplayer over the internet." if not b.duels else "Ratings move with every decided dogfight, for you and for them. A list for all players comes with multiplayer over the internet.")
	var last: Array = b.flights.slice(-8); last.reverse(); if last: gap(6); head("Last flights", 26)
	for f in last: note("%s: %s, %s%s, %s" % [Logbook.when(int(f.at)), Logbook.MODES.get(f.mode, f.mode), Logbook.hours(f.secs), ", %d shot down" % f.kills if f.kills else "", Logbook.ENDS.get(f.end, f.end)])
	gap(); btn("Back", open.bind("main"))

var ticking: Label
func _squadron() -> void:
	head("Squadron"); pick("Training", "train", ["Off", "In the menus", "In the menus and while you fly"]); note("They fight each other in the background, without pictures and much faster than real time, on processor cores the game doesn't use. A pilot tries a small change in how they fly, on the same fights as before, and keeps it only when it clearly helps. The weakest retires now and then; a newcomer learns from two better ones.")
	ticking = note(""); gap(4); var g := GridContainer.new(); g.columns = 6; g.add_theme_constant_override("h_separation", 16); box.add_child(g)
	var cell := func(t: String, dim := false) -> void: var l := Label.new(); l.text = t; l.add_theme_font_size_override("font_size", 17); l.modulate.a = 0.6 if dim else 1.0; g.add_child(l)
	for t in ["Pilot", "Rating", "Won", "Fights", "Lessons kept", "You - them"]: cell.call(t, true)
	for p in game.squad.pilots(): for t in [p.name, str(roundi(p.elo)), str(p.won), str(p.fights), "%d of %d" % [p.kept, p.lessons], "%d - %d" % [p.fell, p.beat] if p.fell + p.beat else "-"]: cell.call(t)
	gap(); btn("Refresh", open.bind("squadron")); btn("Back", open.bind("fight"))

func _options() -> void:
	head("Settings"); pick("Graphics", "quality", ["Low", "Medium", "High", "Ultra"]); check("Keep 60 fps by itself", "auto_res"); note("Lowers the drawing resolution a little when the picture falls behind."); check("Full screen", "fullscreen"); check("Let recorders hook in", "recorders"); note("For OBS game capture or Bandicam with Vulkan. Kept out by default. OBS window or display capture always works. Takes effect at the next start."); pick("Graphics driver", "driver", ["Automatic", "Direct3D 12", "Vulkan"], ["auto", "d3d12", "vulkan"]); note("Now: %s. Automatic changes to the other one after a crash. Your choice takes effect at the next start." % {"d3d12": "Direct3D 12", "vulkan": "Vulkan"}.get(game.driver(), game.driver())); gap(4)
	pick("Weather", "weather", ["Steady, as chosen below", "Calm morning", "Summer afternoon", "Fresh wind", "Rough front"], [], true); note("A scene decides wind, gusts, rising air and clouds. Every flight gets its own version of it."); if cfg.d.weather == 0: pick("Clouds", "clouds", ["Clear", "Few", "Scattered", "Heavy"]); pick("Rough air", "turbulence", ["None", "Light", "Moderate", "Strong"]); gap(4)
	pick("Units", "units", ["Imperial", "Metric"], ["imperial", "metric"]); pick("Flight help", "assist", ["Off", "Full", "Light"]); note("Full: your stick asks for a turn, and the help moves the elevator as far as that needs, at speed only a few degrees. Light: your stick moves elevator and ailerons directly; the help only does the feet. Off: the bare aircraft."); pick("Gun sight (K-14)", "sight", ["Fixed", "Gyro and fixed", "Gyro"]); check("Turn the sight's range grip for me", "sight_auto"); pick("Sight set for a wing span of", "sight_span", ["30 ft", "32 ft: Bf 109", "34 ft: Fw 190", "37 ft: P-51", "41 ft: P-47", "70 ft", "104 ft: B-17"], [30, 32, 34, 37, 41, 70, 104]); check("Aircraft markers", "markers"); check("Show where to aim", "lead"); check("The pilot feels load and thin air", "blackout"); check("Anti-g suit, as from autumn 1944", "suit"); slide("Volume", 0, 1, func() -> float: return cfg.d.volume, func(v: float) -> void: cfg.d.volume = v); gap(4); gap(); btn("Open the log folder", func() -> void: OS.shell_open(ProjectSettings.globalize_path("user://"))); btn("Back", open.bind("main"))

var taken := "" ## the action that just lost its key
func _keys() -> void:
	var c: Controls = game.controls; head("Keys"); note("Choose a key to change it, then press the new one. Mouse buttons, joystick buttons and the hat work too. Esc cancels." if not c.listening.begins_with("key:") else "Press the new key, mouse button or joystick button now. Esc cancels.")
	if taken: for q in Controls.ACTIONS: if q[1] == taken: note("That key belonged to \"%s\". It has %s left." % [q[2], c.names_for(taken) if c.keys_for(taken) else "no key"]).modulate = Color(1, 0.85, 0.5)
	taken = ""; var group := ""
	for q in Controls.ACTIONS:
		if q[0] != group: group = q[0]; gap(4); head(group, 24)
		var h := row(q[2]); var ks := c.keys_for(q[1])
		for slot in Controls.SLOTS:
			var b := btn(c.key_name(ks[slot]) if slot < ks.size() else "-", _listen_key.bind(q[1], slot), h); b.custom_minimum_size.x = 104; b.add_theme_font_size_override("font_size", 17); b.clip_text = true
			if c.listening == "key:%s:%d" % [q[1], slot]: b.text = "..."; b.modulate = Color(1, 0.8, 0.3)
		if ks: btn("x", func() -> void: c.set_key(q[1], ks.size() - 1, 0); open("keys"), h)
	gap(); btn("Back to the usual keys", func() -> void: cfg.d.keys = {}; cfg.save_file(); c.rebuild(); open("keys")); btn("Back", open.bind("main"))
func _listen_key(a: String, slot: int) -> void: var at := sc.scroll_vertical; open("keys"); game.controls.listen("key:%s:%d" % [a, slot]); open("keys", "key:%s:%d" % [a, slot]); await get_tree().process_frame; sc.scroll_vertical = at

func _sticks() -> void:
	var c: Controls = game.controls; head("Joystick and controls")
	if c.devs.is_empty(): note("No joystick found. Plug it in and this page fills itself. Keyboard and mouse always work.")
	elif not c.listening: note("Each control follows one axis. If a bar doesn't follow your hand, press Set and move the right axis all the way. Use Flip if it runs backwards.")
	for a in [["roll", "Roll"], ["pitch", "Pitch (pull = right)"], ["yaw", "Rudder"], ["throttle", "Throttle"], ["propeller", "Propeller (engine speed)"], ["brake_left", "Left toe brake"], ["brake_right", "Right toe brake"]]:
		var m := c.axis_for(a[0]); var h := row(a[1]); h.add_child(_bar(a[0])); btn("Set", _listen.bind("axis:" + a[0]), h); var fl := CheckBox.new(); fl.text = "Flip"; fl.button_pressed = m[2] if m else false; fl.disabled = m.is_empty(); fl.toggled.connect(func(b: bool) -> void: c.flip(a[0], b)); h.add_child(fl)
		btn("Clear", func() -> void: cfg.d.axes[a[0]] = ["", -1, false]; cfg.save_file(); open("sticks"), h); note("      " + c.label(m))
	check("Propeller follows the throttle", "prop_link"); note("A P-51 has a separate lever for engine speed; the propeller then holds that speed by itself, whatever the throttle does. With this on, the lever moves along by the book: 61 inHg with 3000 rpm, 46 with 2700, 36 with 2400. An axis above, or the keys for the propeller, always go first.")
	slide("Dead zone", 0, 0.25, func() -> float: return cfg.d.deadzone, func(v: float) -> void: cfg.d.deadzone = v); slide("Softness in the middle", 0, 1, func() -> float: return cfg.d.curve, func(v: float) -> void: cfg.d.curve = v); gap(4)
	note("The hat looks around and the trigger fires by themselves."); btn("Buttons and hat: choose what they do", open.bind("keys")); btn("Forget my axes and guess again", func() -> void: cfg.d.axes = {}; cfg.save_file(); c.scan(); open("sticks"))
	for d in c.devs:
		gap(4); head(d.name, 22)
		for i in d.axes.size(): row(d.axes[i] + " axis").add_child(_bar([d.id, i]))
	gap(); btn("Back", open.bind("main"))

func _bar(what: Variant) -> ProgressBar: var b := ProgressBar.new(); b.min_value = -1; b.max_value = 1; b.step = 0.001; b.show_percentage = false; b.custom_minimum_size = Vector2(130, 12); b.size_flags_vertical = SIZE_SHRINK_CENTER; live.append([b, what]); return b

func _listen(what: String) -> void: open("sticks"); game.controls.listen(what); var t := note("Waiting for " + ("an axis" if what.begins_with("axis") else "a button") + ". Press Esc to stop."); t.modulate = Color(1, 0.85, 0.5); box.move_child(t, 1)
func _process(_dt: float) -> void:
	if page == "squadron" and visible and is_instance_valid(ticking): var s: Dictionary = game.squad.stats(); ticking.text = "%s fights flown. %d lessons tried, %d kept. %d pilots retired. %s." % [String.num_int64(s.fights), s.lessons, s.kept, s.retired, "Training now on %d %s" % [s.threads, "core" if s.threads == 1 else "cores"] if s.threads else "Not training now"]
	for l in live:
		if l[1] is String: var v: float = game.controls.axis(l[1]); l[0].value = 0.0 if is_nan(v) else v
		else: var d: Dictionary = game.controls.dev(l[1][0]); l[0].value = d.values[l[1][1]] if d and l[1][1] < d.values.size() else 0.0

func _clips() -> void:
	var c: Clips = game.clips; head("Live clips", 22); pick("Film the flight", "clips", ["Off", "Highlights", "Continuous"], [0, 1, 2]); note("Discord gets a film that runs 8 seconds behind your flight, so that pictures, words and instruments always belong together. Highlights: footage of kills, hits and manoeuvres, and thirteen kinds of moving instruments in between. Continuous: footage only, always light. It costs some speed.")
	var ad := LineEdit.new(); ad.placeholder_text = "https://..."; ad.text = cfg.d.clip_host; ad.size_flags_horizontal = SIZE_EXPAND_FILL; var keep := func(x: String) -> void: cfg.d.clip_host = Presence.clean_host(x); cfg.save_file()
	ad.text_submitted.connect(func(x: String) -> void: keep.call(x); open("discord")); ad.focus_exited.connect(func() -> void: keep.call(ad.text)); var h := row("Clip server"); h.add_child(ad); btn("Test", func() -> void: keep.call(ad.text); _test_clip(), h)
	pick("Clip quality", "clip_size", ["Full", "Medium", "Light"], [0, 1, 2]); note("Full: 320 x 320, 12 pictures a second. Medium: 256 x 256, 10 a second. Light: 192 x 192, 8 a second. This is for Highlights; Continuous and the moving instruments are always light. Choose a lower one when Discord in a browser or on a phone stops showing clips."); check("Also keep the last %d clips on this PC" % Clips.KEPT, "clip_keep"); btn("Open the folder with clips", func() -> void: DirAccess.make_dir_recursive_absolute("user://clips"); OS.shell_open(ProjectSettings.globalize_path("user://clips")))
	if c.said: note(c.said)

func _tell(t: String) -> void:
	game.clips.said = t
	if visible and page == "discord": open.call_deferred("discord")
func _test_clip() -> void:
	if not game.clips.can_send(): _tell("Fill in the address first. It begins with https://"); return
	_tell("Sending a test clip..."); var q := HTTPRequest.new(); game.add_child(q); q.request_completed.connect(_test_fetched.bind(q)); q.request(Presence.MEDIA + "clips/sample.webp")
func _test_fetched(res: int, code: int, _h: PackedStringArray, b: PackedByteArray, q: HTTPRequest) -> void:
	q.queue_free()
	if res != HTTPRequest.RESULT_SUCCESS or code != 200: _tell("The test clip on GitHub cannot be reached now."); return
	game.clips.send(b, _test_sent)
func _test_sent(ok: bool, url: String) -> void:
	if ok: game.presence.show_clip(url, "Test of the clip server", 15.0)
	_tell(game.clips.said + (" It works. Look at your profile." if ok else ""))

## what Discord gets, next to what the game knows: the place to try presence ideas
func _discord() -> void:
	var p: Presence = game.presence; head("Discord lab"); check("Show on Discord", "discord"); pick("Update every", "discord_every", ["15 seconds", "10 seconds", "5 seconds"], [15, 10, 5]); note("Discord on this PC takes at most 5 updates in 20 seconds. News, such as a kill, goes out at once. What friends see can lag behind."); note("%s. Sent %d, accepted %d, refused %d." % [p.status(), p.count, p.pipe.accepted(), p.pipe.rejected()]); note("Pictures come from the project's GitHub page." if p.online else "The pictures on GitHub can't be reached, so only the uploaded logo is used."); if not p.online: check("The picture pack is uploaded to Discord", "discord_pack")
	gap(4)
	var card := PresenceCard.new(); card.presence = p; card.game = game; card.custom_minimum_size = Vector2(560, 300); box.add_child(card); note("Above: the card as Discord shows it, and a live drawing made by the game. Discord gets the closest of 216 pictures drawn in advance.")
	btn("Show a moving clip on Discord for one minute", func() -> void: p.trial = Time.get_ticks_msec() + 60000; p.wait = 0.0; note("On its way. Look at your profile, on this PC and on your phone. It should move." if p.online else "The pictures on GitHub cannot be reached now.")); note("A test for live clips: 15 seconds, recorded in the game, as animated WebP.")
	_clips()
	head("Looking ahead", 22); note(p.report(cfg.d.units == "metric")); head("Pages", 22); note("They take turns: " + ", ".join(p.pages(game).map(func(x: Dictionary) -> String: return x.id)) + ". News, such as a kill or a loop, goes first.")
	gap(4); var lv := LineEdit.new(); lv.placeholder_text = "https://..."; lv.text = cfg.d.presence_url; lv.size_flags_horizontal = SIZE_EXPAND_FILL; lv.text_submitted.connect(func(x: String) -> void: cfg.d.presence_url = Presence.clean_host(x); game.apply(); open("discord")); row("Live picture server").add_child(lv); note("Draws the picture from the web address itself, for every update. docs/MAINTENANCE.md explains how to start one. Empty: pictures drawn in advance.")
	var ln := LineEdit.new(); ln.placeholder_text = "Built in. Fill in your own to replace it"; ln.text = cfg.d.discord_id; ln.max_length = 24; ln.size_flags_horizontal = SIZE_EXPAND_FILL; ln.text_submitted.connect(func(x: String) -> void: cfg.d.discord_id = x.strip_edges(); game.apply(); open("discord")); row("Application ID").add_child(ln); gap(); btn("Back", open.bind("main"))
