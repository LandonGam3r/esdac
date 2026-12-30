shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
// Rubber. UV.x runs round the wheel (14 = once round), UV.y across the profile from one bead to the other. The part below the ground is pressed flat and bulges sideways.
instance uniform float ground = -1000000.0;
float h1(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f *= f * (3.0 - 2.0 * f); return mix(mix(h1(i), h1(i + vec2(1.0, 0.0)), f.x), mix(h1(i + vec2(0.0, 1.0)), h1(i + 1.0), f.x), f.y); }
void vertex() {
	vec4 w = MODEL_MATRIX * vec4(VERTEX, 1.0); float under = ground + 0.004 - w.y;
	if (under > -0.10 && ground > -9e5) { vec3 axle = normalize((MODEL_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz); float side = dot(normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz), axle); w.xyz += axle * side * 0.012 * smoothstep(-0.10, 0.0, under); w.y = max(w.y, ground + 0.004); VERTEX = (inverse(MODEL_MATRIX) * w).xyz; }
}
void fragment() {
	float s = abs(UV.y - 0.5) * 2.0, a = UV.x / 14.0; float side = smoothstep(0.42, 0.55, s); // 0 on the tread, 1 on the wall
	float grain = vn(vec2(a * 900.0, UV.y * 160.0)); float ribs = side * smoothstep(0.35, 0.5, abs(fract(s * 7.0) - 0.5)) * 0.35; float marks = side * step(0.62, s) * step(s, 0.80) * step(0.5, h1(vec2(floor(a * 90.0), 3.0))) * step(0.25, fract(a * 90.0)) * step(fract(a * 6.0), 0.35); // moulded lettering, too small to read
	float dust = smoothstep(0.35, 0.8, vn(vec2(a * 26.0, UV.y * 5.0))) * (0.35 + 0.65 * (1.0 - side)); vec3 c = mix(vec3(0.026, 0.026, 0.028), vec3(0.040, 0.039, 0.038), grain) + ribs * 0.012 + marks * 0.018; c = mix(c, vec3(0.115, 0.105, 0.088), dust * 0.42);
	ALBEDO = c; ROUGHNESS = mix(0.72, 0.92, dust); SPECULAR = 0.35; METALLIC = 0.0;
}
