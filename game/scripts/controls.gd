class_name Controls extends Node
## Keyboard, mouse and joystick turned into the same few numbers.
signal action(name: String)
var cfg: Settings
var roll := 0.0
var pitch := 0.0
var yaw := 0.0
var throttle := 0.75
var rpm := 3000.0 ## where the propeller lever stands
var own_prop := false ## the player moved the propeller lever himself; it stays his until the next start
var brake := 0.0
var skew := 0.0 ## how much more one wheel brakes than the other, right is positive
var _key_brake := 0.0
var _rest := {} ## where each toe brake stands when no foot is on it
var fire := false
var guns := [true, true] ## which guns this press is for: machine guns, cannon
var target := false
var look := Vector2.ZERO
var trim := Vector3.ZERO
var zoom := false
var listening := "" ## "axis:roll" or "button:fire" while the menu waits for a movement
var _base := []
var _lever := NAN
var _lever_on := false
var sticks: Object = FlightSticks.new()
var devs := [] ## every device: id, name, axes (names), values, buttons, hat
var fake := [] ## used by the tests in place of real hardware
var _was := {}
const AXES := ["roll", "pitch", "yaw", "throttle", "propeller", "brake_left", "brake_right"]
var dragging := false
var on_panel := Callable()
## every action: group, name in the settings, text, usual keys. Mouse buttons are negative (-1 left, -2 right, -3 middle).
## Joystick buttons are text: "joy|device|button" or "joy|device|up" (down, left, right) for the hat
const ACTIONS := [
	["Flying", "roll_left", "Roll left", [KEY_A, KEY_LEFT]], ["Flying", "roll_right", "Roll right", [KEY_D, KEY_RIGHT]], ["Flying", "nose_down", "Nose down", [KEY_W, KEY_UP]], ["Flying", "nose_up", "Nose up", [KEY_S, KEY_DOWN]], ["Flying", "rudder_left", "Rudder left", [KEY_Q]], ["Flying", "rudder_right", "Rudder right", [KEY_E]],
	["Flying", "throttle_up", "Throttle up", [KEY_R]], ["Flying", "throttle_down", "Throttle down", [KEY_X]], ["Flying", "wep", "Emergency power", [KEY_T]], ["Flying", "rpm_up", "Propeller faster", [KEY_BRACKETRIGHT]], ["Flying", "rpm_down", "Propeller slower", [KEY_BRACKETLEFT]],
	["Flying", "engine", "Start or stop the engine", [KEY_I]], ["Flying", "switches", "Engine switches", [KEY_O]], ["Flying", "gear", "Landing gear", [KEY_G]], ["Flying", "flap_down", "Flaps down", [KEY_V]], ["Flying", "flap_up", "Flaps up", [KEY_C]], ["Flying", "brake", "Brakes (hold)", [KEY_B]], ["Flying", "trim", "Trim for this moment", [KEY_K]], ["Flying", "trim_down", "Trim nose up", [KEY_SEMICOLON]], ["Flying", "trim_up", "Trim nose down", [KEY_APOSTROPHE]], ["Flying", "trim_left", "Rudder trim left", [KEY_COMMA]], ["Flying", "trim_right", "Rudder trim right", [KEY_PERIOD]], ["Flying", "assist", "Flight help", [KEY_H]], ["Flying", "autopilot", "Autopilot", [KEY_L]],
	["Fighting", "fire", "Fire all guns (hold)", [KEY_SPACE, -1]], ["Fighting", "fire_mg", "K-4: machine guns only (hold)", [KEY_J]], ["Fighting", "fire_mk", "K-4: cannon only (hold)", [KEY_Y]], ["Fighting", "target", "Eyes on the enemy (hold)", [KEY_F]], ["Fighting", "next_target", "Next enemy, or next pilot", [KEY_N]], ["Fighting", "zoom", "Zoom (hold)", [KEY_Z]], ["Fighting", "range_up", "Gun sight: further", [KEY_PAGEUP]], ["Fighting", "range_down", "Gun sight: closer", [KEY_PAGEDOWN]], ["Fighting", "sight", "Gun sight: gyro, both, fixed", [KEY_F8]], ["Fighting", "markers", "Aircraft markers", [KEY_F2]], ["Fighting", "lead", "Show where to aim", [KEY_F3]],
	["Looking", "view", "Next view", [KEY_TAB]], ["Looking", "view1", "Cockpit", [KEY_1]], ["Looking", "view2", "Chase", [KEY_2]], ["Looking", "view3", "Fly-by", [KEY_3]], ["Looking", "view4", "Target", [KEY_4]], ["Looking", "view5", "Free camera (replay, AI battle)", [KEY_5]], ["Looking", "data", "Data overlay: air, machine, mind", [KEY_F7]], ["Looking", "look", "Look around (hold and drag)", [-2]], ["Looking", "centre", "Look straight ahead", [-3]], ["Looking", "cutaway", "Look inside", [KEY_F4]],
	["Time", "slower", "Slower", [KEY_MINUS, KEY_KP_SUBTRACT]], ["Time", "faster", "Faster", [KEY_EQUAL, KEY_KP_ADD]], ["Time", "replay", "Replay", [KEY_F5]], ["Time", "pause", "Pause", [KEY_P]], ["Time", "restart", "Start again", [KEY_BACKSPACE]],
	["Looking", "map", "Map", [KEY_F6]], ["Other", "help", "Show the keys", [KEY_F1]], ["Other", "units", "Metric or imperial", [KEY_U]], ["Other", "mute", "Sound on or off", [KEY_M]], ["Other", "fullscreen", "Full screen", [KEY_F11]], ["Other", "photo", "Save a picture", [KEY_F12]]]
