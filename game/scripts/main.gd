extends Node3D
## The game: start modes, cameras, events from the simulation, and everything the player sees.
const VERSION := Presence.VERSION
const TITLE := Presence.TITLE
const TEMPOS := [1.0, 0.5, 0.25, 0.1, 1 / 30.0, 0.01, 1 / 300.0, 0.001]
const SKILL := [0.15, 0.45, 0.75, 1.0]
const VIEWS := ["Cockpit", "Chase", "Fly-by", "Target", "Free"]
var sim := FlightSim.new()
var world := GameWorld.new()
var scenery := Scenery.new()
var fx := Effects.new()
var snd := Sound.new()
var hud := Hud.new()
var panel := Switches.new() ## engine switches
var pops := 0
var said := ""
var parked := false ## brakes set for a cold start, let go when the throttle opens
var menu := Menu.new()
var cfg := Settings.new()
var controls := Controls.new()
var cam := Camera3D.new()
var vision: ShaderMaterial
var planes := [] ## id, team, model, dead, gone, t (trail memory)
var own := 0 ## the aircraft that is looked at. The player's own is always 0; in a battle between computer pilots it can be anybody
var arena := Arena.new()
var data := DataView.new()
var gun_range := 183.0 ## what the range grip of the gun sight stands at, in metres
var hurt_by := {} ## aircraft -> who hit it last
var flying := false
var paused := false
var mode := "demo"
var view := 0
var r := {}
var gear := false
var flap := 0.0
var sink := 0.0 ## a moment ago, for the note about a touchdown
var wep := false
var autopilot := false
var photo := false
var target_id := -1
var enemies_left := -1
var kills := 0
var my_hits := 0
var my_shots := 0
var chase := Basis()
var chase_d := 15.0
var fly_at := Vector3.ZERO
var head := Vector3.ZERO
var book := Logbook.new() ## the player's own record
var body := {} ## the pilot, see FlightSim.body()
var felt := {}
var hears := 1.0
var fainted := false
var wounds := PackedFloat32Array()
const LIMBS := ["head", "chest", "belly", "left arm", "right arm", "left leg", "right leg"]
var fov := 74.0
var over := 0.0
var gun_t := 0.0
var eyes := Vector2.ZERO
var slow := 0.0
var relief := 0 ## how far trees and clouds are cut back when a lower resolution is not enough
var fast := 0.0
var frames := PackedFloat32Array()
var log_t := 0.0
var scale3d := 1.0
var rng := RandomNumberGenerator.new()
var test := {}
var was_ground := false
var seen := [] ## when the player opened which layer, so that a replay shows it again
var own_layer := false ## in a replay: the player chose a layer himself
var cutaway := 0 ## see Inside: 0 off, 1 systems, 2 stress, 3 engine
var presence := Presence.new()
var clips := Clips.new() ## films the flight for the presence
var mark_t := 0.0
var drawn := 0
var safe := false ## the last start failed: simple graphics for this session
var gpu := 0.0
var cpu := 0.0
var told := {}
var tempo := 1.0 ## how fast time runs
var halted := false ## a replay standing still
var bar := ReplayBar.new()
var squad := PilotSquadron.new() ## the learning pilots
var has_squad := false
var crew := {} ## aircraft -> who flies it: the pilot as he was at the start, how he chose to fly, whether the player met him
var hunter := -1 ## who hit the player last
var duel := {} ## the last result against a learning pilot, for the presence
var squad_t := 0.0
var away := false
var dmg := {}
const CRASH := ["", "You hit the ground.", "The nose hit the ground.", "A wing hit the ground.", "The landing was too hard.", "You went into the sea.", "The aircraft exploded.", "Mid-air collision.", "The simulation lost its footing. Please send me the flight log."]

func _ready() -> void:
	var args := OS.get_cmdline_user_args(); var link := Invite.is_link(args)
	if args and args[0].begins_with("seq="): test = {"mode": ""}
	if test: cfg.path = "user://settings-test.json"
	cfg.load_file(); add_child(world); world.setup(sim); add_child(scenery); scenery.setup(world); add_child(fx); fx.setup(world); controls.cfg = cfg; add_child(controls); controls.action.connect(act); add_child(snd); snd.setup(sim)
	if switch_driver(): return
	cam.near = 0.06; cam.far = 150000; cam.fov = fov; cam.cull_mask = 0xFFFFF & ~Clips.THEN; add_child(cam); cam.make_current(); add_child(clips); clips.setup(self); clips.ready_to_show.connect(presence.show_clip); Clips.mark(fx, Clips.NOW); world.air_quad.layers = Clips.NOW
	var l0 := CanvasLayer.new(); l0.layer = 1; add_child(l0); var vr := ColorRect.new(); vr.set_anchors_preset(Control.PRESET_FULL_RECT); vr.mouse_filter = Control.MOUSE_FILTER_IGNORE; vision = ShaderMaterial.new(); vision.shader = load("res://shaders/vision.gdshader"); vr.material = vision; l0.add_child(vr)
	var l := CanvasLayer.new(); l.layer = 2; add_child(l); hud.game = self; l.add_child(hud); l.add_child(panel); panel.setup(self); controls.on_panel = panel.over; menu.game = self; menu.cfg = cfg; l.add_child(menu); Input.joy_connection_changed.connect(func(_d: int, _c: bool) -> void: find_sticks(); if menu.visible and menu.page in ["main", "sticks"]: menu.open(menu.page))
	var fell := FileAccess.get_file_as_string("user://running.txt") if FileAccess.file_exists("user://running.txt") else ""
	safe = "starting" in fell and test.is_empty(); mark(true, "starting"); RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	bar.game = self; l.add_child(bar); others.game = self; add_child(others); l.add_child(map); l.move_child(map, 0); map.setup(self); l.add_child(data); l.move_child(data, 1); data.setup(self); l.add_child(arena); l.move_child(arena, 2); arena.setup(self)
	for p in (["user://squadron.txt"] if test.is_empty() else []) + ["res://pilots/squadron.txt"]: # your own squadron first; it keeps learning between versions
		if has_squad or not FileAccess.file_exists(p): continue
		has_squad = squad.load(FileAccess.get_file_as_string(p)); note("squadron from %s: %s" % [p, "ok" if has_squad else "not readable, left alone"])
		if not has_squad and p.begins_with("user"): DirAccess.copy_absolute(ProjectSettings.globalize_path(p), ProjectSettings.globalize_path("user://squadron-old.txt"))
	apply(); setup_scene("demo"); controls.scan(); menu.open("main"); if fell and test.is_empty(): note("the last session stopped without closing. Its last mark: " + fell)
	if safe: note("safe start: simple graphics for this session"); menu.warning = "The last start failed, so this session uses simple graphics. Your own settings are kept."; menu.open("main")
	note("start %s | %s | Godot %s | %s | %s" % [VERSION, driver(), Engine.get_version_info().string, RenderingServer.get_video_adapter_name(), OS.get_name()])
	find_sticks(); if test.is_empty(): presence.look(self)
	if test.is_empty(): book.load_file(); links()
	if link and Invite.from_args(args): others.invited(Invite.from_args(args))
	if test.has("mode"): run_test()

## ---- the learning pilots
static func temper(b: float) -> String: return "Careful today" if b < -0.33 else "Flies boldly today" if b > 0.33 else "Calm today"
func introduce(c: Dictionary) -> String:
	var w: Dictionary = c.who; var past := "" if w.beat + w.fell == 0 else ". Against you: %d won, %d lost" % [w.beat, w.fell]; return "%s, %d of %d fights won, rated %d%s. %s." % [w.name, w.won, w.fights, roundi(w.elo), past, temper(c.bold)]
## write down what happened between the player and a pilot. -1: the player himself went down
func settle(id: int) -> void:
	if not flying or mode != "fight": return
	if id < 0:
		if crew.has(hunter) and crew[hunter].team == 1: result(hunter, 1)
	elif crew.has(id) and crew[id].team == 1 and sim.score(0).x > crew.values().filter(func(c: Dictionary) -> bool: return c.told and c.get("res", 0) < 0).size(): result(id, -1)
func result(id: int, res: int) -> void:
	var c: Dictionary = crew[id]; if c.told: return
	c.told = true; c["res"] = res; if test.is_empty(): book.duel((1.0 - res) / 2.0, c.who.elo); book.save_file()
	var s := sim.score(id); squad.met(c.who.id, res, int(s.z), int(sim.damage(id).hits)); var now := squad.pilot(c.who.id); if now.is_empty(): return
	duel = {"name": now.name, "res": res, "elo": now.elo, "beat": now.beat, "fell": now.fell, "at": Time.get_ticks_msec()}; hud.say("%s: %s. You %d, %s %d." % [now.name, ["beaten", "undecided", "shot you down"][res + 1], now.fell, now.name.split(" ")[0], now.beat], 8); save_squad()
func settle_duels() -> void: ## leaving a fight that wasn't decided
	if mode != "fight" or not flying or sim.replay_on(): return
	for id in crew: if crew[id].team == 1 and not crew[id].told and sim.damage(id).hits > 0 and sim.alive(id): result(id, 0)
