class_name Scenery extends Node3D
## Trees, villages and airfield buildings around the camera.
var w: GameWorld
var layers := [] ## each: size, spacing, radius, meshes, chunks
var mats := {}
var tree_range := 5200.0
var _q := []
## Five forms of the same tree, each for one band of distance from the eye, in metres. A square of land is only given to the card when its band can be in it:
## throwing trees away in the shader still costs all their triangles, which made woods slow at any resolution (flight log of 0.10 to 0.23).
const BAND := [150.0, 420.0, 900.0, 1700.0]
const HEDGE := 420.0
const CLIP_R := 1500.0

func setup(world: GameWorld) -> void:
	w = world; var sh: Shader = load("res://shaders/tree.gdshader"); var cm = w.land.get_shader_parameter("cloudmap")
	for k in [["leaf_near", 0, 0.0, BAND[0]], ["bark_near", 1, 0.0, BAND[0]], ["leaf_mid", 0, BAND[0], BAND[1]], ["bark_mid", 1, BAND[0], BAND[1]], ["leaf_lite", 0, BAND[1], BAND[2]], ["bark_lite", 1, BAND[1], BAND[2]], ["crown_far", 2, BAND[2], BAND[3]], ["crown_dome", 2, BAND[3], 1e6], ["bush", 3, 0.0, HEDGE], ["crown_clip", 2, 0.0, CLIP_R], ["crown_shade", 2, 0.0, 1e6]]:
		var m := ShaderMaterial.new(); m.shader = sh if k[1] in [0, 3] else load("res://shaders/tree_solid.gdshader"); var v := {"leaves": load("res://textures/leaves.png"), "cloudmap": cm, "kind": k[1], "lo": k[2], "hi": k[3], "sun_dir": w.sun_dir}
		for p in v: m.set_shader_parameter(p, v[p])
		mats[k[0]] = m
	var two := func(lod: String) -> Array: return [_tree("oak", lod), _tree("ash", lod)]
	layers = [ {"size": 64.0, "sp": 8.5, "lo": 0.0, "r": BAND[0], "m": two.call("near"), "c": {}, "shadow": true}, {"size": 64.0, "sp": 0.0, "lo": 0.0, "r": HEDGE, "m": [_bush()], "c": {}, "shadow": true, "hedge": true}, {"size": 128.0, "sp": 8.5, "lo": BAND[0], "r": BAND[1], "m": two.call("mid"), "c": {}, "shadow": true},
		{"size": 256.0, "sp": 8.5, "lo": BAND[1], "r": BAND[2], "m": [_lite("oak"), _lite("ash")], "c": {}, "shadow": false}, {"size": 512.0, "sp": 11.5, "lo": BAND[2], "r": BAND[3], "m": two.call("far"), "c": {}, "shadow": false}, {"size": 1024.0, "sp": 11.5, "lo": BAND[3], "r": tree_range, "m": [_dome("oak"), _dome("ash")], "c": {}, "shadow": false} ]
	# Shade comes from a crown of 15 triangles in every tree, a little smaller than the tree and never seen itself. Leaves that throw shadows cost up to 1.7 million triangles, four times over, close to a wood
	for i in [0, 1, 2]: layers[i].shadow = false
	var sh_ := [_dome("oak"), _dome("ash")]; for t in sh_: t.surface_set_material(0, mats["crown_shade"])
	mats["crown_shade"].set_shader_parameter("grow", 1.0); shade_ = {"size": 128.0, "sp": 8.5, "lo": 0.0, "r": 260.0, "m": sh_, "c": {}, "shadow": true, "only": true, "see": Clips.NOW}
	for i in 5: layers[i]["see"] = Clips.NOW # only for the player's own eye
	# The camera for Discord gets woods of its own: crowns of 15 triangles without shadows. With the player's trees each of its pictures cost a third of a whole one, twelve times a second, which was the stutter low over woods
	var m_ := [_dome("oak"), _dome("ash")]; for t in m_: t.surface_set_material(0, mats["crown_clip"])
	layers.append({"size": 512.0, "sp": 11.5, "lo": 0.0, "r": 0.0, "m": m_, "c": {}, "shadow": false, "see": Clips.THEN, "clip": true}); layers.append(shade_)
	_villages(); _airfield()

