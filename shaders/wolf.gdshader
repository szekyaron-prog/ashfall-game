shader_type spatial;
// A wolf's winter coat drawn in shells (see fur.gdshader): dark along the back, ash grey below, thin where it is hungry.
// Rest positions come in the UVs.
render_mode cull_disabled, depth_draw_opaque;
uniform float shell = 0.0;          // 0 skin, 1 fur tips
uniform float len = 0.05;
uniform float bare = 0.0;           // 1 when there are no shells over the skin (simple graphics): it is the coat then
uniform float shade = 1.0;          // no two of a pack have quite the same coat
uniform float blood = 0.0;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying vec3 rest;

void vertex() {
	rest = vec3(UV.x, 1.0 - UV.y, UV2.x);
	float f = -rest.y;
	float face = smoothstep(0.46, 0.58, f) * smoothstep(0.7, 0.76, rest.z);
	float ear = smoothstep(0.93, 0.955, rest.z);
	float leg = 1.0 - smoothstep(0.16, 0.44, rest.z) * step(-0.56, f);
	float tail = smoothstep(0.52, 0.58, -f);
	float ruff = smoothstep(0.12, 0.3, f) * (1.0 - smoothstep(0.42, 0.54, f)) * smoothstep(0.45, 0.6, rest.z);
	float l = len * mix(1.0, 0.045, max(max(face, ear), leg * (1.0 - tail))) * (1.0 + 0.9 * ruff + 0.7 * tail);
	vec3 comb = normalize(vec3(0.0, -0.7, -0.8));      // down and back; the wolf faces +Z
	VERTEX += (NORMAL + comb * shell * 1.1) * l * shell;
}

float hash(vec3 p) { return fract(sin(dot(p, vec3(17.1, 113.5, 71.7))) * 43758.5); }

void fragment() {
	vec3 q = rest * vec3(260.0, 130.0, 210.0);
	float h = hash(floor(q));
	float clump = texture(noise, rest.xy * 4.0 + rest.z * 2.7).r;
	float clump2 = texture(noise, rest.zy * 10.0 + rest.x).r;
	vec3 e = fract(q) - 0.5;
	if (shell > 0.001 && (h * 0.5 + clump * 0.4 + clump2 * 0.38 < shell * 1.02 || dot(e, e) > mix(0.55, 0.08, shell))) { discard; }
	float f = -rest.y;
	float edge = (clump - 0.5) * 0.16;
	float back = smoothstep(0.60, 0.76, rest.z + edge) * (1.0 - smoothstep(0.42, 0.52, f + edge * 0.5));
	float brow = smoothstep(0.865, 0.895, rest.z + edge * 0.3) * smoothstep(0.4, 0.5, f);
	float cheek = (1.0 - smoothstep(0.80, 0.84, rest.z)) * smoothstep(0.42, 0.5, f);
	vec3 col = mix(vec3(0.21, 0.194, 0.172), vec3(0.40, 0.372, 0.33), clump2);
	col = mix(col, vec3(0.095, 0.088, 0.083), clamp(back * 0.85 + brow * 0.6, 0.0, 1.0));
	col = mix(col, vec3(0.5, 0.465, 0.41), cheek * 0.55);
	col = mix(col, vec3(0.11, 0.084, 0.06), (1.0 - smoothstep(0.02, 0.3, rest.z)) * 0.7);      // mud up the legs
	float wound = smoothstep(1.0 - blood * 0.75, 1.0 - blood * 0.75 + 0.12, clump * 0.6 + clump2 * 0.5);
	float muzzle = smoothstep(0.62, 0.72, f) * 0.35;       // it has eaten, not long ago
	float red = max(wound * step(0.001, blood), muzzle * smoothstep(0.35, 0.6, clump2));
	col = mix(col * shade, vec3(0.11, 0.010, 0.008), red);
	ALBEDO = col * mix(0.36, 0.9, max(shell, bare * 0.45)) * mix(0.65, 1.25, h);
	ROUGHNESS = mix(0.78, 0.3, red);
	SPECULAR = 0.3;
	AO = mix(0.65, 1.0, max(shell, bare));
	AO_LIGHT_AFFECT = 0.7;
}
