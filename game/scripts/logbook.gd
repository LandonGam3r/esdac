class_name Logbook extends RefCounted
## The player's own record: every flight, the totals and a rating against the learning pilots. It stays on this computer.
## Shape changes get a new SCHEMA number and a step in `_migrate`, as in settings.gd.
const SCHEMA := 1
const KEEP := 60 ## flights kept one by one; older ones live on in the totals
const START := 1200.0
var path := "user://logbook.json"
var d := defaults()
var now := {} ## the flight in progress

static func defaults() -> Dictionary: return {"schema": SCHEMA, "first": 0, "last": 0, "sorties": 0, "seconds": 0.0, "kills": 0, "hits": 0, "shots": 0, "landings": 0, "lost": 0, "faints": 0, "online": 0, "rating": START, "duels": 0, "won": 0, "best": {"height": 0.0, "speed": 0.0, "g": 0.0, "kills": 0, "longest": 0.0, "softest": 0.0}, "flights": []}
static func _migrate(s: Dictionary, _from: int) -> Dictionary: return s
static func upgrade(raw: Variant) -> Dictionary:
	var o := defaults(); if not raw is Dictionary: return o
	var s: Dictionary = raw.duplicate(true)
	for v in range(int(s.get("schema", 1)), SCHEMA): s = _migrate(s, v)
	for k in o:
		var v: Variant = s.get(k); if not (v is float or v is int) or not is_finite(float(v)): continue
		if o[k] is int: o[k] = maxi(0, int(v))
		elif o[k] is float: o[k] = maxf(0.0, float(v))
	if s.get("best") is Dictionary:
		for k in o.best: if (s.best.get(k) is float or s.best.get(k) is int) and is_finite(float(s.best[k])): o.best[k] = maxf(0.0, float(s.best[k]))
	o.best.kills = int(o.best.kills); o.schema = SCHEMA; if s.get("flights") is Array: o.flights = s.flights.filter(func(f: Variant) -> bool: return f is Dictionary and f.has_all(["at", "mode", "secs", "kills", "end"])).slice(-KEEP)
	for f in o.flights: for k in f: if f[k] is float: f[k] = int(f[k])
	return o
func load_file() -> void:
	if not FileAccess.file_exists(path): return
	var j := JSON.new(); var ok := j.parse(FileAccess.get_file_as_string(path)) == OK and j.data is Dictionary
	if not ok: DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path + ".old")) # keep what we cannot read
	d = upgrade(j.data if ok else null)
func save_file() -> void:
	var f := FileAccess.open(path + ".new", FileAccess.WRITE); if f == null: return
	f.store_string(JSON.stringify(d, "\t")); f.close(); DirAccess.rename_absolute(ProjectSettings.globalize_path(path + ".new"), ProjectSettings.globalize_path(path))

func begin(mode: String) -> void: finish("left"); now = {"mode": mode, "air": 0.0, "high": 0.0, "fast": 0.0, "g": 0.0, "kills": 0, "hits": 0, "shots": 0, "faints": 0, "land": 0, "soft": 0.0, "sink": 0.0, "up": false, "end": ""}
func tick(dt: float, r: Dictionary, kills: int, hits: int, shots: int, faints: int, dead: bool) -> void:
	if now.is_empty() or now.end: return
	now.kills = kills; now.hits = hits; now.shots = shots; now.faints = faints
	if not r.on_ground and r.agl > 5.0: now.air += dt; now.up = true; now.high = maxf(now.high, r.alt); now.fast = maxf(now.fast, r.tas); now.g = maxf(now.g, r.g); now.end = ""
	elif r.on_ground and now.up and r.tas < 12.0 and not dead: now.up = false; now.land += 1; now.soft = now.sink
	if dead: now.end = "down"
func touched(sink: float) -> void: if not now.is_empty(): now.sink = maxf(0.01, sink)
## the flight is over: write it down when it was one
func finish(how: String) -> bool:
	if now.is_empty(): return false
	var f := now; now = {}; if f.air < 10.0: return false
	if f.end == "": f.end = "landed" if f.land and not f.up else how
	var t := int(Time.get_unix_time_from_system()); if d.first == 0: d.first = t
	d.last = t; d.sorties += 1; d.seconds += f.air; d.kills += f.kills; d.hits += f.hits; d.shots += f.shots; d.landings += f.land; d.faints += f.faints; d.lost += int(f.end == "down"); d.online += int(f.mode == "online")
	var b: Dictionary = d.best; b.height = maxf(b.height, f.high); b.speed = maxf(b.speed, f.fast); b.g = maxf(b.g, f.g); b.kills = maxi(b.kills, f.kills); b.longest = maxf(b.longest, f.air); if f.land: b.softest = f.soft if b.softest <= 0 else minf(b.softest, f.soft)
	d.flights.append({"at": t, "mode": f.mode, "secs": roundi(f.air), "kills": f.kills, "hits": f.hits, "shots": f.shots, "height": roundi(f.high), "speed": roundi(f.fast), "end": f.end}); d.flights = d.flights.slice(-KEEP); save_file(); return true
## a decided fight against a pilot of the squadron. won: 1, undecided 0.5, lost 0. The same sum that rates them (Elo)
func duel(won: float, his: float) -> void: d.duels += 1; d.won += int(won == 1.0); d.rating = maxf(100.0, d.rating + (40.0 if d.duels <= 20 else 20.0) * (won - 1.0 / (1.0 + pow(10.0, (his - d.rating) / 400.0))))

static func hours(s: float) -> String: return "%d min" % roundi(s / 60) if s < 5400 else "%.1f hours" % (s / 3600)
static func when(t: int) -> String:
	if t <= 0: return "never"
	var days := int(floorf((Time.get_unix_time_from_system() + _zone()) / 86400) - floorf((t + _zone()) / 86400)); var c := Time.get_datetime_dict_from_unix_time(t + int(_zone())); return ("today" if days <= 0 else "yesterday" if days == 1 else "%d %s %d" % [c.day, ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"][c.month - 1], c.year]) + ", %02d:%02d" % [c.hour, c.minute]
static func _zone() -> float: return Time.get_time_zone_from_system().bias * 60.0
const MODES := {"runway": "Take-off", "cold": "Cold start", "free": "Free flight", "fight": "Dogfight", "online": "Multiplayer", "practice": "Practice"}
const ENDS := {"landed": "landed", "down": "did not come home", "left": "left in the air"}
