// A still picture of a place, brought to life with its depth: slow drift, banks of fog
// that pass behind what is near and in front of what is far, and fires that flicker.
shader_type canvas_item;
uniform sampler2D pic : filter_linear;
uniform sampler2D depth : filter_linear;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec2 par = vec2(0.0);
uniform float push = 0.0;
uniform float dim = 1.0;
uniform float fog = 1.0;
uniform vec3 fog_col : source_color = vec3(0.36, 0.45, 0.54);
uniform bool live = false;   // a film already moves: only dim it

float n(vec2 p) { return textureLod(noise, p, 0.0).r; }

float bank(vec2 uv, float d, float z, float speed, float seed, float base, float tall) {
	vec2 q = uv * vec2(0.55, 1.15) * (1.0 + z) + vec2(TIME * speed + seed, seed * 0.7 - TIME * speed * 0.12);
	float v = n(q) * 0.65 + n(q * 2.3 + vec2(-TIME * speed * 0.9, 0.3)) * 0.35;
	v = smoothstep(0.36, 0.78, v);
	float band = smoothstep(base - tall, base, uv.y) * (1.0 - smoothstep(base + tall * 0.8, base + tall * 2.2, uv.y));
	return v * band * smoothstep(z - 0.03, z + 0.12, d);
}

void fragment() {
	if (live) {
		COLOR = vec4(texture(pic, UV).rgb * dim, 1.0);
	} else {
		vec2 sway = vec2(sin(TIME * 0.071), sin(TIME * 0.053 + 1.0) * 0.5) * 0.35 + par * vec2(1.0, 0.7);
		float zoom = (1.0 / 1.15) * (1.0 - push * 0.07);
		vec2 uv = 0.5 + (UV - 0.5) * zoom;
		vec2 p = uv;
		for (int i = 0; i < 3; i++) {
			p = uv + sway * 0.034 * (0.75 - texture(depth, p).r);
		}
		float d = texture(depth, p).r;
		vec3 c = texture(pic, p).rgb;
		// fire and windows
		float warm = smoothstep(0.06, 0.34, c.r - c.b);
		float fl = n(vec2(TIME * 0.21, p.x * 1.7)) * 0.6 + n(vec2(TIME * 0.83, p.y * 1.3 + 0.4)) * 0.4;
		c *= 1.0 + warm * (fl - 0.42) * 1.1;
		float f = bank(uv, d, 0.62, 0.0065, 0.13, 0.50, 0.22) * 0.75;
		f = 1.0 - (1.0 - f) * (1.0 - bank(uv, d, 0.44, 0.010, 0.57, 0.63, 0.17) * 0.5);
		f = 1.0 - (1.0 - f) * (1.0 - bank(uv, d, 0.25, 0.016, 0.31, 0.86, 0.17) * 0.42);
		f *= fog;
		c = mix(c, fog_col * (0.55 + 0.6 * dot(c, vec3(0.4)) + warm * vec3(0.5, 0.25, 0.08)), f);
		COLOR = vec4(c * dim, 1.0);
	}
}
