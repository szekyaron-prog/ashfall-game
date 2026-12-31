shader_type spatial;
// Weathered ship timber: planks laid out in object space, so any box or lofted hull works without UVs.
render_mode cull_disabled;
#include "res://shaders/cut.gdshaderinc"
uniform sampler2D noise : repeat_enable, filter_linear_mipmap_anisotropic;
uniform int axis = 2;            // the way the boards run: 0 x, 1 y, 2 z
uniform float board = 0.24;      // board width in metres
uniform float run = 3.2;         // board length
uniform vec3 wood_a : source_color = vec3(0.20, 0.12, 0.07);
uniform vec3 wood_b : source_color = vec3(0.09, 0.055, 0.035);
uniform float wet = 0.4;
uniform float moss = 0.0;
varying vec3 op;
varying vec3 on;
varying vec3 wp;

void vertex() {
	op = VERTEX;
	on = NORMAL;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }

float height_at(vec2 q, out float id) {
	float row = floor(q.y / board);
	float shift = hash(vec2(row, 3.0)) * run;
	float col = floor((q.x + shift) / run);
	id = hash(vec2(row, col));
	float fy = fract(q.y / board);
	float fx = fract((q.x + shift) / run);
	float edge = smoothstep(0.0, 0.07, fy) * smoothstep(0.0, 0.07, 1.0 - fy);
	edge *= smoothstep(0.0, 0.006, fx) * smoothstep(0.0, 0.006, 1.0 - fx);
	float grain = texture(noise, vec2(q.x * 0.16 + id * 7.0, q.y * 2.3 + id * 3.0)).r;
	return edge * (0.62 + 0.38 * grain);
}

void fragment() {
	if (cut_away(wp, cut_at.y, 1.0, 0.42, FRAGCOORD.xy, IN_SHADOW_PASS)) { discard; }
	vec3 a = abs(on);
	vec2 q;
	if (axis == 0) { q = a.y > a.z ? vec2(op.x, op.z) : vec2(op.x, op.y); if (a.x > 0.8) q = vec2(op.z, op.y); }
	else if (axis == 1) { q = a.x > a.z ? vec2(op.y, op.z) : vec2(op.y, op.x); if (a.y > 0.8) q = vec2(op.x, op.z); }
	else { q = a.y > a.x ? vec2(op.z, op.x) : vec2(op.z, op.y); if (a.z > 0.8) q = vec2(op.x, op.y); }
	float id;
	float h = height_at(q, id);
	float e = 0.006;
	float i2;
	float hx = height_at(q + vec2(e * 3.0, 0.0), i2) - h;
	float hy = height_at(q + vec2(0.0, e), i2) - h;
	float stain = texture(noise, wp.xz * 0.11 + wp.y * 0.07).r;
	vec3 col = mix(wood_b, wood_a, clamp(h * 0.75 + (id - 0.5) * 0.6 + (stain - 0.5) * 0.7, 0.0, 1.0));
	col *= mix(0.25, 1.0, smoothstep(0.02, 0.5, h));
	float m = moss * smoothstep(0.45, 0.62, texture(noise, wp.xz * 0.35 + wp.yy * 0.2).r);
	col = mix(col, vec3(0.055, 0.085, 0.03), m);
	ALBEDO = col;
	float w = wet * smoothstep(0.35, 0.6, stain);
	ROUGHNESS = mix(0.82, 0.24, w * (1.0 - m));
	SPECULAR = 0.4;
	vec3 t = normalize(dFdx(VERTEX));
	vec3 bt = normalize(cross(NORMAL, t));
	NORMAL = normalize(NORMAL - (t * hx * 0.5 + bt * hy) * 0.55);
	AO = mix(0.35, 1.0, smoothstep(0.0, 0.35, h));
	AO_LIGHT_AFFECT = 0.6;
}
