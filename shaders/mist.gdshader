shader_type fog;
// Fog that lies on the ground, fills the hollows and drifts in banks between the trees.
uniform sampler2D ground : filter_linear, repeat_disable;   // height of the land in metres
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec4 rect = vec4(0.0, 0.0, 1.0, 1.0);               // x, z, width, depth of the land
uniform vec3 col : source_color = vec3(0.6, 0.7, 0.7);
uniform float thick = 0.12;
uniform float depth = 1.6;                                   // how high the banks stand
uniform float drift = 1.0;
uniform float glow = 0.0;

void fog() {
	vec2 uv = (WORLD_POSITION.xz - rect.xy) / rect.zw;
	float h = WORLD_POSITION.y - textureLod(ground, uv, 0.0).r;
	float t = TIME * 0.008 * drift;
	float a = textureLod(noise, WORLD_POSITION.xz * 0.011 + vec2(t, t * 0.6) + h * 0.006, 0.0).r;
	float b = textureLod(noise, WORLD_POSITION.xz * 0.037 + vec2(-t * 1.9, t * 1.3) + h * 0.03, 0.0).r;
	float n = a * 0.68 + b * 0.32;
	float bank = smoothstep(0.38, 0.66, n);
	float tall = depth * mix(0.35, 2.3, bank);
	float d = exp(-max(h, 0.0) / tall) * mix(0.22, 1.0, bank);
	d *= smoothstep(0.0, 0.04, uv.x) * smoothstep(1.0, 0.96, uv.x) * smoothstep(0.0, 0.04, uv.y) * smoothstep(1.0, 0.94, uv.y);
	DENSITY = d * thick;
	ALBEDO = col;
	EMISSION = col * glow * d;
}
