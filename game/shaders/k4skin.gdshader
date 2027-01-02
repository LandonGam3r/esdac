shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Paint of the Bf 109 K-4, worked out from the place on the aircraft: RLM 74 and 75 above, 76 below, mottles on the sides, crosses, panel lines, rivets, soot. Tones by eye (e).
// zone: 0 body, 1 wing, 2 tailplane, 3 fin, 4 fillet, 5 spinner, 6 hood frames, 7 blades
uniform int zone_of = -1; instance uniform int zone = 0; instance uniform float hurt = 0.0; instance uniform float soot = 0.0; instance uniform vec3 nose : source_color = vec3(1.0);
uniform bool peel = false; uniform int torn[12]; varying vec3 p; varying vec3 n;
const float RIB[19] = float[](0.0, 0.25, 0.50, 0.82, 1.14, 1.425, 1.675, 1.943, 2.248, 2.553, 2.918, 3.076, 3.264, 3.458, 3.641, 3.832, 4.035, 4.45, 4.962);
const vec3 G74 = vec3(0.060, 0.073, 0.068), G75 = vec3(0.125, 0.128, 0.136), G76 = vec3(0.335, 0.405, 0.425);
float h1(vec2 q) { return fract(sin(dot(q, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 q) { vec2 i = floor(q), f = fract(q); f *= f * (3.0 - 2.0 * f); return mix(mix(h1(i), h1(i + vec2(1.0, 0.0)), f.x), mix(h1(i + vec2(0.0, 1.0)), h1(i + 1.0), f.x), f.y); }
float fb(vec2 q) { return vn(q) * 0.55 + vn(q * 2.1 + 7.0) * 0.28 + vn(q * 4.3 + 3.0) * 0.17; }
float ln(float d, float w) { float f = fwidth(d) + 1e-6; return (1.0 - smoothstep(w, w + f, abs(d))) * clamp(w * 2.0 / f, 0.15, 1.0); }
// rivets in a row: u across the row, v along it, 28 mm apart; 1 in the middle of a head of 5 mm
float riv(float u, float v) { return 1.0 - smoothstep(0.0016, 0.0032, length(vec2(u, (fract(v / 0.028) - 0.5) * 0.028))); }
float share(vec3 q) { float y = abs(q.x); return (q.z - (-0.585 + 0.066 * y)) / (2.34 - 1.445 * y / 4.962); }
bool lost(vec3 q, bool low) { float c = share(q), y = abs(q.x); if (c > 0.74 || c < 0.0) return false; int k = (c < 0.45 ? 0 : c < 0.60 ? 1 : 2) + (low ? 3 : 0), b = 0; for (int i = 1; i < 18; i++) if (y >= RIB[i]) b = i; return (torn[k + (q.x > 0.0 ? 6 : 0)] >> b & 1) == 1; }
vec2 cross_(vec2 q, float s) { vec2 a = abs(q); float m = max(a.x, a.y), i = min(a.x, a.y), f = fwidth(m) + 1e-5; float in_ = 1.0 - smoothstep(s, s + f, m); return vec2(in_ * (1.0 - smoothstep(s * 0.36, s * 0.36 + f, i)), in_ * (1.0 - smoothstep(s * 0.22, s * 0.22 + f, i))); }
void vertex() { p = VERTEX; n = NORMAL; }
void fragment() {
	int Z = zone_of >= 0 ? zone_of : zone; float up = normalize(n).y, x = p.x, y = p.y, z = p.z, ax = abs(x); bool low = up < 0.0; float rim = 0.0; vec2 uv = Z == 1 || Z == 2 || abs(up) > 0.72 ? p.xz : p.zy;
	if (peel && Z == 1) { vec2 j = (vec2(vn(p.xz * 23.0), vn(p.xz * 23.0 + 9.0)) - 0.5) * 0.10 + (vec2(vn(p.xz * 70.0), vn(p.xz * 70.0 + 5.0)) - 0.5) * 0.03; vec3 q = p + vec3(j.x, 0.0, j.y); if (lost(q, low)) discard; for (int i = 0; i < 4; i++) { vec2 e = vec2(float(i % 2) * 2.0 - 1.0, float(i / 2) * 2.0 - 1.0) * 0.012; if (lost(q + vec3(e.x, 0.0, e.y), low)) rim = 1.0; } }
	if (Z == 1 && low && ax < 2.1) { if (length(vec2(ax - 1.66, z - 0.08)) < 0.345) discard; vec2 a0 = vec2(0.60, -0.40), ab = vec2(1.06, 0.48), ap = vec2(ax, z) - a0; float k_ = clamp(dot(ap, ab) / dot(ab, ab), 0.0, 1.0); if (length(ap - ab * k_) < 0.10) discard; } // wheel well and slot for the leg
	float sp = step(0.5, fract((floor((z * 0.9 + x * 0.55) / 1.05) + floor((x * 0.8 - z * 0.35 + 9.0) / 1.5)) * 0.5 + 0.25)); vec3 top = mix(G75, G74, sp), c = G76; float rough = 0.62, metal = 0.0, k;
	if (Z == 1 || Z == 2) { float wav = (fb(p.xz * 7.0) - 0.5) * 0.3; k = clamp((up + 0.05) * 30.0, 0.0, 1.0); if (share(p) < 0.03 && Z == 1) k = smoothstep(-0.25, 0.1, up); c = mix(c, top, k); }
	if (Z == 4) c = mix(c, top, clamp((up - 0.12) * 8.0, 0.0, 1.0) * clamp((0.02 - y) * 9.0, 0.0, 1.0));
	if (Z == 0 || Z == 4 || Z == 3) {
		float edge = mix(0.13, 0.10, clamp((z + 2.0) / 7.0, 0.0, 1.0)) + (fb(vec2(z * 2.4, x)) - 0.5) * 0.16; k = Z == 3 ? clamp((0.43 - y) * 14.0, 0.0, 1.0) * step(z, 5.77) : clamp((y - edge) * 14.0, 0.0, 1.0) * step(-0.3, up); c = mix(c, top, k);
		float mot = smoothstep(0.54, 0.68, fb(vec2(z, y) * 5.2 + 3.0)) * 0.72 * (Z == 3 ? 1.0 : (1.0 - k) * clamp((y + 0.42) * 7.0, 0.0, 1.0)); c = mix(c, mix(G75, G74, 0.25), mot); }
	if (Z == 0) { vec2 q = cross_(vec2(z - 2.95, y - 0.0), 0.29); float s = step(0.5, abs(normalize(n).x)); c = mix(c, vec3(0.62), q.x * s); c = mix(c, vec3(0.012), q.y * s);
		float band = smoothstep(3.545, 3.55, z) * (1.0 - smoothstep(3.95, 3.955, z)); c = mix(c, nose, band * step(0.01, distance(nose, vec3(1.0)))); }
	if (Z == 1) { vec2 q = cross_(vec2(ax - 3.35, z - 0.42), 0.40); c = mix(c, vec3(0.62), q.x); c = mix(c, low ? vec3(0.012) : top, q.y); }
	if (Z == 5) { vec2 r = vec2(x, y + 0.09); float t = atan(r.y, r.x) / 6.2831853, l = length(r), s = fract(t + (l - 0.1) * 1.9), f = 0.01; c = vec3(0.012); c = mix(c, distance(nose, vec3(1.0)) > 0.01 ? nose : vec3(0.60), smoothstep(0.0, f, s) * (1.0 - smoothstep(0.17, 0.17 + f, s))); rough = 0.45; }
	if (Z == 6) c = G74 * 0.9; if (Z == 7) { c = vec3(0.016, 0.022, 0.016); rough = 0.42; }
	float L = 0.0, R = 0.0; vec2 cell = vec2(0.0); // joints of the plates, rows of rivets
	if (Z == 1) { float s = share(p); L = max(L, ln((s - 0.45) * 2.0, 0.0014)); for (int i = 2; i < 18; i += 2) { L = max(L, ln(ax - RIB[i], 0.0012) * step(s, 0.745)); } float ch = 2.34 - 1.445 * ax / 4.962; for (int i = 1; i < 18; i++) R = max(R, riv(abs(ax - RIB[i]) - (i % 2 == 0 ? 0.011 : 0.0), z)); R = max(R, riv(abs(s - 0.45) * ch - 0.013, ax)); for (int i = 1; i < 6; i++) if (i != 3) R = max(R, riv((s - 0.15 * float(i)) * ch, ax)); R *= step(s, 0.745) * step(0.02, s); if (!low && ax > 2.553 && ax < 4.45) L = max(L, ln((s - 0.115) * 1.6, 0.004)); }
	if (Z == 0 || Z == 4) { const float F[9] = float[](1.865, 2.295, 2.73, 3.16, 3.59, 4.03, 4.46, 4.89, 5.25); for (int i = 0; i < 9; i++) { L = max(L, ln(z - F[i], 0.0014)); R = max(R, riv(abs(z - F[i]) - 0.014, atan(y, x) * 0.40)); } if (z > 1.9) { float a8 = atan(y, x) / 6.2831853 * 16.0, rr = length(p.xy); R = max(R, riv((fract(a8) - 0.5) * 6.2831853 / 16.0 * rr, z)); } else R *= step(1.8, z); L = max(L, ln(z + 0.083, 0.003)); if (z < -0.083) { L = max(L, ln(y - 0.12, 0.002)); L = max(L, ln(x, 0.002) * step(0.3, abs(up))); } if (z > 1.9) L = max(L, ln(x, 0.0013) * step(0.3, abs(up))); }
	if (Z == 2 || Z == 3) { float a = Z == 2 ? ax : y; R = riv((fract(a / 0.18) - 0.5) * 0.18, z); }
	c *= 1.0 - 0.62 * L; c *= 1.0 - 0.35 * R * clamp(0.02 / (length(fwidth(p)) + 1e-5), 0.0, 1.0);
	float ex = exp(-pow((y + 0.165 - 0.02 * (z + 1.0)) / 0.12, 2.0)) * clamp((z + 1.45) * 1.6, 0.0, 1.0) * clamp(1.0 - (z + 0.4) / 2.6, 0.0, 1.0) * step(ax, 0.66) * (Z == 0 || Z == 4 || Z == 1 ? 1.0 : 0.0); c = mix(c, vec3(0.018), ex * 0.72 * (0.7 + 0.3 * vn(vec2(z * 3.0, y * 40.0)))); // what the exhausts leave behind
	float tread = Z == 1 && !low ? smoothstep(1.15, 0.75, ax) * smoothstep(0.15, 0.3, share(p)) * smoothstep(0.85, 0.7, share(p)) : 0.0; tread = max(tread, Z == 0 || Z == 1 ? L * 0.55 : 0.0); float chip = smoothstep(0.80, 0.84, vn(uv * 42.0) * 0.5 + vn(uv * 13.0) * 0.32 + tread * 0.17); if (Z < 5) { c = mix(c, vec3(0.50), chip * 0.8); metal = chip * 0.8; rough = mix(rough, 0.42, chip); }
	float worn = fb(uv * vec2(3.0, 9.0)); c *= 0.90 + 0.18 * worn; rough += (worn - 0.5) * 0.14;
	if (hurt > 0.01) { vec2 q = uv / 0.085, cc = floor(q); float d = 9.0; for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) { vec2 w = cc + vec2(float(i), float(j)); float h = h1(w); if (h < hurt * 0.62) { vec2 s = w + 0.2 + 0.6 * vec2(h1(w + 3.1), h1(w + 7.7)), e = q - s; float an = atan(e.y, e.x), rr = (0.16 + 0.30 * h1(w + 1.7)) * (1.0 + 0.28 * sin(an * 3.0 + h * 40.0) + 0.18 * sin(an * 7.0 + h * 90.0)); d = min(d, length(e) - rr); } }
		if (d < -0.02) discard; float ring = 1.0 - smoothstep(0.0, 0.11, d); c = mix(c, vec3(0.55), ring * 0.8); metal = max(metal, ring); rough = mix(rough, 0.35, ring); }
	c = mix(c, vec3(0.012), soot * 0.85); c = mix(c, vec3(0.62), rim); metal = max(metal, rim); if (!FRONT_FACING) { c = vec3(0.10, 0.115, 0.085); metal = 0.0; rough = 0.7; }
	// relief: joints are grooves, rivet heads sit a hair below the skin, and thin plate is never quite flat between its frames
	float pxl = length(fwidth(p)) + 1e-5, H = -0.0009 * L * clamp(0.012 / pxl, 0.0, 1.0) - 0.0005 * R * clamp(0.004 / pxl, 0.0, 1.0) + (Z < 5 ? 0.0011 * (vn(uv * 5.5) + 0.4 * vn(uv * 13.0)) : 0.0);
	vec3 px_ = dFdx(VERTEX), py_ = dFdy(VERTEX), r1 = cross(py_, NORMAL), r2 = cross(NORMAL, px_); float det = dot(px_, r1); NORMAL = normalize(abs(det) * NORMAL - sign(det) * (dFdx(H) * r1 + dFdy(H) * r2) * clamp(0.06 / pxl, 0.0, 1.0));
	ALBEDO = c; ROUGHNESS = clamp(rough, 0.05, 1.0); METALLIC = metal; SPECULAR = 0.4;
}
