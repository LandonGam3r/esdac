class_name Cutter
## For pictures: the same material, but gone behind a plane, with a glowing edge. `where` is a line of shader code that gives `wz` from the place `wp`.
static func of(m: Material, where: String, glow := 2.2) -> ShaderMaterial:
	var o := ShaderMaterial.new(); o.shader = Shader.new(); var code := ""
	if m is ShaderMaterial and "void fragment() {" in m.shader.code: code = m.shader.code; for u in m.shader.get_shader_uniform_list(): o.set_meta(u.name, m.get_shader_parameter(u.name))
	elif m is StandardMaterial3D: code = "shader_type spatial; render_mode %s; uniform vec4 c : source_color; uniform float r; uniform float me; void fragment() { ALBEDO = c.rgb; ROUGHNESS = r; METALLIC = me; }" % ("cull_disabled" if m.cull_mode == BaseMaterial3D.CULL_DISABLED else "cull_back"); o.set_meta("c", m.albedo_color); o.set_meta("r", m.roughness); o.set_meta("me", m.metallic)
	else: return null
	var at := code.rfind("}"); code = code.substr(0, at) + " EMISSION += vec3(0.25, 0.75, 1.0) * %f * smoothstep(cutz - 0.16, cutz, wz); }" % glow
	o.shader.code = code.replace("void fragment() {", "uniform float cutz = 100.0; void fragment() { vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz; float wz = %s; if (wz > cutz) discard;" % where); for k in o.get_meta_list(): o.set_shader_parameter(k, o.get_meta(k))
	return o
static func meshes(p: Node) -> Array: return [p] if p is MeshInstance3D else p.find_children("*", "MeshInstance3D", true, false)
## moves a camera until everything in `nodes` fills this part of the picture, in the middle of it. Pictures of any version and angle come out centred
## `part` is given in shares of the picture, 0 to 1
static func fit(cam: Camera3D, nodes: Array, part: Rect2) -> void:
	var all := cam.get_viewport().get_visible_rect().size; var into := Rect2(part.position * all, part.size * all)
	var pts := PackedVector3Array(); for n in nodes: for m in meshes(n): var f: PackedVector3Array = m.mesh.get_faces(); for i in range(0, f.size(), 11): pts.append(m.global_transform * f[i])
	var middle := Vector3.ZERO; for p in pts: middle += p / pts.size()
	for k in 12:
		var a := Vector2.INF; var b := -Vector2.INF; for p in pts: var q := cam.unproject_position(p); a = a.min(q); b = b.max(q)
		var far := absf((cam.global_transform.affine_inverse() * middle).z); var h := cam.get_viewport().get_visible_rect().size.y; var per := 2.0 * far * tan(deg_to_rad(cam.fov / 2)) / h; var off := (a + b) / 2 - into.get_center(); var big := maxf((b.x - a.x) / into.size.x, (b.y - a.y) / into.size.y)
		cam.global_position += cam.global_basis * Vector3(off.x * per, -off.y * per, far * (big - 1.0) * 0.9)
