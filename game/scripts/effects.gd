class_name Effects extends Node3D
## Tracers, smoke, fire, explosions, splashes and loose wreckage.
const MAX := 4096
var w: GameWorld
var puffs: MultiMesh
var pm: ShaderMaterial
var tracers: MultiMesh
var now := 0.0
var _i := 0
var wreck := [] ## node, position, velocity, spin axis, spin rate, smoking, age
var rng := RandomNumberGenerator.new()

func setup(world: GameWorld) -> void:
	w = world; pm = ShaderMaterial.new(); pm.shader = load("res://shaders/puff.gdshader"); pm.render_priority = 40; pm.set_shader_parameter("sun_dir", w.sun_dir); puffs = _mm(MAX, pm); var tm := ShaderMaterial.new(); tm.shader = load("res://shaders/tracer.gdshader"); tm.render_priority = 45; tracers = _mm(600, tm); clear()

func _mm(n: int, m: Material) -> MultiMesh:
	var q := QuadMesh.new(); q.size = Vector2.ONE; q.material = m; var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = q; mm.instance_count = n
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5); mi.extra_cull_margin = 16384; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi); return mm

func clear() -> void:
	for i in MAX: puffs.set_instance_transform(i, Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3(-100, 0.001, 0)), Vector3.ZERO))
	for o in wreck: o[0].queue_free()
	wreck.clear(); tracers.visible_instance_count = 0

func puff(p: Vector3, v: Vector3, s0: float, s1: float, life: float, c: Color, glow := 0.0, rise := 0.0, delay := 0.0) -> void:
	puffs.set_instance_transform(_i, Transform3D(Basis(v, Vector3(s0, s1, rise), Vector3(now + delay, life, glow)), p)); puffs.set_instance_color(_i, c); _i = (_i + 1) % MAX

func rv(s: float) -> Vector3: return Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * s

## p: the muzzle as it stands in this picture, dt: how long the picture lasts (the puff is born at its end), big: a cannon
func flash(p: Vector3, v: Vector3, from_inside := false, big := 1.0, dt := 0.0) -> void:
	if from_inside: puff(p, v, 0.06 * big, 0.17 * big, 0.045, Color(1, 0.8, 0.5, 0.75), 11.0, 0.0, dt); return
	puff(p, v, 0.10 * big, 0.28 * big, 0.045, Color(1, 0.8, 0.5, 0.9), 14.0, 0.0, dt); if rng.randf() < 0.4: puff(p, v * 0.55, 0.12, 0.9, 0.5, Color(0.55, 0.55, 0.55, 0.10), 0.0, 0.0, dt)

## how long a tracer's streak may be, in seconds: what the eye keeps, but never further back than the barrel that it left
static func streak(v: Vector3, gun: Vector3, cam_: Vector3, age: float) -> float: return minf(0.022, maxf(age, 0.0) * v.distance_to(gun) / maxf(v.distance_to(cam_), 1.0))

func hit(p: Vector3, v: Vector3) -> void:
	puff(p, v, 0.12, 0.5, 0.07, Color(1, 0.9, 0.6, 1), 16.0); for i in 2: puff(p, v * 0.7 + rv(5), 0.12, 1.3, 0.8, Color(0.32, 0.32, 0.31, 0.35))

func strike(p: Vector3, water: bool) -> void:
	if water: puff(p, Vector3(0, 9, 0), 0.3, 1.7, 0.9, Color(0.85, 0.9, 0.95, 0.6)); puff(p, Vector3(0, 16, 0), 0.2, 1.0, 1.0, Color(0.85, 0.9, 0.95, 0.5))
	else: puff(p, Vector3(rng.randfn() * 1.5, 5, rng.randfn() * 1.5), 0.3, 2.0, 1.6, Color(0.33, 0.27, 0.19, 0.55))

