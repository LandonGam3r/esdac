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
var _base := {}
var _thr := {}
var dragging := false
const KEYS := {KEY_G: "gear", KEY_V: "flap_down", KEY_C: "flap_up", KEY_T: "wep", KEY_L: "autopilot", KEY_H: "assist", KEY_P: "pause", KEY_ESCAPE: "menu", KEY_1: "view1", KEY_2: "view2", KEY_3: "view3", KEY_4: "view4", KEY_TAB: "view", KEY_U: "units", KEY_M: "mute", KEY_K: "trim", KEY_BACKSPACE: "restart", KEY_N: "next_target", KEY_F2: "markers", KEY_F3: "lead", KEY_F11: "fullscreen", KEY_F12: "photo", KEY_F1: "help"}

static func axis_of(s: Dictionary, dev: int, n: String) -> float:
	var m: Array = s.axes[n]
	return 0.0 if m[0] < 0 else clampf(Input.get_joy_axis(dev, m[0]), -1, 1) * (-1.0 if m[1] else 1.0)

static func shape(v: float, s: Dictionary) -> float:
	var a: float = maxf(0.0, absf(v) - s.deadzone) / (1.0 - s.deadzone)
	return signf(v) * lerpf(a, a * a * a, s.curve)

func reset(t: float) -> void:
	roll = 0; pitch = 0; yaw = 0; throttle = t; rpm = 3000; brake = 0; look = Vector2.ZERO; trim = Vector3.ZERO; _thr.clear()

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and KEYS.has(e.physical_keycode): action.emit(KEYS[e.physical_keycode]); get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_RIGHT: dragging = e.pressed
		elif e.button_index == MOUSE_BUTTON_MIDDLE and e.pressed: look = Vector2.ZERO
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_UP: action.emit("closer")
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN: action.emit("further")
	elif e is InputEventMouseMotion and dragging:
		look.x = clampf(look.x - e.relative.x * cfg.d.mouse_look, -2.75, 2.75); look.y = clampf(look.y - e.relative.y * cfg.d.mouse_look, -1.0, 1.45)

func _input(e: InputEvent) -> void:
	if e is InputEventJoypadButton and e.pressed:
		var s := cfg.stick(Input.get_joy_guid(e.device))
		if listening.begins_with("button:"):
			for b in s.buttons: if s.buttons[b] == e.button_index: s.buttons[b] = -1
			s.buttons[listening.substr(7)] = e.button_index; listening = ""; cfg.save_file(); action.emit("assigned"); return
		for b in s.buttons:
			if s.buttons[b] == e.button_index and b not in ["fire", "brake", "target"]: action.emit(b)

func listen(what: String) -> void:
	listening = what; _base.clear()
	for dev in Input.get_connected_joypads():
		for a in 10: _base[[dev, a]] = Input.get_joy_axis(dev, a)

func _process(_dt: float) -> void:
	if not listening.begins_with("axis:"): return
	for k in _base:
		if absf(Input.get_joy_axis(k[0], k[1]) - _base[k]) > 0.55:
			var s := cfg.stick(Input.get_joy_guid(k[0])); var n := listening.substr(5)
			for a in s.axes: if s.axes[a][0] == k[1]: s.axes[a][0] = -1
			s.axes[n][0] = k[1]; listening = ""; _thr.clear(); cfg.save_file(); action.emit("assigned"); return

static func k(c: Key) -> float: return 1.0 if Input.is_physical_key_pressed(c) else 0.0
static func go(cur: float, tgt: float, up: float, down: float) -> float: return move_toward(cur, tgt, down if tgt == 0.0 or signf(tgt) != signf(cur) else up)

func update(dt: float) -> void:
	var kr := clampf(k(KEY_D) + k(KEY_RIGHT) - k(KEY_A) - k(KEY_LEFT), -1, 1); var kp := clampf(k(KEY_S) + k(KEY_DOWN) - k(KEY_W) - k(KEY_UP), -1, 1); var ky := k(KEY_E) - k(KEY_Q)
	var sr := 0.0; var sp := 0.0; var sy := 0.0; var has := false; fire = k(KEY_SPACE) > 0 or (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not dragging); var br := k(KEY_B); target = k(KEY_F) > 0; zoom = k(KEY_Z) > 0
	for dev in Input.get_connected_joypads(): # stick, separate throttle and pedals may all be different devices
		var s := cfg.stick(Input.get_joy_guid(dev)); has = true; sr += shape(axis_of(s, dev, "roll"), s); sp += shape(axis_of(s, dev, "pitch"), s); sy += shape(axis_of(s, dev, "yaw"), s)
		if s.axes.throttle[0] >= 0:
			var t := axis_of(s, dev, "throttle")
			if not _thr.has(dev): _thr[dev] = t
			elif absf(t - _thr[dev]) > 0.012 or _thr.has([dev]): _thr[[dev]] = true; throttle = (t + 1) / 2 # the lever takes over once it moves
		var B: Dictionary = s.buttons
		if B.fire >= 0 and Input.is_joy_button_pressed(dev, B.fire): fire = true
		if B.brake >= 0 and Input.is_joy_button_pressed(dev, B.brake): br = 1
		if B.target >= 0 and Input.is_joy_button_pressed(dev, B.target): target = true
		var hat := Vector2(float(Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_LEFT)) - float(Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_RIGHT)), float(Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_UP)) - float(Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_DOWN)))
		look += hat * dt * 2.2; look = look.clamp(Vector2(-2.75, -1.0), Vector2(2.75, 1.45))
	if has and kr == 0: roll = clampf(sr, -1, 1)
	else: roll = go(roll, kr, 2.6 * dt, 5 * dt)
	if has and kp == 0: pitch = clampf(sp, -1, 1)
	else: pitch = go(pitch, kp, 1.7 * dt, 4 * dt)
	if has and ky == 0 and absf(sy) > 0.001: yaw = clampf(sy, -1, 1)
	else: yaw = go(yaw, ky, 2.2 * dt, 4 * dt)
	throttle = clampf(throttle + (k(KEY_R) - k(KEY_X)) * dt * 0.45, 0, 1); rpm = clampf(rpm + (k(KEY_BRACKETRIGHT) - k(KEY_BRACKETLEFT)) * 500 * dt, 1600, 3000); brake = move_toward(brake, br, dt * 3)
	trim.x = clampf(trim.x + (k(KEY_SEMICOLON) - k(KEY_APOSTROPHE)) * dt * 0.25, -1, 1); trim.y = clampf(trim.y + (k(KEY_PERIOD) - k(KEY_COMMA)) * dt * 0.25, -1, 1)
