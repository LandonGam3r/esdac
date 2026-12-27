class_name Controls extends Node
## Keyboard, mouse and joystick turned into the same few numbers.
signal action(name: String)
var cfg: Settings
var roll := 0.0
var pitch := 0.0
var yaw := 0.0
var throttle := 0.75
var rpm := 3000.0
var brake := 0.0
var fire := false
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
const AXES := ["roll", "pitch", "yaw", "throttle"]
const HELD := ["fire", "brake", "target"]
var dragging := false
## every key action: group, name in the settings, text, usual keys. Mouse buttons are negative (-1 left, -2 right, -3 middle)
const ACTIONS := [
	["Flying", "roll_left", "Roll left", [KEY_A, KEY_LEFT]], ["Flying", "roll_right", "Roll right", [KEY_D, KEY_RIGHT]], ["Flying", "nose_down", "Nose down", [KEY_W, KEY_UP]], ["Flying", "nose_up", "Nose up", [KEY_S, KEY_DOWN]], ["Flying", "rudder_left", "Rudder left", [KEY_Q]], ["Flying", "rudder_right", "Rudder right", [KEY_E]],
	["Flying", "throttle_up", "Throttle up", [KEY_R]], ["Flying", "throttle_down", "Throttle down", [KEY_X]], ["Flying", "wep", "Emergency power", [KEY_T]], ["Flying", "rpm_up", "Propeller faster", [KEY_BRACKETRIGHT]], ["Flying", "rpm_down", "Propeller slower", [KEY_BRACKETLEFT]],
	["Flying", "gear", "Landing gear", [KEY_G]], ["Flying", "flap_down", "Flaps down", [KEY_V]], ["Flying", "flap_up", "Flaps up", [KEY_C]], ["Flying", "brake", "Brakes (hold)", [KEY_B]], ["Flying", "trim", "Trim for this moment", [KEY_K]], ["Flying", "trim_down", "Trim nose up", [KEY_SEMICOLON]], ["Flying", "trim_up", "Trim nose down", [KEY_APOSTROPHE]], ["Flying", "trim_left", "Rudder trim left", [KEY_COMMA]], ["Flying", "trim_right", "Rudder trim right", [KEY_PERIOD]], ["Flying", "assist", "Flight help", [KEY_H]], ["Flying", "autopilot", "Autopilot", [KEY_L]],
	["Fighting", "fire", "Fire (hold)", [KEY_SPACE, -1]], ["Fighting", "target", "Eyes on the enemy (hold)", [KEY_F]], ["Fighting", "next_target", "Next enemy", [KEY_N]], ["Fighting", "zoom", "Zoom (hold)", [KEY_Z]], ["Fighting", "markers", "Aircraft markers", [KEY_F2]], ["Fighting", "lead", "Show where to aim", [KEY_F3]],
	["Looking", "view", "Next view", [KEY_TAB]], ["Looking", "view1", "Cockpit", [KEY_1]], ["Looking", "view2", "Chase", [KEY_2]], ["Looking", "view3", "Fly-by", [KEY_3]], ["Looking", "view4", "Target", [KEY_4]], ["Looking", "look", "Look around (hold and drag)", [-2]], ["Looking", "centre", "Look straight ahead", [-3]], ["Looking", "cutaway", "Look inside", [KEY_F4]],
	["Time", "slower", "Slower", [KEY_MINUS, KEY_KP_SUBTRACT]], ["Time", "faster", "Faster", [KEY_EQUAL, KEY_KP_ADD]], ["Time", "replay", "Replay", [KEY_F5]], ["Time", "pause", "Pause", [KEY_P]], ["Time", "restart", "Start again", [KEY_BACKSPACE]],
	["Other", "help", "Show the keys", [KEY_F1]], ["Other", "units", "Metric or imperial", [KEY_U]], ["Other", "mute", "Sound on or off", [KEY_M]], ["Other", "fullscreen", "Full screen", [KEY_F11]], ["Other", "photo", "Save a picture", [KEY_F12]]]
const HOLD := ["roll_left", "roll_right", "nose_down", "nose_up", "rudder_left", "rudder_right", "throttle_up", "throttle_down", "rpm_up", "rpm_down", "brake", "trim_down", "trim_up", "trim_left", "trim_right", "fire", "target", "zoom", "look"]
var _map := {} ## key code -> action, rebuilt when a key changes

