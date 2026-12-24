shader_type spatial;
// Dark hair on cards: white strands on black are what is drawn.
render_mode cull_disabled;
uniform sampler2D card : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tint : source_color = vec3(0.07, 0.055, 0.045);

void fragment() {
	float a = texture(card, UV).r;
	ALBEDO = tint * mix(0.6, 1.4, a);
	ALPHA = clamp(a * 1.6, 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.35;
	ROUGHNESS = 0.6;
}