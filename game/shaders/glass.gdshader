shader_type spatial;
render_mode cull_disabled, blend_premul_alpha, depth_draw_never, specular_schlick_ggx, shadows_disabled;
uniform float inside = 0.0; uniform float dirt = 1.0; uniform vec3 tint : source_color = vec3(0.86, 0.93, 0.90);
float h(vec2 p) { return fract(sin(dot(floor(p), vec2(12.98, 78.23))) * 43758.5); }
void fragment() {
	float f = 0.04 + 0.96 * pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 5.0); vec2 p = UV * 60.0; float sc = smoothstep(0.985, 1.0, h(vec2(p.x * 9.0 + p.y * 1.3, p.y * 0.5))) * 0.05 + smoothstep(0.994, 1.0, h(p * 11.0)) * 0.10;
	ALBEDO = vec3(0.45) * sc * dirt; ROUGHNESS = 0.04; SPECULAR = 0.5; METALLIC = 0.0; ALPHA = clamp(mix(f * 0.9 + 0.05, 0.015 + f * 0.25, inside) + sc * dirt, 0.0, 1.0); if (inside > 0.5) SPECULAR = 0.12;
}
