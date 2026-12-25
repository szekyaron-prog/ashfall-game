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
uniform sampler2D road_t : repeat_disable, filter_linear_mipmap_anisotropic;   // r height, g standing water, b mud
uniform vec4 road_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform float road_on = 0.0;
uniform sampler2D floor_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;   // bare black earth under the old trees
uniform sampler2D floor_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float wild = 0.0;
uniform vec3 sky_c = vec3(0.0);     // what lies in the puddles: the grey above, and the low sun
uniform vec3 glow_c = vec3(0.0);
uniform vec3 glow_dir = vec3(0.0, 1.0, 0.0);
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
	a = mix(a, texture(earth_a, p * 0.4).rgb * vec3(0.62, 0.6, 0.58), g);
	nm = mix(nm, texture(earth_n, p * 0.4).rgb, g);
	rough = mix(rough, mix(0.8, 0.22, smoothstep(0.5, 0.72, n + (n2 - 0.5) * 0.35)), g);
	float m = smoothstep(0.5, 0.7, w.b * 0.75 + n * 0.5 + (n2 - 0.5) * 0.3) * (1.0 - g * 0.8);
	vec3 mo = texture(moss_a, p * 0.6).rgb;
	a = mix(a, mix(vec3(dot(mo, vec3(0.33))), mo, 0.6) * vec3(0.25, 0.26, 0.17), m);
	rough = mix(rough, 0.95, m);
	if (wild > 0.0) {
		float d1 = texture(noise, p * 0.021 + 0.37).r;
		float bare = smoothstep(0.5, 0.62, d1 * 0.62 + n2 * 0.38 - m * 0.12) * wild;
		vec3 fl = texture(floor_a, p * 0.55).rgb;
		float crack = 1.0 - smoothstep(0.16, 0.4, fl.g);
		a = mix(a, fl * vec3(0.27, 0.225, 0.185) * mix(1.0, 0.45, crack), bare);
		nm = mix(nm, texture(floor_n, p * 0.55).rgb, bare);
		rough = mix(rough, mix(0.34, 0.8, n), bare);
		a *= mix(1.0, mix(0.8, 1.3, d1), wild);          // rot and shade
		a = mix(a, vec3(dot(a, vec3(0.33))), 0.25 * wild);
	}
	vec2 slope = vec2(0.0);
	float water = 0.0;
	if (road_on > 0.5) {
		vec2 ru = (p - road_rect.xy) / road_rect.zw;
		vec2 e = vec2(0.05) / road_rect.zw;
		vec3 k = texture(road_t, ru).rgb;
		float on = step(0.0, ru.x) * step(ru.x, 1.0) * step(0.0, ru.y) * step(ru.y, 1.0);
		float mu = smoothstep(0.3, 0.7, k.b + (n2 - 0.5) * 0.3) * on;
		slope = vec2(texture(road_t, ru + vec2(e.x, 0.0)).r - texture(road_t, ru - vec2(e.x, 0.0)).r, texture(road_t, ru + vec2(0.0, e.y)).r - texture(road_t, ru - vec2(0.0, e.y)).r) * 2.2 * mu;
		water = smoothstep(0.35, 0.65, k.g) * on;
		vec3 mc = texture(earth_a, p * 0.55).rgb * vec3(0.66, 0.63, 0.6) * mix(0.62, 1.15, smoothstep(0.35, 0.75, k.r));
		a = mix(a, mc, mu);
		nm = mix(nm, texture(earth_n, p * 0.55).rgb, mu);
		rough = mix(rough, mix(0.34, 0.66, smoothstep(0.42, 0.72, k.r + (n - 0.5) * 0.35)), mu);
		float rim = smoothstep(0.02, 0.35, k.g) * (1.0 - water);
		rough = mix(rough, 0.2, rim);
		a *= mix(1.0, 0.6, rim);
		a = mix(a, vec3(0.012, 0.011, 0.01), water);
		rough = mix(rough, 0.035, water);
	}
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
	SPECULAR = mix(0.42, mix(0.6, 0.22, wild), water);
	if (water > 0.0) {
		vec3 vw = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
		float fr = 0.05 + 0.95 * pow(1.0 - clamp(vw.y, 0.0, 1.0), 3.5);
		vec3 rd = vec3(-vw.x, vw.y, -vw.z);
		float toward = pow(clamp(dot(normalize(rd), normalize(glow_dir)) * 0.5 + 0.5, 0.0, 1.0), 6.0);
		float ripple = 0.8 + 0.4 * texture(noise, wp.xz * 0.35 + TIME * 0.012).r;
		EMISSION = (sky_c + glow_c * toward) * fr * water * ripple;
	}
	// planar normal map without tangents
	vec3 t = nm * 2.0 - 1.0;
	vec3 wnn = normalize(wn + vec3(t.x, 0.0, -t.y) * mix(0.9, 0.7, steep) + vec3(0.0, t.y, 0.0) * steep * 0.6 - vec3(slope.x, 0.0, slope.y));
	wnn = normalize(mix(wnn, vec3(0.0, 1.0, 0.0), water));
	NORMAL = normalize((VIEW_MATRIX * vec4(wnn, 0.0)).xyz);
}