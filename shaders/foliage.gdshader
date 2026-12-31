shader_type spatial;
// Leaves, needles, ferns and grass on alpha cards: wind, colour variety and light through the leaf.
render_mode cull_disabled;
#include "res://shaders/cut.gdshaderinc"
uniform sampler2D card : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(0.5, 0.55, 0.45);
uniform vec3 dry : source_color = vec3(0.42, 0.33, 0.2);
uniform float dryness = 0.25;
uniform float sway = 0.12;
uniform float glow = 0.35;
uniform float up = 0.45;
varying float vary;
varying vec3 wp;
varying flat float foot;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vary = fract(sin(dot(o.xz, vec2(12.9, 78.2))) * 43758.5);
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = clamp(VERTEX.y * 0.25, 0.0, 1.0);
	float tip = 1.0 - UV.y;
	float t = TIME * 1.1 + o.x * 0.4 + o.z * 0.3;
	vec3 d = vec3(sin(t + w.y * 0.35) + 0.4 * sin(t * 2.7 + w.x * 1.7), 0.3 * sin(t * 1.9 + w.z), cos(t * 0.8 + w.y * 0.3)) * sway * (h * 0.5 + tip * tip * 0.6);
	VERTEX += (inverse(MODEL_MATRIX) * vec4(d, 0.0)).xyz;
	wp = w;
	foot = o.y;
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), up));
}

void fragment() {
	if (cut_away(wp, foot, 0.9, 1.0, FRAGCOORD.xy, IN_SHADOW_PASS)) { discard; }
	vec4 c = texture(card, UV);
	vec3 col = mix(vec3(dot(c.rgb, vec3(0.33))), c.rgb, 0.7) * mix(tint, dry, dryness * vary) * mix(0.7, 1.2, vary);
	ALBEDO = col * mix(0.55, 1.0, 1.0 - UV.y);
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	vec2 texels = vec2(textureSize(card, 0)) * max(abs(dFdx(UV)), abs(dFdy(UV)));
	float mip = max(0.0, log2(max(max(texels.x, texels.y), 0.0001)));
	ALPHA = clamp(c.a * (1.0 + mip * 0.28), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ROUGHNESS = 0.72;
	SPECULAR = 0.25;
	BACKLIGHT = col * glow;
}