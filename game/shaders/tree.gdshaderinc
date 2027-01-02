// Shared by tree.gdshader (leaves, cut out) and tree_solid.gdshader (bark and crowns). kind: 0 leaves, 1 bark, 2 crown, 3 leaves of a hedge, which grow out of the ground at the edge of their band instead of popping up
uniform sampler2D leaves : source_color, filter_linear_mipmap; uniform sampler2D cloudmap : filter_linear_mipmap, repeat_enable; uniform float lo = 0.0; uniform float hi = 1e6; uniform int kind = 0; uniform float grow = 0.0; uniform vec2 world_origin; uniform vec3 sun_dir; uniform vec2 cloud_drift; uniform float cloud_cover = 0.47; uniform float t_sea;
varying vec4 ic; varying float sh; varying vec3 lp;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; float d = distance(o, CAMERA_POSITION_WORLD); ic = INSTANCE_CUSTOM; lp = VERTEX;
	if (d < lo || d >= hi) VERTEX = vec3(0.0); else { if (kind == 3) VERTEX *= smoothstep(hi, hi - 70.0, d); if (kind == 2 && grow > 0.0) VERTEX *= 0.72; if (kind != 1) { float s = sin(t_sea * 1.3 + ic.x * 30.0) * 0.5 + 0.5 * sin(t_sea * 2.9 + ic.y * 40.0 + VERTEX.x * 9.0); VERTEX.xz += s * 0.008 * VERTEX.y * VERTEX.y; } }
	vec2 w = o.xz + world_origin + sun_dir.xz / sun_dir.y * (1550.0 - o.y); sh = smoothstep(1.0 - cloud_cover + 0.02, 1.0 - cloud_cover + 0.13, textureLod(cloudmap, (w + cloud_drift) / 26000.0, 1.0).r);
}
float h3(vec3 p) { return fract(sin(dot(floor(p), vec3(12.99, 78.23, 37.7))) * 43758.5); }
