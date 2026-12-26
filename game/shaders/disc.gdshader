shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
uniform float spin = 0.0; uniform float alpha = 1.0;
void fragment() { float r = length(UV), a = atan(UV.y, UV.x); if (r > 1.0 || r < 0.13) discard; float b = 0.5 + 0.5 * cos((a - spin) * 4.0); b = b * b * b; float w = mix(0.30, 0.16, r); float tip = smoothstep(0.915, 0.925, r) * (1.0 - smoothstep(0.985, 0.998, r)); ALBEDO = mix(vec3(0.018), vec3(0.62, 0.37, 0.02), tip); ROUGHNESS = 0.5; ALPHA = (w * (0.55 + 0.9 * b) * (1.0 - smoothstep(0.985, 1.0, r)) + tip * 0.05) * alpha * smoothstep(0.13, 0.2, r); }