func save_squad() -> void:
	if not has_squad or not test.is_empty(): return
	var f := FileAccess.open("user://squadron.new", FileAccess.WRITE); if f == null: return
	f.store_string(squad.save()); f.close(); DirAccess.rename_absolute(ProjectSettings.globalize_path("user://squadron.new"), ProjectSettings.globalize_path("user://squadron.txt"))
## training runs on processor cores the game doesn't need, with the lowest priority
func training(dt: float) -> void:
	if not has_squad or not test.is_empty(): return
	var busy := flying and not paused; var n := 0; if cfg.d.train == 2 and busy: n = 1
	elif cfg.d.train > 0 and not busy: n = clampi(OS.get_processor_count() - 2, 1, 6)
	if squad.stats().threads != n: squad.train(n)
	squad_t += dt; if squad_t > 120 and n > 0: squad_t = 0; save_squad()

## ---- the graphics driver. Direct3D 12 is the usual one; after a crash the next start uses the other one
func driver() -> String: return RenderingServer.get_current_rendering_driver_name()
func switch_driver() -> bool:
	if OS.get_name() != "Windows" or test or "switched" in OS.get_cmdline_user_args(): return false
	var want: String = cfg.d.driver; var memo := "user://driver.txt"
	if FileAccess.file_exists("user://running.txt"):
		var fell := FileAccess.get_file_as_string("user://running.txt"); var bad := "d3d12" if "d3d12" in fell else "vulkan"; var f := FileAccess.open(memo, FileAccess.WRITE); if f: f.store_string("vulkan" if bad == "d3d12" else "d3d12")
	if want == "auto": want = FileAccess.get_file_as_string(memo).strip_edges() if FileAccess.file_exists(memo) else "d3d12"
	if not want in ["vulkan", "d3d12"] or want == driver(): return false
	note("graphics driver: %s instead of %s" % [want, driver()]); return OS.create_process(OS.get_executable_path(), ["--rendering-driver", want, "--", "switched"]) > 0 and leave()
func leave() -> bool: set_process(false); get_tree().quit(); return true

var others := Together.new() ## multiplayer
var map := MapView.new()
var sky_seed := 1
var hangar: Hangar
func enter_hangar() -> void:
	if hangar: return
	hangar = Hangar.new(); add_child(hangar); hangar.closed.connect(func() -> void: hangar = null; menu.open("main")); hangar.open(self)

## the Windows entry for Join links follows the setting, and the place of the program when that moves
func links() -> void:
	var want: String = OS.get_executable_path() if cfg.d.join_links else ""; if want == cfg.d.join_exe: return
	if OS.get_name() == "Windows" and test.is_empty(): note("join links %s: %s" % ["on" if want else "off", "ok" if Invite.register(want != "") else "failed"])
	cfg.d.join_exe = want; cfg.save_file()
func quit() -> void: settle_duels(); book.finish("left"); squad.train(0); save_squad(); cfg.save_file(); write_log(); mark(false); presence.stop(); clips.stop(); get_tree().quit()
func _notification(w: int) -> void:
	if w == NOTIFICATION_WM_CLOSE_REQUEST: quit()
	elif w == NOTIFICATION_APPLICATION_FOCUS_OUT and test.is_empty():
		if flying and not paused: act("menu")
		if cfg.d.fullscreen: away = true; RenderingServer.render_loop_enabled = false # draw nothing while another window is in front: that switch is where the graphics driver crashed
	elif w == NOTIFICATION_APPLICATION_FOCUS_IN and away: away = false; await get_tree().create_timer(0.4).timeout; if not away: RenderingServer.render_loop_enabled = true

## the air of this flight: one of the scenes, or steady wind with the clouds and roughness chosen in the settings
func weather() -> void:
	if others.on and others.stage != Together.OFF and not sim.net_state().get("hosting", true): return
	if cfg.d.weather > 0: sim.set_sky(cfg.d.weather - 1, sky_seed)
	else: sim.set_weather(1.5, 1.0, [0.0, 0.5, 1.2, 2.6][clampi(cfg.d.turbulence, 0, 3)])
	see_sky()
## how the pilot is dressed, and whether his body matters. With others in the air it does for everybody
func dress() -> void: if not planes.is_empty(): sim.set_body(0, cfg.d.suit, not cfg.d.blackout and not others.on)
func see_sky() -> void:
	world.show_sky(sim.sky()); if cfg.d.weather == 0 and not sim.sky().on: world.set_weather([0.0, 0.33, 0.45, 0.60][clampi(cfg.d.clouds, 0, 3)])
	if safe: world.set_weather(0.0)

func apply() -> void: ## put the settings into effect
	links()
	var q: int = 0 if safe else clampi(cfg.d.quality, 0, 3); var vp := get_viewport(); vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_4X][q]; vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if q < 2 else Viewport.SCREEN_SPACE_AA_DISABLED; vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR; scale3d = [0.77, 1.0, 1.0, 1.0][q]; vp.scaling_3d_scale = scale3d; relief = 0
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 4096, 8192][q], true); world.sun.directional_shadow_max_distance = [140.0, 220.0, 380.0, 600.0][q]; world.sun.shadow_blur = 0.7; vp.fsr_sharpness = 1.4; vp.texture_mipmap_bias = 0.25; world.cloud_scale = [0.34, 0.42, 0.5, 0.6][q]; world.march.set_shader_parameter("steps", [30, 40, 56, 72][q]); scenery.set_range([2600.0, 3800.0, 5200.0, 7500.0][q]); scenery.set_detail(DETAIL[q])
	scenery.for_clips(cfg.d.clips > 0); weather(); dress(); sim.set_unlimited_ammo(cfg.d.unlimited and not others.on); others.line(); snd.master(cfg.d.volume)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if cfg.d.fullscreen else DisplayServer.WINDOW_MODE_MAXIMIZED if test.is_empty() else DisplayServer.WINDOW_MODE_WINDOWED)
	cfg.save_file(); if test.is_empty(): presence.apply(cfg)

## which aircraft somebody flies: 0 P-51D, 1 Bf 109 K-4. Online it is still the P-51D for everybody. The learning pilots train in the P-51, but what they learned also helps them in the K-4 (15 against 5 won from the written rules)
func type_of(team: int, player: bool) -> int:
	if mode in ["demo", "online"] or others.on: return 1 if mode == "demo" and team == 1 else 0
	if mode == "arena": return clampi(cfg.d.arena_a if team == 0 else cfg.d.arena_b, 0, 1)
	if player: return clampi(cfg.d.plane, 0, 1)
	return clampi(cfg.d.plane if team == 0 else cfg.d.foe, 0, 1)
func add(team: int, player: bool, x: float, alt: float, z: float, tas: float, hdg: float, ai: float) -> void:
	var type := type_of(team, player); var id := sim.add_plane_of(team, type); sim.place(id, x, alt, z, tas, hdg, 0.0, false); sim.settle(id, 4.0); var m := AircraftModel.new(); add_child(m); m.setup(player, Color(1, 1, 1) if team == 0 else Color(0.62, 0.05, 0.03), type); Clips.mark(m, Clips.NOW); if ai >= 0: sim.set_ai(id, true, ai)
	if ai >= 0 and has_squad and (mode == "fight" and cfg.d.pilots == 1 or mode == "arena"):
		var who: int = roster.pop_front() if roster else squad.pick(PackedInt32Array(crew.values().map(func(c: Dictionary) -> int: return c.who.id))); var b := squad.decide(who)
		if sim.set_flyer(id, squad, who, b): crew[id] = {"who": squad.pilot(who), "bold": b, "team": team, "told": false}
	planes.append({"id": id, "team": team, "model": m, "dead": false, "gone": false, "t": {}, "burn": 0.0, "wreck": false})