func set_range(r: float) -> void: tree_range = r; if layers: layers[5].r = r; layers[4].r = minf(r, far3)
## are there clips to film? Otherwise their trees are not made
func for_clips(on: bool) -> void: if layers: layers[6].r = CLIP_R if on else 0.0

var turn_ := 0
var shade_ := {}
var far3: float = BAND[3]
## k: how far the finer forms reach, 1 as in BAND. The leaves of near trees lie over each other many times, which costs the most of all close to a wood
func set_detail(k: float) -> void:
	if layers.is_empty(): return
	var b := []; for v in BAND: b.append(v * k)
	if k < 0.9: b[0] *= 0.62 # the form with 170 twigs only right beside the aircraft
	if k < 0.9: b[2] = b[1] + 1.0 # below High the form of loose twigs at middle distance is left out: closed crowns cover each other without any work for the card
	far3 = b[3]; var hedge := HEDGE * k; var at := {"near": [0.0, b[0]], "mid": [b[0], b[1]], "lite": [b[1], b[2]], "far": [b[2], b[3]], "dome": [b[3], 1e6], "bush": [0.0, hedge], "clip": [0.0, CLIP_R], "shade": [0.0, 1e6]}
	for n in mats: var r_: Array = at[n.get_slice("_", n.get_slice_count("_") - 1)]; mats[n].set_shader_parameter("lo", r_[0]); mats[n].set_shader_parameter("hi", r_[1])
	for i in [[0, 0.0, b[0]], [1, 0.0, hedge], [2, b[0], b[1]], [3, b[1], b[2]], [4, b[2], minf(tree_range, b[3])]]: layers[i[0]].lo = i[1]; layers[i[0]].r = i[2]
	layers[5].lo = b[3]

## Working out where trees stand happens on another processor core; here finished squares are handed to the card for at most 1.2 ms a picture, or flying low over woods would stutter
var waiting_ := [] ## layer, square, number of the job, room for the answer
func _ask(L: Dictionary, k: Vector2i) -> void:
	var o := [L, k, 0, []]; var n: int = L.m.size(); var size_: float = L.size; var sp: float = L.sp; var hedge: bool = L.has("hedge"); var sim = w.sim; var box: Array = o[3]
	o[2] = WorkerThreadPool.add_task(func() -> void: box.append(_places(sim, k, n, size_, sp, hedge))); waiting_.append(o)
func _collect(most: int) -> void: ## most: microseconds for this picture
	var i := 0; var t0 := Time.get_ticks_usec()
	while i < waiting_.size() and Time.get_ticks_usec() - t0 < most:
		var o: Array = waiting_[i]; if not WorkerThreadPool.is_task_completed(o[2]): i += 1; continue
		WorkerThreadPool.wait_for_task_completion(o[2]); waiting_.remove_at(i); if o[0].c.has(o[1]): for q in o[0].c[o[1]]: q.queue_free()
		if o[0].c.has(o[1]): o[0].c[o[1]] = _plant(o[0], o[1], o[3][0])
func _exit_tree() -> void:
	for o in waiting_: WorkerThreadPool.wait_for_task_completion(o[2])
	waiting_.clear()

