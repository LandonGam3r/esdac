shader_type spatial;
render_mode unshaded, skip_vertex_transform, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Columns: velocity relative to the camera | (age, length of the streak in seconds, 0) | unused | position near the camera
varying float k; varying float dim;
void vertex() {
	vec3 a = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz, b = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz - MODEL_MATRIX[0].xyz * MODEL_MATRIX[1].y, 1.0)).xyz; if (b.z > -0.4) b = mix(a, b, clamp((a.z + 0.4) / (a.z - b.z), 0.0, 1.0));
	vec3 c = mix(a, b, UV.y); vec2 s = a.xy / max(-a.z, 0.1) - b.xy / max(-b.z, 0.1); s = length(s) > 1e-5 ? normalize(s) : vec2(0.0, 1.0); float w = max(0.018, -c.z * 0.0015); k = UV.x * 2.0 - 1.0; VERTEX = c + vec3(vec2(-s.y, s.x) * k * w + s * (0.5 - UV.y) * 2.0 * w, 0.0); dim = clamp(1.6 - MODEL_MATRIX[1].x * 0.55, 0.0, 1.0) * mix(1.0, 0.25, UV.y);
}
void fragment() { float e = 1.0 - k * k; ALBEDO = vec3(1.0, 0.30, 0.07) * 9.0 * e * dim + vec3(3.0, 2.4, 1.4) * pow(e, 6.0) * dim; }
