shader_type sky;
// Heavy layered cloud with an optional low sun and lightning.
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec3 high : source_color = vec3(0.035, 0.045, 0.06);
uniform vec3 low : source_color = vec3(0.10, 0.11, 0.12);
uniform vec3 cloud : source_color = vec3(0.015, 0.018, 0.024);
uniform vec3 glow : source_color = vec3(0.9, 0.5, 0.2);
uniform vec3 sun_dir = vec3(0.0, 0.2, -1.0);
uniform float glow_power = 0.0;
uniform float cover = 0.55;
uniform float flash = 0.0;
uniform float speed = 1.0;

void sky() {
	vec3 d = EYEDIR;
	float up = max(d.y, 0.0);
	vec3 col = mix(low, high, pow(up, 0.45));
	float s = max(dot(d, normalize(sun_dir)), 0.0);
	col += glow * glow_power * (pow(s, 6.0) * 0.45 + pow(s, 60.0) * 0.9) * (1.0 - up * 0.6);
	if (d.y > 0.0) {
		vec2 uv = d.xz / (d.y + 0.16);
		float n = texture(noise, uv * 0.10 + TIME * 0.004 * speed).r * 0.55
			+ texture(noise, uv * 0.23 - TIME * 0.006 * speed).r * 0.3
			+ texture(noise, uv * 0.61 + TIME * 0.009 * speed).r * 0.15;
		float c = smoothstep(1.0 - cover - 0.12, 1.0 - cover + 0.22, n);
		vec3 lit = cloud + low * 0.55 * (1.0 - n) + glow * glow_power * pow(s, 5.0) * 0.35;
		col = mix(col, lit, c * smoothstep(0.0, 0.14, d.y));
		col += flash * vec3(0.55, 0.65, 0.9) * (0.25 + smoothstep(0.35, 0.75, n));
	}
	COLOR = col;
}
