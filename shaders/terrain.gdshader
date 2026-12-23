shader_type spatial;
// Ground: sand, leaf litter, mud path and moss by vertex colour (r sand, g mud, b moss), rock on the steeps.
uniform sampler2D sand_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D sand_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D litter_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D litter_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D earth_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D earth_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D moss_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float cave = 0.0;
uniform float shore = 1.0;
varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 p = wp.xz;
	float n = texture(noise, p * 0.043).r;
	float n2 = texture(noise, p * 0.31).r;
	vec3 w = cave > 0.5 ? vec3(0.0, 1.0, 0.25) : COLOR.rgb;
	float steep = 1.0 - smoothstep(0.62, 0.86, wn.y + (n2 - 0.5) * 0.28);
	vec3 a = texture(litter_a, p * 0.42).rgb * vec3(0.44, 0.38, 0.33);
	vec3 nm = texture(litter_n, p * 0.42).rgb;
	float rough = 0.88;
	float g = smoothstep(0.35, 0.65, w.g + (n2 - 0.5) * 0.7);
	a = mix(a, texture(earth_a, p * 0.36).rgb * vec3(0.4, 0.36, 0.32), g);
	nm = mix(nm, texture(earth_n, p * 0.36).rgb, g);
	rough = mix(rough, mix(0.8, 0.22, smoothstep(0.5, 0.72, n + (n2 - 0.5) * 0.35)), g);
	float m = smoothstep(0.5, 0.7, w.b * 0.75 + n * 0.5 + (n2 - 0.5) * 0.3) * (1.0 - g * 0.8);
	a = mix(a, texture(moss_a, p * 0.6).rgb * vec3(0.3, 0.37, 0.2), m);
	rough = mix(rough, 0.95, m);
	float s = smoothstep(0.4, 0.6, w.r + (n2 - 0.5) * 0.4);
	float wet = (1.0 - smoothstep(0.15, 1.1, wp.y + (n - 0.5) * 0.5)) * shore;
	a = mix(a, texture(sand_a, p * 0.3).rgb * mix(vec3(0.5, 0.47, 0.43), vec3(0.19, 0.18, 0.17), wet), s);
	nm = mix(nm, texture(sand_n, p * 0.3).rgb, s);
	rough = mix(rough, mix(0.85, 0.16, wet), s);
	vec3 b = abs(wn);
	b = pow(b, vec3(4.0));
	b /= b.x + b.y + b.z;
	vec2 rx = wp.zy * 0.2, rz = wp.xy * 0.2, ry = wp.xz * 0.2;
	vec3 r = texture(rock_a, rx).rgb * b.x + texture(rock_a, ry).rgb * b.y + texture(rock_a, rz).rgb * b.z;
	vec3 rn = texture(rock_n, rx).rgb * b.x + texture(rock_n, ry).rgb * b.y + texture(rock_n, rz).rgb * b.z;
	r *= mix(vec3(0.4, 0.4, 0.39), vec3(0.24, 0.29, 0.17), smoothstep(0.5, 0.75, n2 + wn.y * 0.3) * 0.8);
	a = mix(a, r, steep);
	nm = mix(nm, rn, steep);
	rough = mix(rough, mix(0.42, 0.75, n2), steep);
	if (cave > 0.5) { a *= vec3(0.75, 0.68, 0.6); }
	ALBEDO = a * mix(0.72, 1.12, n);
	ROUGHNESS = rough;
	SPECULAR = 0.42;
	// planar normal map without tangents
	vec3 t = nm * 2.0 - 1.0;
	vec3 wnn = normalize(wn + vec3(t.x, 0.0, -t.y) * mix(0.9, 0.7, steep) + vec3(0.0, t.y, 0.0) * steep * 0.6);
	NORMAL = normalize((VIEW_MATRIX * vec4(wnn, 0.0)).xyz);
}