func follow(cx: float, cy: float, cz: float, moved: bool, budget: int) -> void:
	_collect(1200 if budget < 1000 else 0)
	for k in mats: var m: ShaderMaterial = mats[k]; m.set_shader_parameter("world_origin", w.origin); m.set_shader_parameter("cloud_drift", w.land.get_shader_parameter("cloud_drift")); m.set_shader_parameter("t_sea", w.time); m.set_shader_parameter("cloud_cover", w.cloud_cover)
	for L in layers:
		if moved: for k in L.c: for n in L.c[k]: n.position = w.local(k.x * L.size, 0, k.y * L.size)
		if L.r <= 0.0 and L.c.is_empty(): continue
		var early := clampf(L.size * 0.8, 110.0, 400.0) if L.size < 600 else 250.0; var quick_ := budget if budget > 1000 else 24 if L.size < 200 else 5 # land is asked for well before it can be seen
		turn_ += 1; if budget < 1000 and not moved and turn_ % 5 != 0: continue # each layer once in five pictures is often enough: at 200 m/s that is 17 m
		if L.r <= 0.0:
			for k in L.c:
				for q in L.c[k]: q.queue_free()
			L.c.clear(); continue
		var ci := floori(cx / L.size); var cj := floori(cz / L.size); var n := ceili((L.r + early) / L.size) + 1; var made := 0
		for k in L.c.keys():
			var d := _dist(k, L.size, cx, cz)
			if d > L.r + early + L.size * 0.5:
				for q in L.c[k]: q.queue_free()
				L.c.erase(k) # on a line of its own: behind the loop it only ran for squares with trees, and empty ones piled up for the whole session (0.24 to 0.26)
		for k in L.c: # a square shows when its nearest and furthest corner say that the band can lie in it
			for q in L.c[k]: var y0: float = q.get_meta("y0"); var y1: float = q.get_meta("y1"); var up := maxf(0.0, maxf(cy - y1, y0 - cy)); var fu := maxf(absf(cy - y0), absf(cy - y1)); var d := _dist(k, L.size, cx, cz); var e := Vector2(absf(cx - (k.x + 0.5) * L.size) + L.size / 2, absf(cz - (k.y + 0.5) * L.size) + L.size / 2).length(); q.visible = Vector2(d, up).length() < L.r + 30.0 and Vector2(e, fu).length() >= L.lo - 30.0
		for rr in n + 1:
			for j in range(cj - rr, cj + rr + 1):
				for i in (range(ci - rr, ci + rr + 1) if absi(j - cj) == rr else [ci - rr, ci + rr]):
					var k := Vector2i(i, j); if L.c.has(k) or _dist(k, L.size, cx, cz) > L.r + early: continue
					if budget > 1000: L.c[k] = _chunk(L, k) # everything at once: for pictures
					elif waiting_.size() < 120: L.c[k] = []; _ask(L, k)
					else: made = quick_
					made += 1; if made >= quick_: break
				if made >= quick_: break
			if made >= quick_: break

func _tree(kind: String, lod: String) -> Mesh:
	var m: Mesh = load("res://models/trees_%s_%s.res" % [kind, lod]).duplicate(); for i in m.get_surface_count(): m.surface_set_material(i, mats[m.surface_get_name(i) + "_" + lod])
	return m

## for the middle distance: half of the twigs, each larger, on a plain stem of three sides. 46 triangles where the mid form has 248
func _lite(kind: String) -> Mesh:
	var src: Mesh = load("res://models/trees_%s_mid.res" % kind); var m := ArrayMesh.new()
	for i in src.get_surface_count():
		var a := src.surface_get_arrays(i); var o := []; o.resize(Mesh.ARRAY_MAX); var v := PackedVector3Array(); var nn := PackedVector3Array(); var uv := PackedVector2Array(); var c := PackedColorArray(); var ix := PackedInt32Array(); var leaf: bool = src.surface_get_name(i) == "leaf"
		if leaf:
			for q in range(0, a[0].size() / 4, 2):
				var mid := Vector3.ZERO; for k in 4: mid += a[0][q * 4 + k] * 0.25
				for k in 4: v.append(mid + (a[0][q * 4 + k] - mid) * 1.42); nn.append(a[Mesh.ARRAY_NORMAL][q * 4 + k]); uv.append(a[Mesh.ARRAY_TEX_UV][q * 4 + k]); c.append(a[Mesh.ARRAY_COLOR][q * 4 + k])
				var s := v.size() - 4; ix.append_array([s + 2, s + 1, s, s + 3, s + 2, s])
		else:
			for k in 6: var t := TAU * (k % 3) / 3.0; var up := k > 2; v.append(Vector3(cos(t), 0, sin(t)) * (0.010 if up else 0.026) + Vector3(0, 0.62 if up else 0.0, 0)); nn.append(Vector3(cos(t), 0, sin(t))); uv.append(Vector2(k % 3, int(up))); c.append(Color(0.8, 0.8, 0.8))
			for k in 3: var l := (k + 1) % 3; ix.append_array([k, l, k + 3, l, l + 3, k + 3])
		o[Mesh.ARRAY_VERTEX] = v; o[Mesh.ARRAY_NORMAL] = nn; o[Mesh.ARRAY_TEX_UV] = uv; o[Mesh.ARRAY_COLOR] = c; o[Mesh.ARRAY_INDEX] = ix; m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, o); m.surface_set_material(m.get_surface_count() - 1, mats["leaf_lite" if leaf else "bark_lite"])
	return m

