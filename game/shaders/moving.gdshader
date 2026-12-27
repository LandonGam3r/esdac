shader_type spatial;
render_mode cull_disabled;
// Everything that turns or slides in the engine, at its real speed. One picture lasts a moment, and in that moment the crank
// turns `sweep`. Each part is drawn SAMPLES times, spread over that moment, and every pixel looks at one of those times by
// chance, like film does with light. So 3,000 rpm gives a true blur, and slow motion gives a sharp picture, by itself.
// INSTANCE_CUSTOM: sample number, cylinder angle at which it fires (rad), tilt of its bank (rad), z
uniform int kind = 0; // 0 turns about its own axis, 1 connecting rod, 2 piston, 3 valve
uniform float crank = 0.0; uniform float sweep = 0.0; uniform int samples = 12; uniform float moment = 0.0;
uniform float ratio = 1.0; uniform float phase = 0.0; uniform float arm = 0.0762; uniform float rod = 0.2667; uniform vec2 opens = vec2(0.0); uniform float health[12];
varying flat float slot; varying flat float hurt;
mat3 turn(float a) { float s = sin(a), c = cos(a); return mat3(vec3(c, s, 0.0), vec3(-s, c, 0.0), vec3(0.0, 0.0, 1.0)); }
void vertex() {
	slot = INSTANCE_CUSTOM.x; float n = float(samples); float a = crank - sweep * (slot + fract(moment + slot * 0.618)) / n; mat3 m = mat3(1.0); vec3 at = vec3(0.0); hurt = 0.0;
	if (kind == 0) m = turn(a * ratio + phase);
	else {
		float ph = a - INSTANCE_CUSTOM.y, b = INSTANCE_CUSTOM.z; vec3 up = vec3(sin(b), cos(b), 0.0); float y = arm * cos(ph) + sqrt(rod * rod - arm * arm * sin(ph) * sin(ph)); vec3 pin = vec3(sin(b - ph), cos(b - ph), 0.0) * arm;
		if (kind == 1) { vec3 d = normalize(up * y - pin); m = mat3(vec3(d.y, -d.x, 0.0), d, vec3(0.0, 0.0, 1.0)); at = pin; }
		else if (kind == 2) { m = turn(-b); at = up * y; hurt = 1.0 - health[int(INSTANCE_CUSTOM.w + 0.5)]; }
		else { m = turn(-b); float q = degrees(mod(ph, 12.566371)); float s = q < opens.x || q > opens.y ? 0.0 : sin(PI * (q - opens.x) / (opens.y - opens.x)); at = -up * 0.0149 * s * s * (1.6 - 0.6 * s * s); }
	}
	VERTEX = m * VERTEX + at; NORMAL = m * NORMAL; if (slot > n - 0.5) VERTEX = vec3(0.0 / 1.0);
}
void fragment() {
	float r = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))) + moment * 7.31); if (samples > 1 && int(r * float(samples)) != int(slot + 0.5)) discard;
	vec3 c = pow(COLOR.rgb, vec3(2.2)); if (!FRONT_FACING) NORMAL = -NORMAL;
	ALBEDO = mix(c, vec3(0.7, 0.03, 0.01), hurt); ROUGHNESS = 0.33; METALLIC = 0.82 * (1.0 - hurt); EMISSION = vec3(0.035, 0.037, 0.04) + vec3(0.8, 0.05, 0.02) * hurt;
}