const HOLD := ["roll_left", "roll_right", "nose_down", "nose_up", "rudder_left", "rudder_right", "throttle_up", "throttle_down", "rpm_up", "rpm_down", "range_up", "range_down", "brake", "trim_down", "trim_up", "trim_left", "trim_right", "fire", "fire_mg", "fire_mk", "target", "zoom", "look"]
const SLOTS := 3
const HAT := {"up": Vector2.UP, "down": Vector2.DOWN, "left": Vector2.LEFT, "right": Vector2.RIGHT}
var _map := {} ## key code -> action, rebuilt when a key changes
var _joy := {} ## joystick button -> action

func keys_for(a: String) -> Array:
	if cfg.d.keys.has(a): return cfg.d.keys[a]
	for q in ACTIONS: if q[1] == a: return q[3]
	return []
func rebuild() -> void:
	_map.clear(); _joy.clear()
	for q in ACTIONS:
		for c in keys_for(q[1]):
			if c is String: _joy[c] = q[1]
			else: _map[int(c)] = q[1]
## the trigger fires by itself, unless that button was given another job or firing was given another button
func trigger() -> String:
	if keys_for("fire").any(func(c: Variant) -> bool: return c is String): return ""
	for d in devs:
		if is_pedals(d) or is_lever(d) or d.buttons.is_empty(): continue
		var c := "joy|%s|0" % d.id; return "" if _joy.has(c) else c
	return ""
func pressed(c: Variant) -> bool:
	if not c is String and c < 0 and on_panel.is_valid() and on_panel.call(): return false # a click on the switches does not fire the guns
	if not c is String: return Input.is_mouse_button_pressed(-int(c)) if c < 0 else Input.is_physical_key_pressed(c)
	var p: PackedStringArray = c.split("|"); if p.size() != 3: return false
	var d := dev(p[1]); if d.is_empty(): return false
	if HAT.has(p[2]): return Vector2(d.hat.x, -d.hat.y).dot(HAT[p[2]]) > 0.5
	var i := int(p[2]); return i < d.buttons.size() and d.buttons[i] != 0
## give an action a key. It leaves the action it had, whose name is returned. an empty code clears the slot
func set_key(a: String, slot: int, code: Variant) -> String:
	rebuild(); var none: bool = code is int and code == 0; var from: String = "" if none else _joy.get(code, "") if code is String else _map.get(code, "")
	if from: var o := keys_for(from).duplicate(); o.erase(code); cfg.d.keys[from] = o
	var k := keys_for(a).duplicate(); k.erase(code)
	if none:
		if slot < k.size(): k.remove_at(slot)
	elif slot < k.size(): k[slot] = code
	else: k.append(code)
	cfg.d.keys[a] = k; rebuild(); cfg.save_file(); return from if from != a else ""
func key_name(c: Variant) -> String:
	if c is String: var p: PackedStringArray = c.split("|"); var d := dev(p[1]); var w := ("Hat " + p[2]) if HAT.has(p[2]) else "Button %d" % (int(p[2]) + 1); return w if d and not is_pedals(d) and not is_lever(d) else ("%s, %s" % [d.name, w] if d else w + " (unplugged)")
	if c < 0: return ["Left mouse", "Right mouse", "Middle mouse", "Wheel up", "Wheel down", "", "", "Mouse 4", "Mouse 5"][clampi(-c - 1, 0, 8)]
	var n: int = DisplayServer.keyboard_get_keycode_from_physical(c) if DisplayServer.get_name() != "headless" else c; var t := OS.get_keycode_string(n if n else c); return {"BracketLeft": "[", "BracketRight": "]", "Semicolon": ";", "Apostrophe": "'", "Comma": ",", "Period": ".", "Minus": "-", "Equal": "=", "Slash": "/", "BackSlash": "\\", "QuoteLeft": "`", "Kp Subtract": "Num -", "Kp Add": "Num +"}.get(t, t)