func keys_for(a: String) -> Array:
	if cfg.d.keys.has(a): return cfg.d.keys[a]
	for q in ACTIONS: if q[1] == a: return q[3]
	return []
func rebuild() -> void:
	_map.clear()
	for q in ACTIONS: for c in keys_for(q[1]): _map[int(c)] = q[1]
## give an action a key. It leaves the action it had, whose name is returned. slot 0 or 1; code 0 clears the slot
func set_key(a: String, slot: int, code: int) -> String:
	rebuild(); var from: String = _map.get(code, "") if code else ""
	if from: var o := keys_for(from).duplicate(); o.erase(code); cfg.d.keys[from] = o
	var k := keys_for(a).duplicate()
	if code == 0:
		if slot < k.size(): k.remove_at(slot)
	elif slot < k.size(): k[slot] = code
	else: k.append(code)
	cfg.d.keys[a] = k; rebuild(); cfg.save_file(); return from if from != a else ""
static func key_name(c: int) -> String:
	if c < 0: return ["Left mouse", "Right mouse", "Middle mouse", "Wheel up", "Wheel down", "", "", "Mouse 4", "Mouse 5"][clampi(-c - 1, 0, 8)]
	var n: int = DisplayServer.keyboard_get_keycode_from_physical(c) if DisplayServer.get_name() != "headless" else c; var t := OS.get_keycode_string(n if n else c); return {"BracketLeft": "[", "BracketRight": "]", "Semicolon": ";", "Apostrophe": "'", "Comma": ",", "Period": ".", "Minus": "-", "Equal": "=", "Slash": "/", "BackSlash": "\\", "QuoteLeft": "`", "Kp Subtract": "Num -", "Kp Add": "Num +"}.get(t, t)
func names_for(a: String) -> String: var o := keys_for(a).map(func(c: Variant) -> String: return key_name(int(c))); return " or ".join(PackedStringArray(o)) if o else "none"
func down(a: String) -> bool:
	for c in keys_for(a): if (Input.is_mouse_button_pressed(-c) if c < 0 else Input.is_physical_key_pressed(c)): return true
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
	for o in cfg.d.axes: if g and cfg.d.axes[o][0] == g[0] and cfg.d.axes[o][1] == g[1]: return [] # already used for something else
	return g

func button_for(fn: String) -> Array:
	if cfg.d.buttons.has(fn): return cfg.d.buttons[fn] if cfg.d.buttons[fn][1] >= 0 else []
	if fn != "fire": return []
	for d in devs:
		if is_pedals(d) or is_lever(d) or d.buttons.is_empty(): continue
		for o in cfg.d.buttons.values(): if o[0] == d.id and o[1] == 0: return []
		return [d.id, 0]
	return []

func axis(fn: String) -> float: ## -1 to 1, NAN when nothing moves this control
	var m := axis_for(fn); if m.is_empty(): return NAN
	var d := dev(m[0]); if d.is_empty() or m[1] >= d.values.size(): return NAN
	return clampf(d.values[m[1]], -1, 1) * (-1.0 if m[2] else 1.0)

func held(fn: String) -> bool:
	var m := button_for(fn); if m.is_empty(): return false
	var d := dev(m[0]); return not d.is_empty() and m[1] < d.buttons.size() and d.buttons[m[1]] != 0

func set_axis(fn: String, id: String, i: int) -> void: ## one axis, one control
	var flip: bool = axis_for(fn)[2] if axis_for(fn) else fn == "throttle"
	for o in AXES: var m := axis_for(o); if o != fn and m and m[0] == id and m[1] == i: cfg.d.axes[o] = ["", -1, false]
	cfg.d.axes[fn] = [id, i, flip]; _lever = NAN; _lever_on = false; cfg.save_file()

func flip(fn: String, on: bool) -> void: var m := axis_for(fn); if m: cfg.d.axes[fn] = [m[0], m[1], on]; cfg.save_file()

