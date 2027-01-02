class_name Presence extends RefCounted
## Shows on Discord what the aircraft is doing. Pages of telemetry take turns; news goes first; numbers are
## looked ahead to the middle of the time Discord will show them. See docs/MAINTENANCE.md.
const TITLE := "E.S.D.A.C." ## the short name, shown in Discord
const FULL := "E.S.D.A.C. AI Research Application"
const REPO := "https://github.com/LandonGam3r/esdac" ## opened by a click on either picture
const TECH := REPO + "/blob/main/docs/TECHNICAL.md"
const VERSION := "0.28.0"
const APP_ID := "1586740208001482879" ## built-in Discord application ID; the one in the settings goes first
const PICTURE := ["", "loop", "immelmann", "split_s", "aileron_roll", "barrel_roll", "break_turn", "sustained_turn", "zoom_climb", "steep_dive", "dive_pullout", "stall"]
const MEDIA := "https://raw.githubusercontent.com/LandonGam3r/esdac/main/media/" ## pictures on the project's GitHub page, used once they can be reached
const INTRO := {"id": "intro", "details": "AI Research Application", "state": "Version " + VERSION, "pic": "intro"}
var online := false
var sent := [] ## when the last updates went out: Discord takes at most 5 in 20 seconds
var pipe := DiscordPresence.new()
var id := ""
var since := int(Time.get_unix_time_from_system())
var last := ""
var wait := 0.0
var count := 0
var turn := 0
var peek := 0.0
var shown := {} ## the page that is on Discord now, for the lab
const GREET_MS := int(3 * 12670 + 2500) ## three times through media/intro.gif, and a moment for Discord to fetch it
const CLIP := {"id": "clip", "details": "Moving clip from the game", "state": "A test of one minute", "pic": "clips/sample"} ## 15 seconds, animated WebP
var film := {} ## the live clip that is on Discord: address, text, until when it shows
var reel := [] ## clips that are on the server and wait for their moment
const LAG := int((Clips.LONGEST + 4.0) * 1000) ## from the first picture of a clip to its turn on Discord, the same for every clip: each then shows exactly as long as it lasts, whatever its length
var trial := 0 ## until when the test clip shows
var greet := 0 ## when the intro has to end; 0 before it began, -1 when it is over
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

