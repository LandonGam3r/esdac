class_name Presence extends RefCounted
## Shows on Discord what the aircraft is doing. Pages of telemetry take turns; news goes first; numbers are
## looked ahead to the middle of the time Discord will show them. See docs/MAINTENANCE.md.
const APP_ID := "1586740208001482879" ## built-in Discord application ID; the one in the settings goes first
const PICTURE := ["", "loop", "immelmann", "split_s", "aileron_roll", "barrel_roll", "break_turn", "sustained_turn", "zoom_climb", "steep_dive", "dive_pullout", "stall"]
var pipe := DiscordPresence.new()
var id := ""
var since := int(Time.get_unix_time_from_system())
var last := ""
var wait := 0.0
var count := 0
var turn := 0
var shown := {} ## the page that is on Discord now, for the lab
var told := "" ## news already shown
var asked := false ## a look ahead is on its way
var guess := {} ## the look ahead that is being checked against what really happens
var errs := {"ahead": [0.0, 0.0, 0], "plain": [0.0, 0.0, 0]} ## height and speed error added up, and how often

func apply(cfg: Settings) -> void:
	var want: String = (cfg.d.discord_id if cfg.d.discord_id else APP_ID) if cfg.d.discord else ""
	if want == id: return
	id = want; last = ""
	if id: pipe.start(id)
	else: pipe.stop()
func stop() -> void: pipe.stop(); id = ""
func status() -> String: return "Off" if id.is_empty() else ["That doesn't look like an application ID", "Looking for Discord", "Connected to Discord"][pipe.status()]

static func height(m: float, metric: bool) -> String: return "%d m" % (roundi(m / 10.0) * 10) if metric else "%d ft" % (roundi(m / 0.3048 / 50.0) * 50)
static func speed(v: float, metric: bool) -> String: return "%d km/h" % roundi(v * 3.6) if metric else "%d mph" % roundi(v / 0.44704)
static func compass(h: float) -> String: return ["N", "NE", "E", "SE", "S", "SW", "W", "NW"][posmod(roundi(h / (PI / 4)), 8)]
static func meter(v: float, n := 10) -> String: var k := clampi(roundi(v * n), 0, n); return "▰".repeat(k) + "▱".repeat(n - k)

## the state of the game as plain values, so the pages can be tested without a flight
static func facts(g: Node) -> Dictionary:
	var f := {"flying": g.flying, "mode": g.mode, "metric": g.cfg.d.units == "metric", "kills": g.kills, "left": g.enemies_left, "dead": g.planes[0].dead, "tempo": g.tempo, "replay": g.sim.replay_on(), "at": 0.0, "of": 0.0, "enemies": 0, "hits": g.my_hits, "shots": g.my_shots}
	f.r = g.r; f.s = g.sim.systems(0) if g.flying else {}; f.m = g.sim.moves() if g.flying else {}; f.enemies = g.planes.filter(func(p: Dictionary) -> bool: return p.team != 0).size() if g.mode == "fight" else 0
	if f.replay: f.at = g.sim.replay_time(); f.of = g.sim.replay_length()
	return f

## every page that makes sense now: id, details, state, picture
static func pages(f: Variant) -> Array:
	if f is Node: f = facts(f)
	var o := []; var M: bool = f.metric
	if not f.flying or f.r.is_empty(): return [{"id": "hangar", "details": "In the hangar", "state": "P-51D Mustang", "pic": "logo"}]
	if f.replay: return [{"id": "replay", "details": "Watching a replay", "state": "%s of %s%s" % [ReplayBar.clock(f.at), ReplayBar.clock(f.of), "" if f.tempo == 1.0 else ", %d times slower" % roundi(1.0 / f.tempo)], "pic": "replay"}]
	if f.dead: return [{"id": "down", "details": "Shot down" if f.mode == "fight" else "Down", "state": "%d shot down first" % f.kills if f.mode == "fight" and f.kills else "P-51D Mustang", "pic": "logo"}]
	var r: Dictionary = f.r; var s: Dictionary = f.s
	if r.get("on_ground", false): o.append({"id": "ground", "details": "On the runway", "state": "%d rpm" % roundi(r.rpm), "pic": "logo"})
	else: o.append({"id": "flight", "details": "%s, %s" % [height(r.alt, M), speed(r.ias, M)], "state": "Heading %s, %.1f g" % [compass(r.heading), r.g], "pic": "logo"})
	if f.mode == "fight": o.append({"id": "fight", "details": "Dogfight won" if f.left == 0 else "Dogfight, %d of %d left" % [f.left, f.enemies], "state": "%d shot down%s" % [f.kills, ", %d%% of rounds hit" % roundi(100.0 * f.hits / f.shots) if f.shots > 20 else ""], "pic": "fight"})
	if s:
		var hp: float = s.brake_hp; o.append({"id": "power", "details": "Merlin at %d hp" % maxi(0, roundi(hp)), "state": "%s %d inHg, %d rpm" % [meter(hp / 1720.0, 8), roundi(r.map), roundi(r.rpm)], "pic": "power_%d" % clampi(roundi(hp / 1720.0 * 5), 0, 5)})
		o.append({"id": "heat", "details": "Coolant %d °C, oil %d °C" % [roundi(s.cool_c), roundi(s.oil_c)], "state": "Oil %d psi, bearings %d °C" % [roundi(s.oil_psi), roundi(s.bearing_c)], "pic": "engine"})
		o.append({"id": "stress", "details": "Airframe at %d%% of its limit" % roundi(s.g_worst * 100), "state": "%s %.1f g" % [meter(s.g_worst, 8), r.g], "pic": "stress"})
		o.append({"id": "cylinder", "details": "Peak pressure %d psi" % roundi(s.peak_psi), "state": "%d power strokes a second" % roundi(r.rpm / 10.0), "pic": "engine"})
	if f.tempo < 1.0: o = [{"id": "slow", "details": "Time runs %d times slower" % roundi(1.0 / f.tempo), "state": "Merlin turning at %.1f rpm" % (r.rpm * f.tempo), "pic": "engine"}]
	return o

