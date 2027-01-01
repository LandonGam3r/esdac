class_name Settings extends RefCounted
## Saved choices. Every change of shape gets a new SCHEMA number and one step in `_migrate`.
## Never edit an old step. A file from a newer version keeps everything this version understands.
const SCHEMA := 6
const PATH := "user://settings.json"
var path := PATH
var d := defaults()

static func defaults() -> Dictionary:
	return {"schema": SCHEMA, "units": "imperial", "quality": 1, "auto_res": true, "fullscreen": false, "markers": true, "lead": false, "assist": 1, "sight": 1, "sight_auto": true, "sight_span": 37, "arena_side": 2, "arena_a": 0, "arena_b": 1, "plane": 0, "foe": 1, "arena_pick": 0, "arena_height": 2, "arena_loop": true, "unlimited": false, "volume": 0.7, "mouse_look": 0.0025, "clouds": 2, "turbulence": 1, "skill": 1, "allies": 1, "enemies": 2, "blackout": true, "prop_link": true, "deadzone": 0.04, "curve": 0.3, "recorders": false, "discord": true, "discord_id": "", "keys": {}, "pilots": 1, "train": 2, "driver": "auto", "presence_url": "", "clips": 1, "clip_host": "", "clip_key": "", "clip_keep": false, "clip_size": 0, "discord_every": 15, "discord_pack": false, "net_name": "", "net_side": 0, "net_line": 0, "weather": 2, "net_invite": true, "join_links": false, "join_exe": "", "suit": true, "axes": {}}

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
		3: # joystick buttons had their own short list; now they stand between the keys, for every action. Learning pilots replaced "trained" and "half and half"
			var ks: Dictionary = s.get("keys", {}) if s.get("keys") is Dictionary else {}; var bs: Variant = s.get("buttons")
			for fn in (bs if bs is Dictionary else {}):
				var b: Variant = bs[fn]; if not (b is Array and b.size() == 2 and b[0] is String and int(b[1]) >= 0): continue
				var l: Array = ks[fn] if ks.get(fn) is Array else []
				if l.is_empty() and not ks.has(fn): for q in Controls.ACTIONS: if q[1] == fn: l = q[3].duplicate()
				l.append("joy|%s|%d" % [b[0], int(b[1])]); ks[fn] = l
			s["keys"] = ks; s.erase("buttons"); s["pilots"] = 1 if int(s.get("pilots", 0)) > 0 else 0
		4: # clips were full or light; now there is a step in between
			s["clip_size"] = 2 if s.get("clip_light", false) else 0; s.erase("clip_light")
		5: # flight help was on or off; now there is a light one that leaves the stick to the player
			s["assist"] = 1 if s.get("assist", true) else 0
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
	o.axes = _binds(o.axes, 3); o.keys = _keys(o.keys); o.deadzone = clampf(o.deadzone, 0, 0.4); o.curve = clampf(o.curve, 0, 1); o.schema = SCHEMA; return o

## name -> [device id, axis or button number, flipped]; anything malformed is dropped
static func _binds(v: Dictionary, n: int) -> Dictionary:
	var o := {}
	for k in v:
		if v[k] is Array and v[k].size() == n and v[k][0] is String: o[k] = [v[k][0], int(v[k][1])] + ([bool(v[k][2])] if n == 3 else [])
	return o

## action -> at most three keys or joystick buttons; unknown actions and malformed entries are dropped, so the usual keys come back
static func _keys(v: Dictionary) -> Dictionary:
	var o := {}; var known := Controls.ACTIONS.map(func(q: Array) -> String: return q[1])
	for k in v: if k in known and v[k] is Array: o[k] = v[k].filter(func(c: Variant) -> bool: return c is String and c.split("|").size() == 3 and c.begins_with("joy|") or (c is float or c is int) and int(c) != 0).map(func(c: Variant) -> Variant: return c if c is String else int(c)).slice(0, 3)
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
