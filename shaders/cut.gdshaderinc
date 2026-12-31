// Whatever stands between the lens and the people one is looking after dissolves (scripts/world/top_cam.gd, outlook.gd).
global uniform float cut_on;       // 0: nothing is cut
global uniform vec4 cut_at;        // the ground looked at, and how far round it the view is kept open
global uniform vec4 cut_who;       // a head, and how wide the way to it is kept open
global uniform vec3 cut_eye;       // where the lens is

// low: metres above its foot that always stay. foot: the height it stands at. wide: how much of the open ground it keeps clear of.
bool cut_away(vec3 p, float foot, float low, float wide, vec2 px, bool shadow) {
	if (cut_on <= 0.0 || shadow) {
		return false;
	}
	float gone = 0.0;
	vec3 to = cut_who.xyz - cut_eye;
	float t = dot(p - cut_eye, to) / dot(to, to);
	if (t < 0.97) {
		float off = distance(p, cut_eye + to * max(t, 0.0));
		gone = 1.0 - smoothstep(cut_who.w * 0.6, cut_who.w, off);
	}
	vec3 d = p - cut_eye;
	if (cut_at.w > 0.0 && d.y < -0.01) {
		vec2 g = cut_eye.xz + d.xz * (cut_at.y - cut_eye.y) / d.y;      // the ground this hides
		float near_ = 1.0 - smoothstep(cut_at.w * wide * 0.8, cut_at.w * wide, min(distance(g, cut_at.xz), distance(p.xz, cut_at.xz)));
		gone = max(gone, near_ * smoothstep(low, low * 1.5 + 0.2, p.y - foot));
	}
	else if (cut_at.w > 0.0) {
		gone = max(gone, step(cut_at.y, p.y));      // as high as the lens, or higher
	}
	float grain = fract(52.9829189 * fract(dot(px, vec2(0.06711056, 0.00583715))));
	return gone * cut_on > grain * 0.98 + 0.01;
}
