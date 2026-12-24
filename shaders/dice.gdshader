shader_type spatial;
render_mode specular_schlick_ggx;
// An engraved die. The relief (tools/dice/bake_dice.py) says where the raised pattern is;
// the style's colours and metals are painted here.
// COLOR.r: 1 on the flat of a face, 0 on the rounded edges. COLOR.g: which cell of the atlas / 20.

uniform sampler2D relief : hint_default_black, filter_linear_mipmap_anisotropic;
uniform vec3 body : source_color = vec3(0.02);
uniform vec2 body_surf = vec2(0.4, 0.0);     // roughness, metal
uniform vec3 veins : source_color = vec3(0.02);  // second colour swirled through the body
uniform float swirl = 0.0;
uniform vec3 ink : source_color = vec3(0.8, 0.6, 0.1);
uniform vec2 ink_surf = vec2(0.4, 0.0);
uniform vec3 num : source_color = vec3(0.9);
uniform vec2 num_surf = vec2(0.4, 0.0);
uniform float glass = 0.0;                  // light caught inside the body
uniform float wear = 0.4;                   // rubbed edges and grime
uniform float num_radius = 0.43;
uniform vec3 glow : source_color = vec3(1.0, 0.7, 0.3);
uniform float lit = 0.0;                    // the rolled number burning
uniform float lit_cell = -1.0;
uniform float hover = 0.0;

varying vec3 obj;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm(vec3 p) {
	return noise(p) * 0.55 + noise(p * 2.1 + 7.0) * 0.3 + noise(p * 4.3 + 19.0) * 0.15;
}

void vertex() {
	obj = VERTEX;
}

void fragment() {
	vec4 r = texture(relief, UV);
	float face = smoothstep(0.5, 0.95, COLOR.r);
	float m = r.b * face;
	float in_num = 1.0 - smoothstep(num_radius - 0.01, num_radius + 0.01, length(UV2));
	float cloud = fbm(obj * 3.0);
	float fine = noise(obj * 46.0);
	float band = fbm(obj * 1.7 + vec3(cloud * 2.6, cloud * 1.3, -cloud * 2.0));

	vec3 b = mix(body, veins, swirl * smoothstep(0.42, 0.62, band));
	vec2 bs = body_surf;
	// edges are handled the most: polished on metal, paler on resin
	float rub = (1.0 - COLOR.r) * wear * smoothstep(0.35, 0.65, cloud + fine * 0.18);
	b = mix(b, mix(b * 1.8 + 0.02, ink * 0.4 + 0.02, 0.2 + 0.5 * bs.y), rub * 0.7);
	vec3 top = mix(ink, num, in_num);
	vec2 ts = mix(ink_surf, num_surf, in_num);
	// grime sits in the raised pattern's worn spots and along its foot
	top *= 1.0 - wear * 0.45 * smoothstep(0.45, 0.8, cloud * 0.7 + fine * 0.4) * (1.0 - in_num * 0.75);

	float mine = 1.0 - step(0.4, abs(COLOR.g * 20.0 - lit_cell));
	float burn = lit * mine * face;
	b *= 1.0 - 0.7 * burn;    // so the number stands out on pale dice too
	ALBEDO = mix(b, top, m) * mix(1.0, r.a, 0.75 * face);
	ROUGHNESS = clamp(mix(bs.x, ts.x, m) + (fine - 0.5) * 0.12 + (cloud - 0.5) * 0.28 * wear, 0.05, 1.0);
	METALLIC = mix(bs.y, ts.y, m);
	SPECULAR = 0.4;
	AO = mix(1.0, r.a, face);
	AO_LIGHT_AFFECT = 0.35;
	vec2 nxy = (r.rg - vec2(128.0 / 255.0)) * face;
	NORMAL_MAP = vec3(nxy + 0.5, 1.0);
	NORMAL_MAP_DEPTH = 1.0;

	// glass: a cloudy glimmer that shifts with the eye, as if from within
	vec3 eye = normalize((inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz - obj);
	float deep = fbm(obj * 2.3 - eye * 1.5);
	float deep2 = noise(obj * 9.0 - eye * 4.0);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	vec3 inside = veins * (smoothstep(0.4, 0.75, deep) * 0.9 + smoothstep(0.86, 0.97, deep2) * 1.6 + rim * 0.8);
	EMISSION = inside * glass * (1.0 - m) * 0.3;
	EMISSION += glow * burn * (m * in_num * 2.6 + m * (1.0 - in_num) * 0.7 + (1.0 - r.a) * 0.5);
	EMISSION += glow * hover * (rim * 0.10 + m * 0.10);
}
