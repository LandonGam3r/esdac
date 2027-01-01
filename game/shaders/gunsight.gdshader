// The picture of the K-14: a cross (with the 70 mil ring when the sight is fixed), and the dot with six diamonds that the gyro moves
shader_type spatial; render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled; uniform vec2 lead = vec2(0.0); uniform float ring = 0.0308; uniform int mode = 1; uniform float fixed_ring = 0.035; varying mat3 b; void vertex(){ b = mat3(MODELVIEW_MATRIX); }
float line(float d, float w, float px) { return 1.0 - smoothstep(w, w + px, d); }
void fragment(){ vec3 d = normalize(-VIEW); vec3 f = normalize(mat3(VIEW_MATRIX) * (MODEL_MATRIX * vec4(0.0,-0.51503807,-0.85716730,0.0)).xyz); vec3 r = normalize(b[0]); vec3 u = cross(r, f); vec2 p = vec2(dot(d, r), dot(d, u)) / max(dot(d, f), 0.01); float px = fwidth(p.x) + 1e-5; float a = 0.0;
	if (mode < 2) { float l = length(p); if (mode == 0) a += line(abs(l - fixed_ring), 0.0005, px); vec2 c = abs(p); a += line(min(c.x, c.y), 0.0004, px) * line(max(c.x, c.y), 0.0055, px); }
	if (mode > 0) { vec2 q = p - lead; a += line(length(q), 0.001, px * 1.2); for (int i = 0; i < 6; i++) { float t = float(i) * 1.0471976 + 0.5235988; vec2 c = vec2(cos(t), sin(t)); vec2 e = q - c * (ring + 0.0022); a += line(abs(dot(e, c)) / 0.0022 + abs(e.x * -c.y + e.y * c.x) / 0.0013 - 1.0, 0.0, px / 0.0016); } }
	ALBEDO = vec3(1.0, 0.24, 0.015) * 1.6; ALPHA = clamp(a, 0.0, 1.0) * 0.93; }