var roster := [] ## who has to fly, in order; empty: anybody
func setup_scene(m: String) -> void:
	settle_duels(); crew.clear(); hunter = -1; own = 0; hurt_by.clear(); roster.clear(); arena.reset()
	for p in planes: p.model.queue_free()
	var going: bool = flying and not planes.is_empty(); if going: book.finish("left")
	planes.clear(); data.page = 0; clips.forget(); sim.reset(); fx.clear(); mode = m; over = 0; kills = 0; parked = m == "cold"; panel.visible = false; my_hits = 0; my_shots = 0; enemies_left = -1; target_id = -1; autopilot = false; wep = false; flap = 0; gear = false; fainted = false; wounds = PackedFloat32Array(); body = {}; cutaway = 0; seen.clear(); own_layer = false; told.clear(); tempo = 1.0; halted = false; bar.visible = false; bar.marks.clear(); head = Vector3.ZERO; hud.msgs.clear(); was_ground = false; sim.take_events(); sky_seed = int(test.get("seed", "77")) if test else randi_range(1, 2000000000); weather(); map.reset()
	var g: float = world.places.field_h
	match m:
		"runway", "cold":
			var type := type_of(0, true); var id := sim.add_plane_of(0, type); sim.place(id, 0, g + (1.58 if type else 1.40), 860, 0, 0, 0.229 if type else 0.237, true); var a := AircraftModel.new(); add_child(a); a.setup(true, Color(1, 1, 1), type); Clips.mark(a, Clips.NOW); planes.append({"id": id, "team": 0, "model": a, "dead": false, "gone": false, "t": {}, "burn": 0.0, "wreck": false}); gear = true; flap = 0.3; controls.reset(0.0)
			if m == "cold": sim.cold(id, 15.0); flap = 0; panel.visible = true; panel.shown = -1; hud.say("The engine is cold. Press %s to start it, or use the switches yourself." % controls.names_for("engine"), 14)
			elif type == 1: flap = 0.5; sim.set_flap_now(id, 0.5); hud.say("Flaps 20, tail wheel locked. Throttle slowly, right rudder, stick a little right. Pull at 180 km/h (110 mph).", 16)
			else: hud.say("Runway 36. Full throttle, a little right rudder, let the tail come up, lift off near 110 mph.", 10)
		"free": add(0, true, -3000, 1981, 5000, 150, 0.6, -1); controls.reset(0.75)
		"online":
			var h: Array = others.home(0); add(0, true, h[0], h[1], h[2], h[3], h[4], -1); controls.reset(0.9)
		"fight":
			add(0, true, 0, 3000, 5200, 155, 0, -1); controls.reset(0.95); var na: int = cfg.d.allies; var ne: int = [1, 2, 3, 4, 6][cfg.d.enemies]
			for i in na: add(0, false, (i + 1) * 90.0 * (1 if i % 2 else -1), 3000 + 40 * i, 5260 + 60 * i, 155, 0, 0.6)
			for i in ne: add(1, false, 500 + i * 130.0, 3100 + 60 * i, -700 - 90 * i, 155, PI, SKILL[cfg.d.skill])
			enemies_left = ne; hud.say("%d %s ahead, coming at you." % [ne, "enemy" if ne == 1 else "enemies"], 5); next_target()
			for c in crew.values(): if c.team == 1: hud.say(introduce(c), 9)
		"arena":
			var n: int = cfg.d.arena_side; var a: float = [600.0, 1500.0, 3000.0, 6000.0][cfg.d.arena_height] + g; var side := [0, 1, 1, 0, 0, 1, 1, 0].slice(0, n * 2); if has_squad and cfg.d.arena_pick == 1: roster = squad.pilots().slice(0, n * 2).map(func(q: Dictionary) -> int: return q.id)
			var k := [0, 0]
			for t in side: add(t, false, (k[t] - (n - 1) / 2.0) * 140.0 + (250.0 if t else 0.0), a + 50 * k[t], (-1900.0 - 60 * k[t]) if t else 1900.0 + 60 * k[t], 150, PI if t else 0.0, 0.8); k[t] += 1
			controls.reset(0.9); hud.say("%d against %d. %s" % [n, n, Arena.RULE if has_squad else ""], 7)
		"demo":
			add(0, true, 300, 760, 3300, 140, 0, 0.8); add(1, false, 260, 800, 2700, 135, 0.2, 0.5); controls.reset(0.75)
	dress(); for p in (planes if m == "arena" else planes.slice(0, 1)): sim.set_detail(p.id, m != "demo") # in a battle everybody is worked out in full, so that following somebody else changes nothing
	view = 2 if m == "demo" else 1 if m == "arena" else 0; fly_at = Vector3.ZERO; chase = sim.basis(0); if m == "arena": arena.build(); target_id = arena.foe(0)
	set_view(view)

## look at another aircraft
func follow(id: int) -> void:
	if id < 0 or id >= planes.size() or id == own: return
	var was: AircraftModel = planes[own].model; was.set_inside(false); if cutaway: was.cutaway(0)
	Clips.mark(was, Clips.NOW); own = id; var m: AircraftModel = planes[id].model; if m.cockpit == null: m._cockpit(); Clips.mark(m, Clips.NOW)
	if cutaway: m.cutaway(cutaway); Clips.mark(m, Clips.NOW)
	chase = sim.basis(id); head = Vector3.ZERO; wounds = PackedFloat32Array(); fainted = false; body = {}; felt = {}; pops = sim.systems(id).pops; map.trail.clear(); data.hist.clear(); r = sim.readings(id); target_id = arena.foe(id); hud.msgs.clear(); hud.say("Following " + arena.name_of(id), 2); if arena.visible: arena.list()
	if view == 4: arena.at = Vector3(0, 4, 16) if arena.along else arena.at
	else: set_view(view)

func start(m: String) -> void:
	setup_scene(m); sim.record(true); flying = true; paused = false; menu.visible = false; if test.is_empty() and m != "arena": book.begin(m)
	if not hud.show_help and not m in ["runway", "cold"]: hud.say("F1 shows the keys", 5)
func resume() -> void: paused = false; menu.visible = false
func set_view(v: int) -> void:
	if v == 0 and planes[own].model.cockpit == null: planes[own].model._cockpit(); Clips.mark(planes[own].model, Clips.NOW)
	if v == 4 and view != 4: var p := sim.position(own); arena.enter_free(Vector3(p[0], p[1], p[2]))
	if v != 4 and view == 4: controls.look = Vector2.ZERO
	view = v; planes[own].model.set_inside(v == 0); fly_at = Vector3.ZERO; cam.near = 0.06 if v == 0 else 0.3
func can_roam() -> bool: return mode == "arena" or sim.replay_on() ## in your own flight the keys of the free camera fly the aircraft
func next_target() -> void:
	var c := planes.filter(func(p: Dictionary) -> bool: return p.team != 0 and not p.dead); target_id = -1
	if c.is_empty(): return
	var at: Vector3 = planes[0].model.global_position; c.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.model.global_position.distance_squared_to(at) < b.model.global_position.distance_squared_to(at)); target_id = c[0].id

const ARENA_KEYS := ["view", "view1", "view2", "view3", "view4", "view5", "next_target", "closer", "further", "units", "markers", "cutaway", "mute", "pause", "data", "sight", "lead", "map"]
func act(n: String) -> void:
	if menu.visible and n != "menu" and get_viewport().gui_get_focus_owner() is LineEdit: return # typing
	if n == "assigned": menu.open("sticks"); return
	if n.begins_with("key_set:"): menu.taken = n.trim_prefix("key_set:"); menu.open("keys"); return
	if n == "fullscreen": cfg.d.fullscreen = not cfg.d.fullscreen; apply(); return
	if n == "photo": photo = true; hud.visible = false; await RenderingServer.frame_post_draw; var f := "user://picture-%s.png" % Time.get_datetime_string_from_system().replace(":", "-"); get_viewport().get_texture().get_image().save_png(f); hud.visible = true; photo = false; hud.say("Picture saved in the log folder."); return
	if hangar:
		if n == "menu": hangar.close()
		return
	if n == "menu" and map.visible and not menu.visible: map.toggle(); return
	if n == "menu":
		if menu.visible and controls.listening: menu.open("sticks")
		elif sim.replay_on(): close_replay(); paused = true; menu.open("main")
		elif menu.visible and menu.page != "main": menu.open("main")
		elif menu.visible and flying: resume()
		elif flying: paused = true; menu.open("main")
		return
	if not flying: return
	if n == "help": hud.show_help = not hud.show_help; return
	if n == "restart":
		if others.on: others.respawn()
		else: start(mode)
		return
	if paused: return
	if others.on and n in ["slower", "faster", "replay"]: hud.say("Together with others, time runs in real time and there is no replay.", 3); return
	if n in ["slower", "faster"]: var k := TEMPOS.find(tempo); tempo = TEMPOS[clampi(k + (1 if n == "slower" else -1), 0, TEMPOS.size() - 1)]; hud.msgs.clear(); hud.say("Real time" if tempo == 1.0 else "Time runs %d times slower" % roundi(1.0 / tempo), 2); return
	if n == "replay":
		if sim.replay_on(): close_replay()
		else: open_replay()
		return
	if sim.replay_on() and not n in ["view", "view1", "view2", "view3", "view4", "view5", "next_target", "data", "sight", "lead", "map", "closer", "further", "units", "markers", "cutaway", "mute", "pause"]: return
	if mode == "arena" and not sim.replay_on() and not n in ARENA_KEYS: return
	match n:
		"switches": panel.visible = not panel.visible; panel.shown = -1
		"engine":
			var lit: float = sim.systems(0).lit
			if lit < 0.5: sim.engine_start(true); if planes[0].model.kind == 1: hud.say("Two men turn the crank of the flywheel. After five seconds it is let in.", 6)
			if lit < 0.5: panel.visible = true; panel.shown = -1
			elif r.on_ground: sim.engine_start(false); hud.say("Stopping the engine", 3)
			else: hud.say("In the air the engine stops only by its own switches (%s)." % controls.names_for("switches"), 4)
		"gear": gear = not gear; hud.say("Gear down" if gear else "Gear up", 2)
		"flap_down": flap = minf(1, flap + 0.2)
		"flap_up": flap = maxf(0, flap - 0.2)
		"wep": wep = not wep; hud.say("War emergency power on" if wep else "War emergency power off", 2)
		"autopilot": autopilot = not autopilot; sim.set_autopilot(0, autopilot); hud.say("Autopilot holds this height" if autopilot else "Autopilot off", 2)
		"own_prop": hud.say("The propeller lever is yours now", 3)
		"assist": cfg.d.assist = (int(cfg.d.assist) + 1) % 3; cfg.save_file(); hud.say(["Flight help off: the bare aircraft", "Full flight help", "Light flight help: the stick is yours, the feet are helped"][cfg.d.assist], 3)
		"trim": controls.trim = sim.trim_now(0); hud.say("Trimmed", 2)
		"pause":
			if sim.replay_on(): halted = not halted
			elif mode == "arena": arena.still = not arena.still
			else: paused = true; menu.open("main")
		"view": var o := [0, 1, 2] + ([3] if target_id >= 0 else []) + ([4] if can_roam() else []); arena.auto = false; set_view(o[(o.find(view) + 1) % o.size()]); hud.say(VIEWS[view], 1.5)
		"view1": arena.auto = false; set_view(0)
		"view2": arena.auto = false; set_view(1)
		"view3": arena.auto = false; set_view(2)
		"view4": if target_id >= 0: arena.auto = false; set_view(3)
		"view5":
			if can_roam(): arena.auto = false; set_view(4); hud.msgs.clear(); hud.say("Free camera: right mouse turns, W A S D move, Q and E down and up, Shift faster, %s: stand still or travel along" % controls.names_for("lead"), 6)
			else: hud.say("The free camera works in a replay (%s) and in an AI battle." % controls.names_for("replay"), 4)
		"data": data.next()
		"sight": cfg.d.sight = (int(cfg.d.sight) + 1) % 3; cfg.save_file(); hud.say("Gun sight: " + ["fixed", "gyro and fixed", "gyro"][cfg.d.sight], 2)
		"next_target" when mode == "arena":
			arena.auto = false; var st := own
			for i in planes.size():
				st = (st + 1) % planes.size()
				if not planes[st].dead: break
			follow(st)
		"next_target":
			var ids := planes.filter(func(p: Dictionary) -> bool: return p.team != 0 and not p.dead).map(func(p: Dictionary) -> int: return p.id)
			if ids: target_id = ids[(ids.find(target_id) + 1) % ids.size()]
		"closer": chase_d = maxf(9, chase_d * 0.9)
		"further": chase_d = minf(60, chase_d * 1.1)
		"units": cfg.d.units = "metric" if cfg.d.units == "imperial" else "imperial"; cfg.save_file()
		"markers": cfg.d.markers = not cfg.d.markers; cfg.save_file()
		"lead":
			if view == 4: var p := sim.position(own); arena.toggle_along(Vector3(p[0], p[1], p[2]))
			else: cfg.d.lead = not cfg.d.lead; cfg.save_file()
		"cutaway":
			set_layer((cutaway + 1) % 6)
			if sim.replay_on(): own_layer = true
			else:
				seen.append([r.get("time", 0.0), cutaway]); if cutaway: clips.event("layer", own, -1, "Inside: " + Inside.NAMES[cutaway]); bar.marks.append([sim.replay_time(), 5])
			if cutaway: hud.msgs.clear(); hud.say(["", "Systems: what flows and how fast", "Stress: how hard the metal works", "Engine: every cylinder, at its real speed", "Airflow: how the air moves, and where it carries you", "Pilot: heart, blood, oxygen and wounds"][cutaway], 3)
		"mute": snd.silent = not snd.silent
		"map": map.toggle()

