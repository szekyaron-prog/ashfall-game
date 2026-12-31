shader_type spatial;
// Wet cave rock from three sides, with silt and standing water on the floor. drip = 1: dripstone, paler and glazed.
#include "res://shaders/cut.gdshaderinc"
uniform sampler2D rock_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D silt_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D silt_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float drip = 0.0;
uniform float wet = 0.6;
uniform float pale = 1.0;      // how light the dripstone is
uniform vec3 tint : source_color = vec3(0.8, 0.78, 0.74);
varying vec3 wp;
varying vec3 wn;
varying float root;       // 0 where dripstone grows out of the rock

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = MODEL_NORMAL_MATRIX * NORMAL;
	root = smoothstep(-0.03, 0.3, VERTEX.y > 0.0 ? min(VERTEX.y, 1.02 - VERTEX.y) : -VERTEX.y);
}

vec3 tri(sampler2D t, vec3 p, vec3 b) {
	return texture(t, p.zy).rgb * b.x + texture(t, p.xz).rgb * b.y + texture(t, p.xy).rgb * b.z;
}

vec3 trin(sampler2D t, vec3 p, vec3 b) {
	return texture(t, p.zy).rgb * b.x + texture(t, p.xz).rgb * b.y + texture(t, p.xy).rgb * b.z;
}

// normal maps from three sides, laid over the surface's own normal
vec3 bump(sampler2D t, vec3 p, vec3 b, vec3 n, float k) {
	vec3 x = texture(t, p.zy).rgb * 2.0 - 1.0;
	vec3 y = texture(t, p.xz).rgb * 2.0 - 1.0;
	vec3 z = texture(t, p.xy).rgb * 2.0 - 1.0;
	return normalize(n + k * (vec3(0.0, -x.y, x.x) * b.x + vec3(y.x, 0.0, -y.y) * b.y + vec3(z.x, -z.y, 0.0) * b.z));
}

void fragment() {
	if (cut_away(wp, cut_at.y, 1.6, 1.0, FRAGCOORD.xy, IN_SHADOW_PASS)) { discard; }
	vec3 n = normalize(wn);
	vec3 b = pow(abs(n), vec3(4.0));
	b /= b.x + b.y + b.z;
	float big = trin(noise, wp * 0.07, b).r;
	float mid = trin(noise, wp * 0.33 + 0.4, b).r;
	vec3 a = tri(rock_a, wp * 0.3, b);
	a = mix(a, tri(rock_a, wp * 1.1 + 0.3, b), 0.4);
	float lum = dot(a, vec3(0.33));
	a = mix(vec3(lum), a, 0.6) * tint * mix(0.55, 1.25, big);
	a *= mix(vec3(1.0), vec3(1.2, 0.86, 0.6), smoothstep(0.55, 0.75, mid) * 0.6);      // rust
	// water running down the walls: narrow in the flat, long in the height
	float run = texture(noise, vec2((wp.x + wp.z) * 0.55, wp.y * 0.05)).r;
	float film = smoothstep(0.5, 0.68, run * 0.65 + big * 0.35) * wet;
	vec3 nn = bump(rock_n, wp * 0.3, b, n, 0.85);
	nn = normalize(mix(nn, bump(rock_n, wp * 1.1 + 0.3, b, nn, 0.6), 0.6));
	float rough = mix(0.82, 0.24, film);
	a *= mix(1.0, 0.6, film);
	if (drip > 0.0) {
		float band = texture(noise, vec2(wp.y * 0.9, (wp.x + wp.z) * 0.04)).r;
		vec3 lime = mix(vec3(0.13, 0.102, 0.075), vec3(0.235, 0.198, 0.152), smoothstep(0.3, 0.7, band * 0.5 + mid * 0.5)) * mix(0.5, 1.5, lum * 2.2) * pale;
		a = mix(a, lime, drip * 0.75 * root);
		rough = mix(rough, mix(0.42, 0.16, wet * run * 1.4), drip);
		nn = normalize(mix(nn, n, 0.4 * drip * root));
	}
	float up = smoothstep(0.72, 0.92, n.y + (mid - 0.5) * 0.25) * (1.0 - drip);
	float low = 1.0 - smoothstep(0.02, 0.4, wp.y);
	float silt = up * low * smoothstep(0.3, 0.6, big + mid * 0.35);
	a = mix(a, texture(silt_a, wp.xz * 0.45).rgb * vec3(0.36, 0.33, 0.29), silt * 0.85);
	nn = mix(nn, bump(silt_n, wp * 0.45, vec3(0.0, 1.0, 0.0), n, 0.9), silt);
	rough = mix(rough, 0.55, silt);
	float pool = up * low * smoothstep(0.6, 0.72, texture(noise, wp.xz * 0.055 + 0.21).r * 0.75 + (0.02 - wp.y) * 2.2 + mid * 0.2) * step(0.3, wet);
	a = mix(a, a * 0.42, smoothstep(0.0, 0.5, pool));      // the rim is dark and damp before the water stands
	rough = mix(rough, 0.07, pool);
	nn = normalize(mix(nn, vec3(0.0, 1.0, 0.0), pool * 0.97));
	ALBEDO = a;
	ROUGHNESS = rough;
	SPECULAR = mix(0.4, 0.6, max(film, pool));
	AO = mix(0.5, 1.0, smoothstep(0.1, 0.4, lum));
	NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz);
}