## something worth showing at once, or nothing
static func news(f: Dictionary) -> Dictionary:
	if not f.flying or f.replay or f.dead: return {}
	if f.m and f.m.kind > 0 and f.m.age < 12.0 and f.m.kind < PICTURE.size(): return {"id": "move", "key": "m%d.%d" % [f.m.kind, f.m.count[f.m.kind]], "details": f.m.name, "state": ("Up to %.1f g" % f.m.g if f.m.g > 1.5 else "At %.1f g" % f.m.g) + (", height %s%s" % ["+" if f.m.height >= 0 else "-", height(absf(f.m.height), f.metric)] if absf(f.m.height) > 30 else ""), "pic": PICTURE[f.m.kind]}
	return {}

func tick(dt: float, g: Node) -> void:
	check(g); wait -= dt
	var going: bool = g.flying and not g.paused and not g.planes[0].dead and not g.sim.replay_on() and g.tempo == 1.0
	if wait < 1.0 and not asked and going: g.sim.predict(8.5); asked = true ## ready just before it is sent
	if wait > 0: return
	var every: float = g.cfg.d.discord_every; wait = every; var f := facts(g); var plain: Dictionary = f.r; var a: Dictionary = g.sim.prediction() if asked else {}; asked = false
	if a and going and a.alive:
		f.r = f.r.duplicate(); for k in ["alt", "ias", "heading", "g"]: f.r[k] = a[k]
		if guess.is_empty(): guess = {"due": g.r.time + 7.5, "alt": a.alt, "ias": a.ias, "alt0": plain.alt, "ias0": plain.ias}
	var n := news(f); var p: Dictionary
	if n and n.key != told: told = n.key; p = n
	else: var L := pages(f); p = L[turn % L.size()]; turn += 1
	shown = p; if id.is_empty(): return
	var js := JSON.stringify(activity(p, f, g.cfg.d.discord_pack))
	if js != last: last = js; pipe.show(js); count += 1

func activity(p: Dictionary, f: Dictionary, pack: bool) -> Dictionary:
	var a := {"details": p.details, "state": p.state, "timestamps": {"start": since}, "assets": {"large_image": p.pic if pack else "logo", "large_text": "WW2 Flight Test Bed"}}
	if pack and p.pic != "logo": a.assets.small_image = "logo"; a.assets.small_text = "P-51D Mustang"
	if f.replay and f.tempo == 1.0: var now := int(Time.get_unix_time_from_system()); a.timestamps = {"start": now - int(f.at), "end": now + int(f.of - f.at)}
	return a

## how good is looking ahead, against simply showing the numbers of the moment of sending?
func check(g: Node) -> void:
	if guess.is_empty(): return
	if not g.flying or g.sim.replay_on() or g.planes[0].dead or g.r.time < guess.due - 8.0: guess = {}; return
	if g.r.time < guess.due: return
	for k in ["ahead", "plain"]: var z := "" if k == "ahead" else "0"; errs[k][0] += absf(guess["alt" + z] - g.r.alt); errs[k][1] += absf(guess["ias" + z] - g.r.ias); errs[k][2] += 1
	guess = {}
func report(metric := true) -> String:
	var n: int = errs.ahead[2]; if n == 0: return "Discord shows each update for 15 seconds. The game therefore flies ahead in the background and sends the numbers of 7.5 seconds later. Fly for half a minute to see here how well that works."
	return "Checked %d times, 7.5 seconds later. Looking ahead was off by %s and %s on average. The numbers of the moment of sending were off by %s and %s." % [n, height(errs.ahead[0] / n, metric), speed(errs.ahead[1] / n, metric), height(errs.plain[0] / n, metric), speed(errs.plain[1] / n, metric)]