## far away a tree is a few dots high: a crown of 15 triangles
func _dome(kind: String) -> Mesh:
	var src: Mesh = load("res://models/trees_%s_far.res" % kind); var a := src.surface_get_arrays(0); var box := src.get_aabb(); var mid := box.get_center(); var o := []; o.resize(Mesh.ARRAY_MAX); var v := PackedVector3Array(); var nn := PackedVector3Array(); var uv := PackedVector2Array(); var c := PackedColorArray(); var ix := PackedInt32Array()
	for k in 11:
		var t := TAU * (k % 5 + 0.5 * int(k > 4)) / 5.0; var d := Vector3(cos(t) * 0.80, -0.75, sin(t) * 0.80) if k < 5 else Vector3(cos(t), 0.25, sin(t)) if k < 10 else Vector3(0, 1, 0); v.append(mid + d * box.size * 0.5); nn.append(d.normalized()); uv.append(Vector2.ZERO)
		var best := 0; for q in a[0].size(): if a[0][q].distance_to(v[k]) < a[0][best].distance_to(v[k]): best = q
		c.append(a[Mesh.ARRAY_COLOR][best])
	for k in 5: var l := (k + 1) % 5; ix.append_array([k, l, k + 5, l, l + 5, k + 5, k + 5, l + 5, 10])
	o[Mesh.ARRAY_VERTEX] = v; o[Mesh.ARRAY_NORMAL] = nn; o[Mesh.ARRAY_TEX_UV] = uv; o[Mesh.ARRAY_COLOR] = c; o[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, o); m.surface_set_material(0, mats["crown_dome"]); return m

## a bush is the leafy part of a tree without its trunk, squashed by the hedge transform
func _bush() -> Mesh:
	var src: Mesh = load("res://models/trees_ash_mid.res"); var m := ArrayMesh.new()
	for i in src.get_surface_count():
		if src.surface_get_name(i) != "leaf": continue
		var a := src.surface_get_arrays(i); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var lo := 1e9; var hi := -1e9; var rad := 0.0
		for p in v: lo = minf(lo, p.y); hi = maxf(hi, p.y); rad = maxf(rad, absf(p.x))
		for q in v.size(): v[q] = Vector3(v[q].x * 0.5 / rad, (v[q].y - lo) / (hi - lo), v[q].z * 0.5 / rad)
		a[Mesh.ARRAY_VERTEX] = v; m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); m.surface_set_material(0, mats["bush"])
	return m

func _dist(k: Vector2i, s: float, x: float, z: float) -> float: return Vector2(maxf(0, absf(x - (k.x + 0.5) * s) - s / 2), maxf(0, absf(z - (k.y + 0.5) * s) - s / 2)).length()

func _chunk(L: Dictionary, k: Vector2i) -> Array: return _plant(L, k, _places(w.sim, k, L.m.size(), L.size, L.sp, L.has("hedge")))
## for each kind of tree: the list for the graphics card, and the lowest and highest foot
static func _places(sim: Object, k: Vector2i, kinds: int, size_: float, sp: float, hedge: bool) -> Array:
	var out := []
	for kind in kinds:
		var b: PackedFloat32Array = sim.hedges(k.x * size_, k.y * size_, size_) if hedge else sim.scatter(k.x * size_, k.y * size_, size_, sp, kind); var y0 := 1e9; var y1 := -1e9; for i in range(7, b.size(), 16): y0 = minf(y0, b[i]); y1 = maxf(y1, b[i])
		out.append([b, y0 - 1.0, y1 + 24.0])
	return out
