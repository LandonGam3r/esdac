class_name Settings extends RefCounted
## Saved choices. Every change of shape gets a new SCHEMA number and one step in `_migrate`.
## Never edit an old step. A file from a newer version keeps everything this version understands.
const SCHEMA := 2
const PATH := "user://settings.json"
var path := PATH
var d := defaults()

static func defaults() -> Dictionary:
	return {"schema": SCHEMA, "units": "imperial", "quality": 1, "auto_res": true, "fullscreen": false, "markers": true, "lead": false, "assist": true, "unlimited": false, "volume": 0.7, "mouse_look": 0.0025, "clouds": 2, "turbulence": 1, "skill": 1, "allies": 1, "enemies": 2, "blackout": true, "sticks": {}}

static func stick_defaults() -> Dictionary:
	return {"axes": {"roll": [0, false], "pitch": [1, false], "yaw": [-1, false], "throttle": [-1, true]}, "buttons": {"fire": 0, "gear": -1, "flap_down": -1, "flap_up": -1, "brake": -1, "wep": -1, "view": -1, "target": -1}, "deadzone": 0.04, "curve": 0.3}

static func _migrate(s: Dictionary, from: int) -> Dictionary:
	match from:
		1: # early test builds kept one joystick for everything
			if s.has("stick") and s.stick is Dictionary: s["sticks"] = {"any": s.stick}
			s.erase("stick")
	return s

static func upgrade(raw: Variant) -> Dictionary:
	if not raw is Dictionary: return defaults()
	var s: Dictionary = raw.duplicate(true)
	for v in range(int(s.get("schema", 1)), SCHEMA): s = _migrate(s, v)
	var o := defaults()
	for k in o:
		if not s.has(k): continue
		var same := typeof(s[k]) == typeof(o[k])
		if o[k] is int and s[k] is float: o[k] = int(s[k])
		elif o[k] is float and s[k] is int: o[k] = float(s[k])
		elif same: o[k] = s[k]
	for g in o.sticks.keys(): o.sticks[g] = _fix_stick(o.sticks[g])
	o.schema = SCHEMA; return o

static func _fix_stick(s: Variant) -> Dictionary:
	var o := stick_defaults()
	if not s is Dictionary: return o
	for a in o.axes:
		var v = s.get("axes", {}).get(a)
		if v is Array and v.size() == 2: o.axes[a] = [int(v[0]), bool(v[1])]
	for b in o.buttons:
		if s.get("buttons", {}).has(b): o.buttons[b] = int(s.buttons[b])
	o.deadzone = clampf(float(s.get("deadzone", 0.04)), 0, 0.4); o.curve = clampf(float(s.get("curve", 0.3)), 0, 1); return o

func load_file() -> void:
	if not FileAccess.file_exists(path): return
	var txt := FileAccess.get_file_as_string(path); var raw = JSON.parse_string(txt)
	if raw is Dictionary and int(raw.get("schema", 1)) != SCHEMA: # keep the old file, so going back a version is safe
		var b := FileAccess.open(path.trim_suffix(".json") + "-v%d.json" % int(raw.get("schema", 1)), FileAccess.WRITE)
		if b: b.store_string(txt)
	d = upgrade(raw)

func save_file() -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(d, "\t"))

func stick(guid: String) -> Dictionary:
	if not d.sticks.has(guid): d.sticks[guid] = _fix_stick(d.sticks.get("any"))
	return d.sticks[guid]
