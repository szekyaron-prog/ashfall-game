shader_type spatial;
// Everything cut, split or laid by hand in the village. Vertex colour carries the piece's own shade, alpha how sheltered it is.
render_mode cull_disabled;
#include "res://shaders/cut.gdshaderinc"
uniform sampler2D albedo_t : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_t : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rough_t : repeat_enable, filter_linear_mipmap;
uniform sampler2D moss_t : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(1.0);
uniform float grey = 0.3;
uniform float moss = 0.4;
uniform float wet = 0.5;
uniform float rough = 1.0;
uniform float scale = 1.0;
uniform float bump = 1.2;
varying vec3 wn;
varying vec3 wp;

void vertex() {
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (cut_away(wp, cut_at.y, 1.0, 0.42, FRAGCOORD.xy, IN_SHADOW_PASS)) { discard; }
	vec2 uv = UV * scale;
	vec3 a = texture(albedo_t, uv).rgb;
	a = mix(a, vec3(dot(a, vec3(0.33))), grey) * tint * COLOR.rgb * 1.6;
	float n = texture(noise, wp.xz * 0.23 + wp.y * vec2(0.13, 0.19)).r;
	float f = texture(noise, wp.xz * 1.3 + wp.y * vec2(0.9, 0.7)).r;
	float ao = COLOR.a;
	// rain runs down from the eaves; the foot of a wall drinks from the ground
	float foot = 1.0 - smoothstep(0.1, 1.1, wp.y - MODEL_MATRIX[3].y + (n - 0.5) * 0.9);
	float w = wet * clamp(smoothstep(0.42, 0.62, n) * 0.8 + foot * 0.7, 0.0, 1.0);
	a *= mix(1.0, 0.55, w);
	float up = clamp(wn.y, 0.0, 1.0);
	float m = moss * smoothstep(0.5, 0.68, n * 0.62 + f * 0.34 + up * 0.16 + foot * 0.16);
	vec3 mo = texture(moss_t, wp.xz * 0.9 + wp.y * 0.7).rgb * vec3(0.33, 0.37, 0.21);
	a = mix(a, mo, m);
	ALBEDO = a * mix(0.55, 1.0, ao);
	NORMAL_MAP = texture(normal_t, uv).rgb;
	NORMAL_MAP_DEPTH = bump * (1.0 - m * 0.6);
	float r = texture(rough_t, uv).r * rough;
	ROUGHNESS = clamp(mix(mix(r, 0.36, w * (0.4 + 0.6 * up)), 0.95, m), 0.05, 1.0);
	SPECULAR = 0.4;
	AO = mix(0.4, 1.0, ao);
	AO_LIGHT_AFFECT = 0.35;
}
