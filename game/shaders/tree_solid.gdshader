shader_type spatial;
render_mode cull_back, diffuse_lambert_wrap, specular_disabled;
// Without anything see-through, so that the graphics card can skip every crown that stands behind another
#include "tree.gdshaderinc"
void fragment() {
	vec3 c; if (kind == 1) c = vec3(0.10, 0.082, 0.062) * COLOR.r;
	else { vec3 hue = mix(vec3(0.78, 0.92, 0.62), vec3(1.10, 1.04, 0.74), ic.x) * mix(0.72, 1.12, ic.y); float n = h3(lp * vec3(9.0, 11.0, 9.0) + ic.x * 50.0) * 0.6 + h3(lp * 21.0) * 0.4; c = vec3(0.064, 0.110, 0.033) * hue * COLOR.r * (0.55 + 0.9 * n); }
	ALBEDO = c * mix(1.0, 0.36, sh); ROUGHNESS = 1.0;
}
