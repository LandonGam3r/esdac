shader_type spatial;
render_mode cull_back;
// Pipes: stripes run at the speed of the fluid, colour follows its temperature, and an empty circuit goes grey.
uniform vec4 tint[10] : source_color; uniform float run[10]; uniform float full[10];
varying flat int k; void vertex() { k = int(UV.x); }
void fragment() { float s = fract(UV.y * 5.0 - run[k]); float w = smoothstep(0.0, 0.12, s) * (1.0 - smoothstep(0.40, 0.62, s)); vec3 c = tint[k].rgb; c = mix(vec3(0.16), c, clamp(full[k] * 1.5, 0.12, 1.0)); ALBEDO = c * (0.55 + 0.45 * w); EMISSION = c * (0.05 + 0.40 * w) * clamp(full[k], 0.0, 1.0); ROUGHNESS = 0.3; METALLIC = 0.2; }