func set_layer(v: int) -> void:
	cutaway = v; planes[own].model.cutaway(v); Clips.mark(planes[own].model, Clips.NOW); if v and not view in [1, 4]: set_view(1)
func layer_at(t: float) -> int:
	var v := 0
	for e in seen: if e[0] <= t + 0.001: v = e[1]
	return v

func open_replay() -> void:
	if mode == "demo" or not sim.replay_begin(): hud.say("Fly for a moment first.", 2); return
	hud.msgs.clear(); halted = false; own_layer = mode == "arena"; arena.still = false; bar.visible = true; if autopilot: autopilot = false
	replay_to(maxf(0, sim.replay_length() - 20.0)); if view == 0: set_view(1)
func close_replay() -> void:
	sim.replay_end(); bar.visible = false; halted = false; tempo = 1.0; if mode != "arena": set_layer(seen[-1][1] if seen else 0); if view == 4: set_view(1)
	resync()
func replay_to(t: float) -> void: sim.replay_seek(clampf(t, 0, sim.replay_length())); resync()

## after a jump in time: make every aircraft look the way it is at that moment
func resync() -> void:
	sim.take_events(); fx.clear(); told.clear(); clips.jump()
	for a in planes:
		a.t = {}; var rd := sim.readings(a.id); var c := int(rd.crashed); var sea := sim.ground(rd.x, rd.z) <= 0.01; a.dead = not sim.alive(a.id); a.gone = c != 0 and (sea or c in [6, 7]); a.wreck = c != 0 and not sea; a.model.visible = not a.gone
		if a.gone: continue
		a.model.restore(); if a.id == own: a.model.set_inside(view == 0); a.model.cutaway(cutaway)
		var dm := sim.damage(a.id); a.model.damage(sim.sections(a.id), clampf(dm.fire * 0.6, 0, 1)); a.model.tear(sim.torn(a.id)); a.model.parts["body"].set_instance_shader_parameter("hurt", clampf(dm.hits * 0.012, 0, 0.5))
	chase = sim.basis(own); over = 0.01 if planes[0].dead else 0.0; arena.over = 0

var frame_dt := 0.0 ## how much flight time this picture adds
func _process(dt: float) -> void:
	var real := dt; dt = minf(dt, 0.1); var again := sim.replay_on(); var run := (not paused or others.on) and not (again and halted) and not (mode == "arena" and arena.still and not again); var world_dt := dt * tempo
	if again and not paused:
		var tap := (1 if Input.is_action_just_pressed("ui_right") else 0) - (1 if Input.is_action_just_pressed("ui_left") else 0)
		if tap and Input.is_key_pressed(KEY_SHIFT): halted = true; run = false; replay_to(sim.replay_time() + tap / 240.0)
		elif tap: replay_to(sim.replay_time() + tap * 5.0)
		if run and sim.replay_time() >= sim.replay_length() - 0.005: halted = true; run = false
		controls.looking(dt)
	if mode == "arena" and flying and not paused and not again: controls.looking(dt)
	elif flying and run and not again and not (paused and others.on):
		controls.update(dt); var c := controls
		if not autopilot and planes[0].get("auto") == null: sim.set_controls(0, c.roll, c.pitch, c.yaw, cfg.d.assist)
		if parked and (c.throttle > 0.22 or not r.get("on_ground", true)): parked = false; hud.say("Brakes off", 2)
		sim.set_guns(0, c.guns[0], c.guns[1]); sim.set_levers(0, c.throttle, wep, flap, gear, 1.0 if parked else c.brake, c.fire, 3000.0 if wep and not c.own_prop else c.rpm); sim.set_brakes(0, 1.0 if parked else c.brake, 0.0 if parked else c.skew); if not autopilot: sim.set_trim(0, c.trim.x, c.trim.y, c.trim.z)
		if autopilot and (absf(c.roll) > 0.3 or absf(c.pitch) > 0.3): act("autopilot")
	if real * 1000 > peak.get("ms", 0.0) and flying: peak = {"ms": real * 1000, "with": ", ".join(lap_now.keys().map(func(k: String) -> String: return "%s %.1f" % [k, lap_now[k]])) + ", card %.1f" % RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())} # dt is the time of the picture before, and so are these
	lap("rest"); frame_dt = world_dt if run else 0.0
	if run: sim.advance(world_dt)
	lap("flight")
	others.tick(dt)
	r = sim.readings(own); if again and not own_layer and layer_at(r.time) != cutaway: set_layer(layer_at(r.time))
	events(); camera(dt if run or (again or mode == "arena") and not paused else 0.0); draw_planes(world_dt if run else 0.0); fx.update(world_dt if run else 0.0, sim.velocity(own) if view != 2 and not (view == 4 and not arena.along) else Vector3.ZERO)
	lap("drawing")
	if run and not again: rules(world_dt)
	if flying and view == 0 and planes.size() > 0: gun_sight(world_dt if run else 0.0)
	if run: senses(world_dt)
	if planes.size() > 0:
		var order := planes.filter(func(p: Dictionary) -> bool: return p.id != own and not p.gone).map(func(p: Dictionary) -> Array: return [p.id, p.model.global_position.distance_to(cam.global_position), false]); order.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1]); order.push_front([own, 0.0 if view == 0 else planes[own].model.global_position.distance_to(cam.global_position), view == 0]); order = order.slice(0, 2)
		for o in order: if not o[2]: snd.ear(o[0], planes.filter(func(p: Dictionary) -> bool: return p.id == o[0])[0].model, cam, cam_ground())
		snd.update(order, run, tempo, world_dt)
	lap("sound")
	if flying and not paused: clips.tick(world_dt if run else 0.0, dt)
	lap("clips")
	cough(); panel.tick(); map.tick(dt); performance(real); hud.tick(dt); arena.tick(dt); data.tick(dt); lap("display")

func cam_ground() -> float: var c := cam.global_position; return sim.ground(c.x + world.origin.x, c.z + world.origin.y)

