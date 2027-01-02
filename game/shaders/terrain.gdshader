shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "fields.gdshaderinc"
uniform sampler2D height_tex : filter_linear, repeat_disable; uniform sampler2D normal_tex : filter_linear_mipmap_anisotropic, repeat_disable; uniform sampler2D cover_tex : filter_linear_mipmap_anisotropic, repeat_disable; uniform sampler2D line_tex : filter_linear_mipmap_anisotropic, repeat_disable; uniform sampler2D airfield : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D grass_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable; uniform sampler2D grass_nrm : filter_linear_mipmap_anisotropic, repeat_enable; uniform sampler2D rock_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable; uniform sampler2D cloudmap : filter_linear_mipmap, repeat_enable;
uniform float half_size; uniform float map_size; uniform float grid_n = 128.0; uniform vec2 world_origin; uniform vec3 sun_dir; uniform vec2 cloud_drift; uniform float cloud_cover = 0.5; uniform float cloud_base = 1300.0; uniform float t_sea; uniform vec3 cam_pos;
instance uniform vec2 org; instance uniform float cell = 8.0; instance uniform vec4 hole = vec4(1.0, 1.0, 0.0, 0.0);
varying highp vec2 wp; varying float wh;
// Map samples lie at texel centres: 20 m apart for height and cover, 10 m for roads and rivers. Leaving out this half step puts the drawn land beside the physical land.
float ht(vec2 w) { return textureLod(height_tex, (w + half_size + 10.0) / map_size, 0.0).r; }
void vertex() {
	vec2 g = VERTEX.xz; float e = max(abs(g.x - grid_n * 0.5), abs(g.y - grid_n * 0.5)) / (grid_n * 0.5), m = clamp((e - 0.80) / 0.15, 0.0, 1.0); g -= fract(g * 0.5) * 2.0 * m;
	wp = org + g * cell; wh = ht(wp); VERTEX = vec3(wp.x - world_origin.x, max(wh, 0.0), wp.y - world_origin.y);
}
const float GM = 0.2600;
uniform sampler2D noise_tex : filter_linear, repeat_enable; // 256 x 256 random numbers: one look-up in place of four sums, the same smooth noise
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); return textureLod(noise_tex, (i + f * f * (3.0 - 2.0 * f) + 0.5) / 256.0, 0.0).r; }
float edge(float d, float w, float px) { return 1.0 - smoothstep(w - px * 0.5, w + px * 0.5, d); }
float cloud_shadow(vec2 w, float h) { vec2 s = w + sun_dir.xz / max(sun_dir.y, 0.1) * (cloud_base + 250.0 - h); vec4 c = textureLod(cloudmap, (s + cloud_drift) / 26000.0, 1.0); return smoothstep(1.0 - cloud_cover + 0.02, 1.0 - cloud_cover + 0.13, c.r); }
void fragment() {
	vec2 lap = min(fwidth(wp) * 1.5, vec2(cell)); if (wp.x > hole.x + lap.x && wp.x < hole.z - lap.x && wp.y > hole.y + lap.y && wp.y < hole.w - lap.y) discard; // the rings of land overlap by a dot, so that no light shows between them
	vec2 uv = (wp + half_size + 10.0) / map_size; float dist = length(VERTEX); vec2 dx = dFdx(wp), dy = dFdy(wp); float px = clamp(sqrt(abs(dx.x * dy.y - dx.y * dy.x)) + 0.02, 0.02, 400.0), pm = max(length(dx), length(dy));
	float sh = cloud_shadow(wp, max(wh, 0.0)), light = mix(1.0, 0.34, sh); vec3 n; vec3 col; float rough = 0.93, spec = 0.25, ao = 1.0;
	if (wh <= 0.02) { // sea: small waves near, a rougher average far away
		float r = clamp(1.0 - pm / 30.0, 0.0, 1.0); vec2 a = vec2(0.0); float s = 1.0, w = 0.055;
		for (int i = 0; i < 5; i++) { vec2 q = wp / (46.0 * s) + vec2(t_sea * 0.07, t_sea * 0.05) / sqrt(s) * (i % 2 == 0 ? 1.0 : -0.8) + float(i) * 7.3; float k = clamp(1.3 - pm / (10.0 * s), 0.0, 1.0); a += (vec2(vn(q + vec2(0.25, 0.0)) - vn(q - vec2(0.25, 0.0)), vn(q + vec2(0.0, 0.25)) - vn(q - vec2(0.0, 0.25)))) * 2.0 * w * k; s *= 0.47; w *= 1.18; float cs = 0.8, sn = 0.6; }
		n = normalize(vec3(-a.x, 1.0, -a.y)); float depth = smoothstep(0.0, -17.0, wh); col = mix(vec3(0.060, 0.135, 0.115), vec3(0.008, 0.030, 0.045), depth); float foam = edge(abs(wh + 0.7 + 0.6 * sin(t_sea * 0.45 + vn(wp / 45.0) * 9.0)), 0.30, 0.3) * step(-3.5, wh) * (0.5 + 0.5 * vn(wp / 3.0)); float caps = smoothstep(0.84, 0.95, vn(wp / vec2(3.2, 5.5) + t_sea * 0.25) * 0.55 + vn(wp / 71.0) * 0.45) * r * 0.5; col = mix(col, vec3(0.62), max(foam, caps)); rough = mix(mix(0.24, 0.10, r), 0.8, max(foam, caps)); spec = 0.5; light = mix(1.0, 0.6, sh); ALBEDO = col * light; ROUGHNESS = rough; SPECULAR = spec * mix(1.0, 0.45, sh);
	} else {
		vec2 nt = texture(normal_tex, uv).rg * 2.0 - 1.0; n = normalize(vec3(nt.x, sqrt(max(0.05, 1.0 - dot(nt, nt))), nt.y)); vec4 cv = texture(cover_tex, uv); vec2 ln = texture(line_tex, uv - 5.0 / map_size).rg; float road = ln.r * 80.0, slope = 1.0 - n.y;
		float near = clamp(1.0 - pm / 3.0, 0.0, 1.0), mid = clamp(1.0 - pm / 22.0, 0.0, 1.0); vec3 g1 = texture(grass_tex, wp / 3.1).rgb, g2 = texture(grass_tex, wp.yx / 17.0 + 0.37).rgb; float blades = clamp(1.15 - pm / 0.22, 0.0, 1.0); /* single tufts show from a few metres; from the air only soft patches are left, as the eye sees grass */ float lum = mix(1.0, dot(g1, vec3(0.33)) / GM, 0.22 * near + 0.50 * blades) * mix(1.0, dot(g2, vec3(0.33)) / GM, mid * 0.22); float mott = 0.80 + 0.42 * cv.a, patchy = vn(wp / 61.0) * 0.6 + vn(wp / 19.0) * 0.4;
		uint id; vec2 row; float hd = field_at(wp, id, row); float k = f01(id), k2 = f01(fhash(int(id & 0xffffu), 3, 1u)); float across = dot(wp, vec2(-row.y, row.x)), along = dot(wp, row); float rows = 0.0; vec3 bump = vec3(0.0); float cut = 0.0;
		vec3 past = mix(vec3(0.070, 0.118, 0.026), vec3(0.108, 0.135, 0.038), k2);
		if (k < 0.40) { col = past * (0.82 + 0.34 * patchy); col = mix(col, vec3(0.13, 0.13, 0.055), smoothstep(0.62, 0.86, patchy) * 0.45); } // pasture
		else if (k < 0.52) { cut = step(0.5, fract(across / 9.0)) * 0.10; col = mix(vec3(0.155, 0.155, 0.055), vec3(0.23, 0.21, 0.095), k2) * (0.93 + cut); } // mown hay
		else if (k < 0.71) { rows = 1.7; col = mix(vec3(0.115, 0.150, 0.038), vec3(0.270, 0.225, 0.085), smoothstep(0.2, 1.0, k2)); } // wheat, green turning gold
		else if (k < 0.80) { rows = 1.7; col = mix(vec3(0.20, 0.19, 0.085), vec3(0.33, 0.28, 0.14), k2); } // barley
		else if (k < 0.89) { rows = 0.7; col = mix(vec3(0.100, 0.066, 0.040), vec3(0.155, 0.110, 0.072), k2) * (0.86 + 0.26 * patchy); } // bare soil
		else { rows = 0.75; col = mix(mix(vec3(0.11, 0.075, 0.045), vec3(0.05, 0.10, 0.022), 0.75), vec3(0.045, 0.105, 0.03), k2); } // roots, beans
		if (rows > 0.0) { float f = 6.2832 * across / rows, fade = clamp(1.0 - pm / rows * 0.9, 0.0, 1.0); col *= 1.0 + 0.16 * sin(f) * fade; float head = smoothstep(9.0, 11.0, hd); col *= mix(0.93, 1.0, head); bump.xz += vec2(-row.y, row.x) * cos(f) * 0.28 * fade * head; col *= 1.0 + 0.05 * sin(along / 38.0 + k * 40.0) * sin(across / 27.0); }
		col *= mott * lum; vec3 chalk = vec3(0.36, 0.34, 0.28); col = mix(col, col * 0.6 + chalk * 0.22, smoothstep(0.60, 0.78, cv.a) * smoothstep(0.02, 0.07, slope) * 0.6);
		float rough_g = smoothstep(150.0, 235.0, wh + 70.0 * (cv.a - 0.5)) + smoothstep(0.045, 0.085, slope); rough_g = clamp(rough_g, 0.0, 1.0); vec3 moor = mix(vec3(0.088, 0.105, 0.034), vec3(0.135, 0.115, 0.055), patchy) * mott * lum; col = mix(col, moor, rough_g); col = mix(col, vec3(0.055, 0.105, 0.026) * lum, cv.g * 0.40);
		// hedges, with the shade they throw
		float hw = 1.55 + 0.7 * vn(wp / 11.0), gap = smoothstep(0.16, 0.24, vn(wp / 26.0 + 5.0)), hk = (1.0 - rough_g) * gap; vec2 sd = -sun_dir.xz / max(sun_dir.y, 0.15);
		if (pm < 9.0) { uint i2; vec2 r2; float hs = field_at(wp - sd * 1.7, i2, r2); col *= 1.0 - 0.55 * edge(hs, hw + 0.3, pm * 1.2) * hk; }
		vec3 hc = vec3(0.026, 0.046, 0.013) * (0.65 + 0.9 * vn(wp / 1.7) * near + 0.35 * (1.0 - near)); col = mix(col, hc, edge(hd, hw, pm * 1.1) * hk * clamp(2.2 - pm / 9.0, 0.40, 1.0));
		// villages: gardens and yards
		float vb = cv.b * smoothstep(3.0, 6.0, road); float along_ = along + 6.0 * sin(across / 37.0) + 3.0 * vn(wp / 23.0), pw = 15.0 + 9.0 * f01(fhash(int(floor(across / 31.0)), 7, 11u)), pa = floor(along_ / pw), kind_ = step(0.70, f01(fhash(int(pa), int(floor(across / 31.0)), 4u))); vec3 gard = mix(vec3(0.078, 0.112, 0.034) * (0.88 + 0.24 * f01(fhash(int(pa), int(floor(across / 31.0)), 5u))), vec3(0.125, 0.100, 0.064), kind_) * lum; float ged = min(along_ - pa * pw, (pa + 1.0) * pw - along_); ged = min(ged, min(fract(across / 31.0), 1.0 - fract(across / 31.0)) * 31.0 + 0.25); gard = mix(gard, hc * 1.5, edge(ged, 0.45, pm) * 0.75 * step(0.3, f01(fhash(int(pa), int(floor(across / 31.0)), 12u)))); gard *= 1.0 + 0.10 * sin(across * 5.2) * kind_ * clamp(1.0 - pm / 0.5, 0.0, 1.0); col = mix(col, gard, smoothstep(0.25, 0.55, vb));
		// woods: canopy seen from above; nearby real trees stand on a dark floor
		float wn = (vn(wp / 23.0) - 0.5) * 0.35 + (vn(wp / 7.0) - 0.5) * 0.22 * near, wd = smoothstep(0.42, 0.58, cv.r + wn * (1.0 - abs(cv.r * 2.0 - 1.0))); float ws = smoothstep(0.42, 0.58, textureLod(cover_tex, (wp - sd * 9.0 + half_size + 10.0) / map_size, 0.0).r); col *= 1.0 - 0.55 * ws * (1.0 - wd);
		float crown = vn(wp / 8.5) * 0.6 + vn(wp / 4.1 + 9.0) * 0.4; vec3 can = mix(vec3(0.022, 0.044, 0.011), vec3(0.060, 0.092, 0.024), mix(0.5, crown, clamp(1.3 - pm / 10.0, 0.0, 1.0))) * (0.75 + 0.5 * vn(wp / 140.0)); float nearwood = 1.0 - smoothstep(900.0, 2600.0, dist); can = mix(can, vec3(0.020, 0.026, 0.010), nearwood * 0.75); col = mix(col, can, wd); if (wd > 0.1) { vec2 q = wp / 8.5; bump.xz += vec2(vn(q + vec2(0.3, 0.0)) - vn(q - vec2(0.3, 0.0)), vn(q + vec2(0.0, 0.3)) - vn(q - vec2(0.0, 0.3))) * -1.6 * wd * clamp(1.4 - pm / 9.0, 0.0, 1.0) * (1.0 - nearwood); }
		// roads, rivers, beaches, cliffs
		float verge = edge(road, 6.5, pm); col = mix(col, past * 1.15 * lum, verge * (1.0 - wd * 0.5)); float rk = edge(road, 2.9, pm) * clamp(2.4 - pm / 8.0, 0.45, 1.0); vec3 rc = mix(vec3(0.155, 0.150, 0.142), vec3(0.27, 0.235, 0.18), smoothstep(0.35, 0.65, vn(wp / 3300.0))) * (0.88 + 0.2 * vn(wp / 5.0)); col = mix(col, rc, rk); rough = mix(rough, 0.85, rk);
		float rv = smoothstep(0.34, 0.50, ln.g); float rock = smoothstep(0.14, 0.26, slope); vec3 rt = texture(rock_tex, (wp + wh * 0.7) / 9.0).rgb; float cliff = rock * (1.0 - smoothstep(35.0, 90.0, wh)); col = mix(col, mix(rt * 0.9, vec3(0.62, 0.60, 0.53) * (0.7 + dot(rt, vec3(0.5))), cliff), rock * 0.9);
		float sand = (1.0 - smoothstep(1.2, 4.2, wh + 1.6 * vn(wp / 35.0))) * (1.0 - rock); col = mix(col, vec3(0.42, 0.35, 0.235) * (0.86 + 0.2 * vn(wp / 6.0)), sand); col = mix(col, col * 0.45, (1.0 - smoothstep(0.1, 0.9, wh)) * 0.7);
		// airfield: mown grass, then paving
		vec2 au = wp / 2800.0 + 0.5; float in_f = 1.0 - smoothstep(1180.0, 1330.0, max(abs(wp.x), abs(wp.y) / 1.10));
		if (in_f > 0.0) { vec4 af = texture(airfield, au); vec3 mown = vec3(0.066, 0.088, 0.030) * lum * (0.86 + 0.26 * patchy); mown *= 1.0 + 0.045 * sign(sin(wp.x * 0.26 + wp.y * 0.05)) * mid; col = mix(col, mown, in_f); float worn = smoothstep(0.02, 0.5, texture(airfield, au, 3.5).a); col = mix(col, vec3(0.15, 0.125, 0.075) * lum, worn * 0.35 * (1.0 - af.a) * in_f); if (af.a > 0.01) { // up close the paving gets its own slabs, joints, grit and crisp paint
			vec3 pc = af.rgb; float L = dot(pc, vec3(0.333)); float edge = clamp(fwidth(L) * 1.2, 0.04, 0.2); float paint = smoothstep(0.50 - edge, 0.50 + edge, L); vec3 bare = min(pc, vec3(0.40)); pc = mix(pc, mix(bare, vec3(0.66, 0.65, 0.61), paint), near); vec2 sl = wp / 6.1, sf = abs(fract(sl) - 0.5); vec2 si = floor(sl); float jw = max(0.004, pm / 6.1); float jt = smoothstep(0.5 - 0.006 - jw, 0.5 - 0.003, max(sf.x, sf.y)) * min(1.0, 0.008 / jw);
			float grit = dot(texture(rock_tex, wp / 1.7).rgb, vec3(0.333)); float grit2 = dot(texture(rock_tex, wp.yx / 7.3 + 0.2).rgb, vec3(0.333)); float tone = 0.93 + 0.13 * fract(sin(dot(si, vec2(12.9, 78.2))) * 4375.5); float hair = 1.0 - smoothstep(0.0, 0.012 + pm * 0.5, abs(vn(wp / 2.3) - 0.5)) * 1.0; hair = (1.0 - smoothstep(0.004, 0.012 + pm * 0.3, abs(vn(wp / 2.7 + 9.0) - 0.5))) * step(0.72, fract(sin(dot(si, vec2(3.1, 17.7))) * 917.3));
			pc *= mix(1.0, tone * (0.62 + 0.55 * grit / 0.30 * 0.36 + 0.55 * grit2 / 0.30 * 0.36), near); pc *= 1.0 - (0.55 * jt + 0.35 * hair * near) * clamp(1.0 - pm / 1.2, 0.0, 1.0); col = mix(col, pc, af.a); } rough = mix(rough, 0.80, af.a); bump *= 1.0 - in_f; spec = mix(spec, 0.35, af.a); }
		vec3 nd = texture(grass_nrm, wp / 3.1).rbg * 2.0 - 1.0; n = normalize(n + bump * 0.6 + vec3(nd.x, 0.0, nd.z) * (0.10 * near + 0.45 * blades) * (1.0 - rk));
		if (rv > 0.0) { vec2 a2 = vec2(0.0); float s2 = 6.0; for (int i = 0; i < 4; i++) { vec2 q = wp / s2 + vec2(t_sea * 0.22, -t_sea * 0.15) / sqrt(s2 * 0.3) * (i % 2 == 0 ? 1.0 : -0.7) + float(i) * 5.1; float k = clamp(1.2 - pm / (s2 * 0.4), 0.0, 1.0); a2 += vec2(vn(q + vec2(0.2, 0.0)) - vn(q - vec2(0.2, 0.0)), vn(q + vec2(0.0, 0.2)) - vn(q - vec2(0.0, 0.2))) * 0.16 * k; s2 *= 0.42; } vec3 wn3 = normalize(vec3(-a2.x, 1.0, -a2.y)); n = normalize(mix(n, wn3, rv)); col = mix(col, vec3(0.030, 0.042, 0.022), rv); rough = mix(rough, 0.13, rv); spec = mix(spec, 0.5, rv); }
		ALBEDO = col * light; ROUGHNESS = rough; SPECULAR = spec * light;
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
