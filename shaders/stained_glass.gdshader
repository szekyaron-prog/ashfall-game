shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, blend_mix;
// Leaded window panes lit from outside: lead came grid, tinted cracked glass, mostly clear red.

uniform vec3 tint : source_color = vec3(1.0, 0.22, 0.12);
uniform vec2 panes = vec2(4.0, 10.0);

float hash(vec2 p){ p = fract(p*vec2(123.34,456.21)); p += dot(p,p+45.32); return fract(p.x*p.y); }

void fragment() {
	vec2 g = UV * panes;
	// diamond lattice
	vec2 d = vec2(g.x + g.y, g.x - g.y) * 0.5;
	vec2 f = abs(fract(d) - 0.5);
	float lead = 1.0 - smoothstep(0.035, 0.06, 0.5 - max(f.x, f.y));
	float id = hash(floor(d) + 0.3);
	vec3 glass = tint * (0.55 + 0.45 * id);
	glass = mix(glass, vec3(1.0, 0.55, 0.25), step(0.92, id) * 0.6);
	ALBEDO = mix(glass * 1.6, vec3(0.01), lead);
	ALPHA = mix(0.55, 1.0, lead);
}