## the K-14: the grip on the throttle follows the range, the gyro does the rest. The help turns the grip as a pilot would: 600 ft until somebody is before the nose
func gun_sight(dt: float) -> void:
	var m: AircraftModel = planes[own].model; if m.sight == null: return
	var hand := 420.0 * dt; var by_hand := 0.0
	if mode != "arena" and not sim.replay_on(): by_hand = float(controls.down("range_up")) - float(controls.down("range_down"))
	if by_hand != 0.0: gun_range += by_hand * hand * 0.8
	elif cfg.d.sight_auto:
		var want := 183.0; var best := 0.22; var b := sim.basis(own); var p := sim.position(own); var me := Vector3(p[0], p[1], p[2])
		for a in planes:
			if a.id == own or a.gone or a.dead or a.team == planes[own].team: continue
			var q := sim.position(a.id); var v := Vector3(q[0], q[1], q[2]) - me; var off := (-b.z).angle_to(v)
			if v.length() < 1100.0 and off < best: best = off; want = v.length()
		gun_range = move_toward(gun_range, want, hand)
	gun_range = clampf(gun_range, 182.88, 731.52); m.aim(sim.gun_sight(own, dt, gun_range), cfg.d.sight_span * 0.3048 / gun_range / 2.0, int(cfg.d.sight))

## smoke from the exhausts while the engine coughs into life, and the steps of the automatic start
func cough() -> void:
	if not flying or paused or planes.is_empty(): return
	var s: Dictionary = sim.systems(own); var n: int = s.pops
	if n > pops and s.lit < 0.97 and not halted:
		var b: Basis = planes[own].model.basis; var p := sim.position(own)
		for i in mini(n - pops, 3): var sd := 1.0 if rng.randf() < 0.5 else -1.0; var at := Vector3(p[0], p[1], p[2]) + b * Vector3(0.50 * sd, 0.42, rng.randf_range(-2.35, -1.25)); fx.puff(at, sim.velocity(own) + b * Vector3(2.4 * sd, 0.6, 2.2) + fx.rv(0.5), 0.10, 1.1 + rng.randf() * 0.7, 1.7, Color(0.62, 0.64, 0.68, 0.42), 0.0, 0.5)
	pops = n; if mode == "arena": return
	var w := sim.engine_says()
	if w != said and w == "" and s.lit > 0.9 and r.on_ground: hud.say("The engine runs. Warm it up at about 1300 rpm, then take off." if s.oil_c < 40 else "The engine runs.", 6)
	elif w != said and w == "" and s.lit < 0.1 and r.rpm > 30 and said.begins_with("Ignition"): hud.say("It won't catch. Wait a moment and try again.", 5)
	said = w

func rules(dt: float) -> void:
	if mode == "arena": return
	var me: Dictionary = planes[0]; var s := sim.score(0); my_shots = int(s.y); my_hits = int(s.z); kills = int(s.x)
	if mode == "demo":
		over += dt; if me.dead or planes[1].dead or over > 150: over += dt * 12; if over > 170: setup_scene("demo")
		return
	if me.dead and over == 0: over = 0.01; hud.say("Backspace starts again, Esc opens the menu.", 30)
	if mode == "fight" and flying:
		var left := 0
		for p in planes: if p.team != 0 and not p.dead: left += 1
		if left < enemies_left and left == 0 and not me.dead: hud.say("All enemies are down. Fly home, or press Backspace for another round.", 14)
		enemies_left = left; if target_id >= 0 and planes[target_id].dead: next_target(); if target_id < 0 and view == 3: set_view(1)
	if r.on_ground and not was_ground and r.tas > 25 and r.crashed == 0:
		book.touched(sink); var tv := sim.velocity(0); note("touchdown: %.0f mph, sinking %.1f m/s, nose %.0f degrees off its path, bank %.0f, pitch %.0f, wind help %s, rudder %.2f" % [r.ias / 0.44704, sink, rad_to_deg(angle_difference(atan2(tv.x, -tv.z), r.heading)), rad_to_deg(r.roll), rad_to_deg(r.pitch), cfg.d.assist, sim.surfaces(0)[2]])
		var p := sim.position(0); for i in 6: fx.puff(Vector3(p[0], p[1] - 1.25, p[2]) + fx.rv(0.8), sim.velocity(0) * 0.15 + Vector3.UP, 0.5, 2.6, 1.4, Color(0.6, 0.6, 0.6, 0.35))
	if flying and not sim.replay_on(): book.tick(dt, r, kills, my_hits, my_shots, body.get("faints", 0), me.dead)
	was_ground = r.on_ground; sink = -r.climb

## where a pilot looks: the player where his own view goes, the others at the nearest aircraft
func sees(id: int) -> Vector3:
	if id == 0 and mode != "arena": return Basis.from_euler(Vector3(controls.look.y, controls.look.x, 0)) * Vector3.FORWARD if view == 0 else Vector3.ZERO
	var me: Vector3 = planes[id].model.position; var best := 2500.0; var o := Vector3.ZERO
	for p in planes: if p.id != id and not p.gone: var d: Vector3 = p.model.position - me; if d.length() < best: best = d.length(); o = d
	return planes[id].model.basis.inverse() * o

## what the pilot's body does: g dims the sight, wounds redden it
func senses(dt: float) -> void:
	body = sim.body(own); var on: bool = flying and not planes[own].dead; var out: bool = on and not body.awake
	var k := minf(1.0, dt * 6.0); var now := {"grey": maxf(body.grey, body.daze * 0.6), "dark": 1.0 if out else maxf(body.dark, body.daze * 0.45), "red": body.red, "hurt": clampf(body.pain * 0.8 + body.lost, 0, 1) * 0.7}
	for q in now: felt[q] = lerpf(felt.get(q, 0.0), now[q] if on else 0.0, k); vision.set_shader_parameter(q, felt[q])
	hears = lerpf(hears, body.hears if on else 1.0, k); snd.master(cfg.d.volume * (0.25 + 0.75 * hears))
	if not on: wounds = PackedFloat32Array(); return
	if mode == "arena": return
	if out != fainted: fainted = out; hud.say("You passed out." if out else "You come round. Everything is still slow.", 4.0)
	if wounds.size() == body.wounds.size():
		for i in wounds.size(): if body.wounds[i] > wounds[i] + 0.02: hud.say("You are hit in the %s%s." % [LIMBS[i], ", and it bleeds badly" if body.bleeding[i] > 0.35 else ""], 4.0)
	wounds = body.wounds

func camera(dt: float) -> void:
	var who: int = planes[0].get("watch", own); var p := sim.position(who); var b := sim.basis(who); var v := sim.velocity(who); var cx := p[0]; var cy := p[1]; var cz := p[2]; var want := fov * (0.45 if controls.zoom else 1.0); var up := Vector3.UP; var dead: bool = planes[own].dead
	if view == 0 and dead: set_view(1)
	var tv := Vector3.ZERO
	if target_id >= 0: var q := sim.position(target_id); tv = Vector3(q[0] - p[0], q[1] - p[1], q[2] - p[2])
	match view:
		0:
			var tgt := controls.look
			if controls.target and target_id >= 0: var l := b.inverse() * tv.normalized(); tgt = Vector2(clampf(atan2(-l.x, -l.z), -2.6, 2.6), clampf(asin(clampf(l.y, -1, 1)), -0.9, 1.4))
			eyes = eyes.lerp(tgt, 1.0 - exp(-9.0 * dt)); var g: float = clampf(r.g, -3, 8); head = head.lerp(Vector3(clampf(-r.gside * 0.012, -0.03, 0.03), -(g - 1) * 0.0045, 0), 1.0 - exp(-7.0 * dt)); var sh: float = r.buffet * 0.0035 + (0.0016 if r.firing else 0.0) + (0.0008 if r.on_ground and r.tas > 5 else 0.0); var look := Basis(Vector3.UP, eyes.x) * Basis(Vector3.RIGHT, eyes.y)
			var eye: Vector3 = planes[own].model.eye() + head * (1.0 if absf(eyes.x) < 0.3 else 0.5) + Vector3(-sin(eyes.x) * 0.09 - signf(eyes.x) * 0.10 * smoothstep(1.7, 2.5, absf(eyes.x)), 0.02 * absf(eyes.x), -0.05 * (1.0 - cos(eyes.x))) + Vector3(rng.randfn(), rng.randfn(), 0) * sh; cam.global_basis = b * look * Basis(Vector3.RIGHT, rng.randfn() * sh * 0.6); var o := b * eye; cx += o.x; cy += o.y; cz += o.z
			if controls.zoom: want = 34
		1, 3:
			if dt > 0: chase = Basis(chase.get_rotation_quaternion().slerp(b.get_rotation_quaternion(), 1.0 - exp(-4.5 * dt)))
			var f := b if cutaway == 3 else chase; if view == 3 and target_id >= 0: f = Basis.looking_at(tv.normalized(), up)
			f = f * Basis(Vector3.UP, controls.look.x) * Basis(Vector3.RIGHT, controls.look.y - 0.13); var o: Vector3 = f * Vector3(0, 0, chase_d if cutaway != 3 else clampf(chase_d * 0.2, 1.6, 6.0)) + (chase.y * 0.9 if cutaway != 3 else b * planes[own].model.engine_at()); cx += o.x; cy += o.y; cz += o.z; cam.global_basis = f; want = minf(want, 62)
		4:
			var q := arena.fly(dt, Vector3(cx, cy, cz)); cam.global_basis = q.basis; cx = q.origin.x; cy = q.origin.y; cz = q.origin.z
		2:
			var me := Vector3(cx, cy, cz)
			if fly_at == Vector3.ZERO or fly_at.distance_to(me) > (330 if v.length() > 5 else 60): var side := b.x * (1 if rng.randf() < 0.5 else -1); side.y = 0; fly_at = me + v * 1.55 + side.normalized() * rng.randf_range(12, 30) + Vector3(0, rng.randf_range(-6, 5), 0) + (Vector3(14, 2, 8) if v.length() < 5 else Vector3.ZERO)
			fly_at.y = maxf(fly_at.y, sim.ground(fly_at.x, fly_at.z) + 1.7); var d := me - fly_at; cx = fly_at.x; cy = fly_at.y; cz = fly_at.z
			if d.length() > 0.5: cam.global_basis = Basis.looking_at(d.normalized(), up)
			want = clampf(rad_to_deg(2 * atan(13.0 / maxf(d.length(), 10))), 9, 62)
	cy = maxf(cy, sim.ground(cx, cz) + 0.8); cam.fov = lerpf(cam.fov, want, 1.0 - exp(-8.0 * dt)) if view != 2 else want; var moved := world.follow(cam, cx, cy, cz, dt); cam.global_position = world.local(cx, cy, cz); scenery.follow(cx, cy, cz, moved, 3)

