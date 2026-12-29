shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// The airframe coloured by its live load. data: row 0 = load as a share of what the element can bear, row 1 = strength left.
uniform sampler2D data : filter_nearest, repeat_disable; uniform float show = 1.0; uniform float see = 1.0; uniform float skin = 0.0;
float h1(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec3 ramp(float x) { x = sqrt(clamp(x, 0.0, 1.2)); vec3 a = vec3(0.10, 0.17, 0.34), b = vec3(0.05, 0.50, 0.42), c = vec3(0.95, 0.75, 0.10), d = vec3(1.0, 0.10, 0.02); return x < 0.45 ? mix(a, b, x / 0.45) : x < 0.75 ? mix(b, c, (x - 0.45) / 0.30) : mix(c, d, clamp((x - 0.75) / 0.25, 0.0, 1.0)); }
// the elevators and the rudder turn: angles, and the lines they turn about
uniform vec2 turned = vec2(0.0); uniform vec2 elev_at = vec2(0.0); uniform float rud_at = 0.0; uniform int tail = 100000;
varying flat int el; varying vec3 at;
void vertex() { el = int(UV.x); int q = el - tail; if (q >= 0 && q < 330 && q % 15 >= 12) { bool rud = q >= 240; float a = rud ? turned.y : turned.x, s = sin(a), c = cos(a); mat3 m = rud ? mat3(vec3(c, 0.0, -s), vec3(0.0, 1.0, 0.0), vec3(s, 0.0, c)) : mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, c, s), vec3(0.0, -s, c)); vec3 o = rud ? vec3(0.0, 0.0, rud_at) : vec3(0.0, elev_at); VERTEX = m * (VERTEX - o) + o; NORMAL = m * NORMAL; } at = VERTEX; }
void fragment() {
	float load = texelFetch(data, ivec2(el, 0), 0).r, left = texelFetch(data, ivec2(el, 1), 0).r; float n = h1(floor(at.xz * 70.0) + floor(at.y * 70.0));
	if (left < 0.6 && n > left / 0.6 + 0.02) discard; // torn metal
	vec3 c = ramp(load); ALBEDO = mix(vec3(0.30, 0.34, 0.15), c * 0.62, show); METALLIC = 0.15; ROUGHNESS = 0.5; EMISSION = c * show * (0.10 + 1.3 * smoothstep(0.7, 1.0, load));
	if (skin > 0.5) { ALPHA = 0.07 + 0.38 * smoothstep(0.25, 1.0, sqrt(load)); METALLIC = 0.0; }
}
