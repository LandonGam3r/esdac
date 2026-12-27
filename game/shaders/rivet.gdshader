shader_type spatial;
render_mode cull_back;
// One rivet each. A rivet disappears when its row has lost that share of its strength.
uniform sampler2D data : filter_nearest, repeat_disable; varying vec3 c;
vec3 ramp(float x) { x = sqrt(clamp(x, 0.0, 1.2)); vec3 a = vec3(0.30, 0.36, 0.48), b = vec3(0.10, 0.62, 0.50), q = vec3(1.0, 0.80, 0.12), d = vec3(1.0, 0.10, 0.02); return x < 0.45 ? mix(a, b, x / 0.45) : x < 0.75 ? mix(b, q, (x - 0.45) / 0.30) : mix(q, d, clamp((x - 0.75) / 0.25, 0.0, 1.0)); }
void vertex() { ivec2 e = ivec2(int(INSTANCE_CUSTOM.x), 0); float load = texelFetch(data, e, 0).r, left = texelFetch(data, e + ivec2(0, 1), 0).r; if (INSTANCE_CUSTOM.y > left) VERTEX *= 0.0; c = ramp(load); }
void fragment() { ALBEDO = c * 0.6; EMISSION = c * 0.12; METALLIC = 0.6; ROUGHNESS = 0.35; }
