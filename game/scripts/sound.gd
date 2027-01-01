class_name Sound extends Node
## Every sound is generated: two engines by the C++ synthesiser, guns and impacts from shaped noise.
const RATE := 44100
var sim: FlightSim
var gens := []
var shots := [] ## five of each kind: own guns inside, guns outside, guns far away, explosions, hits on our own metal
var gun: AudioStreamPlayer
var far_gun: AudioStreamPlayer
var hit: AudioStreamPlayer
var boom: AudioStreamPlayer
var silent := false
var rng := RandomNumberGenerator.new()
var starved := 0
var tick_: AudioStreamPlayer

func setup(s: FlightSim) -> void:
	sim = s
	for i in 2:
		var g := AudioStreamGenerator.new(); g.mix_rate = RATE; g.buffer_length = 0.12; var p := AudioStreamPlayer.new(); p.stream = g; p.volume_db = -80; add_child(p); p.play(); gens.append({"p": p, "id": -1})
	for k in 9: shots.append(range(6 if k < 2 or k > 4 else 4).map(func(i: int) -> AudioStreamWAV: return _wav(sim.shot_noise(k, i + 1, RATE))))
	gun = _pl(18, -4); far_gun = _pl(12, -14); hit = _pl(8, -5); boom = _pl(4, 0); tick_ = _pl(3, -12); var ck := PackedVector2Array(); for i in 1500: var q := i / float(RATE); var y := (rng.randf() * 2 - 1) * exp(-q * 900) * 0.8 + sin(q * TAU * 1900) * exp(-q * 320) * 0.35 + (0.5 * sin(q * TAU * 1300) * exp(-(q - 0.012) * 400) if q > 0.012 else 0.0); ck.append(Vector2(y, y))
	tick_.stream = _wav(ck)

func _pl(n: int, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new(); p.max_polyphony = n; p.volume_db = db; add_child(p); return p

func _wav(f: PackedVector2Array) -> AudioStreamWAV:
	var b := PackedByteArray(); b.resize(f.size() * 4)
	for i in f.size(): b.encode_s16(i * 4, int(clampf(f[i].x, -1, 1) * 32000)); b.encode_s16(i * 4 + 2, int(clampf(f[i].y, -1, 1) * 32000))
	var w := AudioStreamWAV.new(); w.format = AudioStreamWAV.FORMAT_16_BITS; w.stereo = true; w.mix_rate = RATE; w.data = b; return w

func master(v: float) -> void: AudioServer.set_bus_volume_db(0, linear_to_db(maxf(v, 0.0001))); AudioServer.set_bus_mute(0, v <= 0.001)

func _hit(p: AudioStreamPlayer, kind: int, pitch: float, db: float) -> void:
	if silent: return
	p.stream = shots[kind][rng.randi() % shots[kind].size()]; p.pitch_scale = pitch * rng.randf_range(0.94, 1.06); p.volume_db = db; p.play()

func click() -> void: if not silent: tick_.pitch_scale = rng.randf_range(0.9, 1.1); tick_.play()
## the K-4: its cannon, or one of its two machine guns
func own_gun4(inside: bool, cannon: bool) -> void: _hit(gun, (5 if cannon else 6) if inside else (7 if cannon else 8), 1.0, (-3.0 if cannon else -9.0) if inside else (-5.0 if cannon else -11.0))
func own_gun(inside: bool) -> void: _hit(gun, 0 if inside else 1, 1.0, -7.0 if inside else -8.0)
func other_gun(dist: float, cannon := false) -> void: _hit(far_gun, (7 if cannon else 1) if dist < 180.0 or cannon else 2, clampf(1.0 - dist / 6000.0, 0.7, 1.0), -9.0 - dist / 60.0)
func struck() -> void: _hit(hit, 4, 1.0, -4.0)
func bang(dist: float) -> void: _hit(boom, 3, clampf(1.0 - dist / 9000.0, 0.7, 1.0), 2.0 - dist / 90.0)

## where the ear is: in front of or behind the aircraft, left or right of it, and how long the ground takes to send the sound back
func ear(id: int, model: Node3D, cam: Camera3D, ground: float) -> void:
	var v := cam.global_position - model.global_position; var d := maxf(v.length(), 1.0); var u := v / d; var b := model.global_basis.orthonormalized(); var h := maxf(cam.global_position.y - ground, 0.5); var up := maxf(model.global_position.y - ground, 0.5)
	sim.set_ear(id, u.dot(-b.z), u.dot(b.x), -u.dot(cam.global_basis.x), d, 2.0 * h * up / (d * 340.0) if h < 80.0 else 0.0)

## engines: list of [aircraft id, distance, inside]
## what reaches the ear now left the aircraft a moment ago: distance and speed of approach are read back from that moment
func heard(g: Dictionary, id: int, dist: float, dt: float) -> Vector2:
	if g.id != id or dt <= 0.0 or absf(dist - g.get("d", dist)) > 420.0 * dt + 3.0: g.id = id; g.path = [[now, dist, 0.0]]; g.d = dist; return Vector2(dist, g.get("pitch", 1.0) if dt <= 0.0 else 1.0)
	var v: float = (dist - g.d) / dt; g.d = dist; g.path.append([now, dist, lerpf(g.path[-1][2], v, minf(1.0, dt * 12))]); while g.path.size() > 2 and now - g.path[1][0] >= g.path[1][1] / 340.0: g.path.pop_front()
	var p: Array = g.path[0]; g.pitch = clampf(340.0 / (340.0 + p[2]), 0.62, 2.2); return Vector2(p[1], g.pitch)
var now := 0.0
func update(engines: Array, play: bool, tempo := 1.0, dt := 0.0) -> void:
	now += dt
	for i in 2:
		var g: Dictionary = gens[i]; var p: AudioStreamPlayer = g.p; var on := play and i < engines.size() and not silent
		var ear := heard(g, engines[i][0], engines[i][1], dt) if on else Vector2(0, 1)
		p.volume_db = move_toward(p.volume_db, (-3.0 - 20.0 * log(1.0 + ear.x / 25.0) / log(10.0)) if on else -80.0, 3.0)
		var pb: AudioStreamGeneratorPlayback = p.get_stream_playback(); if pb == null: continue
		var n := pb.get_frames_available(); if n <= 0: continue
		if on: pb.push_buffer(sim.engine_audio(engines[i][0], n, RATE / (tempo * ear.y), engines[i][2])); starved = pb.get_skips()
		else: var z := PackedVector2Array(); z.resize(n); pb.push_buffer(z)