func draw_planes(dt: float) -> void:
	for a in planes:
		var id: int = a.id; var m: AircraftModel = a.model; var p := sim.position(id); m.basis = sim.basis(id); m.position = world.local(p[0], p[1], p[2]); if a.gone: continue
		var rd := r if id == own else sim.readings(id); m.pose(sim.surfaces(id), dt, rd.tas if rd.on_ground else 0.0, tempo); if not (id == own and view == 0): m.watch(sees(id), sim.awake(id), dt)
		var dm := sim.damage(id)
		if id == own:
			dmg = dm
			dm["sys"] = sim.systems(own); warn(dm.sys)
			if cutaway: m.show_parts(dm.parts); if m.works: m.works.update(sim, own, rd, dt, false, tempo)
			if cutaway == 4: m.flow.update(sim, own, cam)
		m.tear(sim.torn(id)) # skin can also tear from pulling too hard
		if m.bones and m.bones.layers != Clips.NOW: m.bones.layers = Clips.NOW
		if dm.hits > 0:
			m.parts["body"].set_instance_shader_parameter("hurt", clampf(dm.hits * 0.012, 0, 0.5))
			m.damage(sim.sections(id), clampf(dm.fire * 0.6, 0, 1))
		if id == own: var sf := sim.surfaces(own); var ai := mode == "arena"; m.instruments(rd, dm, {"throttle": rd.throttle if ai else controls.throttle, "rpm": 3000.0 if ai else controls.rpm, "flap": sf[3] if ai else flap, "gear": sf[4] > 0.5 if ai else gear, "stick": Vector3(sf[0], sf[1], sf[2]).clampf(-1, 1)}, dt)
		if dt <= 0: continue
		var at := Vector3(p[0], p[1], p[2]); var v := sim.velocity(id)
		if a.wreck:
			a.burn -= dt; if a.burn < 0 and world.sim.ground(at.x, at.z) > 0.01: a.burn = 0.32; fx.burn(at, 1.0)
			continue
		var bs := m.basis; var T: Dictionary = a.t
		if dm.coolant_leak > 0 and dm.coolant > 0: fx.trail(T, "c", at + bs * Vector3(0, -0.8, 1.2), v * 0.25, 5.0, func(q: Vector3, u: Vector3) -> void: fx.puff(q, u, 0.35, 2.6, 2.6, Color(0.85, 0.87, 0.9, 0.34)))
		if dm.oil_leak > 0 and dm.oil > 0 or dm.engine < 0.6 and rd.rpm > 400: fx.trail(T, "o", at + bs * Vector3(0, -0.2, -1.5), v * 0.25, 4.5, func(q: Vector3, u: Vector3) -> void: fx.puff(q, u, 0.4, 3.6, 4.2, Color(0.05, 0.047, 0.045, 0.42)))
		for s in 2: if dm[["fuel_leak_l", "fuel_leak_r"][s]] > 0 and rd[["fuel_l", "fuel_r"][s]] > 0: fx.trail(T, "f%d" % s, at + bs * Vector3(-1.3 if s == 0 else 1.3, -0.3, 1.0), v * 0.3, 5.0, func(q: Vector3, u: Vector3) -> void: fx.puff(q, u, 0.15, 1.7, 1.5, Color(0.9, 0.92, 0.95, 0.22)))
		if dm.fire > 0: fx.trail(T, "b", at + bs * Vector3(0, 0.1, 0.3), v * 0.45, 2.6, func(q: Vector3, u: Vector3) -> void: fx.puff(q, u, 0.7, 2.4, 0.5, Color(0.12, 0.09, 0.07, 0.7), 8.0); fx.puff(q, u * 0.6, 1.0, 7.0, 6.5, Color(0.03, 0.028, 0.027, 0.62), 0.0, 1.0))
		if rd.g > 5.2 and rd.tas > 90 and rd.alt < 4500: for s in [-1, 1]: if sim.sections(id)[6 if s < 0 else 13] >= 0: fx.trail(T, "v%d" % s, at + bs * Vector3(5.6 * s, 0.17, 0.4), v * 0.05, 1.6, func(q: Vector3, u: Vector3) -> void: fx.puff(q, u, 0.05, 0.22, 0.55, Color(0.95, 0.97, 1, 0.4 * clampf((rd.g - 5.2) / 2, 0.2, 1))))

func find(id: int) -> Dictionary: return planes[id] if id >= 0 and id < planes.size() else {}

func note_mark(kind: int, id: int, by: int) -> void: ## for the replay bar and the presence
	var k := -1; if mode == "arena": k = 2 if kind in [6, 7] else 4 if kind == 2 else -1
	elif kind == 1: k = 0 if id == 0 else 1 if by == 0 else -1
	elif kind == 7 or kind == 6: k = 2
	elif kind in [2, 9, 10] and id == 0: k = 4
	var t := sim.replay_time(); if k >= 0 and (bar.marks.is_empty() or bar.marks[-1][1] != k or t - bar.marks[-1][0] > 1.5): bar.marks.append([t, k])

func events() -> void:
	var again := sim.replay_on()
	var e := sim.take_events(); var mine := own if mode != "arena" else -1; var me := cam.global_position; var bang := 0
	for i in range(0, e.size(), 8):
		var id := int(e[i + 1]); var at := Vector3(e[i + 4], e[i + 5], e[i + 6]); var by := int(e[i + 7]); if not again: note_mark(int(e[i]), id, by)
		var dist := world.local(at.x, at.y, at.z).distance_to(me); var a := find(id)
		match int(e[i]):
			0:
				var four: bool = sim.kind_of(id) == 1; var inside_ := id == own and view == 0 # the guns of the K-4 sit in front of its windscreen: their smoke would drift through the pilot
				if dist < 2500: fx.flash(sim.muzzle(id, int(e[i + 2])), sim.velocity(id), inside_ and four, 1.7 if four and int(e[i + 2]) == 0 else 1.0, frame_dt)
				if id == own and four: snd.own_gun4(view == 0, int(e[i + 2]) == 0)
				elif id == own and int(e[i + 2]) % 2 == 0: snd.own_gun(view == 0)
				elif id != own and dist < 1200 and int(e[i + 2]) == 0: snd.other_gun(dist, four)
			1:
				hurt_by[id] = by; if id == 0: hunter = by
				if not again: clips.event("hit", id, by)
				fx.hit(at, sim.velocity(id)); if id == own: snd.struck(); vision.set_shader_parameter("hurt", 0.4)
			2:
				var sd := 1 if e[i + 3] >= 0 else -1; var fr := absi(int(e[i + 3])) - 100; if fr < 0: fr = 0
				var m: AircraftModel = a.model; var d := m.debris(int(e[i + 2]), sd, fr); fx.throw(d, m.basis, at, sim.velocity(id), true); for k in 6: fx.puff(at + fx.rv(1), sim.velocity(id) * 0.7 + fx.rv(6), 0.3, 2.2, 1.0, Color(0.3, 0.3, 0.29, 0.5))
				if not again: note("part lost: aircraft %d%s, %s, at %.0f km/h and %.1f g, hit by %d" % [id, " (followed)" if id == own else "", ["wing", "tailplane", "fin", "engine", "gear leg"][int(e[i + 2])], sim.readings(id).ias * 3.6, sim.readings(id).g, by])
				m.damage(sim.sections(id), 0); if not again: clips.event("lost", id, by, "Lost a wing" if id == mine and int(e[i + 2]) == 0 else "Lost the engine" if id == mine and int(e[i + 2]) == 3 else "Broke the landing gear" if id == mine and int(e[i + 2]) == 4 else "")
				if id == mine: hud.say(["A wing broke off!", "Part of the tailplane is gone!", "The fin is gone!", "The engine tore out of the aircraft! Get out.", "A landing gear leg broke off!"][int(e[i + 2])], 5)
			3: if id == mine: hud.say("You are on fire! Dive to try to blow it out.", 6)
			4: if id == mine: hud.say("The fire is out.", 4)
			5: if id == mine: hud.say("The engine has stopped. Find a field.", 7)
			6: if id == mine: hud.say("You have been hit.", 5)
			7:
				var kind := int(e[i + 2]); var sea := world.sim.ground(at.x, at.z) <= 0.01; if id == mine: hud.say(CRASH[kind], 12)
				if not again and id == 0: clips.event("down", id, hunter if kind == 6 else -1)
				if kind != 4 or sea: fx.explode(at, sim.velocity(id) * (1.0 if kind in [6, 7] else 0.1), 1.3, sea); snd.bang(dist); a.model.visible = not (sea or kind in [6, 7]); a.gone = sea or kind in [6, 7]; a.wreck = not sea
				if kind in [6, 7]: for k in 5: fx.throw(a.model.debris(0, 1 if k % 2 else -1, k + 1), a.model.basis, at, sim.velocity(id) * 0.8 + fx.rv(14), true)
			9:
				if id == mine: hud.say("Lost: " + a.model.name_of(int(e[i + 2])), 6)
				elif by == mine and flying and a.team != 0: hud.say("Enemy hit: %s out" % a.model.name_of(int(e[i + 2])).to_lower(), 3)
			10:
				var bay := int(e[i + 2]); var pc := AircraftModel.scrap(Vector2(randf_range(0.4, 0.7), randf_range(0.35, 0.6))); fx.throw(pc, a.model.basis, at, sim.velocity(id) * 0.82, false); if id == mine: hud.say("Skin tore off the %s wing!" % ("left" if bay < 100 else "right"), 4)
			8: if dist < 3500 and rng.randf() < 0.6: fx.strike(at, int(e[i + 2]) == 1)
	for a in planes:
		if a.dead or sim.alive(a.id): continue
		a.dead = true
		if mode == "arena":
			var by: int = hurt_by.get(a.id, -1); hud.say("%s is going down%s." % [arena.name_of(a.id), ", hit by " + arena.name_of(by) if by >= 0 else ""], 5); if not again: clips.event("kill" if by >= 0 else "down", a.id, by)
			continue
		if a.id != 0 and flying: hud.say("%s is going down." % (a.name if a.get("name", "") else crew[a.id].who.name if crew.has(a.id) else "An enemy" if a.team else "A friend"), 4)
		if not again: settle(a.id if a.id else -1); clips.event("kill" if a.id and sim.score(0).x > kills else "down", a.id, 0 if a.id and sim.score(0).x > kills else hunter if a.id == 0 else -1)

