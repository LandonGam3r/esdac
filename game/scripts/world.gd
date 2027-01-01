class_name GameWorld extends Node3D
## Land, sea, sky, sun, clouds and trees. Everything is placed relative to `origin`, which
## follows the camera, so positions stay exact far from the airfield.
const N := 2048
const CELL := 20.0
const HALF := (N - 1) * CELL / 2.0
const GRID := 128
const LEVELS := 9
var sim: FlightSim
var origin := Vector2.ZERO
var places: Dictionary
var airfield_info: Dictionary
var sun_dir := Vector3(-0.52, 0.56, 0.58).normalized()
var land: ShaderMaterial
var sky_mat: ShaderMaterial
var march: ShaderMaterial
var air: ShaderMaterial
var env: Environment
var sun: DirectionalLight3D
var cloud_vp: SubViewport
var air_quad: MeshInstance3D
var rings: Array[MeshInstance3D] = []
var cloud_cover := 0.47
var cloud_scale := 0.5
var ease := 1.0 ## less than 1 while the graphics card cannot keep up
var time := 0.0
var drift := Vector2.ZERO ## how far the clouds have moved
var sky := {} ## the weather, see FlightSim.sky()
var _frame := 0
var _sky_h := -1e9
var statics := Node3D.new() ## houses and other things fixed to the land; shifted with origin

static func bytes(p: String) -> PackedByteArray: return FileAccess.get_file_as_bytes("res://world/" + p)

func setup(s: FlightSim) -> void:
	sim = s
	var raw := bytes("height.bin"); var hs := PackedFloat32Array(); hs.resize(N * N)
	for i in N * N: hs[i] = raw.decode_u16(i * 2) / 64.0 - 100.0
	sim.set_heightmap(hs, N, CELL)
	var cover := bytes("cover.bin"); var lines := bytes("lines.bin"); sim.set_cover(cover, lines, N, 4096)
	places = JSON.parse_string(FileAccess.get_file_as_string("res://world/places.json")); airfield_info = JSON.parse_string(FileAccess.get_file_as_string("res://world/airfield.json"))
	var cm := _tex(Image.create_from_data(1024, 1024, false, Image.FORMAT_RGB8, bytes("cloudmap.bin")), true)
	var slices: Array[Image] = []; var c3 := bytes("cloud3d.bin")
	for k in 128: slices.append(Image.create_from_data(128, 128, false, Image.FORMAT_RG8, c3.slice(k * 32768, (k + 1) * 32768)))
	var shape := ImageTexture3D.new(); shape.create(Image.FORMAT_RG8, 128, 128, 128, false, slices)
	# sun and sky
	sun = DirectionalLight3D.new(); sun.basis = Basis.looking_at(-sun_dir, Vector3.UP); sun.light_color = Color(1.0, 0.925, 0.82); sun.light_energy = 3.3; sun.light_angular_distance = 0.53; sun.shadow_enabled = true; sun.directional_shadow_max_distance = 420.0; sun.directional_shadow_split_1 = 0.035; sun.directional_shadow_split_2 = 0.12; sun.directional_shadow_split_3 = 0.36; sun.directional_shadow_blend_splits = true; sun.shadow_bias = 0.03; sun.shadow_normal_bias = 1.2; add_child(sun)
	sky_mat = ShaderMaterial.new(); sky_mat.shader = load("res://shaders/sky.gdshader"); sky_mat.set_shader_parameter("sun_dir", sun_dir); sky_mat.set_shader_parameter("cloudmap", cm)
	var sky := Sky.new(); sky.sky_material = sky_mat; sky.radiance_size = Sky.RADIANCE_SIZE_256; sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env = Environment.new(); env.background_mode = Environment.BG_SKY; env.sky = sky; env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.ambient_light_energy = 1.0; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY; env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.tonemap_exposure = 0.86; env.glow_enabled = true; env.glow_intensity = 0.35; env.glow_bloom = 0.0; env.glow_hdr_threshold = 3.0; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE; env.adjustment_enabled = true; env.adjustment_contrast = 1.16; env.adjustment_saturation = 1.16; env.ssao_enabled = false; env.ssao_radius = 0.7; env.ssao_intensity = 1.6
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	# land
	land = ShaderMaterial.new(); land.shader = load("res://shaders/terrain.gdshader")
	var par := {"region_tex": _regions(), "noise_tex": _noise(), "height_tex": _tex(Image.create_from_data(N, N, false, Image.FORMAT_RF, hs.to_byte_array()), false), "normal_tex": _tex(Image.create_from_data(N, N, false, Image.FORMAT_RG8, bytes("normal.bin")), true), "cover_tex": _tex(Image.create_from_data(N, N, false, Image.FORMAT_RGBA8, cover), true), "line_tex": _tex(Image.create_from_data(4096, 4096, false, Image.FORMAT_RG8, lines), true), "airfield": load("res://world/airfield.png"), "grass_tex": load("res://textures/ground037_alb_ht.png"), "grass_nrm": load("res://textures/ground037_nrm_rgh.png"), "rock_tex": load("res://textures/rock023_alb_ht.png"), "cloudmap": cm, "half_size": HALF, "map_size": N * CELL, "grid_n": float(GRID), "sun_dir": sun_dir}
	for k in par: land.set_shader_parameter(k, par[k])
	var gm := _grid()
	for l in LEVELS + 1:
		var m := MeshInstance3D.new(); m.mesh = gm; m.material_override = land; m.custom_aabb = AABB(Vector3(-2e5, -200, -2e5), Vector3(4e5, 1200, 4e5)); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.extra_cull_margin = 16384; add_child(m); rings.append(m)
	# clouds: marched small in their own view, then laid over the picture together with the haze
	cloud_vp = SubViewport.new(); cloud_vp.use_hdr_2d = true; cloud_vp.transparent_bg = true; cloud_vp.disable_3d = true; cloud_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; cloud_vp.size = Vector2i(800, 450); add_child(cloud_vp); RenderingServer.viewport_set_measure_render_time(cloud_vp.get_viewport_rid(), true)
	march = ShaderMaterial.new(); march.shader = load("res://shaders/cloud_march.gdshader"); march.set_shader_parameter("shape", shape); march.set_shader_parameter("cloudmap", cm); march.set_shader_parameter("sun_dir", sun_dir)
	var cr := ColorRect.new(); cr.set_anchors_preset(Control.PRESET_FULL_RECT); cr.material = march; cloud_vp.add_child(cr)
	air = ShaderMaterial.new(); air.shader = load("res://shaders/air.gdshader"); air.set_shader_parameter("sun_dir", sun_dir); air.set_shader_parameter("cloud_tex", cloud_vp.get_texture()); air.render_priority = -100
	var q := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(2, 2); q.mesh = qm; q.material_override = air; q.custom_aabb = AABB(Vector3.ONE * -1e6, Vector3.ONE * 2e6); q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; q.extra_cull_margin = 16384; add_child(q); air_quad = q
	add_child(statics); set_weather(cloud_cover)