## are the pictures on GitHub there? Asked once at the start
func look(host: Node) -> void:
	if not host.cfg.d.discord: return
	var q := HTTPRequest.new(); q.timeout = 8.0; host.add_child(q); q.request_completed.connect(func(res: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void: online = res == HTTPRequest.RESULT_SUCCESS and code == 200; last = ""; wait = 0.0; q.queue_free())
	if q.request(MEDIA + "logo.png", [], HTTPClient.METHOD_HEAD) != OK: q.queue_free()

static func commas(n: int) -> String:
	var s := str(n); var i := s.length() - 3
	while i > 0: s = s.insert(i, ","); i -= 3
	return s
## the address of a picture that the live-card server (server/live-card.mjs) draws from the address itself. Empty without a server
static func live(f: Dictionary) -> String:
	var host: String = f.get("host", ""); if host == "" or not f.flying or f.replay or f.dead or f.r.is_empty() or f.s.is_empty(): return ""
	var r: Dictionary = f.r; var e: Dictionary = f.get("foe", {}); var u := "%s/card.png?a=%d&v=%d&g=%.1f&b=%d&p=%d&w=%.2f&f=%d&u=%s" % [host, roundi(r.alt / 10.0) * 10, roundi(r.ias), r.g, roundi(rad_to_deg(r.get("roll", 0.0))), roundi(rad_to_deg(r.get("pitch", 0.0))), clampf(f.s.brake_hp / 1720.0, 0, 1), roundi(f.s.g_worst * 100), "m" if f.metric else "i"]
	if e: u += "&k=%d.%d&n=%s" % [f.kills, f.enemies, e.name.uri_encode()]
	return u if u.length() <= 256 else ""
## what a player typed, as a plain https address without a slash at the end; anything else gives nothing
static func clean_host(t: String) -> String: var x := t.strip_edges().trim_suffix("/").trim_suffix("/card.png"); return x if x.begins_with("https://") and x.length() > 11 and x.length() < 120 and not " " in x and not "?" in x else ""

## the nearest of the 216 drawn attitudes: 24 banks, 9 pitches
static func attitude(r: Dictionary) -> String: return "live/b%02d_p%d" % [posmod(roundi(rad_to_deg(r.get("roll", 0.0)) / 15.0), 24), clampi(roundi(rad_to_deg(r.get("pitch", 0.0)) / 20.0), -4, 4) + 4]

## the state of the game as plain values, so the pages can be tested without a flight
static func facts(g: Node) -> Dictionary:
	var f := {"plane": AircraftModel.NAMES[g.sim.kind_of(g.own if g.get("own") else 0)] if g.sim.has_method("kind_of") else "P-51D", "flying": g.flying, "mode": g.mode, "metric": g.cfg.d.units == "metric", "kills": g.kills, "left": g.enemies_left, "dead": g.planes[g.own if g.get("own") else 0].dead, "tempo": g.tempo, "replay": g.sim.replay_on(), "at": 0.0, "of": 0.0, "enemies": 0, "hits": g.my_hits, "shots": g.my_shots, "others": g.others.st.get("planes", 1) - 1 if g.get("others") and g.others.on and not g.others.st.get("practice", false) else -1, "hangar": g.get("hangar") != null, "part": g.hangar.subject() if g.get("hangar") else ""}
	f.r = g.r; f.s = g.sim.systems(g.own if g.get("own") else 0) if g.flying else {}; f.m = g.sim.moves() if g.flying else {}; f.enemies = g.planes.filter(func(p: Dictionary) -> bool: return p.team != 0).size() if g.mode == "fight" else 0
	f.body = g.body if g.flying and g.get("body") else {}; f.sky = g.sim.sky() if g.flying else {}; if f.sky.get("on", false): var pw: PackedFloat64Array = g.sim.position(0); f.sky.here = g.sim.wind_at(pw[0], pw[1], pw[2])
	f.code = g.others.code if g.get("others") and g.cfg.d.net_invite else ""; f.party = [g.others.st.get("players", 1), 8] if g.get("others") and g.others.on and g.others.st.get("hosting", false) and not g.others.st.get("practice", false) else []; f.book = g.book.d if g.get("book") else {}; f.host = g.cfg.d.presence_url; f.door = g.cfg.d.presence_url if g.cfg.d.presence_url else g.cfg.d.clip_host; f.foe = {}; f.duel = g.duel; f.squad = {}
	if g.has_squad and not g.flying: f.squad = g.squad.stats(); var l: Array = g.squad.pilots(); f.squad.best = l[0] if l else {}
	if f.enemies and g.crew.has(g.target_id) and g.crew[g.target_id].team == 1: var c: Dictionary = g.crew[g.target_id]; f.foe = {"name": c.who.name, "elo": c.who.elo, "won": c.who.won, "fights": c.who.fights, "beat": c.who.beat, "fell": c.who.fell, "temper": g.temper(c.bold), "range": g.planes[0].model.position.distance_to(g.planes[g.target_id].model.position), "hits": int(g.sim.score(g.target_id).z)}
	if g.mode == "arena": f.arena = {"who": g.arena.name_of(g.own), "sides": [0, 1].map(func(t: int) -> int: return g.planes.filter(func(p: Dictionary) -> bool: return p.team == t and not p.dead).size()), "does": str(g.sim.mind(g.own).get("mode", "")).to_lower()}
	if f.replay: f.at = g.sim.replay_time(); f.of = g.sim.replay_length()
	return f

## every page that makes sense now: id, details, state, picture
static func pages(f: Variant) -> Array:
	if f is Node: f = facts(f)
	var o := []; var M: bool = f.metric
	if f.get("hangar", false): return [{"id": "inspect", "details": "Inspecting a P-51D", "state": f.part.left(60) if f.part else "In the hangar", "pic": "logo"}]
	if not f.flying or f.r.is_empty(): 
		o = [{"id": "hangar", "details": "In the hangar", "state": "P-51D, version %s" % VERSION, "pic": "logo"}]; var q: Dictionary = f.get("squad", {})
		if q and q.fights: o.append({"id": "squadron", "details": "%s training fights flown" % commas(q.fights), "state": "Squadron of 24, %d lessons kept" % q.kept, "pic": "fight"})
		if q and q.get("best"): o.append({"id": "best", "details": "Top pilot: %s" % q.best.name, "state": "Rated %d, %d of %d fights won" % [roundi(q.best.elo), q.best.won, q.best.fights], "pic": "fight"})
		var b: Dictionary = f.get("book", {}); if b and b.sorties: o.append({"id": "record", "details": "%d sortie%s, %s in the air" % [b.sorties, "" if b.sorties == 1 else "s", Logbook.hours(b.seconds)], "state": "%d shot down, %d landings%s" % [b.kills, b.landings, ", rated %d" % roundi(b.rating) if b.duels else ""], "pic": "logo"})
		return o
	if f.replay: return [{"id": "replay", "details": "Watching a replay", "state": "%s of %s%s" % [ReplayBar.clock(f.at), ReplayBar.clock(f.of), "" if f.tempo == 1.0 else ", %d times slower" % roundi(1.0 / f.tempo)], "pic": "replay"}]
	if f.has("arena"):
		var z: Array = f.arena.sides; o = [{"id": "arena", "details": "Watching an AI battle", "state": "%d against %d still flying" % [z[0], z[1]], "pic": "fight"}]
		if not f.dead: o.append({"id": "arena_who", "details": ("Following %s" % f.arena.who).left(120), "state": "%s, %s, %.1f g" % [f.arena.does.capitalize(), speed(f.r.ias, M), f.r.g], "pic": attitude(f.r)})
		return o
	if f.dead: return [{"id": "down", "details": "Shot down" if f.mode == "fight" else "Down", "state": "%d shot down first" % f.kills if f.mode == "fight" and f.kills else f.get("plane", "P-51D"), "pic": "logo"}]
	var r: Dictionary = f.r; var s: Dictionary = f.s
	if r.get("on_ground", false): o.append({"id": "ground", "details": "On the runway", "state": "%d rpm" % roundi(r.rpm), "pic": "logo"})
	else: o.append({"id": "flight", "details": "%s, %s" % [height(r.alt, M), speed(r.ias, M)], "state": "Heading %s, %.1f g" % [compass(r.heading), r.g], "pic": attitude(r)})
	if f.get("others", -1) >= 0: o.append({"id": "online", "details": "Flying with %d other%s" % [f.others, "" if f.others == 1 else "s"] if f.others else "Waiting for others", "state": "%d shot down" % f.kills, "pic": "fight"}); o.append({"id": "read", "details": "Read tech doc first", "state": TECH.trim_prefix("https://"), "pic": "logo"})
	if f.mode == "fight": o.append({"id": "fight", "details": "Dogfight won" if f.left == 0 else "Dogfight, %d of %d left" % [f.left, f.enemies], "state": "%d shot down%s" % [f.kills, ", %d%% of rounds hit" % roundi(100.0 * f.hits / f.shots) if f.shots > 20 else ""], "pic": "fight", "party": [f.enemies - f.left, f.enemies]})
	if s and s.get("lit", 1.0) < 0.9: o = [{"id": "start", "details": "Starting the Merlin" if r.rpm > 15 else "Engine off", "state": "%.0f volts, %d rpm" % [s.volts, roundi(r.rpm)], "pic": "engine"}] if r.get("on_ground", false) else [{"id": "glide", "details": "Gliding, engine out", "state": "%s, windmilling at %d rpm" % [height(r.alt, M), roundi(r.rpm)], "pic": "engine"}]; return o
	var e: Dictionary = f.get("foe", {})
	if e and f.left:
		o.append({"id": "foe", "details": "Against %s" % e.name, "state": "Rated %d, %d of %d won" % [roundi(e.elo), e.won, e.fights], "pic": "fight"})
		o.append({"id": "duel", "details": "%s, %s away" % [e.name, height(e.range, M)], "state": "%s. You %d, %s %d" % [e.temper, e.fell, e.name.split(" ")[0], e.beat], "pic": "fight"})
	if s:
		var hp: float = s.brake_hp; o.append({"id": "power", "details": "Merlin at %d hp" % maxi(0, roundi(hp)), "state": "%s %d inHg, %d rpm" % [meter(hp / 1720.0, 8), roundi(r.map), roundi(r.rpm)], "pic": "power_%d" % clampi(roundi(hp / 1720.0 * 5), 0, 5)})
		o.append({"id": "heat", "details": "Coolant %d °C, oil %d °C" % [roundi(s.cool_c), roundi(s.oil_c)], "state": "Oil %d psi, bearings %d °C" % [roundi(s.oil_psi), roundi(s.bearing_c)], "pic": "engine"})
		if f.get("body", {}): var bd: Dictionary = f.body; o.append({"id": "pilot", "details": "Pilot: heart at %d" % roundi(bd.pulse), "state": "Unconscious" if not bd.awake else "Wounded, lost %.1f litres of blood" % (5.2 - bd.blood) if bd.lost > 0.04 else "Pressure at the eyes %d mmHg, oxygen %d%%" % [roundi(bd.eyes), roundi(bd.sat * 100)], "pic": attitude(r)})
		if f.get("sky", {}).has("here"): var v: Vector3 = f.sky.here; o.append({"id": "weather", "details": MapView.KINDS[f.sky.kind + 1], "state": "Wind %s from %s" % [speed(Vector2(v.x, v.z).length(), M), compass(atan2(-v.x, v.z))], "pic": attitude(r)})
		o.append({"id": "stress", "details": "Airframe at %d%% of its limit" % roundi(s.g_worst * 100), "state": "%s %.1f g" % [meter(s.g_worst, 8), r.g], "pic": "stress"})
		o.append({"id": "cylinder", "details": "Peak pressure %d psi" % roundi(s.peak_psi), "state": "%d power strokes a second" % roundi(r.rpm / 10.0), "pic": "engine"})
	if s.has("blade") and not r.get("on_ground", false): o.append({"id": "prop", "details": "Propeller blades at %d°" % roundi(s.blade), "state": "Generator %d amps, %.0f volts" % [roundi(s.amps), s.volts], "pic": "engine"})
	if f.tempo < 1.0: o = [{"id": "slow", "details": "Time runs %d times slower" % roundi(1.0 / f.tempo), "state": "Merlin turning at %.1f rpm" % (r.rpm * f.tempo), "pic": "engine"}]
	return o

## something worth showing at once, or nothing
static func news(f: Dictionary) -> Dictionary:
	var d: Dictionary = f.get("duel", {})
	if d and f.flying and not f.replay and Time.get_ticks_msec() - d.at < 20000: return {"id": "result", "key": "d%d" % d.at, "details": [ "Shot down %s", "Drew with %s", "Shot down by %s"][d.res + 1] % d.name, "state": "You %d, %s %d. Now rated %d" % [d.fell, d.name.split(" ")[0], d.beat, roundi(d.elo)], "pic": "fight"}
	if not f.flying or f.replay or f.dead: return {}
	if f.m and f.m.kind > 0 and f.m.age < 12.0 and f.m.kind < PICTURE.size(): return {"id": "move", "key": "m%d.%d" % [f.m.kind, f.m.count[f.m.kind]], "details": f.m.name, "state": ("Up to %.1f g" % f.m.g if f.m.g > 1.5 else "At %.1f g" % f.m.g) + (", height %s%s" % ["+" if f.m.height >= 0 else "-", height(absf(f.m.height), f.metric)] if absf(f.m.height) > 30 else ""), "pic": PICTURE[f.m.kind]}
	return {}

## the intro shows in the menu after the start, until it has played three times or a flight begins
func welcome(f: Dictionary, now: int) -> bool:
	if f.flying or greet < 0 or greet > 0 and now >= greet: greet = -1; return false
	if not online: return false
	if greet == 0: greet = now + GREET_MS
	return true

## the words beside the film. Discord changes words at once but needs a moment to fetch a picture, so they say only what does not change during a flight; everything else is written in the picture
static func stays(g: Node) -> String:
	if g.sim.replay_on(): return "Watching a replay"
	if g.mode == "arena": return "Watching an AI battle"
	return AircraftModel.NAMES[g.sim.kind_of(g.own)] + (", dogfight" if g.mode == "fight" else ", with others" if g.others.on else ", free flight")
const BEHIND := "Live film, half a minute behind"
## how things stand, for the first seconds of a clip: drawn in the picture
static func under(g: Node) -> String:
	var plane: String = AircraftModel.NAMES[g.sim.kind_of(g.own)]
	if g.sim.replay_on(): return "Replay, " + plane
	if g.mode == "arena": return "AI battle, %d against %d" % [g.planes.filter(func(p: Dictionary) -> bool: return p.team == 0 and not p.dead).size(), g.planes.filter(func(p: Dictionary) -> bool: return p.team == 1 and not p.dead).size()]
	if g.mode == "fight": var n: int = g.planes.filter(func(p: Dictionary) -> bool: return p.team != 0).size(); return ("%s, dogfight won" % plane if g.enemies_left == 0 else "%s against %d" % [plane, maxi(g.enemies_left, 0)]) + (", %d shot down" % g.kills if g.kills and n > 1 else "")
	return plane + (", on the ground" if g.r.get("on_ground", false) else ", with others" if g.others.on else ", free flight")
## While the film runs, Discord shows nothing else: no numbers of this moment beside pictures of a quarter of a minute ago. Without a clip for 45 seconds the pages come back
var air_since := 0
func filming(g: Node) -> bool:
	var c: Variant = g.get("clips"); var now := Time.get_ticks_msec()
	if c == null or not c.live(): air_since = 0; reel.clear(); return false
	if reel or film and now < film.end: return true # what was filmed is shown to its end, also after the flight
	if not g.flying or g.paused: air_since = 0; return false
	if air_since == 0: air_since = now
	return now - maxi(air_since, film.get("at", 0)) < 60000

## a new clip is on the server. It waits until the one before it has been seen to the end; the first one goes at once
func show_clip(url: String, text: String, seconds: float, under := "", small := "", closed := 0) -> void:
	var now := Time.get_ticks_msec(); reel.append({"url": url, "text": text, "under": under, "small": small, "secs": seconds, "due": (closed if closed else now) + LAG - int(seconds * 1000)})
	if film.is_empty() or now > film.end: reel[-1].due = mini(reel[-1].due, now)
	_reel(now)
func _reel(now: int) -> void:
	if reel.is_empty() or now < reel[0].due: return
	film = reel.pop_front()
	while reel and now >= reel[0].due: film = reel.pop_front() # the line was slow: the newest one that is due
	film["at"] = now; film["end"] = now + int(film.secs * 1000) + 500; film["until"] = now + 30000; wait = 0.0

func tick(dt: float, g: Node) -> void:
	check(g); wait -= dt; _reel(Time.get_ticks_msec())
	if g.flying and greet >= 0: greet = -1; wait = minf(wait, 0.0) # a flight goes first
	elif greet > 0 and Time.get_ticks_msec() >= greet: wait = minf(wait, 0.0)
	var going: bool = g.flying and g.mode != "arena" and not g.paused and not g.planes[0].dead and not g.sim.replay_on() and g.tempo == 1.0
	if wait < 1.0 and not asked and going: g.sim.predict(8.5); asked = true ## ready just before it is sent
	var now := Time.get_ticks_msec(); peek -= dt; var early := {}
	var on := filming(g)
	if on and film and (film.at >= air_since or now < film.end): film.until = maxi(film.until, now + 2000)
	elif not on and film: film.until = mini(film.until, now) # until the next one is there
	if wait > 0.0 and peek <= 0.0 and going and not on: peek = 0.5; early = news(facts(g))
	if early and early.key == told: early = {} # news does not wait for its turn
	sent = sent.filter(func(t: int) -> bool: return now - t < 20000)
	var fresh: bool = film and not film.get("shown", false) # a new clip keeps one of Discord's few updates free for itself
	if wait > 0 and early.is_empty() or sent.size() >= (4 if fresh or not (film and now < film.until) else 3): return
	var every: float = g.cfg.d.discord_every; wait = every; var f := facts(g); var plain: Dictionary = f.r; var a: Dictionary = g.sim.prediction() if asked else {}; asked = false
	if a and going and a.alive:
		f.r = f.r.duplicate(); for k in ["alt", "ias", "heading", "g", "pitch", "roll"]: f.r[k] = a[k]
		if guess.is_empty(): guess = {"due": g.r.time + 7.5, "alt": a.alt, "ias": a.ias, "alt0": plain.alt, "ias0": plain.ias}
	var n := {} if on else news(f); var p: Dictionary
	if n and n.key != told: told = n.key; p = n
	elif now < trial and online: p = CLIP
	elif on and (film.is_empty() or film.at < air_since and now > film.end): film = {}; p = {"id": "soon", "details": stays(g), "state": "The film begins in a moment", "pic": "logo"} # the film begins in a moment
	elif on: p = {"id": "film", "details": film.under, "state": BEHIND, "pic": "logo"}
	elif pipe.status() == 2 and welcome(f, now): p = INTRO # the same message again is not sent, so it plays on undisturbed
	else: var L := pages(f); p = L[turn % L.size()]; turn += 1
	shown = p; if id.is_empty(): return
	var js := JSON.stringify(activity(p, f, g.cfg.d.discord_pack))
	if js != last: last = js; pipe.show(js); count += 1; sent.append(now)
	if fresh and film.url in js: film.shown = true; g.note("clip shown to Discord %.1f s after its upload" % ((now - film.at) / 1000.0))

## while flying with others: the technical document, and a way in. Discord shows at most two, and not to the player himself
static func buttons(f: Dictionary) -> Array:
	var o := [{"label": "Read tech doc first", "url": TECH}]; var h := clean_host(f.get("door", "")); if f.get("code", "") and h: o.append({"label": "Join", "url": "%s/join/%s" % [h, f.code]})
	return o

func activity(p: Dictionary, f: Dictionary, pack: bool) -> Dictionary:
	var pic: String = p.pic; if pic.begins_with("live/") and not online: pic = "logo"
	var url := func(n: String) -> String: return MEDIA + (n if "/" in n else ("" if n in ["logo", "intro"] else "cards/") + n) + (".gif" if n == "intro" else ".webp" if n.begins_with("clips/") else ".png") + "?v=" + VERSION
	var card := live(f) if not pic in ["intro"] and not p.id in ["soon", "film"] else ""; var a := {"name": TITLE, "details": p.details, "state": p.state, "timestamps": {"start": since}, "assets": {"large_image": card if card else url.call(pic) if online else pic if pack else "logo", "large_text": "%s, version %s" % [FULL, VERSION], "large_url": REPO}}
	if not pic in ["logo", "intro"] and (online or pack): a.assets.small_image = url.call("logo") if online else "logo"; a.assets.small_text = "Version %s. Code: %s" % [VERSION, REPO.trim_prefix("https://")]; a.assets.small_url = REPO
	if p.has("party") and p.party[0] > 0: a["party"] = {"id": "fight", "size": p.party}
	if f.get("party", []): a["party"] = {"id": "flight-" + str(since), "size": f.party}
	if f.get("others", -1) >= 0: a["buttons"] = buttons(f)
	if film and Time.get_ticks_msec() < film.until and not pic in ["intro", "clips/sample"]:
		a.assets.large_image = film.url; a.details = film.under if film.get("under", "") else TITLE; a.state = BEHIND; a.timestamps = {"start": since}; a.erase("party"); # no badge over the film, unless it is a live one itself
		for q in ["small_image", "small_text", "small_url"]: a.assets.erase(q)
		if film.get("small", ""): a.assets.small_image = film.small; a.assets.small_text = "Live: bank, load and victories of the same moment"; a.assets.small_url = TECH
	elif f.replay and f.tempo == 1.0: var now := int(Time.get_unix_time_from_system()); a.timestamps = {"start": now - int(f.at), "end": now + int(f.of - f.at)}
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