## frame times go to a small log, and the picture is drawn a little coarser when it falls behind
var clouds_ms := 0.0
var card_ms := 0.0
var hold := 0.0
var trial_ := {}
## how long each step of a picture takes on the processor, smoothed, and what stood out in the slowest picture of the last 20 seconds
var laps := {}
var lap_now := {}
var lap_t := 0
var peak := {}
func lap(n: String) -> void:
	var x := Time.get_ticks_usec(); if n: lap_now[n] = (x - lap_t) / 1000.0; laps[n] = lerpf(laps.get(n, 0.0), lap_now[n], 0.03)
	lap_t = x
func performance(real: float) -> void:
	drawn += 1; if drawn in [1, 3, 10, 60, 300]: mark(true, "starting, %d frames drawn" % drawn if drawn < 300 else "")
	mark_t += real; if mark_t > 5 and drawn > 300: mark_t = 0; mark(true)
	var vr := get_viewport().get_viewport_rid(); gpu = maxf(gpu * 0.995, RenderingServer.viewport_get_measured_render_time_gpu(vr)); cpu = maxf(cpu * 0.995, RenderingServer.viewport_get_measured_render_time_cpu(vr) + RenderingServer.get_frame_setup_time_cpu())
	presence.tick(real, self); training(real)
	clouds_ms = lerpf(clouds_ms, world.cloud_ms(), 0.03); card_ms = lerpf(card_ms, RenderingServer.viewport_get_measured_render_time_gpu(vr), 0.03)
	hud.frame_ms = lerpf(hud.frame_ms, real * 1000, 0.08); if not flying or paused: return
	frames.append(real * 1000); log_t += real; if log_t > 20: write_log()
	if not cfg.d.auto_res or test: return
	if hud.frame_ms > 17.8: slow += real; fast = 0
	elif hud.frame_ms < 17.0: fast += real; slow = maxf(0, slow - real)
	var vp := get_viewport(); var s := vp.scaling_3d_scale; var ready := 4.0 if card_ms + clouds_ms < 10.5 else 25.0 # room to spare on the card: back to the sharp picture soon, not after minutes
	# a coarser picture only helps when the graphics card is the brake. So every cut is a trial: brings it nothing, it is taken back
	hold = maxf(0.0, hold - real)
	if trial_:
		trial_.t += real; slow = 0.0
		if trial_.t > 1.6:
			if hud.frame_ms > trial_.ms * 0.95 and card_ms + clouds_ms + clips.cost * 0.7 < 13.5: vp.scaling_3d_scale = trial_.s; if relief != trial_.relief: relief = trial_.relief; cut_back()
			if vp.scaling_3d_scale == trial_.s and relief == trial_.relief: hold = 40.0; note("a coarser picture brought nothing (%.1f ms before, %.1f after, card %.1f): taken back" % [trial_.ms, hud.frame_ms, card_ms])
			trial_ = {}
		return
	if hold > 0.0: slow = 0.0
	if slow > 1.5 and (s > 0.605 or slow > 3 and relief < 3): trial_ = {"t": 0.0, "ms": hud.frame_ms, "s": s, "relief": relief}
	if slow > 3 and s <= 0.605 and relief < 3: relief += 1; cut_back(); slow = 0
	elif fast > ready and relief > 0: relief -= 1; cut_back(); fast = 0
	clips.pace = 12.0 if hud.frame_ms < 19.0 else 8.0 if hud.frame_ms > 22.0 else clips.pace
	if slow > 1.5 and s > 0.605: vp.scaling_3d_scale = maxf(0.6, s - 0.07); slow = 0
	elif fast > ready and s < scale3d: vp.scaling_3d_scale = minf(scale3d, s + 0.07); fast = 0

const DETAIL := [0.55, 0.75, 1.0, 1.2] ## how far the finer forms of trees reach
func cut_back() -> void:
	var k: float = [1.0, 0.7, 0.5, 0.35][relief]; var q: int = clampi(cfg.d.quality, 0, 3); scenery.set_range(maxf(1800, [2600.0, 3800.0, 5200.0, 7500.0][q] * k)); scenery.set_detail(maxf(0.3, DETAIL[q] * (1.0 - 0.2 * relief))); world.ease = [1.0, 0.9, 0.8, 0.7][relief]; world.march.set_shader_parameter("steps", maxi(20, int([30, 40, 56, 72][q] * k)))

func write_log() -> void:
	if frames.size() < 30: return
	var a := frames.duplicate(); a.sort(); var sum := 0.0; for x in a: sum += x
	note("%s view %d quality %d relief %d scale %.2f window %s | average %.1f ms, middle %.1f, slowest 1%% %.1f, worst %.1f | height %d m, aircraft %d, sound gaps %d, graphics memory %d MB, usual: picture %.1f ms, clouds %.1f ms, rudder help %s, slowest: card %.1f ms, processor %.1f ms, clips %d at %.1f ms, triangles %.1f + %.1f million in the shadows" % [mode, view, cfg.d.quality, relief, get_viewport().scaling_3d_scale, get_window().size, sum / a.size(), a[a.size() / 2], a[int(a.size() * 0.99)], a[-1], roundi(r.agl), planes.size(), snd.starved, vram(), card_ms, clouds_ms, cfg.d.assist, gpu, cpu, clips.made, clips.cost, tri_(Viewport.RENDER_INFO_TYPE_VISIBLE), tri_(Viewport.RENDER_INFO_TYPE_SHADOW)]); note("  steps of the processor, ms: %s | slowest picture %.0f ms with %s | trees waiting %d" % [", ".join(laps.keys().map(func(k: String) -> String: return "%s %.1f" % [k, laps[k]])), peak.get("ms", 0.0), peak.get("with", "nothing"), scenery.waiting_.size()]); peak = {}; frames.clear(); log_t = 0

func vram() -> int: return int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576)

## a small file that only exists while the game runs. If it is still there at the next start, the game stopped by itself, and it says where
func mark(on: bool, stage := "") -> void:
	if not test.is_empty(): return
	if not on: DirAccess.remove_absolute(ProjectSettings.globalize_path("user://running.txt")); return
	var f := FileAccess.open("user://running.txt", FileAccess.WRITE); if f: f.store_string("%s, version %s, " % [Time.get_datetime_string_from_system(), VERSION] + "%s, %s%s, view %d, inside %d, graphics %d, %d MB graphics memory, %d aircraft" % [driver(), mode if flying else "menu", " (%s)" % stage if stage else "", view, cutaway, cfg.d.quality, vram(), planes.size()])

## what the gauges would make a pilot worry about, each said once
func warn(s: Dictionary) -> void:
	if not flying or planes[0].dead or sim.replay_on() or mode == "arena": return
	for w in [["oil", s.oil_psi < 40 and r.rpm > 1500 and r.time > 8, "Oil pressure is dropping"], ["cool", s.cool_c > 121, "Coolant too hot"], ["steam", s.steam > 0.02, "The coolant is boiling away"], ["head", s.head_c > 320, "Engine overheating: throttle back"], ["fuel", s.fuel_psi < 9 and r.fuel_l + r.fuel_r > 1, "Fuel pressure is gone"], ["hyd", s.hyd_psi < 200, "No hydraulic pressure: flaps are stuck, wheels only fall down"], ["bear", s.bearing_c > 175, "The engine bearings are failing"], ["g", s.g_worst > 0.92 and r.g > 5, "The wings can't take much more"]]:
		if w[1] and not told.has(w[0]): told[w[0]] = true; hud.say(w[2], 5)