## clouds, their height and their movement follow the weather, so that everybody sees the same sky
func show_sky(s: Dictionary) -> void:
	sky = s if s.get("on", false) else {}; var b: float = sky.get("base", 1300.0); march.set_shader_parameter("base_h", b); march.set_shader_parameter("top_h", sky.get("top", 2900.0)); land.set_shader_parameter("cloud_base", b); if sky: set_weather(sky.cover)
func cloud_ms() -> float: return RenderingServer.viewport_get_measured_render_time_gpu(cloud_vp.get_viewport_rid())

func set_weather(c: float) -> void:
	cloud_cover = c
	for m in [march, land]: m.set_shader_parameter("cover" if m == march else "cloud_cover", c)
	air.set_shader_parameter("clouds", c > 0.02); cloud_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if c > 0.02 else SubViewport.UPDATE_DISABLED

func _tex(im: Image, mips: bool) -> ImageTexture:
	if mips: im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

func _grid() -> ArrayMesh:
	var v := PackedVector3Array(); var ix := PackedInt32Array(); var w := GRID + 1
	for j in w: for i in w: v.append(Vector3(i, 0, j))
	for j in GRID: for i in GRID: var a := j * w + i; ix.append_array([a, a + 1, a + w, a + 1, a + w + 1, a + w])
	var ar := []; ar.resize(Mesh.ARRAY_MAX); ar[Mesh.ARRAY_VERTEX] = v; ar[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar); return m

## world position (64-bit east, up, south) to a position near the camera
func local(x: float, y: float, z: float) -> Vector3: return Vector3(x - origin.x, y, z - origin.y)

