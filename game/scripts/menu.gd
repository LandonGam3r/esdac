class_name Menu extends Control
var game: Node
var cfg: Settings
var pages := {}
var box: VBoxContainer
var live := []
var page := ""
var warning := ""

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT); var th := Theme.new(); var f := SystemFont.new(); f.font_names = ["Bahnschrift", "Segoe UI", "DejaVu Sans"]; th.default_font = f; th.default_font_size = 21
	var sb := func(c: Color, l := 0) -> StyleBoxFlat: var s := StyleBoxFlat.new(); s.bg_color = c; s.set_corner_radius_all(3); s.content_margin_left = 16; s.content_margin_right = 16; s.content_margin_top = 8; s.content_margin_bottom = 8; s.border_width_left = l; s.border_color = Color(0.93, 0.70, 0.16); return s
	for t in ["Button", "OptionButton"]: th.set_stylebox("normal", t, sb.call(Color(1, 1, 1, 0.07))); th.set_stylebox("hover", t, sb.call(Color(1, 1, 1, 0.16), 4)); th.set_stylebox("pressed", t, sb.call(Color(0.93, 0.70, 0.16, 0.35), 4)); th.set_stylebox("focus", t, sb.call(Color(1, 1, 1, 0.10), 4)); th.set_stylebox("disabled", t, sb.call(Color(1, 1, 1, 0.03)))
	theme = th; var side := PanelContainer.new(); side.add_theme_stylebox_override("panel", sb.call(Color(0.055, 0.065, 0.055, 0.90))); side.custom_minimum_size.x = 640; add_child(side); side.set_anchors_and_offsets_preset(PRESET_LEFT_WIDE)
	var sc := ScrollContainer.new(); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; side.add_child(sc); var mg := MarginContainer.new(); for m in ["left", "right", "top", "bottom"]: mg.add_theme_constant_override("margin_" + m, 26)
	mg.size_flags_horizontal = SIZE_EXPAND_FILL; sc.add_child(mg); box = VBoxContainer.new(); box.add_theme_constant_override("separation", 9); mg.add_child(box)

func open(p: String) -> void:
	page = p; visible = true; live.clear(); game.controls.listening = ""
	for c in box.get_children(): c.queue_free()
	call("_" + p)

func head(t: String, size := 34) -> void: var l := Label.new(); l.text = t; l.add_theme_font_size_override("font_size", size); box.add_child(l)
func note(t: String) -> Label: var l := Label.new(); l.text = t; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.add_theme_font_size_override("font_size", 17); l.modulate.a = 0.78; box.add_child(l); return l
func btn(t: String, f: Callable, par: Node = null) -> Button: var b := Button.new(); b.text = t; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.pressed.connect(f); (par if par else box).add_child(b); return b
func gap(h := 10) -> void: var c := Control.new(); c.custom_minimum_size.y = h; box.add_child(c)
func row(t: String) -> HBoxContainer: var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 10); var l := Label.new(); l.text = t; l.custom_minimum_size.x = 230; h.add_child(l); box.add_child(h); return h
func pick(t: String, key: String, opts: Array, vals: Array = []) -> void:
	var o := OptionButton.new(); o.size_flags_horizontal = SIZE_EXPAND_FILL
	for s in opts: o.add_item(s)
	o.select(cfg.d[key] if vals.is_empty() else maxi(0, vals.find(cfg.d[key]))); o.item_selected.connect(func(i: int) -> void: cfg.d[key] = i if vals.is_empty() else vals[i]; game.apply()); row(t).add_child(o)
func check(t: String, key: String) -> void: var c := CheckButton.new(); c.button_pressed = cfg.d[key]; c.toggled.connect(func(b: bool) -> void: cfg.d[key] = b; game.apply()); row(t).add_child(c)
func slide(t: String, a: float, b: float, get_v: Callable, set_v: Callable) -> void: var s := HSlider.new(); s.min_value = a; s.max_value = b; s.step = (b - a) / 100.0; s.value = get_v.call(); s.size_flags_horizontal = SIZE_EXPAND_FILL; s.size_flags_vertical = SIZE_SHRINK_CENTER; s.value_changed.connect(func(v: float) -> void: set_v.call(v); game.apply()); row(t).add_child(s)

func _main() -> void:
	head("WW2 Flight Test Bed", 40); note("P-51D-20 Mustang  ·  version %s" % ProjectSettings.get_setting("application/config/version")); if warning: note(warning).modulate = Color(1, 0.85, 0.5)
	gap()
	if game.flying: btn("Continue", game.resume); gap(4)
	btn("Take off from the airfield", game.start.bind("runway")); btn("Free flight at 6,500 ft", game.start.bind("free")); btn("Dogfight", open.bind("fight")); gap()
	btn("Joystick and controls", open.bind("sticks")); btn("Settings", open.bind("options")); btn("Keys", open.bind("keys")); gap(); btn("Quit", game.quit); gap()
	var ds: Array = game.controls.devs; note("Connected: " + ", ".join(ds.map(func(d: Dictionary) -> String: return d.name)) + ". Check them under Joystick and controls before your first flight." if ds else "No joystick found. Plug it in and it appears by itself.")

func _fight() -> void:
	head("Dogfight"); note("Everyone flies a P-51D and obeys the same physics as you, enemies included."); pick("Enemy skill", "skill", ["Rookie", "Regular", "Veteran", "Ace"]); pick("Enemies", "enemies", ["1", "2", "3", "4", "6"]); pick("Friends with you", "allies", ["None", "1", "2", "3"]); check("Unlimited ammunition", "unlimited"); gap(); btn("Start", game.start.bind("fight")); btn("Back", open.bind("main"))

