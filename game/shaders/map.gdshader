shader_type canvas_item;
// The land as a map: height colours with shaded hills, water, woods and roads; over it the layers of the weather.
uniform sampler2D height_tex : filter_linear, repeat_disable; uniform sampler2D cover_tex : filter_linear_mipmap, repeat_disable; uniform sampler2D line_tex : filter_linear_mipmap, repeat_disable; uniform sampler2D cloudmap : filter_linear_mipmap, repeat_enable; uniform sampler2D air_tex : filter_linear, repeat_disable;
uniform float half_size; uniform float map_size; uniform vec2 centre; uniform vec2 span; uniform int layer = 0; uniform float cover = 0.45; uniform vec2 drift; uniform vec4 air_box; // air_box: east, south, size
float ht(vec2 w) { return texture(height_tex, (w + half_size + 10.0) / map_size).r; }
void fragment() {
	vec2 w = centre + (UV - 0.5) * span; float px = span.x * dFdx(UV.x) / max(1e-6, dFdx(UV.x)) * 0.0 + span.y / 1000.0; float d = max(20.0, px * 1.5); float h = ht(w); vec2 uv = (w + half_size + 10.0) / map_size; bool off = uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0;
	vec3 land = mix(vec3(0.52, 0.60, 0.40), vec3(0.74, 0.68, 0.50), smoothstep(20.0, 260.0, h)); land = mix(land, vec3(0.62, 0.52, 0.42), smoothstep(260.0, 700.0, h)); land = mix(land, vec3(0.95), smoothstep(1100.0, 1700.0, h));
	vec4 cv = texture(cover_tex, uv); land = mix(land, vec3(0.27, 0.42, 0.24), smoothstep(0.4, 0.6, cv.r) * 0.75); vec2 ln = texture(line_tex, uv).rg;
	vec2 g = vec2(ht(w + vec2(d, 0.0)) - ht(w - vec2(d, 0.0)), ht(w + vec2(0.0, d)) - ht(w - vec2(0.0, d))) / (2.0 * d); float sh = clamp(0.92 - dot(g, vec2(-0.7, -0.7)) * -2.4, 0.45, 1.35); vec3 c = land * sh; float it = h / 100.0; float ctr = abs(fract(it - 0.5) - 0.5) / max(1e-4, fwidth(it)); c = mix(c, c * 0.72, (1.0 - smoothstep(0.6, 1.4, ctr)) * step(5.0, h) * 0.6);
	if (h < 0.4 || off) c = mix(vec3(0.33, 0.52, 0.66), vec3(0.24, 0.41, 0.56), smoothstep(0.0, -40.0, h));
	if (layer == 1 || layer == 2) { // rising air, or the strength of the wind
		vec2 a = (w - air_box.xy) / air_box.z; vec4 v = texture(air_tex, a); float in_box = step(0.0, a.x) * step(a.x, 1.0) * step(0.0, a.y) * step(a.y, 1.0); c = mix(c, vec3(dot(c, vec3(0.33))), 0.55);
		if (layer == 1) { float u = v.b; c = mix(c, u > 0.0 ? vec3(0.95, 0.35, 0.10) : vec3(0.15, 0.40, 0.95), clamp(abs(u) / 3.0, 0.0, 0.85) * in_box); } else { float s = length(v.rg); vec3 k = mix(vec3(0.20, 0.45, 0.85), vec3(0.30, 0.75, 0.45), smoothstep(0.0, 8.0, s)); k = mix(k, vec3(0.95, 0.80, 0.20), smoothstep(8.0, 18.0, s)); k = mix(k, vec3(0.90, 0.20, 0.15), smoothstep(18.0, 35.0, s)); c = mix(c, k, 0.55 * in_box); } }
	if (layer == 3) { vec4 q = textureLod(cloudmap, (w + drift) / 26000.0, 0.0); float k = smoothstep(1.0 - cover + 0.02, 1.0 - cover + 0.13, q.r); c = mix(mix(c, vec3(dot(c, vec3(0.33))), 0.35) * 0.8, vec3(0.97), k * 0.88); }
	COLOR = vec4(c, 1.0);
}
