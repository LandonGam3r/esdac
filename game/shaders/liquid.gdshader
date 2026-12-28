shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_always;
// Tanks: glass above the level, fluid below it.
uniform vec4 tints[11] : source_color; uniform float levels[10]; varying flat int k;
void vertex() { k = int(UV.x); } 
void fragment() { vec4 tint = tints[k]; float level = levels[k]; float y = UV.y; float f = 1.0 - pow(abs(dot(normalize(NORMAL), VIEW)), 1.5); bool wet = y < level; float edge = 1.0 - smoothstep(0.0, 0.02, abs(y - level)); ALBEDO = wet ? tint.rgb * 0.8 : vec3(0.7, 0.8, 0.85); EMISSION = wet ? tint.rgb * (0.06 + edge * 0.6) : vec3(0.0); ALPHA = wet ? 0.82 : 0.05 + 0.25 * f; ROUGHNESS = 0.15; }
