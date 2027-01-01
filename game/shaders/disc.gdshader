shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
// The turning propeller. Four blades sweep over `sweep` radians while the picture is taken; a pixel is as dark as the share of that time a blade stood there.
uniform float spin = 0.0; uniform float sweep = 1.0; uniform float alpha = 1.0; uniform float blades = 4.0; uniform float band = 1.0;
void fragment() {
	float r = length(UV), a = atan(UV.y, UV.x); if (r > 1.0 || r < 0.13) discard;
	float half_w = mix(0.030, 0.082, smoothstep(0.13, 0.42, r)) * (1.0 - 0.35 * smoothstep(0.6, 1.0, r)) / r; // half the width of a blade, as an angle
	float q = 6.2831853 / blades, x = a - spin, t0 = (x - half_w) / q, t1 = (x + half_w) / q, s = max(sweep, 0.002) / q; // in quarter turns: the blade passes this pixel while its angle is between t0 and t1
	// time share in which some blade covers the pixel: integrate the periodic window over the sweep
	float w = min(t1 - t0, 1.0); vec2 e = vec2(s - t0, -t0); vec2 f = floor(e) * w + min(fract(e), vec2(w)); float share = clamp((f.x - f.y) / s, 0.0, 1.0);
	float tip = band * smoothstep(0.915, 0.925, r) * (1.0 - smoothstep(0.985, 0.998, r)); ALBEDO = mix(vec3(0.018), vec3(0.62, 0.37, 0.02), tip); ROUGHNESS = 0.5; ALPHA = share * (1.0 - smoothstep(0.985, 1.0, r)) * alpha;
}
