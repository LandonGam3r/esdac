shader_type spatial;
render_mode ambient_light_disabled, cull_disabled;
// Painted metal inside a cockpit. Between the walls only a part of the sky is seen, so the light from all sides is worked out here: less towards the floor, a little more from above, and grey instead of the blue of an open sky.
uniform vec3 paint : source_color = vec3(0.3); uniform float rough = 0.7; uniform float metal = 0.0; uniform float fill = 1.9; uniform float low = -0.31; uniform float top = 0.42;
varying vec3 up_; varying float high;
void vertex() { up_ = NORMAL; high = VERTEX.y; }
void fragment() {
	vec3 n = normalize(up_) * (FRONT_FACING ? 1.0 : -1.0); float sky = 0.5 + 0.5 * n.y; float open = smoothstep(low - 0.15, top, high);
	ALBEDO = paint; ROUGHNESS = rough; METALLIC = metal; SPECULAR = 0.35;
	EMISSION = paint * mix(vec3(1.0, 0.95, 0.88) * 0.55, vec3(0.93, 0.97, 1.05), sky) * mix(0.32, 1.0, open) * fill;
}