func set_button(fn: String, id: String, i: int) -> void:
	for o in cfg.d.buttons.keys(): if cfg.d.buttons[o][0] == id and cfg.d.buttons[o][1] == i: cfg.d.buttons.erase(o)
	cfg.d.buttons[fn] = [id, i]; cfg.save_file()

func label(m: Array, button := false) -> String:
	if m.is_empty(): return "none"
	var d := dev(m[0]); if d.is_empty(): return "not connected"
	return "%s, %s" % [d.name, "button %d" % (m[1] + 1) if button else "%s axis" % d.axes[m[1]]]

func reset(t: float) -> void:
	roll = 0; pitch = 0; yaw = 0; throttle = t; rpm = 3000; brake = 0; look = Vector2.ZERO; trim = Vector3.ZERO; _lever = NAN; _lever_on = false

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

func listen(what: String) -> void: poll(); listening = what; _base = devs.map(func(d: Dictionary) -> Array: return [d.id, d.values.duplicate(), d.buttons.duplicate()])

func _process(_dt: float) -> void:
	poll()
	if listening.begins_with("key:"): return
	if listening:
		for b in _base:
			var d := dev(b[0]); if d.is_empty(): continue
			if listening.begins_with("axis:"):
				for i in d.values.size(): if absf(d.values[i] - b[1][i]) > 0.5: set_axis(listening.substr(5), b[0], i); listening = ""; action.emit("assigned"); return
			else:
				for i in d.buttons.size():
					if d.buttons[i] and not b[2][i]: set_button(listening.substr(7), b[0], i); listening = ""; _was[cfg.d.buttons.keys()[-1]] = true; action.emit("assigned"); return
		return
	for fn in cfg.d.buttons: # presses that do something once
		if fn in HELD: continue
		var h := held(fn); if h and not _was.get(fn, false): action.emit(fn)
		_was[fn] = h

static func go(cur: float, tgt: float, up: float, down: float) -> float: return move_toward(cur, tgt, down if tgt == 0.0 or signf(tgt) != signf(cur) else up)

func looking(dt: float) -> void: ## joystick hat, also in replays
	zoom = down("zoom"); target = down("target") or held("target"); for d in devs: look = (look + Vector2(-d.hat.x, d.hat.y) * dt * 2.2).clamp(Vector2(-2.75, -1.0), Vector2(2.75, 1.45))

func update(dt: float) -> void:
	var kr := on("roll_right") - on("roll_left"); var kp := on("nose_up") - on("nose_down"); var ky := on("rudder_right") - on("rudder_left")
	fire = down("fire") or held("fire"); var br := maxf(on("brake"), float(held("brake"))); target = down("target") or held("target"); zoom = down("zoom")
	var ar := axis("roll"); var ap := axis("pitch"); var ay := axis("yaw"); var at := axis("throttle"); var dz: float = cfg.d.deadzone; var cv: float = cfg.d.curve
	if not is_nan(at): # the lever takes over once it moves
		if is_nan(_lever): _lever = at
		if absf(at - _lever) > 0.02: _lever_on = true
		if _lever_on: throttle = (at + 1) / 2
	for d in devs: look = (look + Vector2(-d.hat.x, d.hat.y) * dt * 2.2).clamp(Vector2(-2.75, -1.0), Vector2(2.75, 1.45))
	roll = shape(ar, dz, cv) if not is_nan(ar) and kr == 0 else go(roll, kr, 2.6 * dt, 5 * dt); pitch = shape(ap, dz, cv) if not is_nan(ap) and kp == 0 else go(pitch, kp, 1.7 * dt, 4 * dt); yaw = shape(ay, dz, cv) if not is_nan(ay) and ky == 0 else go(yaw, ky, 2.2 * dt, 4 * dt)
	throttle = clampf(throttle + (on("throttle_up") - on("throttle_down")) * dt * 0.45, 0, 1); rpm = clampf(rpm + (on("rpm_up") - on("rpm_down")) * 500 * dt, 1600, 3000); brake = move_toward(brake, br, dt * 3)
	trim.x = clampf(trim.x + (on("trim_down") - on("trim_up")) * dt * 0.25, -1, 1); trim.y = clampf(trim.y + (on("trim_right") - on("trim_left")) * dt * 0.25, -1, 1)
