shader_type spatial;
// Boughs, twigs and flowers cut from a picture sheet: wind, dark insides, colour that varies from plant to plant.
render_mode cull_disabled;
#include "res://shaders/cut.gdshaderinc"
uniform sampler2D card : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D card_n : hint_normal, repeat_disable, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(0.5, 0.55, 0.45);
uniform vec3 dry : source_color = vec3(0.42, 0.33, 0.2);
uniform float dryness = 0.3;
uniform float sway = 0.05;
uniform float glow = 0.2;
uniform float up = 0.35;
uniform float reach = 2.0;      // how far out the boughs are in full light, in metres
uniform float bumpy = 0.0;
uniform float cut = 0.42;
varying float vary;
varying float shade;
varying float wet;
varying vec3 wp;
varying flat float foot;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vary = fract(sin(dot(o.xz, vec2(12.9, 78.2))) * 43758.5);
	float out_ = length(VERTEX.xz);
	shade = mix(0.22, 1.0, smoothstep(0.1, 1.0, out_ / reach));
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wet = fract(sin(dot(floor(w * 1.7), vec3(7.1, 3.7, 5.3))) * 917.3);
	float t = TIME * 0.9 + o.x * 0.4 + o.z * 0.3;
	vec3 d = vec3(sin(t + w.y * 0.3) + 0.45 * sin(t * 2.6 + w.x * 1.3), 0.4 * sin(t * 1.7 + w.z), cos(t * 0.8 + w.y * 0.3)) * sway * clamp(out_ / reach, 0.0, 1.4);
	VERTEX += (inverse(MODEL_MATRIX) * vec4(d, 0.0)).xyz;
	wp = w;
	foot = o.y;
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), up));
}

void fragment() {
	if (cut_away(wp, foot, 0.9, 1.0, FRAGCOORD.xy, IN_SHADOW_PASS)) { discard; }
	vec4 c = texture(card, UV);
	vec3 col = mix(vec3(dot(c.rgb, vec3(0.33))), c.rgb, 0.62) * mix(tint, dry, dryness * vary) * mix(0.7, 1.2, vary) * mix(0.85, 1.12, wet);
	ALBEDO = col * shade;
	if (bumpy > 0.0) {
		NORMAL_MAP = texture(card_n, UV).rgb;
		NORMAL_MAP_DEPTH = bumpy;
	}
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	vec2 texels = vec2(textureSize(card, 0)) * max(abs(dFdx(UV)), abs(dFdy(UV)));
	float mip = max(0.0, log2(max(max(texels.x, texels.y), 0.0001)));
	ALPHA = clamp(c.a * (1.0 + mip * 0.3), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = cut;
	AO = shade;
	AO_LIGHT_AFFECT = 0.6;
	ROUGHNESS = 0.62;
	SPECULAR = 0.25;
	BACKLIGHT = col * glow * shade;
}
