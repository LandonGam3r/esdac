class_name Menu extends Control
var game: Node
var cfg: Settings
var pages := {}
var box: VBoxContainer
var live := []
var page := ""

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
	head("WW2 Flight Test Bed", 40); note("P-51D-20 Mustang  ·  version %s" % ProjectSettings.get_setting("application/config/version")); gap()
	if game.flying: btn("Continue", game.resume); gap(4)
	btn("Take off from the airfield", game.start.bind("runway")); btn("Free flight at 6,500 ft", game.start.bind("free")); btn("Dogfight", open.bind("fight")); gap()
	btn("Joystick and controls", open.bind("sticks")); btn("Settings", open.bind("options")); btn("Keys", open.bind("keys")); gap(); btn("Quit", game.quit); gap()
	var pads := Input.get_connected_joypads(); note("Joystick: " + ", ".join(pads.map(func(i: int) -> String: return Input.get_joy_name(i))) if pads else "No joystick found. Plug it in and it appears by itself.")
	if pads and cfg.stick(Input.get_joy_guid(pads[0])).axes.throttle[0] < 0: note("Set up the twist and throttle under Joystick and controls before your first flight.")

func _fight() -> void:
	head("Dogfight"); note("Everyone flies a P-51D and obeys the same physics as you, enemies included."); pick("Enemy skill", "skill", ["Rookie", "Regular", "Veteran", "Ace"]); pick("Enemies", "enemies", ["1", "2", "3", "4", "6"]); pick("Friends with you", "allies", ["None", "1", "2", "3"]); check("Unlimited ammunition", "unlimited"); gap(); btn("Start", game.start.bind("fight")); btn("Back", open.bind("main"))

func _options() -> void:
	head("Settings"); pick("Graphics", "quality", ["Low", "Medium", "High", "Ultra"]); check("Keep 60 fps by itself", "auto_res"); note("Lowers the drawing resolution a little when the picture falls behind."); check("Full screen", "fullscreen"); gap(4)
	pick("Clouds", "clouds", ["Clear", "Few", "Scattered", "Heavy"]); pick("Rough air", "turbulence", ["None", "Light", "Moderate", "Strong"]); gap(4)
	pick("Units", "units", ["Imperial", "Metric"], ["imperial", "metric"]); check("Flight help", "assist"); note("Holds your attitude and keeps you from stalling. Turn it off to feel the bare aircraft."); check("Aircraft markers", "markers"); check("Show where to aim", "lead"); check("Blackout in hard turns", "blackout"); slide("Volume", 0, 1, func() -> float: return cfg.d.volume, func(v: float) -> void: cfg.d.volume = v); gap(); btn("Open the log folder", func() -> void: OS.shell_open(ProjectSettings.globalize_path("user://"))); btn("Back", open.bind("main"))

func _keys() -> void:
	head("Keys"); var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 26); box.add_child(g)
	for k in Hud.HELP:
		for i in 2: var l := Label.new(); l.text = k[i]; l.add_theme_font_size_override("font_size", 18); l.modulate = Color(1, 0.85, 0.5) if i == 0 else Color.WHITE; g.add_child(l)
	gap(); btn("Back", open.bind("main"))

func _sticks() -> void:
	head("Joystick and controls"); var pads := Input.get_connected_joypads()
	if pads.is_empty(): note("No joystick found. Plug it in and this page fills itself. Keyboard and mouse always work.")
	elif game.controls.listening: note("Move the axis or press the button now…")
	else: note("Press Set, then move that axis all the way. The bar should follow your hand; use Flip if it runs the wrong way.")
	for dev in pads:
		var s := cfg.stick(Input.get_joy_guid(dev)); gap(4); head(Input.get_joy_name(dev), 23)
		for a in [["roll", "Roll", "left  ·  right"], ["pitch", "Pitch", "push  ·  pull"], ["yaw", "Rudder (twist)", "left  ·  right"], ["throttle", "Throttle", "idle  ·  full"]]:
			var h := row(a[1]); var bar := ProgressBar.new(); bar.min_value = -1; bar.max_value = 1; bar.show_percentage = false; bar.custom_minimum_size = Vector2(130, 12); bar.size_flags_vertical = SIZE_SHRINK_CENTER; bar.tooltip_text = a[2]; h.add_child(bar); live.append([bar, dev, a[0]])
			btn("Set" if s.axes[a[0]][0] >= 0 else "Set (none)", _listen.bind("axis:" + a[0]), h)
			var fl := CheckBox.new(); fl.text = "Flip"; fl.button_pressed = s.axes[a[0]][1]; fl.toggled.connect(func(b: bool) -> void: s.axes[a[0]][1] = b; cfg.save_file()); h.add_child(fl)
		slide("Dead zone", 0, 0.25, func() -> float: return s.deadzone, func(v: float) -> void: s.deadzone = v); slide("Softness in the middle", 0, 1, func() -> float: return s.curve, func(v: float) -> void: s.curve = v)
		for b in [["fire", "Fire"], ["target", "Eyes on the enemy"], ["view", "Next view"], ["gear", "Landing gear"], ["flap_down", "Flaps down"], ["flap_up", "Flaps up"], ["brake", "Brakes"], ["wep", "Emergency power"]]: var h := row(b[1]); btn("Button %d" % (s.buttons[b[0]] + 1) if s.buttons[b[0]] >= 0 else "Set", _listen.bind("button:" + b[0]), h)
	note("The hat switch looks around."); gap(); btn("Back", open.bind("main"))

func _listen(what: String) -> void: open("sticks"); game.controls.listen(what); var t := note("Waiting for " + ("an axis" if what.begins_with("axis") else "a button") + ". Press Esc to stop."); t.modulate = Color(1, 0.85, 0.5); box.move_child(t, 1)
func _process(_dt: float) -> void:
	for l in live: l[0].value = Controls.axis_of(cfg.stick(Input.get_joy_guid(l[1])), l[1], l[2])
