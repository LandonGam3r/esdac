class_name Settings extends RefCounted
## Saved choices. Every change of shape gets a new SCHEMA number and one step in `_migrate`.
## Never edit an old step. A file from a newer version keeps everything this version understands.
const SCHEMA := 3
const PATH := "user://settings.json"
var path := PATH
var d := defaults()

static func defaults() -> Dictionary:
	return {"schema": SCHEMA, "units": "imperial", "quality": 1, "auto_res": true, "fullscreen": false, "markers": true, "lead": false, "assist": true, "unlimited": false, "volume": 0.7, "mouse_look": 0.0025, "clouds": 2, "turbulence": 1, "skill": 1, "allies": 1, "enemies": 2, "blackout": true, "deadzone": 0.04, "curve": 0.3, "recorders": false, "discord": true, "discord_id": "", "keys": {}, "pilots": 0, "discord_every": 15, "discord_pack": false, "axes": {}, "buttons": {}}

static func _migrate(s: Dictionary, from: int) -> Dictionary:
	match from:
		1: # early test builds kept one joystick for everything
			if s.has("stick") and s.stick is Dictionary: s["sticks"] = {"any": s.stick}
			s.erase("stick")
		2: # joysticks each had their own full set of controls, so pedals also moved roll and pitch. Now each control has one axis.
			# Feel is kept; the axes are recognised again, because the old numbers do not match the new reader.
			for g in (s.sticks.values() if s.get("sticks") is Dictionary else []):
				if g is Dictionary: s["deadzone"] = float(g.get("deadzone", 0.04)); s["curve"] = float(g.get("curve", 0.3)); break
			s.erase("sticks")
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
	o.axes = _binds(o.axes, 3); o.buttons = _binds(o.buttons, 2); o.keys = _keys(o.keys); o.deadzone = clampf(o.deadzone, 0, 0.4); o.curve = clampf(o.curve, 0, 1); o.schema = SCHEMA; return o

## name -> [device id, axis or button number, flipped]; anything malformed is dropped
static func _binds(v: Dictionary, n: int) -> Dictionary:
	var o := {}
	for k in v:
		if v[k] is Array and v[k].size() == n and v[k][0] is String: o[k] = [v[k][0], int(v[k][1])] + ([bool(v[k][2])] if n == 3 else [])
	return o

## action -> at most two key codes; unknown actions and malformed entries are dropped, so the usual keys come back
static func _keys(v: Dictionary) -> Dictionary:
	var o := {}; var known := Controls.ACTIONS.map(func(q: Array) -> String: return q[1])
	for k in v: if k in known and v[k] is Array: o[k] = v[k].filter(func(c: Variant) -> bool: return (c is float or c is int) and int(c) != 0).map(func(c: Variant) -> int: return int(c)).slice(0, 2)
	return o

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
