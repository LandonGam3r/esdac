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
const KEYS := {KEY_G: "gear", KEY_V: "flap_down", KEY_C: "flap_up", KEY_T: "wep", KEY_L: "autopilot", KEY_H: "assist", KEY_P: "pause", KEY_ESCAPE: "menu", KEY_1: "view1", KEY_2: "view2", KEY_3: "view3", KEY_4: "view4", KEY_TAB: "view", KEY_U: "units", KEY_M: "mute", KEY_K: "trim", KEY_BACKSPACE: "restart", KEY_N: "next_target", KEY_F2: "markers", KEY_F4: "cutaway", KEY_F3: "lead", KEY_F11: "fullscreen", KEY_F12: "photo", KEY_F1: "help"}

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
	if e is InputEventKey and e.pressed and not e.echo and KEYS.has(e.physical_keycode): action.emit(KEYS[e.physical_keycode]); get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_RIGHT: dragging = e.pressed
		elif e.button_index == MOUSE_BUTTON_MIDDLE and e.pressed: look = Vector2.ZERO
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_UP: action.emit("closer")
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN: action.emit("further")
	elif e is InputEventMouseMotion and dragging:
		look.x = clampf(look.x - e.relative.x * cfg.d.mouse_look, -2.75, 2.75); look.y = clampf(look.y - e.relative.y * cfg.d.mouse_look, -1.0, 1.45)

func listen(what: String) -> void: poll(); listening = what; _base = devs.map(func(d: Dictionary) -> Array: return [d.id, d.values.duplicate(), d.buttons.duplicate()])

func _process(_dt: float) -> void:
	poll()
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

static func k(c: Key) -> float: return 1.0 if Input.is_physical_key_pressed(c) else 0.0
static func go(cur: float, tgt: float, up: float, down: float) -> float: return move_toward(cur, tgt, down if tgt == 0.0 or signf(tgt) != signf(cur) else up)

func update(dt: float) -> void:
	var kr := clampf(k(KEY_D) + k(KEY_RIGHT) - k(KEY_A) - k(KEY_LEFT), -1, 1); var kp := clampf(k(KEY_S) + k(KEY_DOWN) - k(KEY_W) - k(KEY_UP), -1, 1); var ky := k(KEY_E) - k(KEY_Q)
	fire = k(KEY_SPACE) > 0 or (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not dragging) or held("fire"); var br := maxf(k(KEY_B), float(held("brake"))); target = k(KEY_F) > 0 or held("target"); zoom = k(KEY_Z) > 0
	var ar := axis("roll"); var ap := axis("pitch"); var ay := axis("yaw"); var at := axis("throttle"); var dz: float = cfg.d.deadzone; var cv: float = cfg.d.curve
	if not is_nan(at): # the lever takes over once it moves
		if is_nan(_lever): _lever = at
		if absf(at - _lever) > 0.02: _lever_on = true
		if _lever_on: throttle = (at + 1) / 2
	for d in devs: look = (look + Vector2(-d.hat.x, d.hat.y) * dt * 2.2).clamp(Vector2(-2.75, -1.0), Vector2(2.75, 1.45))
	roll = shape(ar, dz, cv) if not is_nan(ar) and kr == 0 else go(roll, kr, 2.6 * dt, 5 * dt); pitch = shape(ap, dz, cv) if not is_nan(ap) and kp == 0 else go(pitch, kp, 1.7 * dt, 4 * dt); yaw = shape(ay, dz, cv) if not is_nan(ay) and ky == 0 else go(yaw, ky, 2.2 * dt, 4 * dt)
	throttle = clampf(throttle + (k(KEY_R) - k(KEY_X)) * dt * 0.45, 0, 1); rpm = clampf(rpm + (k(KEY_BRACKETRIGHT) - k(KEY_BRACKETLEFT)) * 500 * dt, 1600, 3000); brake = move_toward(brake, br, dt * 3)
	trim.x = clampf(trim.x + (k(KEY_SEMICOLON) - k(KEY_APOSTROPHE)) * dt * 0.25, -1, 1); trim.y = clampf(trim.y + (k(KEY_PERIOD) - k(KEY_COMMA)) * dt * 0.25, -1, 1)
