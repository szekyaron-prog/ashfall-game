shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// The night outside the hall windows: blood-red sky, drifting clouds and the moon.

uniform float moon_x = 0.62;

float hash(vec2 p){ p = fract(p*vec2(123.34,456.21)); p += dot(p,p+45.32); return fract(p.x*p.y); }
float noise(vec2 p){ vec2 i=floor(p); vec2 f=fract(p); vec2 u=f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),u.x), mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),u.x), u.y); }
float fbm(vec2 p){ float v=0.0; float a=0.5; for(int i=0;i<5;i++){ v+=a*noise(p); p*=2.03; a*=0.5; } return v; }

void fragment() {
	vec2 uv = vec2(UV.x, 1.0 - UV.y);
	float t = TIME;
	vec3 top = vec3(0.05, 0.006, 0.008);
	vec3 mid = vec3(0.75, 0.06, 0.035);
	vec3 col = mix(mid, top, smoothstep(0.25, 1.0, uv.y));
	vec2 cp = vec2(uv.x * 7.0 + t * 0.01, uv.y * 3.0);
	float c = fbm(cp + fbm(cp * 1.7 + t * 0.02));
	col = mix(col, vec3(1.0, 0.18, 0.08), smoothstep(0.5, 0.85, c) * 0.6);
	col = mix(col, vec3(0.02, 0.004, 0.006), smoothstep(0.55, 0.3, c) * 0.5 * uv.y);
	vec2 p = (uv - vec2(moon_x, 0.62)) * vec2(4.0, 1.0) / 0.16;
	float r = length(p);
	col += vec3(1.0, 0.25, 0.12) * exp(-r * 1.4) * 0.9;
	float disc = 1.0 - smoothstep(0.96, 1.0, r);
	vec3 moon = mix(vec3(1.0, 0.42, 0.25), vec3(0.6, 0.06, 0.04), fbm(p * 2.0 + 3.0));
	col = mix(col, moon * 1.6, disc);
	// distant ridge
	float ridge = 0.12 + 0.07 * fbm(vec2(uv.x * 9.0, 1.0));
	col = mix(col, vec3(0.015, 0.004, 0.005), step(uv.y, ridge));
	ALBEDO = col * 1.4;
}