## cam: the camera; cx, cz: its true position east and south
func follow(cam: Camera3D, cx: float, cy: float, cz: float, dt: float) -> bool:
	time += dt; _frame += 1; var moved := false
	if absf(cx - origin.x) > 1500 or absf(cz - origin.y) > 1500: origin = Vector2(snappedf(cx, 100), snappedf(cz, 100)); moved = true; statics.position = Vector3(-origin.x, 0, -origin.y)
	var agl := maxf(1.0, cy - sim.ground(cx, cz)); var l0 := clampi(int(log(maxf(1.0, agl / 170.0)) / log(2.0)), 0, 5); var hole := Vector4(1, 1, 0, 0)
	for l in rings.size():
		var m := rings[l]; m.visible = l >= l0 and l < LEVELS + 1; if not m.visible: continue
		var s := 5.0 * pow(2.0, l); var sn := s * 2.0; var ox := roundf(cx / sn) * sn - GRID / 2.0 * s; var oz := roundf(cz / sn) * sn - GRID / 2.0 * s
		m.set_instance_shader_parameter("org", Vector2(ox, oz)); m.set_instance_shader_parameter("cell", s); m.set_instance_shader_parameter("hole", hole); hole = Vector4(ox + s, oz + s, ox + (GRID - 1) * s, oz + (GRID - 1) * s)
	drift = Vector2(time * 4.0, time * 2.2)
	if sky: var c: Vector2 = sky.cloud; drift = Vector2(fmod(sky.seed * 137.0, 26000.0), fmod(sky.seed * 71.0, 26000.0)) - c * fmod(sim.sky_time(), 40000.0) # the pattern comes back after a long day
	land.set_shader_parameter("world_origin", origin); land.set_shader_parameter("t_sea", time); land.set_shader_parameter("cloud_drift", drift)
	if absf(cy - _sky_h) > maxf(40.0, _sky_h * 0.05): _sky_h = cy; sky_mat.set_shader_parameter("cam_h", maxf(2.0, cy))
	air.set_shader_parameter("cam_h", maxf(2.0, cy)); var vs := cam.get_viewport().get_visible_rect().size; var px := Vector2(cam.get_viewport().size) if cam.get_viewport() is SubViewport else Vector2(DisplayServer.window_get_size()); var cs := Vector2i((px * cloud_scale * ease * minf(1.0, cam.get_viewport().scaling_3d_scale * 1.15)).max(Vector2(64, 36))) # no finer than the picture they are laid over; if cloud_vp.size != cs: cloud_vp.size = cs
	air.set_shader_parameter("cloud_px", Vector2(1.0 / cs.x, 1.0 / cs.y)); var th := tan(deg_to_rad(cam.fov) / 2.0); march.set_shader_parameter("tan_fov", Vector2(th * vs.x / vs.y, th)); march.set_shader_parameter("cam", Vector3(cx, cy, cz)); march.set_shader_parameter("view", cam.global_basis.orthonormalized()); march.set_shader_parameter("drift", drift); march.set_shader_parameter("frame", _frame)
	return moved

## the same whole-number sums as fhash in native/core/fields.hpp
static func _fhash(x: int, y: int, k: int) -> int: var h := ((x & 0xffffffff) * 374761393 + (y & 0xffffffff) * 668265263 + k * 1274126177) & 0xffffffff; h = ((h ^ (h >> 13)) * 1103515245) & 0xffffffff; h = ((h ^ (h >> 15)) * 2246822519) & 0xffffffff; return h ^ (h >> 16)
static func _f01(x: int, y: int, k: int) -> float: return float(_fhash(x, y, k) >> 8) / 16777216.0
static func _regions() -> ImageTexture:
	var d := PackedFloat32Array(); d.resize(64 * 128 * 4)
	for j in 64:
		for i in 64: var x := i - 32; var y := j - 32; var o := (j * 64 + i) * 4; var u := ((j + 64) * 64 + i) * 4; var a := _f01(x, y, 3) * 1.5708; d[o] = (x + 0.15 + 0.7 * _f01(x, y, 1)) * 1150.0; d[o + 1] = (y + 0.15 + 0.7 * _f01(x, y, 2)) * 1150.0; d[o + 2] = cos(a); d[o + 3] = sin(a); d[u] = 250.0 + 170.0 * _f01(x, y, 4); d[u + 1] = 170.0 + 120.0 * _f01(x, y, 5)
	return ImageTexture.create_from_image(Image.create_from_data(64, 128, false, Image.FORMAT_RGBAF, d.to_byte_array()))
static func _noise() -> ImageTexture:
	var d := PackedFloat32Array(); d.resize(65536); for i in 65536: d[i] = _f01(i & 255, i >> 8, 9)
	return ImageTexture.create_from_image(Image.create_from_data(256, 256, false, Image.FORMAT_RF, d.to_byte_array()))
