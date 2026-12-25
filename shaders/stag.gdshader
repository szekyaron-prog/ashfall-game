shader_type spatial;
// The Stag's hide. Vertex colour: r what tears when the belly bursts, g the swollen part.
render_mode cull_disabled;
uniform sampler2D skin_c : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D skin_n : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D skin_r : filter_linear_mipmap;      // r shade in the folds, g roughness
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(0.62, 0.58, 0.56);
uniform float swell = 0.0;      // metres
uniform float stir = 0.0;       // what is inside, moving
uniform float torn = 0.0;       // 0 whole, 1 burst
uniform float blood = 0.0;
uniform float eyes = 0.0;       // the head only
varying vec4 mask;

void vertex() {
	mask = COLOR;
	float t = TIME;
	vec3 q = normalize(VERTEX - vec3(0.0, 1.6, 0.0));
	// a knee, a hand: two slow shapes that go round under the skin
	vec3 a = normalize(vec3(sin(t * 0.9), -0.7 + 0.3 * sin(t * 1.7), cos(t * 0.7)));
	vec3 b = normalize(vec3(cos(t * 1.3 + 2.0), -0.6 + 0.3 * sin(t * 1.1), sin(t * 0.8 + 1.0)));
	float k = pow(max(0.0, dot(q, a)), 22.0) + 0.8 * pow(max(0.0, dot(q, b)), 30.0);
	VERTEX += NORMAL * COLOR.g * (swell + stir * k * 0.11);
}

void fragment() {
	vec2 uv = UV;
	vec3 c = texture(skin_c, uv).rgb;
	vec2 ar = texture(skin_r, uv).rg;
	float n = texture(noise, uv * 7.0).r;
	float n2 = texture(noise, uv * 23.0).r;
	float edge = mask.r + (n - 0.5) * 0.5 + (n2 - 0.5) * 0.22;
	float cut = mix(1.6, 0.36, torn);
	if (edge > cut) { discard; }
	float rim = smoothstep(cut - 0.3, cut - 0.02, edge) * step(0.02, torn);
	// stretched thin: veins, and a little light through it
	float veins = smoothstep(0.075, 0.0, abs(texture(noise, uv * 2.3).r - 0.5)) * mask.g;
	vec3 col = c * tint;
	col = mix(col, col * vec3(1.12, 0.72, 0.66) + vec3(0.012, 0.0, 0.0), mask.g * 0.75);
	col = mix(col, vec3(0.045, 0.012, 0.022), veins * 0.6);
	float wet = blood * smoothstep(0.5, 0.64, texture(noise, uv * 1.6 + 0.3).r);
	wet = max(wet, max(rim, torn * smoothstep(0.02, 0.3, mask.r) * smoothstep(0.35, 0.6, n)));
	col = mix(col, vec3(0.09, 0.005, 0.004), wet * 0.9);
	if (!FRONT_FACING) { col = vec3(0.11, 0.012, 0.01) * mix(0.6, 1.3, n); wet = 1.0; }
	ALBEDO = col;
	NORMAL_MAP = texture(skin_n, uv).rgb;
	NORMAL_MAP_DEPTH = 1.2;
	ROUGHNESS = mix(clamp(ar.g * 1.05, 0.3, 1.0) - mask.g * 0.12, 0.2, wet);
	SPECULAR = 0.45;
	AO = ar.r;
	AO_LIGHT_AFFECT = 0.5;
	BACKLIGHT = vec3(0.07, 0.014, 0.008) * mask.g * (1.0 - wet);
	float eye = step(uv.x, 0.12) * step(0.56, uv.y) * step(uv.y, 0.75);
	EMISSION = vec3(0.75, 0.82, 0.62) * eye * eyes;
}