func names_for(a: String) -> String: var o := keys_for(a).map(func(c: Variant) -> String: return key_name(c)); return " or ".join(PackedStringArray(o)) if o else "none"
func down(a: String) -> bool:
	for c in keys_for(a): if pressed(c): return true
	if a == "fire": var t := trigger(); return t != "" and pressed(t)
	return false
func on(a: String) -> float: return 1.0 if down(a) else 0.0

static func shape(v: float, dead: float, curve: float) -> float:
	var a: float = maxf(0.0, absf(v) - dead) / (1.0 - dead)
	return signf(v) * lerpf(a, a * a * a, curve)

func scan() -> void: ## look for devices that came or went
	if DisplayServer.get_name() == "Windows": sticks.scan(DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE))
	_was.clear(); poll()

func poll() -> void:
	devs = fake if fake else sticks.poll()
	if devs.is_empty(): # not Windows, or the direct reader found nothing: use Godot's own support
		for i in Input.get_connected_joypads():
			var a := PackedFloat32Array(); var b := PackedByteArray(); for k in 10: a.append(Input.get_joy_axis(i, k))
			for k in 64: b.append(1 if Input.is_joy_button_pressed(i, k) else 0)
			var h := Vector2(b[JOY_BUTTON_DPAD_RIGHT] - b[JOY_BUTTON_DPAD_LEFT], b[JOY_BUTTON_DPAD_UP] - b[JOY_BUTTON_DPAD_DOWN])
			devs.append({"id": Input.get_joy_guid(i), "name": Input.get_joy_name(i), "axes": PackedStringArray(["1", "2", "3", "4", "5", "6", "7", "8", "9", "10"]), "values": a, "buttons": b, "hat": h})

func dev(id: String) -> Dictionary:
	for d in devs: if d.id == id: return d
	return {}

static func is_pedals(d: Dictionary) -> bool: var n: String = d.name.to_lower(); return "rudder" in n or "pedal" in n or "tfrp" in n or "tpr" in n
static func _toes(d: Dictionary) -> bool: return d.axes.has("X") and d.axes.has("Y") and (d.axes.has("Z") or d.axes.has("Rz"))
static func is_lever(d: Dictionary) -> bool: var n: String = d.name.to_lower(); return "throttle" in n or "quadrant" in n

func _first(list: Array, names: Array) -> Array: ## first device that has one of these axes, best name first
	for d in list:
		for n in names: var i: int = d.axes.find(n); if i >= 0: return [d.id, i, false]
	return []

## the one axis that moves a control: what the player chose, otherwise the likeliest one. An empty list means none.
func axis_for(fn: String) -> Array:
	if cfg.d.axes.has(fn): return cfg.d.axes[fn] if cfg.d.axes[fn][1] >= 0 else []
	var main := devs.filter(func(d: Dictionary) -> bool: return not is_pedals(d) and not is_lever(d)); var ped := devs.filter(is_pedals); var lev := devs.filter(is_lever); var g := []
	match fn:
		"roll": g = _first(main, ["X", "1"])
		"pitch": g = _first(main, ["Y", "2"])
		"yaw": g = _first(ped, ["Rz", "Z", "Slider", "3"]); if g.is_empty(): g = _first(main, ["Rz"])
		"throttle": g = _first(lev, ["Z", "Slider", "Y"]); if g.is_empty(): g = _first(main, ["Slider", "Z"]); if g: g[2] = true
		"brake_left": g = _first(ped.filter(_toes), ["Y"])
		"brake_right": g = _first(ped.filter(_toes), ["X"])
	for o in cfg.d.axes: if g and cfg.d.axes[o][0] == g[0] and cfg.d.axes[o][1] == g[1]: return [] # already used for something else
	return g

func axis(fn: String) -> float: ## -1 to 1, NAN when nothing moves this control
	var m := axis_for(fn); if m.is_empty(): return NAN
	var d := dev(m[0]); if d.is_empty() or m[1] >= d.values.size(): return NAN
	return clampf(d.values[m[1]], -1, 1) * (-1.0 if m[2] else 1.0)