func find_sticks() -> void:
	controls.scan(); for d in controls.devs: note("device %s | axes %s | %d buttons" % [d.name, ", ".join(d.axes), d.buttons.size()])
	for a in Controls.AXES: note("  %s = %s" % [a, controls.label(controls.axis_for(a))])

func note(s: String) -> void:
	var p := "user://flight-log.txt"; var f := FileAccess.open(p, FileAccess.READ_WRITE) if FileAccess.file_exists(p) else FileAccess.open(p, FileAccess.WRITE)
	if f == null: return
	if f.get_length() > 400000: f.close(); f = FileAccess.open(p, FileAccess.WRITE)
	f.seek_end(); f.store_line(Time.get_datetime_string_from_system() + " " + s)

## automatic runs, used by tools/shoot.sh and tools/test_game.sh. Several scenes are separated by "/":
## seq="mode=fight skip=20 view=1 shot=/tmp/a.jpg / mode=runway throttle=1 frames=600"
func run_test() -> void:
	var seq: PackedStringArray = OS.get_cmdline_user_args()[0].trim_prefix("seq=").split("/ ")
	for part in seq:
		test = {}
		for a in part.strip_edges().split(" ", false): var kv := a.split("=", true, 1); test[kv[0]] = kv[1] if kv.size() > 1 else "1"
		await one_test()
	get_tree().quit()

func one_test() -> void:
	for k in ["plane", "foe", "arena_a", "arena_b", "arena_side", "arena_pick", "assist", "enemies", "allies", "skill", "quality", "clouds", "clips", "weather"]: if test.has(k): cfg.d[k] = int(test[k])
	if test.has("cliphost"): cfg.d.clip_host = test.cliphost; clips.pairs = true; clips.ready_to_show.connect(func(u: String, t: String, l: float, w: String, s: String, _c: int) -> void: print("TEST film %s | %.1f s | %s | %s | %s" % [t, l, w, u, s]))
	cfg.d.clip_keep = test.has("clips"); clips.level = int(test.get("clevel", "0"))
	apply(); fov = float(test.get("fov", "74")); if test.has("scale"): get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR; get_viewport().scaling_3d_scale = float(test.scale) # the software renderer cannot run FSR
	if test.has("fake"): controls.fake = [{"id": "P", "name": "Rudder pedals", "axes": PackedStringArray(["X", "Y", "Rz"]), "values": PackedFloat32Array([-1, -1, 0.3]), "buttons": PackedByteArray(), "hat": Vector2.ZERO}, {"id": "S", "name": "Flight stick", "axes": PackedStringArray(["X", "Y", "Rz", "Slider"]), "values": PackedFloat32Array([0.4, -0.2, 0, -0.6]), "buttons": PackedByteArray([0, 0, 0, 0]), "hat": Vector2.ZERO}]; controls.scan()
	if hangar: hangar.close(); await get_tree().process_frame
	if test.mode == "practice": others.practice()
	elif test.mode == "hangar": flying = false; paused = false; setup_scene("demo"); menu.open("main"); enter_hangar(); hangar.rehearse(test)
	elif test.mode == "menu": flying = false; paused = false; setup_scene("demo"); menu.open(test.get("page", "main"))
	else: start(test.mode)
	if test.has("auto"): sim.set_ai(0, true, float(test.auto)); planes[0]["auto"] = 1
	if test.has("throttle"): controls.throttle = float(test.throttle)
	if test.has("view"): set_view(int(test.view))
	if test.has("look"): var q: PackedStringArray = test.look.split(","); controls.look = Vector2(float(q[0]), float(q[1])); eyes = controls.look
	if test.has("at"): var q: PackedStringArray = test.at.split(","); sim.place(0, float(q[0]), float(q[1]), float(q[2]), float(q[3]), float(q[4]), 0, false); sim.settle(0, 4)
	Input.parse_input_event(_key(KEY_SPACE, test.has("fire"))); Input.parse_input_event(_key(KEY_F, test.has("target")))
	var skip := float(test.get("skip", "0")); var stop: String = test.get("until", "")
	while skip > 0:
		skip -= 0.05; sim.advance(0.05)
		if stop == "fire" and planes.any(func(a: Dictionary) -> bool: return sim.damage(a.id).fire > 0 and a.id != 0): break
		if stop == "firing" and planes.any(func(a: Dictionary) -> bool: return sim.readings(a.id).firing): break
	if test.has("hurt"): sim.test_hits(0, int(test.hurt))
	if test.has("sys"): for q in test.sys.split(","): sim.hurt_system(0, q.split(":")[0], float(q.split(":")[1]))
	if test.has("tear"): for q in test.tear.split(","): sim.hurt_element(0, int(q), 1.0)
	if test.has("wound"): for q in test.wound.split(","): sim.hurt_body(0, int(q.split(":")[0]), float(q.split(":")[1]))
	if test.has("cut"): for i in int(test.cut): act("cutaway")
	if test.has("do"): for q in test.do.split(","): act(q)
	if test.has("seek"): replay_to(float(test.seek))
	if test.has("map"): map.toggle(); map.layer = int(test.map); map.span = float(test.get("span", "16000"))
	if test.has("open"): paused = true; menu.open(test.open)
	if test.has("near"): chase_d = float(test.near)
	if test.has("break"): var q: PackedStringArray = test["break"].split(","); sim.break_part(int(q[0]), int(q[1]), int(q[2]), int(q[3]))
	if test.has("watch"): planes[0]["watch"] = int(test.watch)
	if test.has("follow"): follow(int(test.follow))
	if test.has("data"): data.page = int(test.data)
	chase = sim.basis(own); fly_at = Vector3.ZERO; cam.fov = fov; var n := int(test.get("frames", "12")); var draw := test.has("shot"); var late := int(test.get("draw", "3"))
	if test.has("clipshot"): # the past that the clip camera needs, without waiting for it on the screen
		for i in 125: sim.advance(1 / 12.0); r = sim.readings(own); draw_planes(1 / 12.0); body = sim.body(own); clips.tick(1 / 12.0, 1 / 12.0)
	for i in n: RenderingServer.render_loop_enabled = not draw or i >= n - late; await get_tree().process_frame # only the last frames are drawn; every effect here runs on game time
	if draw: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg(test.shot, 0.93)
	if test.has("cards"): # every moving card of this moment, to files with this beginning
		RenderingServer.render_loop_enabled = true; cfg.d.clips = 1; var m := clips._look(); if test.has("lit"): m.sys.lit = float(test.lit)
		for q in Cards.KINDS + ["mini"]:
			if q != "mini" and not q in Cards.fitting(m): print("TEST no card ", q); continue
			clips.trace = range(80).map(func(i: int) -> Array: return [m.t - 20.0 + i * 0.25, 1.0 + 3.0 * absf(sin(i * 0.11)), 0.0, 0.0]); clips.clip = {}; clips.calm = true; clips._card(m, q) if q != "mini" else clips.cards.set("kind", q); clips.cards.queue_redraw(); clips.face.render_target_update_mode = SubViewport.UPDATE_ONCE; clips.clip = {}; for i in 2: await RenderingServer.frame_post_draw
			clips.face.get_texture().get_image().save_png("%s_%s.png" % [test.cards, q])
	if test.has("clipshot"): clips.vp.get_texture().get_image().save_png(test.clipshot)
	for i in (120 if test.has("clips") and not test.has("clipshot") else 0): await get_tree().process_frame
	if test.has("count"): # how much the picture asks of the graphics card: triangles, separate things, draw calls; seen and in the shadow map
		var o := []; for t_ in [Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_TYPE_SHADOW]: for i_ in [Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME, Viewport.RENDER_INFO_OBJECTS_IN_FRAME, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME]: o.append(get_viewport().get_render_info(t_, i_))
		if clips.vp: print("TEST clip camera: triangles %d, shadow %d, things %d, size %s" % [clips.vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME), clips.vp.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME), clips.vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_OBJECTS_IN_FRAME), clips.vp.size])
		print("TEST count triangles %d objects %d calls %d | shadow triangles %d objects %d calls %d" % o)
	print("TEST engine %.0f rpm, lit %.2f, oil %.0f C, water %.0f C" % [r.rpm, sim.systems(own).lit, sim.systems(own).oil_c, sim.systems(own).cool_c] if test.has("engine") else "", "TEST mode=%s alt=%.0f agl=%.1f ias=%.1f g=%.2f crashed=%d kills=%d hits=%d/%d left=%d planes=%d wreck=%d" % [mode, r.alt, r.agl, r.ias, r.g, r.crashed, kills, my_hits, my_shots, enemies_left, planes.size(), fx.wreck.size()])

func _key(k: Key, on: bool) -> InputEventKey: var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = on; return e

func tri_(t: int) -> float: return get_viewport().get_render_info(t, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME) / 1e6 ## millions of triangles in the last picture
