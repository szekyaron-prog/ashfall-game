shader_type spatial;
// Sailcloth: soft light through the weave, a painted emblem, salt stains and rips.
render_mode cull_disabled;
uniform sampler2D emblem : source_color, filter_linear_mipmap;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec3 cloth : source_color = vec3(0.42, 0.37, 0.29);
uniform float torn = 0.25;
uniform float wind = 1.0;

void vertex() {
	float sag = sin(UV.x * PI) * sin(UV.y * PI * 0.9 + 0.2);
	VERTEX.z += sag * 0.14 * sin(TIME * 2.3 + UV.x * 4.0 + UV.y * 3.0) * wind;
	VERTEX.x += 0.05 * sin(TIME * 3.7 + UV.y * 6.0) * UV.y * wind;
}

void fragment() {
	float n = texture(noise, UV * vec2(1.7, 1.3)).r;
	float weave = 0.93 + 0.07 * sin(UV.y * 900.0) * sin(UV.x * 900.0);
	float seam = smoothstep(0.0, 0.012, abs(fract(UV.x * 7.0) - 0.5) - 0.485);
	vec3 col = cloth * (0.62 + 0.6 * n) * weave * (1.0 - seam * 0.35);
	vec4 em = texture(emblem, UV);
	col = mix(col, em.rgb * (0.6 + 0.5 * n), em.a * smoothstep(0.2, 0.42, n));
	ALBEDO = col;
	ROUGHNESS = 0.95;
	BACKLIGHT = col * 0.7;
	float edge = min(min(UV.x, 1.0 - UV.x), 1.0 - UV.y);
	float rip = texture(noise, UV * vec2(3.1, 0.8) + 0.37).r;
	ALPHA = step(torn * (0.62 - edge * 1.6), rip) ;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
