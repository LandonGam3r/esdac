shader_type spatial;
render_mode unshaded, skip_vertex_transform, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Smoke, fire, dust and flashes. Each puff is written once and then moves on the graphics card.
// Matrix columns: velocity | start size, end size, rise | birth, life, glow | world position
uniform vec2 world_origin; uniform float now; uniform vec3 sun_dir; uniform float drag = 1.6;
varying float age; varying vec4 tint; varying float glow; varying float seed; varying vec3 sv; varying float soft;
void vertex() {
	float life = MODEL_MATRIX[2].y; float t = now - MODEL_MATRIX[2].x; age = t / max(life, 0.001); tint = COLOR; glow = MODEL_MATRIX[2].z; seed = fract(float(INSTANCE_ID) * 0.61803);
	vec3 p = MODEL_MATRIX[3].xyz + MODEL_MATRIX[0].xyz * (1.0 - exp(-drag * t)) / drag; p.y += MODEL_MATRIX[1].z * t; p.xz -= world_origin; float s = mix(MODEL_MATRIX[1].x, MODEL_MATRIX[1].y, 1.0 - pow(1.0 - clamp(age, 0.0, 1.0), 1.8)); if (age < 0.0 || age >= 1.0) s = 0.0;
	float a = seed * 6.28 + t * (seed - 0.5) * 0.8; vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy; vec3 c = (VIEW_MATRIX * vec4(p, 1.0)).xyz; soft = smoothstep(s * 0.2, s * 1.4 + 0.3, -c.z); VERTEX = c + vec3(q * s * 2.0, 0.0); UV = VERTEX_ID == -1 ? UV : UV; sv = (VIEW_MATRIX * vec4(sun_dir, 0.0)).xyz; sv.xy = vec2(dot(sv.xy, vec2(cos(a), sin(a))), dot(sv.xy, vec2(-sin(a), cos(a))));
}
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	vec2 p = UV * 2.0 - 1.0; p.y = -p.y; float r = length(p); if (r > 1.0) discard; float n = n2(p * 2.6 + seed * 90.0) * 0.6 + n2(p * 6.0 + seed * 40.0) * 0.4;
	float d = smoothstep(1.0, 0.15, r + (n - 0.5) * 0.9); float fade = smoothstep(0.0, 0.06, age) * pow(1.0 - age, 1.5); vec3 nn = vec3(p + (n - 0.5) * 0.6, sqrt(max(0.05, 1.0 - r * r))); float l = 0.5 + 0.5 * dot(normalize(nn), sv);
	float a = d * fade * tint.a * soft; vec3 c = tint.rgb * (vec3(2.4, 2.2, 1.9) * l * l + vec3(0.45, 0.58, 0.75)) * a;
	float hot = glow * pow(1.0 - age, 2.2) * d * d * soft * (0.4 + 1.2 * n); ALBEDO = c * (glow > 1.0 ? 0.35 : 1.0) + vec3(1.0, 0.27, 0.035) * hot * tint.a * 0.55 + vec3(1.0, 0.62, 0.25) * hot * hot * 0.05 * tint.a; ALPHA = a * (glow > 8.0 && tint.r > 0.9 ? 0.0 : 1.0);
}
