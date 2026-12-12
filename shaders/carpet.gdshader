shader_type spatial;
// Worn red runner with a gold-ochre border and a repeating lozenge pattern.

float hash(vec2 p){ p = fract(p*vec2(123.34,456.21)); p += dot(p,p+45.32); return fract(p.x*p.y); }
float noise(vec2 p){ vec2 i=floor(p); vec2 f=fract(p); vec2 u=f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),u.x), mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),u.x), u.y); }

void fragment() {
	vec2 uv = UV;
	float len = 17.6;
	vec2 m = vec2(uv.x * len, uv.y * 2.3);
	float edge = min(min(m.y, 2.3 - m.y), min(m.x, len - m.x));
	vec3 red = vec3(0.30, 0.025, 0.025);
	vec3 col = red;
	float border = step(edge, 0.22) * step(0.06, edge);
	col = mix(col, vec3(0.42, 0.26, 0.08), border);
	col = mix(col, vec3(0.08, 0.01, 0.01), step(edge, 0.06));
	vec2 c = vec2(fract(m.x / 1.15) - 0.5, (m.y - 1.15) / 1.15);
	float lz = abs(c.x) * 2.0 + abs(c.y) * 1.1;
	col = mix(col, vec3(0.16, 0.012, 0.012), step(lz, 0.55) * step(0.42, lz) * step(0.3, edge));
	col = mix(col, vec3(0.45, 0.28, 0.1), step(lz, 0.12) * step(0.3, edge));
	float n = noise(m * 30.0) * 0.5 + noise(m * 3.0) * 0.5;
	col *= 0.7 + 0.45 * n;
	// worn path down the middle
	col = mix(col, col * 0.6 + vec3(0.03), smoothstep(0.6, 0.0, abs(m.y - 1.15)) * noise(m * 1.5) * 0.6);
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.2;
}
