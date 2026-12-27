class_name Round50 extends Node3D
## The projectile of the .50 calibre M2 armour-piercing round at true size: gilding metal jacket with rifling marks and crimp groove,
## black tip, lead point and steel core. 0.511 in across, 0.498 in over the lands; 8 grooves, one turn in 15 in. Length 2.31 in, core 0.427 in and jacket
## thickness are from memory of the data sheets (estimate). Inches here, metres outside. It points along -Z; the origin is its middle.
const IN := 0.0254
const LEN := 2.31
const OGIVE := 1.24 ## length of the curved nose
const TAIL := 0.30 ## boat tail
const CODE := "shader_type spatial; render_mode cull_disabled; uniform vec4 col : source_color; uniform float metal = 1.0; uniform float rough = 0.25; uniform float open = -1.0; uniform bool jacket = false; varying vec3 p;
float h(vec2 q) { return fract(sin(dot(q, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 q) { vec2 i = floor(q), f = fract(q); f *= f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + 1.0), f.x), f.y); }
void vertex() { p = VERTEX / 0.0254; }
void fragment() { float z = p.z + 1.155, a = atan(p.y, p.x); if (jacket && z < open && a > -0.35 && a < 1.25) discard; vec3 c = col.rgb; float r = rough, m = metal;
 if (jacket) { float lines = n(vec2(a * 3.0, z * 160.0)); r += 0.16 * lines; c *= 0.86 + 0.22 * n(vec2(a * 5.0, z * 7.0)); float drag = n(vec2((a + z * 0.419) * 60.0, z * 5.0)); float body = smoothstep(1.16, 1.26, z); float s = fract((a + z * 0.41888) / 6.28318 * 8.0), cut = body * (1.0 - smoothstep(2.01, 2.06, z)) * smoothstep(0.30, 0.34, s) * (1.0 - smoothstep(0.66, 0.70, s)); c = mix(c, c * (0.55 + 0.6 * drag), cut); r += 0.22 * cut; c = mix(c, vec3(0.09, 0.05, 0.035), smoothstep(2.0, 2.31, z) * 0.75);
 float tip = 1.0 - smoothstep(0.44, 0.47, z + 0.008 * n(vec2(a * 9.0, 3.0))); c = mix(c, vec3(0.012), tip); m = mix(m, 0.0, tip); r = mix(r, 0.42, tip); if (!FRONT_FACING) { c = vec3(0.50, 0.25, 0.12); m = 0.7; r = 0.5; } float e = open - z; if (e > 0.0) { float w = min(abs(a + 0.35), abs(a - 1.25)); if (w < 0.05 || e < 0.05) { c = vec3(1.0, 0.62, 0.30); r = 0.3; } } }
 ALBEDO = c; METALLIC = m; ROUGHNESS = r; }"
var jacket: ShaderMaterial
## radius of the outside at a distance from the point, before the rifling
static func outside(z: float) -> float:
	if z < OGIVE: var rho := (OGIVE * OGIVE + 0.2555 * 0.2555) / (2 * 0.2555); return maxf(0.028 * sqrt(clampf(z / 0.03, 0, 1)), sqrt(rho * rho - pow(OGIVE - z, 2)) - (rho - 0.2555))
	if z > LEN - TAIL: return 0.2555 - (z - LEN + TAIL) * tan(deg_to_rad(9.0)) - 0.02 * pow(clampf((z - LEN + 0.05) / 0.05, 0, 1), 2)
	return 0.2555
static func jacketed(z: float, a: float) -> float:
	var r := outside(z); var body := smoothstep(OGIVE - 0.06, OGIVE + 0.06, z) * (1.0 - smoothstep(LEN - TAIL - 0.01, LEN - TAIL + 0.05, z))
	var s := fposmod((a + z * TAU / 15.0) / TAU * 8.0, 1.0); r -= 0.0075 * body * smoothstep(0.30, 0.34, s) * (1.0 - smoothstep(0.66, 0.70, s)) # lands press eight grooves into it
	var g := smoothstep(1.52, 1.53, z) * (1.0 - smoothstep(1.60, 1.61, z)); return r - g * (0.010 + 0.006 * (0.5 + 0.5 * signf(sin(a * 60.0)))) # knurled groove for the crimp
func _lathe(f: Callable, z0: float, z1: float, nz: int, na: int, col: Color, metal: float, rough: float, closed := true) -> ShaderMaterial:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pt := func(i: int, j: int) -> Vector3: var z := lerpf(z0, z1, float(i) / nz); var a := TAU * j / na; var r: float = f.call(z, a); return Vector3(cos(a) * r, sin(a) * r, z - LEN / 2) * IN
	for i in nz + 1: for j in na + 1: st.add_vertex(pt.call(i, j))
	for i in nz: for j in na: var k := i * (na + 1) + j; for q in [k, k + na + 1, k + 1, k + 1, k + na + 1, k + na + 2]: st.add_index(q)
	if closed: st.add_vertex(Vector3(0, 0, z1 - 0.02 - LEN / 2) * IN); var c := (nz + 1) * (na + 1); for j in na: var k := nz * (na + 1) + j; for q in [k, c, k + 1]: st.add_index(q)
	st.generate_normals(); var mi := MeshInstance3D.new(); mi.mesh = st.commit(); var m := ShaderMaterial.new(); m.shader = Shader.new(); m.shader.code = CODE; m.set_shader_parameter("col", col); m.set_shader_parameter("metal", metal); m.set_shader_parameter("rough", rough); mi.material_override = m; add_child(mi); return m
func _init() -> void:
	jacket = _lathe(jacketed, 0.0, LEN, 420, 384, Color(0.78, 0.40, 0.20), 1.0, 0.20); jacket.set_shader_parameter("jacket", true)
	_lathe(func(z: float, _a: float) -> float: return maxf(0.004, outside(z) - 0.036), 0.10, 0.62, 40, 64, Color(0.30, 0.31, 0.34), 0.6, 0.6)
	_lathe(func(z: float, _a: float) -> float: var t := clampf((z - 0.42) / 0.80, 0, 1); return minf(0.2135 * sqrt(1.0 - pow(1.0 - t, 2.0)) + 0.012, outside(z) - 0.038), 0.42, LEN - 0.06, 120, 96, Color(0.62, 0.65, 0.70), 1.0, 0.16)
## 0 closed, 1 opened to the base
func cut(t: float) -> void: jacket.set_shader_parameter("open", -1.0 if t <= 0 else t * (LEN + 0.1))
