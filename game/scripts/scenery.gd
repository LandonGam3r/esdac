class_name Scenery extends Node3D
## Trees, villages and airfield buildings around the camera.
var w: GameWorld
var layers := [] ## each: size, spacing, radius, meshes, chunks
var mats := {}
var tree_range := 5200.0
var _q := []
const NEAR := 330.0
const MID := 1250.0

func setup(world: GameWorld) -> void:
	w = world; var sh: Shader = load("res://shaders/tree.gdshader"); var tx := load("res://textures/leaves.png"); var cm = w.land.get_shader_parameter("cloudmap")
	for k in [["leaf_near", 0, 0.0, NEAR], ["bark_near", 1, 0.0, NEAR], ["leaf_mid", 0, NEAR, MID], ["bark_mid", 1, NEAR, MID], ["crown", 2, MID, 1e6], ["bush", 0, 0.0, 420.0]]:
		var m := ShaderMaterial.new(); m.shader = sh; for p in {"leaves": tx, "cloudmap": cm, "kind": k[1], "lo": k[2], "hi": k[3], "sun_dir": w.sun_dir}.keys(): m.set_shader_parameter(p, {"leaves": tx, "cloudmap": cm, "kind": k[1], "lo": k[2], "hi": k[3], "sun_dir": w.sun_dir}[p])
		mats[k[0]] = m
	layers = [ {"size": 256.0, "sp": 8.5, "r": MID + 120.0, "m": [[_tree("oak", "near"), _tree("oak", "mid")], [_tree("ash", "near"), _tree("ash", "mid")]], "c": {}, "shadow": true}, {"size": 1024.0, "sp": 11.5, "r": tree_range, "m": [[_tree("oak", "far")], [_tree("ash", "far")]], "c": {}, "shadow": false}, {"size": 128.0, "sp": 0.0, "r": 460.0, "m": [[_bush()]], "c": {}, "shadow": true, "hedge": true} ]
	_villages(); _airfield()

func follow(cx: float, cz: float, moved: bool, budget: int) -> void:
	for k in mats: var m: ShaderMaterial = mats[k]; m.set_shader_parameter("world_origin", w.origin); m.set_shader_parameter("cloud_drift", w.land.get_shader_parameter("cloud_drift")); m.set_shader_parameter("t_sea", w.time); m.set_shader_parameter("cloud_cover", w.cloud_cover)
	for L in layers:
		if moved: for k in L.c: for n in L.c[k]: n.position = w.local(k.x * L.size, 0, k.y * L.size)
		var ci := floori(cx / L.size); var cj := floori(cz / L.size); var n := ceili(L.r / L.size) + 1; var made := 0
		for k in L.c.keys():
			var d := _dist(k, L.size, cx, cz)
			if d > L.r + L.size: for q in L.c[k]: q.queue_free(); L.c.erase(k)
		for rr in n + 1:
			for j in range(cj - rr, cj + rr + 1):
				for i in (range(ci - rr, ci + rr + 1) if absi(j - cj) == rr else [ci - rr, ci + rr]):
					var k := Vector2i(i, j); if L.c.has(k) or _dist(k, L.size, cx, cz) > L.r: continue
					L.c[k] = _chunk(L, k); made += 1; if made >= budget: break
				if made >= budget: break
			if made >= budget: break

func _tree(kind: String, lod: String) -> Mesh:
	var m: Mesh = load("res://models/trees_%s_%s.res" % [kind, lod]).duplicate()
	for i in m.get_surface_count():
		var n: String = m.surface_get_name(i); m.surface_set_material(i, mats["crown"] if n == "crown" else mats[n + "_" + lod])
	return m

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

func _chunk(L: Dictionary, k: Vector2i) -> Array:
	var out := []
	for kind in L.m.size():
		var b := w.sim.hedges(k.x * L.size, k.y * L.size, L.size) if L.has("hedge") else w.sim.scatter(k.x * L.size, k.y * L.size, L.size, L.sp, kind)
		if b.is_empty(): continue
		for mi in L.m[kind].size():
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = L.m[kind][mi]; mm.instance_count = b.size() / 16; mm.buffer = b
			var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.position = w.local(k.x * L.size, 0, k.y * L.size); n.custom_aabb = AABB(Vector3(-20, -10, -20), Vector3(L.size + 40, 420, L.size + 40)); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if L.shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if L.shadow and not L.has("hedge"): n.visibility_range_begin = 0.0 if mi == 0 else maxf(0.0, NEAR - L.size); n.visibility_range_end = (NEAR + L.size) if mi == 0 else (MID + L.size)
			add_child(n); out.append(n)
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
static func parked_pose() -> Transform3D: return Transform3D(Basis(Vector3.RIGHT, 0.207), Vector3(0, 1.98, 0))
