shader_type sky;
// What the dice reflect: a dark room, a warm hearth on the left, a cold window behind, candles.

void sky() {
	vec3 d = EYEDIR;
	vec3 c = mix(vec3(0.012, 0.010, 0.014), vec3(0.045, 0.04, 0.06), smoothstep(-0.2, 1.0, d.y));
	float hearth = smoothstep(0.80, 0.97, dot(d, normalize(vec3(-0.85, 0.75, 0.55))));
	c += vec3(3.2, 1.9, 0.95) * hearth;
	vec3 w = normalize(vec3(0.55, 0.7, -0.75));
	vec3 side = normalize(cross(w, vec3(0, 1, 0)));
	vec3 up = cross(side, w);
	float a = dot(d, side);
	float b = dot(d, up);
	float pane = step(0.0, dot(d, w)) * smoothstep(0.30, 0.26, abs(a)) * smoothstep(0.42, 0.38, abs(b));
	pane *= smoothstep(0.015, 0.03, abs(a)) * smoothstep(0.015, 0.03, abs(abs(b) - 0.13));
	c += vec3(0.75, 1.0, 1.7) * pane;
	for (int i = 0; i < 5; i++) {
		float t = float(i) * 1.35 + 0.4;
		vec3 p = normalize(vec3(cos(t), 0.28 + 0.1 * sin(t * 3.0), sin(t)));
		c += vec3(5.0, 2.8, 1.1) * smoothstep(0.994, 0.999, dot(d, p));
	}
	COLOR = c;
}
