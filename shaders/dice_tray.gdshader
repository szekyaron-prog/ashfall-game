shader_type spatial;
// The throwing table: dark leather with gilded tooling pressed into it.

uniform sampler2D relief : hint_default_black, filter_linear_mipmap_anisotropic;
uniform vec3 leather : source_color = vec3(0.105, 0.028, 0.026);
uniform vec3 gilt : source_color = vec3(0.62, 0.42, 0.18);
uniform float disc = 3.2;
uniform float hope = 0.0;
uniform float fear = 0.0;

varying vec3 wp;

vec2 hash2(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i).x, hash2(i + vec2(1, 0)).x, f.x), mix(hash2(i + vec2(0, 1)).x, hash2(i + vec2(1, 1)).x, f.x), f.y);
}

// pebbled grain: distance to the nearest cell border
float grain(vec2 p) {
	vec2 i = floor(p);
	float a = 8.0;
	float b = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = vec2(float(x), float(y));
			float d = length(c + hash2(i + c) - fract(p));
			b = d < a ? a : min(b, d);
			a = min(a, d);
		}
	}
	return smoothstep(0.0, 0.35, b - a);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = wp.xz / disc * 0.5 + 0.5;
	float on = step(max(abs(uv.x - 0.5), abs(uv.y - 0.5)), 0.499);
	vec4 r = mix(vec4(0.5, 0.5, 0.0, 1.0), texture(relief, uv), on);
	vec2 q = wp.xz * 11.0;
	float e = 0.12;
	float g = grain(q);
	vec2 slope = vec2(grain(q + vec2(e, 0)) - g, grain(q + vec2(0, e)) - g);
	float cloud = noise(wp.xz * 0.9) * 0.6 + noise(wp.xz * 2.7) * 0.4;
	float worn = smoothstep(0.35, 0.75, noise(wp.xz * 3.1 + 4.0) * 0.7 + noise(wp.xz * 17.0) * 0.3);
	float foil = r.b * (1.0 - worn * 0.65);
	ALBEDO = mix(leather * (0.6 + 0.55 * cloud) * (0.7 + 0.3 * g), gilt, foil) * mix(0.6, 1.0, r.a);
	ROUGHNESS = mix(0.60 + 0.2 * cloud, 0.34, foil);
	METALLIC = foil * 0.9;
	SPECULAR = 0.4;
	vec3 n = normalize(vec3((r.r - 0.502) * 1.4 - slope.x * 0.35 * (1.0 - foil), 1.0, -(r.g - 0.502) * 1.4 - slope.y * 0.35 * (1.0 - foil)));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float left = step(wp.x, 0.0);
	float seal = r.b * (1.0 - smoothstep(0.26, 0.28, length((uv - 0.5) * 2.0 * 0.98 - vec2(left > 0.5 ? -0.36 : 0.36, 0.0))));
	EMISSION = seal * (vec3(1.0, 0.62, 0.2) * hope * left + vec3(0.62, 0.16, 0.95) * fear * (1.0 - left));
}
