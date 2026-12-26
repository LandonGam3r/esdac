// Same rules as native/core/fields.hpp. Change both together (tests/fields check them).
uint fhash(int x, int y, uint s) { uint h = uint(x) * 374761393u + uint(y) * 668265263u + s * 1274126177u; h = (h ^ (h >> 13u)) * 1103515245u; h = (h ^ (h >> 15u)) * 2246822519u; return h ^ (h >> 16u); }
float f01(uint h) { return float(h >> 8u) / 16777216.0; }
// returns distance to the nearest hedge; id is a random number per field; row is the direction crops are sown in
float field_at(vec2 p, out uint id, out vec2 row) {
	const float RS = 1150.0;
	vec2 w = p + vec2(34.0 * sin(p.y / 173.0) + 21.0 * sin(p.x / 97.0 + 1.7), 31.0 * sin(p.x / 151.0 + 0.6) + 18.0 * sin(p.y / 83.0));
	ivec2 c = ivec2(floor(w / RS)); float d1 = 1e18, d2 = 1e18; vec2 a = vec2(0.0), b = vec2(0.0); ivec2 r = c;
	for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
		ivec2 q = c + ivec2(i, j); vec2 s = (vec2(q) + 0.15 + 0.7 * vec2(f01(fhash(q.x, q.y, 1u)), f01(fhash(q.x, q.y, 2u)))) * RS; vec2 e = s - w; float d = dot(e, e);
		if (d < d1) { d2 = d1; b = a; d1 = d; a = s; r = q; } else if (d < d2) { d2 = d; b = s; }
	}
	float redge = (d2 - d1) / (2.0 * max(1.0, distance(a, b))), an = f01(fhash(r.x, r.y, 3u)) * 1.5708, cs = cos(an), sn = sin(an);
	vec2 l = w - a, q = vec2(cs * l.x + sn * l.y, -sn * l.x + cs * l.y), s = vec2(250.0 + 170.0 * f01(fhash(r.x, r.y, 4u)), 170.0 + 120.0 * f01(fhash(r.x, r.y, 5u)));
	ivec2 f = ivec2(floor(q / s)); vec2 u = q - vec2(f) * s; float e = min(min(u.x, s.x - u.x), min(u.y, s.y - u.y));
	uint h = fhash(f.x + r.x * 37, f.y + r.y * 53, 6u); float k = f01(h), t = 0.36 + 0.28 * f01(fhash(f.x + r.x * 37, f.y + r.y * 53, 7u)); uint hf = 0u;
	if (k < 0.40) { float m = u.x - t * s.x; e = min(e, abs(m)); hf = uint(m > 0.0); } else if (k < 0.72) { float m = u.y - t * s.y; e = min(e, abs(m)); hf = uint(m > 0.0); }
	id = fhash(int(h & 0xffffffu), int(hf), 8u); row = (id & 1u) == 0u ? vec2(cs, sn) : vec2(-sn, cs);
	return min(e, redge);
}
