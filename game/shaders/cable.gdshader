shader_type spatial;
render_mode cull_disabled;
// Control cables: they run along their own path with the stick, pedals and trim wheels. UV.x cable, UV.y metres along it; COLOR.r place of the turnbuckle / 12 m, COLOR.g length / 12 m, COLOR.b direction.
uniform float go[11]; uniform float cut[11];
varying flat int k; varying float at; varying float tb; varying float len; varying float way;
const float RUN[11] = float[](0.045, 0.045, 0.045, 0.045, 0.040, 0.040, 0.038, 0.038, 0.16, 0.12, 0.12); // metres of travel for full control (crank radius times angle, read by eye)
void vertex() {
	k = int(UV.x); at = UV.y; len = COLOR.g * 12.0; way = COLOR.b * 2.0 - 1.0; tb = COLOR.r * 12.0 + go[k] * RUN[k] * way;
	float d = abs(at - tb), r = smoothstep(0.075, 0.055, d) * 0.0040; float far = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz) * 0.0009; VERTEX += NORMAL * max(r, far - 0.0016); // never thinner than about a pixel
	if (cut[k] > 0.5) VERTEX.y -= 0.05 * sin(3.14159 * clamp(at / len, 0.0, 1.0));
}
void fragment() {
	if (cut[k] > 0.5 && abs(at - len * 0.55) < 0.14) discard;
	float pull = clamp(go[k] * way * (k < 8 ? 1.0 : 0.0), 0.0, 1.0); vec3 c = k < 4 ? vec3(0.45, 0.80, 0.95) : k < 6 ? vec3(0.95, 0.75, 0.40) : k < 8 ? vec3(0.62, 0.90, 0.50) : vec3(0.72, 0.68, 0.80);
	float lay = 0.75 + 0.25 * sin((at - go[k] * RUN[k] * way) * 900.0 + UV.x * 6.0); float buckle = step(abs(at - tb), 0.065); c = mix(c * lay, vec3(0.85, 0.62, 0.25), buckle); if (cut[k] > 0.5) c = vec3(0.9, 0.12, 0.06);
	ALBEDO = c * 0.7; EMISSION = c * (0.18 + 0.55 * pull); METALLIC = 0.4; ROUGHNESS = 0.4;
}
