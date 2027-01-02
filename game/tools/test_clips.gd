extends SceneTree
## Live clips without a screen: the moving WebP, the upload to a real server on this PC (tools/test_clips.sh starts it), and what Discord gets.
class Fake extends Node:
	var cfg := Settings.new()
	var said := ""
	func note(s: String) -> void: said = s
var bad := 0
func ok(t: String, v: bool) -> void: print(("ok   " if v else "FAIL ") + t); bad += 0 if v else 1
func _init() -> void: run.call_deferred()
func run() -> void:
	var pics := []; var ms := PackedInt32Array()
	for i in 5: var im := Image.create(65, 40, false, Image.FORMAT_RGB8); im.fill(Color.from_hsv(i / 5.0, 1, 1)); pics.append(im.save_webp_to_buffer(true, 0.6)); ms.append(80 + i)
	var d := MovingPicture.join(pics, ms, Vector2i(65, 40)); ok("the moving picture has the right head and length", d.slice(0, 4).get_string_from_ascii() == "RIFF" and d.decode_u32(4) == d.size() - 8 and d.size() % 2 == 0)
	pics[2] = null; ok("a picture that failed is left out", MovingPicture.join(pics, ms, Vector2i(65, 40)).size() < d.size()); ok("nothing gives nothing", MovingPicture.join([null], PackedInt32Array([80]), Vector2i(65, 40)).is_empty())
	var f := FileAccess.open("user://clip-test.webp", FileAccess.WRITE); f.store_buffer(d); f.close(); print("FILE ", ProjectSettings.globalize_path("user://clip-test.webp"))
	var g := Fake.new(); g.cfg.path = "user://settings-clip-test.json"; root.add_child(g); var c := Clips.new(); g.add_child(c); c.setup(g); ok("without an address nothing is filmed", not c.active())
	g.cfg.d.clip_host = OS.get_environment("CLIP_HOST"); var got := []; c.send(d, func(good: bool, url: String) -> void: got.append([good, url]))
	while got.is_empty(): await process_frame
	ok("the clip arrives: " + c.said, got[0][0]); var q := HTTPRequest.new(); root.add_child(q); q.request(got[0][1]); var r: Array = await q.request_completed; ok("and comes back unchanged", r[1] == 200 and r[3] == d)
	var seen := []; c.ready_to_show.connect(func(_u: String, t: String, _l: float, _w: String, _s: String, _c: int) -> void: seen.append(t)); for n in ["one", "two", "three"]: c._offer(d, n, 15.0)
	while seen.size() < 2 or c.busy: await process_frame
	ok("clips go one at a time and a late one makes way for the newest, and each is looked up before it is shown", seen == ["one", "three"] and c.skipped == 1 and "viewer: whole" in g.said)
	var own: String = g.cfg.d.clip_key; g.cfg.d.clip_key = Clips.new_key(); got.clear(); c.send(d, func(good: bool, url: String) -> void: got.append([good, url]))
	while got.is_empty(): await process_frame
	ok("another key is refused: " + c.said, not got[0][0]); ok("the key never reaches the log", not own in g.said and not g.cfg.d.clip_key in g.said and own.length() == 48)
	g.cfg.d.clip_host = "http://127.0.0.1:1"; got.clear(); c.send(d, func(good: bool, url: String) -> void: got.append([good, url]))
	while got.is_empty(): await process_frame
	ok("no server: " + c.said, not got[0][0])
	var p := Presence.new(); p.online = true; p.show_clip("https://x.workers.dev/c/ab.webp", "Shot down Nora Feld", 15.0); var page := {"id": "flight", "details": "9,350 ft, 290 mph", "state": "x", "pic": "stress"}; var fx := {"flying": true, "replay": false, "dead": false, "tempo": 1.0, "r": {}, "s": {}}
	var a := p.activity(page, fx, false); ok("Discord gets the clip and the telemetry", a.assets.large_image == "https://x.workers.dev/c/ab.webp" and a.details == Presence.TITLE and a.assets.large_url == Presence.REPO and a.state == Presence.BEHIND)
	p.film.end = 0; p.show_clip("https://x.workers.dev/c/cd.webp", "Engine", 12.0, "P-51D, free flight"); a = p.activity(page, fx, false); ok("the words beside it are those that do not change", a.details == "P-51D, free flight")
	ok("nothing covers the film without a live small picture", not a.assets.has("small_image")); p.film.end = 0; p.show_clip("https://x.workers.dev/c/cd.webp", "Engine", 12.0, "P-51D", "https://x.workers.dev/c/cd.s.webp"); ok("and the live one comes from the same upload", p.activity(page, fx, false).assets.small_image.ends_with("cd.s.webp"))
	var big := d.duplicate(); var two := Clips.join_pair(d, d); ok("the server has said that it can keep two in one", c.pairs); g.cfg.d.clip_host = OS.get_environment("CLIP_HOST"); g.cfg.d.clip_key = own; got.clear(); c.send(two, func(good: bool, url: String) -> void: got.append([good, url]))
	while got.is_empty(): await process_frame
	for w in ["", ".s"]: var q2 := HTTPRequest.new(); root.add_child(q2); q2.request(got[0][1].replace(".webp", w + ".webp")); var r2: Array = await q2.request_completed; ok("the %s picture comes back alone" % ("small" if w else "large"), r2[1] == 200 and r2[3] == big)
	var n0 := Time.get_ticks_msec(); var p2 := Presence.new(); p2.show_clip("a", "", 15.0, "", "", n0); p2.show_clip("b", "", 7.0, "", "", n0 + 7000); p2.show_clip("c", "", 15.0, "", "", n0 + 22000); var on := []
	for z in range(0, 46000, 500): p2._reel(n0 + z + 50); if on.is_empty() or on[-1][0] != p2.film.url: on.append([p2.film.url, z])
	ok("every clip has its own moment and is seen to its end: %s" % [on], on.size() == 3 and absi(on[2][1] - on[1][1] - 7000) <= 500 and on[1][1] >= 15000)
	p.film.until = 0; ok("an old clip makes way for the pages", "stress" in p.activity(page, fx, false).assets.large_image)
	print("clips: %d failed" % bad); quit(1 if bad else 0)
