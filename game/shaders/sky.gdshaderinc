// Single-scattering atmosphere: air molecules (blue) and haze (white glow round the sun).
const vec3 BR = vec3(5.8e-6, 13.5e-6, 33.1e-6);
const float BM = 5.5e-6;
const vec3 BO = vec3(0.65e-6, 1.88e-6, 0.085e-6); // ozone
float phase_r(float m) { return 0.0596831 * (1.0 + m * m); }
float phase_m(float m, float g) { float g2 = g * g; return 0.0795775 * (1.0 - g2) / pow(max(1e-4, 1.0 + g2 - 2.0 * g * m), 1.5); }
// optical depth from height h (m) along a direction with vertical part y, flat-earth with horizon softening
vec2 depth_to_space(float h, float y) { float m = 1.0 / (max(y, 0.0) + 0.15 * pow(93.885 - degrees(acos(clamp(y, 0.0, 1.0))), -1.253)); return vec2(8000.0 * exp(-h / 8000.0), 1300.0 * exp(-h / 1300.0)) * min(m, 38.0); }
vec3 extinct(vec2 d) { return exp(-(BR * d.x + BO * d.x * 0.6 + BM * 1.11 * d.y)); }
vec3 sky_light(vec3 dir, vec3 sun, float h, float dist, out vec3 trans) {
	float y = dir.y, far = y > 0.0 ? min(dist, 60000.0 / max(y, 0.09)) : min(dist, h / max(-y, 1e-4)); far = min(far, 240000.0);
	float m = dot(dir, sun), pr = phase_r(m), pm = phase_m(m, 0.76); vec3 sum = vec3(0.0); vec2 od = vec2(0.0); float prev = 0.0;
	for (int i = 0; i < 12; i++) { float t = far * pow((float(i) + 0.5) / 12.0, 2.0), e = far * pow((float(i) + 1.0) / 12.0, 2.0), ds = e - prev; prev = e;
		float z = max(0.0, h + y * t + t * t / 12742000.0); vec2 rho = vec2(exp(-z / 8000.0), exp(-z / 1300.0)); od += rho * ds * 0.5; vec3 T = extinct(od + depth_to_space(z, sun.y)); od += rho * ds * 0.5;
		vec3 multi = (BR * rho.x + BM * rho.y) * 0.055 * extinct(depth_to_space(z, 0.6)) * extinct(od); // light that bounced more than once
		sum += (T * (BR * rho.x * pr + BM * rho.y * pm) + multi) * ds; }
	trans = extinct(od); return sum * 22.0;
}