func explode(p: Vector3, v: Vector3, size: float, water := false) -> void:
	for i in int(16 * size): puff(p + rv(1.2 * size), v * 0.6 + rv(9 * size), 1.4 * size, 5.5 * size, rng.randf_range(0.5, 1.3), Color(0.10, 0.09, 0.08, 0.9), 11.0, 2.0)
	for i in int(22 * size): puff(p + rv(2.0 * size), v * 0.4 + rv(6 * size) + Vector3(0, 5, 0), 2.0 * size, 11.0 * size, rng.randf_range(4, 9), Color(0.045, 0.042, 0.04, 0.75), 0.0, rng.randf_range(1.5, 5.0), rng.randf() * 0.25)
	puff(p, v, 5 * size, 12 * size, 0.12, Color(1, 0.9, 0.7, 1), 16.0)
	if water:
		for i in 26: puff(p + rv(3), Vector3(rng.randfn() * 9, rng.randf_range(12, 48), rng.randfn() * 9), 1.5, 8, rng.randf_range(1.6, 3.6), Color(0.86, 0.91, 0.95, 0.75), 0.0, -4.0)

func burn(p: Vector3, big: float) -> void: ## a wreck burning on the ground, called now and then
	puff(p + rv(0.8), Vector3(0, 4, 0), 1.0 * big, 2.0 * big, 0.7, Color(0.1, 0.08, 0.06, 0.8), 9.0, 3.0); puff(p + Vector3(0, 2, 0) + rv(0.8), Vector3(1, 6, 0.5), 1.6 * big, 13 * big, 11, Color(0.035, 0.033, 0.032, 0.6), 0.0, 5.5)

## leave smoke evenly along the flown path, whatever the frame rate
func trail(o: Dictionary, key: String, p: Vector3, v: Vector3, step: float, f: Callable) -> void:
	var last: Vector3 = o.get(key, p); var d := p.distance_to(last)
	if d > 400: o[key] = p; return
	var n := int(d / step)
	for i in n: f.call(last.lerp(p, (i + rng.randf()) / n), v)
	if n > 0 or not o.has(key): o[key] = p

func throw(n: Node3D, xf: Basis, p: Vector3, v: Vector3, smoking: bool) -> void:
	add_child(n); Clips.mark(n, Clips.NOW); n.basis = xf; wreck.append([n, p, v + rv(4), rv(1).normalized(), rng.randf_range(2, 8), smoking, 0.0, {}])

func update(dt: float, cam_vel: Vector3) -> void:
	now += dt; pm.set_shader_parameter("now", now); pm.set_shader_parameter("world_origin", w.origin); var b := w.sim.bullets(true); var n := mini(b.size() / 3, 600); tracers.visible_instance_count = n
	for i in n: var p := b[i * 3]; var q := b[i * 3 + 2]; tracers.set_instance_transform(i, Transform3D(Basis(b[i * 3 + 1] - cam_vel, Vector3(q.x, streak(b[i * 3 + 1], w.sim.velocity(int(q.y)) if q.y >= 0 else Vector3.ZERO, cam_vel, q.x), 0), Vector3.ZERO), Vector3(p.x - w.origin.x, p.y, p.z - w.origin.y)))
	for k in range(wreck.size() - 1, -1, -1):
		var o: Array = wreck[k]; var v: Vector3 = o[2]; v.y -= 9.81 * dt; v -= v * minf(0.9, v.length() * 0.0042 * dt); o[2] = v; o[1] += v * dt; o[6] += dt; o[0].rotate(o[3], o[4] * dt); o[0].position = w.local(o[1].x, o[1].y, o[1].z)
		if o[5] and o[6] < 6: trail(o[7], "s", o[1], v * 0.2, 5.0, func(q: Vector3, u: Vector3) -> void: puff(q, u, 0.4, 3.0, 3.0, Color(0.06, 0.055, 0.05, 0.5), 3.0 if o[6] < 2 else 0.0))
		var g := w.sim.ground(o[1].x, o[1].z)
		if o[1].y < g + 0.1 or o[6] > 60: strike(o[1], g <= 0.01); strike(o[1] + Vector3(0, 0.5, 0), g <= 0.01); o[0].queue_free(); wreck.remove_at(k)
