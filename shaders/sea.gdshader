shader_type spatial;
// Sea: rolling swells, ripples, crest foam and foam where water meets rock or sand.
render_mode cull_disabled, depth_draw_always, specular_schlick_ggx;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D ripple : repeat_enable, filter_linear_mipmap, hint_normal;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform float swell = 1.0;
uniform float shore_calm = 0.0;     // 1: waves flatten toward shore_z
uniform float shore_z = 16.0;
uniform vec3 deep : source_color = vec3(0.008, 0.028, 0.036);
uniform vec3 shallow : source_color = vec3(0.05, 0.13, 0.13);
uniform vec3 foam_col : source_color = vec3(0.72, 0.77, 0.77);
uniform float foam_amount = 1.0;
uniform float hole = 0.0;           // 1: no water inside the ship's hull
uniform float pool = 0.0;           // 1: a round puddle instead of a sheet
uniform mat4 ship_inv;
varying vec3 wp;
varying float crest;

vec3 wave(vec2 p, vec2 dir, float len, float amp, float speed, inout vec3 tx, inout vec3 tz) {
	float k = TAU / len;
	vec2 d = normalize(dir);
	float f = k * (dot(d, p) - speed * TIME);
	float a = amp;
	tx += vec3(-d.x * d.x * a * k * sin(f), d.x * a * k * cos(f), -d.x * d.y * a * k * sin(f));
	tz += vec3(-d.x * d.y * a * k * sin(f), d.y * a * k * cos(f), -d.y * d.y * a * k * sin(f));
	return vec3(d.x * a * cos(f), a * sin(f), d.y * a * cos(f));
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float s = swell * mix(1.0, smoothstep(0.0, 26.0, w.z - shore_z), shore_calm);
	vec3 tx = vec3(1.0, 0.0, 0.0);
	vec3 tz = vec3(0.0, 0.0, 1.0);
	vec3 o = wave(w.xz, vec2(0.25, -1.0), 26.0, 0.85 * s, 5.2, tx, tz);
	o += wave(w.xz, vec2(-0.6, -0.8), 14.0, 0.38 * s, 4.1, tx, tz);
	o += wave(w.xz, vec2(0.9, -0.4), 7.5, 0.17 * s, 3.0, tx, tz);
	o += wave(w.xz, vec2(-0.2, -1.0), 4.2, 0.07 * s, 2.3, tx, tz);
	// slow run-up and drain of the beach line
	o.y += shore_calm * (1.0 - smoothstep(0.0, 20.0, w.z - shore_z)) * 0.16 * sin(TIME * 0.62 + w.x * 0.06);
	VERTEX += o;
	NORMAL = normalize(cross(tz, tx));
	wp = w + o;
	crest = o.y / max(0.6, 1.3 * s);
}

bool in_hull(vec3 p) {
	vec3 q = (ship_inv * vec4(p, 1.0)).xyz;
	float bow = clamp((q.z - 3.5) / 9.9, 0.0, 1.0);
	float stern = clamp((-q.z - 5.0) / 7.5, 0.0, 1.0);
	float w = 3.6 * sqrt(max(0.0, 1.0 - pow(bow, 2.3))) * (1.0 - 0.26 * stern * stern);
	return q.z > -12.4 && q.z < 13.2 && abs(q.x) < w * 0.97 && q.y > -3.4;
}

void fragment() {
	if (hole > 0.5 && in_hull(wp)) {
		discard;
	}
	vec2 p = wp.xz;
	vec3 n1 = texture(ripple, p * 0.09 + TIME * vec2(0.018, -0.03)).xyz * 2.0 - 1.0;
	vec3 n2 = texture(ripple, p * 0.31 + TIME * vec2(-0.03, -0.045)).xyz * 2.0 - 1.0;
	vec2 n = (n1.xy + n2.xy * 0.7) * 0.42;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(n.x, 0.0, n.y, 0.0)).xyz);
	float raw = texture(depth_tex, SCREEN_UV).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	float thick = max(0.0, -vp.z / vp.w + VERTEX.z);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	vec3 col = mix(shallow, deep, clamp(thick * 0.4, 0.0, 1.0));
	col += shallow * 0.6 * smoothstep(0.2, 1.0, crest);
	float lace = texture(noise, p * 0.22 + n * 0.12 + TIME * 0.012).r * 0.6 + texture(noise, p * 0.71 - TIME * 0.02).r * 0.4;
	float f = smoothstep(0.62, 0.78, lace + crest * 0.22) * smoothstep(0.2, 0.95, crest);
	float edge = 1.0 - smoothstep(0.0, 0.95, thick);
	f = max(f, smoothstep(0.42, 0.62, lace * 0.75 + edge * 0.42) * edge);
	f = clamp(f * foam_amount, 0.0, 1.0);
	ALBEDO = mix(col, foam_col, f);
	ROUGHNESS = mix(0.09, 0.8, f);
	SPECULAR = 0.55;
	METALLIC = 0.0;
	ALPHA = clamp(max(smoothstep(0.0, 0.12, thick) * (0.72 + 0.28 * clamp(thick, 0.0, 1.0)), f) + fres * 0.2, 0.0, 1.0) * smoothstep(0.0, 0.05, thick);
	if (pool > 0.5) {
		float d = length(UV - 0.5) + (texture(noise, p * 0.12).r - 0.5) * 0.3;
		ALPHA = (0.55 + fres * 0.4) * (1.0 - smoothstep(0.32, 0.4, d));
	}
}
