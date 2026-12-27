class_name Sound extends Node
## Every sound is generated: two engines by the C++ synthesiser, guns and impacts from shaped noise.
const RATE := 44100
var sim: FlightSim
var gens := []
var shots: Array[AudioStreamWAV] = []
var gun: AudioStreamPlayer
var far_gun: AudioStreamPlayer
var hit: AudioStreamPlayer
var boom: AudioStreamPlayer
var silent := false
var rng := RandomNumberGenerator.new()
var starved := 0

func setup(s: FlightSim) -> void:
	sim = s
	for i in 2:
		var g := AudioStreamGenerator.new(); g.mix_rate = RATE; g.buffer_length = 0.12; var p := AudioStreamPlayer.new(); p.stream = g; p.volume_db = -80; add_child(p); p.play(); gens.append({"p": p, "id": -1})
	for i in 5: shots.append(_wav(sim.shot_noise(i + 1, int(RATE * 0.35), RATE)))
	gun = _pl(18, -4); far_gun = _pl(12, -14); hit = _pl(8, -5); boom = _pl(4, 0)

func _pl(n: int, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new(); p.max_polyphony = n; p.volume_db = db; add_child(p); return p

func _wav(f: PackedVector2Array) -> AudioStreamWAV:
	var b := PackedByteArray(); b.resize(f.size() * 4)
	for i in f.size(): b.encode_s16(i * 4, int(clampf(f[i].x, -1, 1) * 32000)); b.encode_s16(i * 4 + 2, int(clampf(f[i].y, -1, 1) * 32000))
	var w := AudioStreamWAV.new(); w.format = AudioStreamWAV.FORMAT_16_BITS; w.stereo = true; w.mix_rate = RATE; w.data = b; return w

func master(v: float) -> void: AudioServer.set_bus_volume_db(0, linear_to_db(maxf(v, 0.0001))); AudioServer.set_bus_mute(0, v <= 0.001)

func _hit(p: AudioStreamPlayer, pitch: float, db: float) -> void:
	if silent: return
	p.stream = shots[rng.randi() % shots.size()]; p.pitch_scale = pitch * rng.randf_range(0.94, 1.06); p.volume_db = db; p.play()

func own_gun(inside: bool) -> void: _hit(gun, 0.85 if inside else 1.0, -9.0 if inside else -5.0)
func other_gun(dist: float) -> void: _hit(far_gun, clampf(0.9 - dist / 3000.0, 0.4, 0.9), -8.0 - dist / 55.0)
func struck() -> void: _hit(hit, 1.7, -4.0)
func bang(dist: float) -> void: _hit(boom, clampf(0.32 - dist / 9000.0, 0.14, 0.32), 5.0 - dist / 90.0)

## engines: list of [aircraft id, distance, inside]
func update(engines: Array, play: bool, tempo := 1.0) -> void:
	for i in 2:
		var g: Dictionary = gens[i]; var p: AudioStreamPlayer = g.p; var on := play and i < engines.size() and not silent
		p.volume_db = move_toward(p.volume_db, (-3.0 - 20.0 * log(1.0 + engines[i][1] / 25.0) / log(10.0)) if on else -80.0, 3.0)
		var pb: AudioStreamGeneratorPlayback = p.get_stream_playback(); if pb == null: continue
		var n := pb.get_frames_available(); if n <= 0: continue
		if on: pb.push_buffer(sim.engine_audio(engines[i][0], n, RATE / tempo, engines[i][2])); starved = pb.get_skips()
		else: var z := PackedVector2Array(); z.resize(n); pb.push_buffer(z)
