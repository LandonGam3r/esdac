shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, blend_premul_alpha, shadows_disabled, fog_disabled;
#include "sky.gdshaderinc"
// Lays the clouds and the haze of real air over the finished picture, using each pixel's distance.
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest; uniform sampler2D cloud_tex : filter_linear, repeat_disable; uniform vec3 sun_dir; uniform float cam_h; uniform bool clouds = true;
void vertex() { POSITION = vec4(VERTEX.xy, 1.0, 1.0); }
void fragment() {
	float z = texture(depth_tex, SCREEN_UV).r; vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, max(z, 1e-7), 1.0); vec3 p = v.xyz / v.w; bool sky = z <= 0.0; float dist = sky ? 1e6 : length(p); vec3 d = normalize((INV_VIEW_MATRIX * vec4(p, 0.0)).xyz);
	vec3 ins = vec3(0.0), T = vec3(1.0); if (!sky && dist > 300.0) ins = sky_light(d, sun_dir, cam_h, dist, T);
	vec3 c = ins; float a = 1.0 - dot(T, vec3(0.34, 0.45, 0.21));
	if (clouds) { vec4 k = vec4(0.0); vec2 cpx = 1.0 / vec2(textureSize(cloud_tex, 0)); vec2 q0 = SCREEN_UV / cpx - 2.0, f0 = fract(q0), b0 = floor(q0) + 0.5; vec2 P[3] = vec2[](b0 + 1.0 / (2.0 - f0), b0 + 2.0, b0 + 3.0 + f0 / (1.0 + f0)), W[3] = vec2[](2.0 - f0, vec2(1.0), 1.0 + f0); for (int j = 0; j < 3; j++) for (int i = 0; i < 3; i++) k += texture(cloud_tex, vec2(P[i].x, P[j].y) * cpx) * W[i].x * W[j].y / 16.0; /* every cell of a 4 x 4 square weighs the same wherever the dot lies, so the pattern of the march is gone */
		if (k.b < 0.997 && k.a > 0.0) { float cd = k.a / max(1e-3, 1.0); float vis = sky ? 1.0 : smoothstep(-0.12, 0.12, (dist - cd) / max(cd, 50.0)); vec3 sc = extinct(depth_to_space(2200.0, sun_dir.y)) * 7.2; vec3 amb = vec3(0.62, 0.80, 1.05) * 1.35; vec3 cc = k.r * sc * 0.24 + k.g * amb; vec3 cT, ci = sky_light(d, sun_dir, cam_h, max(cd, 1.0), cT); float o = (1.0 - k.b) * vis; vec3 cf = (cc * cT * vis + ci * o); float far = 1.0 - smoothstep(30000.0, 45000.0, cd); cf *= far; o *= far; c = cf + c * (1.0 - o); a = 1.0 - (1.0 - a) * (1.0 - o); } }
	ALBEDO = c; ALPHA = clamp(a, 0.0, 1.0);
	if (a < 1e-4 && dot(c, vec3(1.0)) < 1e-5) discard;
}
