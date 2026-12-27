shader_type sky;
render_mode use_debanding;
#include "sky.gdshaderinc"
uniform vec3 sun_dir; uniform float cam_h = 100.0; uniform sampler2D cloudmap : repeat_enable, filter_linear_mipmap; uniform float cirrus = 0.6; uniform vec2 drift;
void sky() {
	vec3 d = EYEDIR, T; vec3 dd = normalize(vec3(d.x, max(d.y, -0.004), d.z)); vec3 c = sky_light(dd, sun_dir, cam_h, 1e6, T);
	float m = dot(d, sun_dir);
	if (d.y > 0.012 && cirrus > 0.0) { vec2 p = d.xz / (d.y + 0.07) * 0.55 + drift; float n = texture(cloudmap, p * vec2(0.10, 0.23)).b * 0.65 + texture(cloudmap, p * vec2(0.31, 0.62) + 0.3).b * 0.35, k = smoothstep(0.24, 0.78, n) * cirrus * smoothstep(0.012, 0.22, d.y); vec3 st = extinct(depth_to_space(9000.0, sun_dir.y)); c = mix(c, st * (1.15 + 2.6 * phase_m(m, 0.72)) + c * 0.55, k * 0.62); }
	if (!AT_CUBEMAP_PASS) { float s = smoothstep(0.999958, 0.999970, m); c += T * s * 900.0; }
	if (AT_CUBEMAP_PASS && d.y < 0.0) { vec3 g = vec3(0.105, 0.120, 0.060) * (extinct(depth_to_space(cam_h, sun_dir.y)) * 1.9 * sun_dir.y + vec3(0.22, 0.30, 0.42)); c = mix(c, g, smoothstep(0.0, -0.20, d.y) * exp(-cam_h / 9000.0)); } // land below, so metal reflects ground and not haze
	COLOR = c;
}