func toe(fn: String) -> float: ## 0 to 1. Pedals differ in which end is rest, so rest is the end where the pedal is first seen
	var a := axis(fn); if is_nan(a): return 0.0
	if not _rest.has(fn):
		if absf(a) < 0.85: return 0.0
		_rest[fn] = signf(a)
	return clampf(((1.0 - a * _rest[fn]) / 2.0 - 0.06) / 0.9, 0, 1)

func set_axis(fn: String, id: String, i: int) -> void: ## one axis, one control
	var flip: bool = axis_for(fn)[2] if axis_for(fn) else fn in ["throttle", "propeller"]
	for o in AXES: var m := axis_for(o); if o != fn and m and m[0] == id and m[1] == i: cfg.d.axes[o] = ["", -1, false]
	cfg.d.axes[fn] = [id, i, flip]; _rest.clear(); _lever = NAN; _lever_on = false; cfg.save_file()

func flip(fn: String, on: bool) -> void: var m := axis_for(fn); if m: cfg.d.axes[fn] = [m[0], m[1], on]; cfg.save_file()

func label(m: Array) -> String:
	if m.is_empty(): return "none"
	var d := dev(m[0]); if d.is_empty(): return "not connected"
	return "%s, %s axis" % [d.name, d.axes[m[1]]]

## the propeller setting that belongs to a throttle setting: 61 inHg with 3000 rpm, 46 with 2700, 36 with 2400, and 1800 as the lowest the governor holds
static func book_rpm(t: float) -> float:
	var m := lerpf(12, 61, clampf(t, 0, 1)); var B := [[24.0, 1800.0], [36.0, 2400.0], [46.0, 2700.0], [58.0, 3000.0]]
	if m <= B[0][0]: return B[0][1]
	for i in 3: if m < B[i + 1][0]: return lerpf(B[i][1], B[i + 1][1], (m - B[i][0]) / (B[i + 1][0] - B[i][0]))
	return 3000.0

func reset(t: float) -> void:
	roll = 0; pitch = 0; yaw = 0; throttle = t; own_prop = false; rpm = book_rpm(t) if cfg == null or cfg.d.prop_link else 3000.0; brake = 0; _key_brake = 0; skew = 0; look = Vector2.ZERO; trim = Vector3.ZERO; _lever = NAN; _lever_on = false

func _unhandled_input(e: InputEvent) -> void:
	if _map.is_empty(): rebuild()
	var code := 0; if e is InputEventKey and not e.echo: code = e.physical_keycode
	elif e is InputEventMouseButton: code = -e.button_index
	var a: String = _map.get(code, "") if code else ""
	if e is InputEventKey and e.pressed and code == KEY_ESCAPE: action.emit("menu"); get_viewport().set_input_as_handled(); return
	if a == "look": dragging = e.pressed
	elif a == "centre" and e.pressed: look = Vector2.ZERO
	elif a and e.pressed and not a in HOLD: action.emit(a); get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton:
		if e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_UP: action.emit("closer")
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN: action.emit("further")
	elif e is InputEventMouseMotion and dragging:
		look.x = clampf(look.x - e.relative.x * cfg.d.mouse_look, -2.75, 2.75); look.y = clampf(look.y - e.relative.y * cfg.d.mouse_look, -1.0, 1.45)

## while the menu waits for a key: "key:fire:0"
func _input(e: InputEvent) -> void:
	if not listening.begins_with("key:") or not e.is_pressed() or e.is_echo(): return
	var code := 0; if e is InputEventKey: code = e.physical_keycode
	elif e is InputEventMouseButton: code = -e.button_index
	if code == 0: return
	get_viewport().set_input_as_handled(); var w := listening.split(":"); listening = ""
	var from := "" if code == KEY_ESCAPE else set_key(w[1], int(w[2]), code); action.emit("key_set:" + from)

func listen(what: String) -> void: poll(); listening = what; _base = devs.map(func(d: Dictionary) -> Array: return [d.id, d.values.duplicate(), d.buttons.duplicate(), d.hat])

