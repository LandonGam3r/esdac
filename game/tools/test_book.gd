extends SceneTree
## Logbook, invites and what Discord shows about a flight with others. godot --headless --path game -s res://tools/test_book.gd
var bad := 0
func ok(c: bool, what: String) -> void: print("ok   " if c else "FAIL ", what); bad += 0 if c else 1
func _init() -> void:
	var b := Logbook.new(); b.path = "user://book-test.json"; var r := {"on_ground": false, "agl": 500.0, "alt": 2000.0, "tas": 150.0, "g": 3.0}
	b.begin("fight"); for i in 600: b.tick(0.1, r, 2, 10, 100, 1, false)
	r.on_ground = true; r.tas = 40.0; b.touched(1.2); b.tick(0.1, r, 2, 10, 100, 1, false); r.tas = 3.0; b.tick(0.1, r, 2, 10, 100, 1, false); ok(b.finish("left"), "a flight is written down")
	ok(b.d.sorties == 1 and b.d.kills == 2 and b.d.landings == 1 and b.d.lost == 0 and b.d.faints == 1 and absf(b.d.seconds - 60) < 0.2 and b.d.flights[0].end == "landed" and is_equal_approx(b.d.best.softest, 1.2), "with everything that happened in it")
	b.begin("free"); b.tick(1.0, r, 0, 0, 0, 0, false); ok(not b.finish("left") and b.d.sorties == 1, "sitting on the runway is not a sortie")
	r.on_ground = false; b.begin("free"); for i in 200: b.tick(0.1, r, 0, 0, 0, 0, i > 150)
	b.finish("left"); ok(b.d.lost == 1 and b.d.sorties == 2, "a lost aircraft counts once"); var was: float = b.d.rating; b.duel(1.0, 1400.0); ok(b.d.rating > was + 20 and b.d.rating < was + 40, "beating a better pilot helps a lot"); was = b.d.rating; b.duel(0.0, 1000.0); ok(b.d.rating < was - 25, "losing to a weaker one costs")
	b.save_file(); var c := Logbook.new(); c.path = b.path; c.load_file(); if c.d != b.d: print(c.d, "\n", b.d)
	ok(c.d.hash() == b.d.hash() or JSON.stringify(c.d) == JSON.stringify(b.d), "saved and read back the same")
	var f := FileAccess.open(b.path, FileAccess.WRITE); f.store_string("{broken"); f.close(); c.load_file(); ok(c.d == Logbook.defaults() and FileAccess.file_exists(b.path + ".old"), "a broken file is kept aside"); ok(Logbook.upgrade({"schema": 9, "sorties": 5.0, "kills": "x", "best": {"g": INF}, "flights": [1, {}]}).sorties == 5, "odd values do no harm")
	for i in 80: b.begin("free"); for k in 12: b.tick(1.0, r, 0, 0, 0, 0, false)
	b.finish("left"); ok(b.d.flights.size() <= Logbook.KEEP and b.d.sorties > 2, "the list stays short"); DirAccess.remove_absolute(ProjectSettings.globalize_path(b.path)); DirAccess.remove_absolute(ProjectSettings.globalize_path(b.path + ".old"))
	# invites
	var codes := {}; for i in 300: var q := Invite.make(); codes[q] = 1; if Invite.clean(q) != q: bad += 1
	ok(codes.size() == 300, "codes have the right shape and differ"); ok(Invite.from_args(["esdac://join/7kq2m9xa"]) == "7KQ2M9XA" and Invite.from_args(["esdac://join/7KQ2M9XA/"]) == "7KQ2M9XA", "a link gives its code")
	for q in ["esdac://join/7KQ2M9X", "esdac://join/7KQ2M9XA?x=1", "esdac://join/../../../", "esdac:seq=mode=free shot=c:/x", "esdac://join/7KQ2M9X%22", "http://join/7KQ2M9XA", ""]: ok(Invite.from_args([q]) == "", "refused: " + q)
	var e := Invite.entry("C:/Games/My Sim/ESDAC.exe"); ok('@="\\"C:\\\\Games\\\\My Sim\\\\ESDAC.exe\\" -- \\"%1\\""' in e and e.count("[HKEY_CURRENT_USER\\Software\\Classes\\esdac") == 2, "the Windows entry is written correctly")
	var fa := {"others": 2, "party": [3, 8], "code": "7KQ2M9XA", "door": "https://x.workers.dev", "metric": true, "flying": true, "mode": "online", "kills": 1, "left": 0, "enemies": 0, "dead": false, "replay": false, "tempo": 1.0, "hits": 0, "shots": 0, "m": {}, "s": {}, "at": 0.0, "of": 0.0, "host": "", "foe": {}, "duel": {}, "r": {"alt": 2000.0, "ias": 120.0, "tas": 130.0, "g": 1.0, "heading": 0.0, "pitch": 0.0, "roll": 0.0, "rpm": 2700.0, "map": 40.0, "on_ground": false, "agl": 1900.0}}
	var u := Presence.buttons(fa); ok(u[0].label == "Read tech doc first" and u[0].url.ends_with("docs/TECHNICAL.md") and u[1] == {"label": "Join", "url": "https://x.workers.dev/join/7KQ2M9XA"}, "Discord: first the document, then Join"); fa.code = ""; ok(Presence.buttons(fa).size() == 1, "no Join button when you don't want it")
	var a := Presence.new().activity(Presence.pages(fa)[0], fa, false); ok(a.buttons.size() == 1 and a.party.size == [3, 8] and not a.has("secrets"), "the message to Discord carries them"); ok(Presence.pages(fa).any(func(p: Dictionary) -> bool: return p.details == "Read tech doc first" and p.state.length() < 100), "and the link stands in view")
	print("book: %d failed" % bad); quit(1 if bad else 0)
