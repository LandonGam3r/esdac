shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, diffuse_lambert_wrap, specular_disabled;
uniform sampler2D leaves : source_color, filter_linear_mipmap; uniform sampler2D cloudmap : filter_linear_mipmap, repeat_enable; uniform float lo = 0.0; uniform float hi = 1e6; uniform int kind = 0; uniform vec2 world_origin; uniform vec3 sun_dir; uniform vec2 cloud_drift; uniform float cloud_cover = 0.47; uniform float t_sea;
varying vec4 ic; varying float sh; varying vec3 lp;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; float d = distance(o, CAMERA_POSITION_WORLD); ic = INSTANCE_CUSTOM; lp = VERTEX;
	if (d < lo || d >= hi) VERTEX = vec3(0.0); else if (kind != 1) { float s = sin(t_sea * 1.3 + ic.x * 30.0) * 0.5 + 0.5 * sin(t_sea * 2.9 + ic.y * 40.0 + VERTEX.x * 9.0); VERTEX.xz += s * 0.008 * VERTEX.y * VERTEX.y; }
	vec2 w = o.xz + world_origin + sun_dir.xz / sun_dir.y * (1550.0 - o.y); sh = smoothstep(1.0 - cloud_cover + 0.02, 1.0 - cloud_cover + 0.13, textureLod(cloudmap, (w + cloud_drift) / 26000.0, 1.0).r);
}
float h3(vec3 p) { return fract(sin(dot(floor(p), vec3(12.99, 78.23, 37.7))) * 43758.5); }
void fragment() {
	vec3 c; float a = 1.0;
	if (kind == 1) { c = vec3(0.10, 0.082, 0.062) * COLOR.r; }
	else { vec3 hue = mix(vec3(0.78, 0.92, 0.62), vec3(1.10, 1.04, 0.74), ic.x) * mix(0.72, 1.12, ic.y);
		if (kind == 0) { vec4 t = texture(leaves, UV); float m = textureQueryLod(leaves, UV).x; a = t.a * (1.0 + max(0.0, m) * 0.28); c = t.rgb * hue * COLOR.r * COLOR.g * 0.80; }
		else { float n = h3(lp * vec3(9.0, 11.0, 9.0) + ic.x * 50.0) * 0.6 + h3(lp * 21.0) * 0.4; c = vec3(0.052, 0.088, 0.024) * hue * COLOR.r * (0.55 + 0.9 * n); } }
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ALBEDO = c * mix(1.0, 0.36, sh); ROUGHNESS = 1.0; if (kind == 0) { ALPHA = a; ALPHA_SCISSOR_THRESHOLD = 0.42; BACKLIGHT = c * vec3(0.55, 0.62, 0.20) * mix(1.0, 0.3, sh); }
}
