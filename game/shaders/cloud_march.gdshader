shader_type canvas_item;
render_mode blend_disabled, unshaded;
// Marches rays through the cloud layer at low resolution. Writes sunlight, sky light, see-through and distance.
uniform sampler3D shape : filter_linear, repeat_enable; uniform sampler2D cloudmap : filter_linear_mipmap, repeat_enable;
uniform vec3 cam; uniform mat3 view; uniform vec2 tan_fov; uniform vec3 sun_dir; uniform float cover = 0.5; uniform float base_h = 1300.0; uniform float top_h = 2900.0; uniform vec2 drift; uniform int frame; uniform int steps = 72;
const float THR = 0.40;
float dens(vec3 p, bool fine) {
	float h = (p.y - base_h) / (top_h - base_h); if (h < 0.0 || h > 1.0) return 0.0;
	vec4 m = textureLod(cloudmap, (p.xz + drift) / 26000.0, 0.0); float c = smoothstep(1.0 - cover, 1.0 - cover + 0.20, m.r); if (c <= 0.0) return 0.0;
	float top = clamp(0.13 + 0.78 * c * (0.25 + m.g), 0.0, 1.0), prof = smoothstep(0.0, 0.035, h) * (1.0 - smoothstep(top * 0.35, top, h)); if (prof <= 0.0) return 0.0;
	float s = textureLod(shape, vec3(p.x, p.y * 1.1, p.z) / 2300.0, 0.0).r; float th = mix(0.98, THR, sqrt(c) * prof), d = (s - th) / (1.0 - THR) * 1.35; if (d <= 0.0) return 0.0;
	if (fine) { float e = textureLod(shape, p / 610.0 + 0.3, 0.0).g * 0.62 + textureLod(shape, p / 187.0, 0.0).g * 0.38; d -= (h < 0.25 ? e : 1.0 - e) * 0.40 * (1.0 - smoothstep(0.05, 0.75, d)); }
	return min(max(d, 0.0), 1.0) * (0.6 + 1.3 * h);
}
float hg(float m, float g) { return 0.0795775 * (1.0 - g * g) / pow(1.0 + g * g - 2.0 * g * m, 1.5); }
void fragment() {
	vec2 n = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0); vec3 d = normalize(view * vec3(n * tan_fov, -1.0)); vec4 o = vec4(0.0, 0.0, 1.0, 0.0);
	float a = (base_h - cam.y) / d.y, b = (top_h - cam.y) / d.y; if (abs(d.y) < 1e-4) { a = cam.y > base_h && cam.y < top_h ? 0.0 : -1.0; b = 30000.0; } float t0 = max(0.0, min(a, b)), t1 = max(a, b); if (cam.y > base_h && cam.y < top_h) { t0 = 0.0; } t1 = min(t1, 46000.0);
	if (t1 > t0 && t0 < 46000.0) {
		ivec2 g4 = ivec2(FRAGCOORD.xy) % 4; int bx = g4.x ^ g4.y; float j = (float(((bx & 1) << 3) | ((g4.y & 1) << 2) | (bx & 2) | (g4.y >> 1)) + 0.5) / 16.0; // sixteen starting points in squares of 4 x 4, which air.gdshader averages away exactly
		float st = 72.0 / float(steps), t = t0 + st * (22.0 + t0 * 0.016) * j, T = 1.0, sl = 0.0, am = 0.0, wd = 0.0, ww = 0.0; float m = dot(d, sun_dir), ph = mix(hg(m, 0.80), hg(m, -0.18), 0.42) + 0.035 , ph2 = hg(m, 0.35);
		for (int i = 0; i < steps * 2 && t < t1 && T > 0.012; i++) {
			vec3 p = cam + d * t; float q = dens(p, t < 14000.0), sz = st * (22.0 + t * 0.016);
			if (q > 0.0) { float sg = q * 0.060, tau = 0.0, ls = 34.0; vec3 lp = p; for (int k = 0; k < 5; k++) { lp += sun_dir * ls; tau += dens(lp, false) * ls; ls *= 1.75; } tau *= 0.075; float h = clamp((p.y - base_h) / (top_h - base_h), 0.0, 1.0);
				float en = exp(-tau) * ph + exp(-tau * 0.28) * ph2 * 0.52 + exp(-tau * 0.09) * 0.030; float dT = exp(-sg * sz * 0.62), w = T * (1.0 - dT); sl += w * en * 12.566 * (1.0 - 0.55 * exp(-q * 9.0)); am += w * mix(0.42, 1.0, sqrt(h)) * (0.55 + 0.45 * exp(-tau * 0.25)); wd += w * t; ww += w; T *= dT; t += sz * 0.62; }
			else t += sz * 1.3;
		}
		if (T < 0.02) T = 0.0; o = vec4(sl, am, T, ww > 0.0 ? wd / ww : 0.0);
	}
	COLOR = o;
}