func _plant(L: Dictionary, k: Vector2i, found: Array) -> Array:
	var out := []
	for kind in found.size():
		var b: PackedFloat32Array = found[kind][0]; if b.is_empty(): continue
		var y0: float = found[kind][1]; var y1: float = found[kind][2]; var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = L.m[kind]; mm.instance_count = b.size() / 16; mm.buffer = b
		var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.position = w.local(k.x * L.size, 0, k.y * L.size); n.custom_aabb = AABB(Vector3(-12, y0, -12), Vector3(L.size + 24, y1 - y0, L.size + 24)); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if L.has("only") else GeometryInstance3D.SHADOW_CASTING_SETTING_ON if L.shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.layers = L.get("see", 1); n.set_meta("y0", y0); n.set_meta("y1", y1); n.visible = false; add_child(n); out.append(n)
	return out

func build_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_texture = load("res://textures/buildings.png"); m.normal_enabled = true; m.normal_texture = load("res://textures/buildings_n.png"); m.roughness = 0.88; m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC; m.vertex_color_use_as_albedo = true; return m

func _put(mesh: Mesh, xf: Array, far: float) -> void: ## one MultiMesh per 4 km square so distant ones are skipped
	var by := {}; for t: Transform3D in xf: by.get_or_add(Vector2i(floori(t.origin.x / 4000), floori(t.origin.z / 4000)), []).append(t)
	for k in by:
		var o := Vector3(k.x * 4000.0 + 2000.0, 0, k.y * 4000.0 + 2000.0); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = mesh; mm.instance_count = by[k].size()
		for i in mm.instance_count: var t: Transform3D = by[k][i]; var v := 0.82 + 0.30 * fposmod(sin(t.origin.x * 12.9) * 4375.5, 1.0); t.origin -= o; mm.set_instance_transform(i, t); mm.set_instance_color(i, Color(v, v * 0.99, v * 0.96))
		var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.position = o; n.visibility_range_end = far + 2900; w.statics.add_child(n)

func _mesh(p: String, m: Material) -> Mesh:
	var q: Mesh = load("res://models/buildings_%s.res" % p).duplicate(); var wh := StandardMaterial3D.new(); wh.albedo_color = Color(0.6, 0.6, 0.56); wh.roughness = 0.8
	for i in q.get_surface_count(): q.surface_set_material(i, m if q.surface_get_name(i) == "build" else wh)
	return q

func _villages() -> void:
	var m := build_mat(); var by := [[], [], [], [], []]
	for h in w.places.houses: var y := w.sim.ground(h[0], h[1]); by[int(h[3])].append(Transform3D(Basis(Vector3.UP, h[2]).scaled_local(Vector3.ONE * (0.92 + 0.2 * h[4])), Vector3(h[0], y - 0.25, h[1])))
	for t in 5: _put(_mesh("h%d" % t, m), by[t], 11000.0)

func _airfield() -> void:
	var m := build_mat(); var g: float = w.places.field_h; var f := func(x: float, z: float, a: float) -> Transform3D: return Transform3D(Basis(Vector3.UP, a), Vector3(x, g - 0.05, z))
	_put(_mesh("hangar", m), [f.call(962, -120, PI / 2 * -1), f.call(962, 130, -PI / 2)], 14000.0); _put(_mesh("tower", m), [f.call(742, 240, 0.0)], 9000.0)
	var h := []; for i in 14: h.append(f.call(1010.0 + (i % 2) * 28.0, 215.0 + (i / 2) * 17.0, PI / 2)); _put(_mesh("hut", m), h, 9000.0)
	# aircraft parked on the dispersals, one light mesh for all of them
	var pm: Mesh = load("res://models/static_p51.res").duplicate(); var M := AircraftModel.mats()
	for i in pm.get_surface_count(): var nm: String = pm.surface_get_name(i); pm.surface_set_material(i, M.get(nm, M["dialglass"]))
	var px := []; var idx := 0
	for d in w.airfield_info.dispersals: idx += 1; var a: float = -d[2] + PI / 2 * (1 if idx % 2 else -1); px.append(Transform3D(Basis(Vector3.UP, a), Vector3(d[0], w.sim.ground(d[0], d[1]), d[1])) * parked_pose())
	_put(pm, px, 1500.0)

## tail-down attitude of a P-51D standing on its wheels
static func parked_pose() -> Transform3D: return Transform3D(Basis(Vector3.RIGHT, 0.237), Vector3(0, 1.38, 0))
