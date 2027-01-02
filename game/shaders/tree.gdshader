shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
#include "tree.gdshaderinc"
void fragment() {
	vec3 hue = mix(vec3(0.78, 0.92, 0.62), vec3(1.10, 1.04, 0.74), ic.x) * mix(0.72, 1.12, ic.y); vec4 t = texture(leaves, UV); float m = textureQueryLod(leaves, UV).x; float a = t.a * (1.0 + max(0.0, m) * 0.28); vec3 c = t.rgb * hue * COLOR.r * COLOR.g * 0.80;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ALBEDO = c * mix(1.0, 0.36, sh); ROUGHNESS = 1.0; ALPHA = a; ALPHA_SCISSOR_THRESHOLD = 0.42; BACKLIGHT = c * vec3(0.55, 0.62, 0.20) * mix(1.0, 0.3, sh);
}
