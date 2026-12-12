shader_type spatial;
// Castle masonry without textures: world-space ashlar blocks (walls) or flagstones (floor),
// with mortar joints, per-stone colour, grime, chips and a bumped normal.
// mode 0 = wall blocks (running bond), 1 = floor flagstones, 2 = rough pillar stone.

uniform int mode = 0;
uniform vec3 stone_a : source_color = vec3(0.23, 0.21, 0.2);
uniform vec3 stone_b : source_color = vec3(0.13, 0.12, 0.12);
uniform vec3 mortar_col : source_color = vec3(0.06, 0.055, 0.05);
uniform vec2 block = vec2(0.9, 0.45);
uniform float mortar = 0.035;
uniform float bump = 1.0;
uniform float moss = 0.0;
uniform float wet = 0.0;

varying vec3 wpos;
varying vec3 wnrm;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1, 0)), u.x), mix(hash12(i + vec2(0, 1)), hash12(i + vec2(1, 1)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(17.1, 9.3);
		a *= 0.5;
	}
	return v;
}

// returns: x = distance to joint (0 at mortar), y = stone id, zw = local uv
vec4 masonry(vec2 p) {
	vec2 b = block;
	if (mode == 1) {
		// flagstones: rows of varying width
		float row = floor(p.y / b.y);
		float w = b.x * (0.7 + 0.6 * hash12(vec2(row, 3.0)));
		p.x += hash12(vec2(row, 7.0)) * w;
		float col = floor(p.x / w);
		vec2 l = vec2(fract(p.x / w) * w, fract(p.y / b.y) * b.y);
		float d = min(min(l.x, w - l.x), min(l.y, b.y - l.y));
		return vec4(d, hash12(vec2(col, row) + 0.5), l / vec2(w, b.y));
	}
	float row = floor(p.y / b.y);
	p.x += mod(row, 2.0) * b.x * 0.5 + hash12(vec2(row, 1.0)) * 0.12;
	vec2 cell = floor(p / b);
	vec2 l = fract(p / b) * b;
	float d = min(min(l.x, b.x - l.x), min(l.y, b.y - l.y));
	return vec4(d, hash12(cell + 0.5), l / b);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec2 plane_uv(vec3 n, vec3 p) {
	vec3 a = abs(n);
	if (a.y > a.x && a.y > a.z) return p.xz;
	if (a.x > a.z) return vec2(p.z, p.y);
	return vec2(p.x, p.y);
}

float height_at(vec2 uv) {
	vec4 m = masonry(uv);
	float edge = smoothstep(0.0, mortar + 0.04, m.x - mortar * 0.5);
	float chip = fbm(uv * 7.0 + m.y * 13.0);
	float h = edge * (0.75 + 0.25 * chip) - smoothstep(0.62, 0.8, fbm(uv * 3.1 + 40.0)) * 0.25 * edge;
	if (mode == 2) h = 0.6 + 0.4 * fbm(uv * 4.0);
	return h;
}

void fragment() {
	vec2 uv = plane_uv(wnrm, wpos);
	vec4 m = masonry(uv);
	float joint = 1.0 - smoothstep(mortar * 0.5, mortar, m.x);
	if (mode == 2) joint = 0.0;
	float big = fbm(uv * 0.6);
	float fine = fbm(uv * 9.0 + m.y * 31.0);
	vec3 col = mix(stone_b, stone_a, clamp(m.y * 0.75 + fine * 0.5 - 0.1, 0.0, 1.0));
	col *= 0.75 + 0.5 * big;
	// soot and grime collect low on walls and in the corners of each stone
	float grime = smoothstep(1.4, 0.0, wpos.y) * (mode == 0 ? 0.45 : 0.0);
	grime += (1.0 - smoothstep(0.0, 0.12, m.x)) * 0.25;
	col *= 1.0 - grime * fbm(uv * 2.0 + 5.0);
	col = mix(col, vec3(0.08, 0.1, 0.05), moss * smoothstep(0.55, 0.75, fbm(uv * 1.7 + 11.0)) * (1.0 - joint));
	col = mix(col, mortar_col, joint);
	ALBEDO = col;
	float wetness = wet * smoothstep(0.45, 0.7, fbm(uv * 0.8 + 3.0));
	ROUGHNESS = mix(0.88 - fine * 0.12, 0.35, wetness);
	SPECULAR = 0.35;
	// normal from the height field (screen-independent finite differences)
	float e = 0.01;
	float h0 = height_at(uv);
	float hx = height_at(uv + vec2(e, 0.0));
	float hy = height_at(uv + vec2(0.0, e));
	vec3 tn = normalize(vec3((h0 - hx) * bump * 2.2, (h0 - hy) * bump * 2.2, e * 4.0));
	NORMAL_MAP = tn * 0.5 + 0.5;
	AO = mix(1.0, 0.55, joint);
}