func _process(_dt: float) -> void:
	poll()
	if listening.begins_with("key:"): # a joystick button for this action
		for b in _base:
			var d := dev(b[0]); if d.is_empty(): continue
			var got := ""; for i in d.buttons.size(): if d.buttons[i] and not b[2][i]: got = str(i)
			if d.hat != b[3] and d.hat.length() > 0.5: got = ("up" if d.hat.y > 0 else "down") if absf(d.hat.y) > absf(d.hat.x) else "right" if d.hat.x > 0 else "left"
			b[2] = d.buttons.duplicate(); b[3] = d.hat; if got == "": continue
			var w := listening.split(":"); listening = ""; var c := "joy|%s|%s" % [b[0], got]; var from := set_key(w[1], int(w[2]), c); _was[c] = true; action.emit("key_set:" + from); return
		return
	if listening:
		for b in _base:
			var d := dev(b[0]); if d.is_empty(): continue
			for i in d.values.size(): if absf(d.values[i] - b[1][i]) > 0.5: set_axis(listening.substr(5), b[0], i); listening = ""; action.emit("assigned"); return
		return
	if _map.is_empty(): rebuild()
	for c in _joy: # presses that do something once
		var h := pressed(c); var a: String = _joy[c]
		if h and not _was.get(c, false) and not a in HOLD:
			if a == "centre": look = Vector2.ZERO
			else: action.emit(a)
		_was[c] = h

func _propeller(dt: float) -> void: ## its own axis, its own keys, or along with the throttle
	var a := axis("propeller"); var k := on("rpm_up") - on("rpm_down")
	if not is_nan(a): rpm = lerpf(1800, 3000, (a + 1) / 2); return
	if k != 0 and not own_prop: own_prop = true; if cfg.d.prop_link: action.emit("own_prop")
	if own_prop or not cfg.d.prop_link: rpm = clampf(rpm + k * 500 * dt, 1800, 3000)
	else: rpm = move_toward(rpm, book_rpm(throttle), 900 * dt)

static func go(cur: float, tgt: float, up: float, down: float) -> float: return move_toward(cur, tgt, down if tgt == 0.0 or signf(tgt) != signf(cur) else up)

func hats(dt: float) -> void: ## a hat looks around, except in the directions that were given another job
	for d in devs:
		var h: Vector2 = d.hat; for k in HAT: if _joy.has("joy|%s|%s" % [d.id, k]) and Vector2(h.x, -h.y).dot(HAT[k]) > 0.5: h = Vector2(0, h.y) if HAT[k].x != 0 else Vector2(h.x, 0)
		look = (look + Vector2(-h.x, h.y) * dt * 2.2).clamp(Vector2(-2.75, -1.0), Vector2(2.75, 1.45))
func looking(dt: float) -> void: ## joystick hat, also in replays
	zoom = down("zoom"); target = down("target"); hats(dt)

func update(dt: float) -> void:
	var kr := on("roll_right") - on("roll_left"); var kp := on("nose_up") - on("nose_down"); var ky := on("rudder_right") - on("rudder_left")
	var all_ := down("fire"); var mg_ := down("fire_mg"); var mk_ := down("fire_mk"); fire = all_ or mg_ or mk_; guns = [all_ or mg_ or not mk_, all_ or mk_ or not mg_]; var br := on("brake"); target = down("target"); zoom = down("zoom")
	var ar := axis("roll"); var ap := axis("pitch"); var ay := axis("yaw"); var at := axis("throttle"); var dz: float = cfg.d.deadzone; var cv: float = cfg.d.curve
	if not is_nan(at): # the lever takes over once it moves
		if is_nan(_lever): _lever = at
		if absf(at - _lever) > 0.02: _lever_on = true
		if _lever_on: throttle = (at + 1) / 2
	hats(dt)
	roll = shape(ar, dz, cv) if not is_nan(ar) and kr == 0 else go(roll, kr, 2.6 * dt, 5 * dt); pitch = shape(ap, dz, cv) if not is_nan(ap) and kp == 0 else go(pitch, kp, 1.7 * dt, 4 * dt); yaw = shape(ay, dz, cv) if not is_nan(ay) and ky == 0 else go(yaw, ky, 2.2 * dt, 4 * dt)
	throttle = clampf(throttle + (on("throttle_up") - on("throttle_down")) * dt * 0.45, 0, 1); _propeller(dt); _key_brake = move_toward(_key_brake, br, dt * 3); var tl := toe("brake_left"); var tr := toe("brake_right"); var most := maxf(tl, tr)
	brake = maxf(_key_brake, most); skew = (tr - tl) / most if most > maxf(_key_brake, 0.02) else yaw # with one brake key the pedals choose the wheel
	trim.x = clampf(trim.x + (on("trim_down") - on("trim_up")) * dt * 0.25, -1, 1); trim.y = clampf(trim.y + (on("trim_right") - on("trim_left")) * dt * 0.25, -1, 1)
