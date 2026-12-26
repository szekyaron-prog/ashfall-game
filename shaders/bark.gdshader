shader_type spatial;
// Bark that varies from tree to tree, darkens when wet and grows moss on upward and shaded sides.
#include "res://shaders/cut.gdshaderinc"
uniform sampler2D albedo_t : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_t : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_t : repeat_enable, filter_linear_mipmap;
uniform sampler2D moss_t : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(0.42, 0.36, 0.31);
uniform float moss = 0.6;
uniform float scale = 1.0;
varying vec3 wn;
varying vec3 wp;
varying float vary;

void vertex() {
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vary = fract(sin(dot(MODEL_MATRIX[3].xz, vec2(12.9, 78.2))) * 43758.5);
}

void fragment() {
	if (cut_away(wp, MODEL_MATRIX[3].y, 2.4, 1.0, FRAGCOORD.xy, IN_SHADOW_PASS)) { discard; }
	vec2 uv = UV * scale;
	vec3 a = texture(albedo_t, uv).rgb;
	a = mix(vec3(dot(a, vec3(0.33))), a, 0.65) * tint * mix(0.6, 1.25, vary);
	vec3 orm = texture(orm_t, uv).rgb;
	float n = texture(noise, wp.xz * 0.21 + wp.y * vec2(0.07, 0.11)).r * 0.7 + texture(noise, uv * 0.8).r * 0.3;
	float low = 1.0 - smoothstep(0.3, 5.5, wp.y - MODEL_MATRIX[3].y);
	float m = clamp(wn.y * 0.9 + 0.12 + low * 0.5 + wn.z * 0.15, 0.0, 1.0) * moss;
	m = smoothstep(0.42, 0.62, m * 0.8 + n * 0.55);
	vec3 an = abs(wn);
	vec2 mu = an.y > max(an.x, an.z) ? wp.xz : (an.x > an.z ? wp.zy : wp.xy);
	vec3 mo = texture(moss_t, mu * 0.8).rgb;
	mo = mix(vec3(dot(mo, vec3(0.3, 0.59, 0.11))), mo, 0.55) * vec3(0.72, 0.68, 0.6);      // old moss, not spring
	mo = mix(vec3(dot(mo, vec3(0.33))), mo, 0.7) * vec3(0.4, 0.42, 0.27);
	ALBEDO = mix(a, mo, m) * mix(0.55, 1.0, orm.r);
	NORMAL_MAP = texture(normal_t, uv).rgb;
	NORMAL_MAP_DEPTH = mix(1.7, 0.6, m);
	ROUGHNESS = mix(clamp(orm.g * 0.82, 0.0, 1.0), 0.95, m);
	SPECULAR = 0.3;
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.5;
}