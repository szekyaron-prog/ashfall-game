shader_type spatial;
// A shepherd's coat drawn in shells (see fur.gdshader): black saddle, tan legs, dark face. Rest positions come in the UVs.
render_mode cull_disabled, depth_draw_opaque;
uniform float shell = 0.0;          // 0 skin, 1 fur tips
uniform float len = 0.034;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying vec3 rest;

void vertex() {
	rest = vec3(UV.x, 1.0 - UV.y, UV2.x);
	float f = -rest.y;
	float face = smoothstep(0.28, 0.38, f) * smoothstep(0.6, 0.66, rest.z);
	float ear = smoothstep(0.765, 0.79, rest.z);
	float leg = 1.0 - smoothstep(0.1, 0.36, rest.z) * step(-0.44, f);
	float tail = smoothstep(0.41, 0.47, -f);
	float ruff = smoothstep(0.1, 0.24, f) * (1.0 - smoothstep(0.26, 0.36, f)) * smoothstep(0.36, 0.46, rest.z);
	float l = len * mix(1.0, 0.16, max(max(face, ear), leg * (1.0 - tail))) * (1.0 + 0.6 * ruff + 0.7 * tail);
	vec3 comb = normalize(vec3(0.0, -0.7, -0.7));      // down and back; the dog faces +Z
	VERTEX += (NORMAL + comb * shell * 1.1) * l * shell;
}

float hash(vec3 p) { return fract(sin(dot(p, vec3(17.1, 113.5, 71.7))) * 43758.5); }

void fragment() {
	vec3 q = rest * vec3(330.0, 170.0, 260.0);
	float h = hash(floor(q));
	float clump = texture(noise, rest.xy * 5.0 + rest.z * 2.7).r;
	float clump2 = texture(noise, rest.zy * 12.0 + rest.x).r;
	vec3 e = fract(q) - 0.5;
	if (shell > 0.001 && (h * 0.55 + clump * 0.35 + clump2 * 0.35 < shell * 1.02 || dot(e, e) > mix(0.55, 0.08, shell))) { discard; }
	float f = -rest.y;
	float edge = (clump - 0.5) * 0.12;
	float saddle = smoothstep(0.42, 0.52, rest.z + edge) * (1.0 - smoothstep(0.24, 0.36, f + edge));
	float mask = max(smoothstep(0.45, 0.52, f + edge * 0.3), smoothstep(0.78, 0.8, rest.z));
	vec3 col = mix(vec3(0.060, 0.030, 0.012), vec3(0.105, 0.064, 0.030), clump2);
	col = mix(col, vec3(0.009, 0.008, 0.007), clamp(saddle + mask * 0.85, 0.0, 1.0));
	ALBEDO = col * mix(0.35, 1.0, shell) * mix(0.7, 1.25, h);
	ROUGHNESS = 0.72;
	SPECULAR = 0.3;
	AO = mix(0.4, 1.0, shell);
	AO_LIGHT_AFFECT = 0.7;
}
