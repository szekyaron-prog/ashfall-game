shader_type spatial;
// Shell fur: the same skin drawn in layers, each a little further out and a little thinner.
render_mode cull_disabled, depth_draw_opaque;
uniform float shell = 0.0;          // 0 skin, 1 fur tips
uniform float len = 0.13;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D fur_a : source_color, repeat_enable, filter_linear_mipmap;
uniform vec3 root : source_color = vec3(0.05, 0.03, 0.018);
uniform vec3 tip : source_color = vec3(0.34, 0.225, 0.135);
uniform float wet = 0.4;
uniform float blood = 0.0;
varying vec3 rest;

void vertex() {
	rest = vec3(UV.x, 1.0 - UV.y, UV2.x);
	float face = smoothstep(-1.45, -1.85, rest.y);
	float paw = 1.0 - smoothstep(0.1, 0.35, rest.z);
	float mane = smoothstep(0.1, -0.7, rest.y) * smoothstep(1.2, 1.6, rest.z);
	float l = len * mix(1.0, 0.18, max(face, paw)) * (1.0 + mane * 0.9);
	vec3 comb = normalize(vec3(0.0, -0.75, -0.65));
	VERTEX += (NORMAL + comb * shell * 1.1) * l * shell;
}

float hash(vec3 p) { return fract(sin(dot(p, vec3(17.1, 113.5, 71.7))) * 43758.5); }

void fragment() {
	// strands: cells in rest space, stretched along the lie of the hair
	vec3 q = rest * vec3(120.0, 62.0, 100.0);
	vec3 c = floor(q);
	float h = hash(c);
	float clump = texture(noise, rest.xy * 1.7 + rest.z * 0.9).r;
	float clump2 = texture(noise, rest.zy * 4.3 + rest.x).r;
	float height = h * 0.55 + clump * 0.35 + clump2 * 0.35;
	vec3 f = fract(q) - 0.5;
	float r = dot(f, f);
	if (shell > 0.001 && (height < shell * 1.02 || r > mix(0.55, 0.06, shell))) { discard; }
	vec3 col = mix(root, tip * mix(0.55, 1.4, clump), pow(shell, 1.2) * 0.9 + 0.1);
	col *= mix(0.75, 1.25, h);
	float g = blood * smoothstep(0.52, 0.66, texture(noise, rest.xy * 0.9 + rest.zz * 0.4).r);
	col = mix(col, vec3(0.10, 0.006, 0.004), g);
	ALBEDO = col;
	ROUGHNESS = mix(0.8, 0.38, max(wet * clump2, g));
	SPECULAR = 0.35;
	AO = mix(0.35, 1.0, shell);
	AO_LIGHT_AFFECT = 0.7;
}