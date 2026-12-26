shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
// Aircraft skin. `hurt` tears bullet holes into a part as the simulation reports damage.
uniform sampler2D alb : source_color, filter_linear_mipmap_anisotropic; uniform sampler2D nrm : hint_normal, filter_linear_mipmap_anisotropic; uniform sampler2D orm : filter_linear_mipmap_anisotropic; uniform float px_per_m = 356.0; uniform vec2 sheet = vec2(4096.0); uniform vec3 tail_tint : source_color = vec3(1.0);
instance uniform float hurt = 0.0; instance uniform float soot = 0.0; instance uniform vec3 nose : source_color = vec3(1.0);
float h1(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec3 a = texture(alb, UV).rgb, o = texture(orm, UV).rgb; vec3 n = texture(nrm, UV).rgb; float m = o.b, r = o.g;
	float yel = smoothstep(0.10, 0.30, a.r - a.b * 1.6 - 0.05) * (1.0 - m); a = mix(a, a.r * 1.5 * nose, yel * step(0.001, distance(nose, vec3(1.0))));
	if (hurt > 0.01) { vec2 p = UV * sheet / px_per_m / 0.085; vec2 c = floor(p); float d = 9.0; float hh = 0.0; for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) { vec2 q = c + vec2(float(i), float(j)); float h = h1(q); if (h < hurt * 0.62) { vec2 s = q + 0.2 + 0.6 * vec2(h1(q + 3.1), h1(q + 7.7)); vec2 e = p - s; float an = atan(e.y, e.x); float rr = (0.16 + 0.30 * h1(q + 1.7)) * (1.0 + 0.28 * sin(an * 3.0 + h * 40.0) + 0.18 * sin(an * 7.0 + h * 90.0)); float k = length(e) - rr; if (k < d) { d = k; hh = h; } } }
		if (d < -0.02) discard; float ring = 1.0 - smoothstep(0.0, 0.11, d); a = mix(a, vec3(0.55), ring * 0.8); m = mix(m, 1.0, ring); r = mix(r, 0.35, ring); float sm = (1.0 - smoothstep(0.0, 0.55, d)) * 0.45; a *= 1.0 - sm; r = mix(r, 0.8, sm); }
	a = mix(a, vec3(0.012), soot * 0.85); r = mix(r, 0.9, soot); m *= 1.0 - soot * 0.8;
	ALBEDO = a; METALLIC = m; ROUGHNESS = r; AO = o.r; NORMAL_MAP = n; NORMAL_MAP_DEPTH = 0.9; SPECULAR = 0.5;
}