func _options() -> void:
	head("Settings"); pick("Graphics", "quality", ["Low", "Medium", "High", "Ultra"]); check("Keep 60 fps by itself", "auto_res"); note("Lowers the drawing resolution a little when the picture falls behind."); check("Full screen", "fullscreen"); check("Let recorders hook in", "recorders"); note("For OBS game capture or Bandicam. They were loaded in every crash so far, so they are kept out by default. OBS window or display capture always works. Takes effect at the next start."); gap(4)
	pick("Clouds", "clouds", ["Clear", "Few", "Scattered", "Heavy"]); pick("Rough air", "turbulence", ["None", "Light", "Moderate", "Strong"]); gap(4)
	pick("Units", "units", ["Imperial", "Metric"], ["imperial", "metric"]); check("Flight help", "assist"); note("Holds your attitude and keeps you from stalling. Turn it off to feel the bare aircraft."); check("Aircraft markers", "markers"); check("Show where to aim", "lead"); check("Blackout in hard turns", "blackout"); slide("Volume", 0, 1, func() -> float: return cfg.d.volume, func(v: float) -> void: cfg.d.volume = v); gap(4); check("Show on Discord", "discord"); var ln := LineEdit.new(); ln.placeholder_text = "Discord application ID"; ln.text = cfg.d.discord_id; ln.max_length = 24; ln.size_flags_horizontal = SIZE_EXPAND_FILL; ln.text_changed.connect(func(x: String) -> void: cfg.d.discord_id = x.strip_edges(); cfg.save_file()); ln.text_submitted.connect(func(_x: String) -> void: game.apply(); open("options")); row("Application ID").add_child(ln); note("Press Enter after filling it in. Status: %s." % game.presence.status()); gap(); btn("Open the log folder", func() -> void: OS.shell_open(ProjectSettings.globalize_path("user://"))); btn("Back", open.bind("main"))

func _keys() -> void:
	head("Keys"); var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 26); box.add_child(g)
	for k in Hud.HELP:
		for i in 2: var l := Label.new(); l.text = k[i]; l.add_theme_font_size_override("font_size", 18); l.modulate = Color(1, 0.85, 0.5) if i == 0 else Color.WHITE; g.add_child(l)
	gap(); btn("Back", open.bind("main"))

func _sticks() -> void:
	var c: Controls = game.controls; head("Joystick and controls")
	if c.devs.is_empty(): note("No joystick found. Plug it in and this page fills itself. Keyboard and mouse always work.")
	elif not c.listening: note("Each control follows one axis. If a bar doesn't follow your hand, press Set and move the right axis all the way. Use Flip if it runs backwards.")
	for a in [["roll", "Roll"], ["pitch", "Pitch (pull = right)"], ["yaw", "Rudder"], ["throttle", "Throttle"]]:
		var m := c.axis_for(a[0]); var h := row(a[1]); h.add_child(_bar(a[0])); btn("Set", _listen.bind("axis:" + a[0]), h); var fl := CheckBox.new(); fl.text = "Flip"; fl.button_pressed = m[2] if m else false; fl.disabled = m.is_empty(); fl.toggled.connect(func(b: bool) -> void: c.flip(a[0], b)); h.add_child(fl)
		btn("Clear", func() -> void: cfg.d.axes[a[0]] = ["", -1, false]; cfg.save_file(); open("sticks"), h); note("      " + c.label(m))
	slide("Dead zone", 0, 0.25, func() -> float: return cfg.d.deadzone, func(v: float) -> void: cfg.d.deadzone = v); slide("Softness in the middle", 0, 1, func() -> float: return cfg.d.curve, func(v: float) -> void: cfg.d.curve = v); gap(4)
	for b in [["fire", "Fire"], ["target", "Eyes on the enemy"], ["view", "Next view"], ["gear", "Landing gear"], ["flap_down", "Flaps down"], ["flap_up", "Flaps up"], ["brake", "Brakes"], ["wep", "Emergency power"]]: btn(c.label(c.button_for(b[0]), true), _listen.bind("button:" + b[0]), row(b[1]))
	note("The hat switch looks around."); btn("Forget my choices and guess again", func() -> void: cfg.d.axes = {}; cfg.d.buttons = {}; cfg.save_file(); c.scan(); open("sticks"))
	for d in c.devs:
		gap(4); head(d.name, 22)
		for i in d.axes.size(): row(d.axes[i] + " axis").add_child(_bar([d.id, i]))
	gap(); btn("Back", open.bind("main"))

func _bar(what: Variant) -> ProgressBar: var b := ProgressBar.new(); b.min_value = -1; b.max_value = 1; b.step = 0.001; b.show_percentage = false; b.custom_minimum_size = Vector2(130, 12); b.size_flags_vertical = SIZE_SHRINK_CENTER; live.append([b, what]); return b

func _listen(what: String) -> void: open("sticks"); game.controls.listen(what); var t := note("Waiting for " + ("an axis" if what.begins_with("axis") else "a button") + ". Press Esc to stop."); t.modulate = Color(1, 0.85, 0.5); box.move_child(t, 1)
func _process(_dt: float) -> void:
	for l in live:
		if l[1] is String: var v: float = game.controls.axis(l[1]); l[0].value = 0.0 if is_nan(v) else v
		else: var d: Dictionary = game.controls.dev(l[1][0]); l[0].value = d.values[l[1][1]] if d and l[1][1] < d.values.size() else 0.0
