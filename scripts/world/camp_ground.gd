extends Wilds
## Where the company sleeps: a small round place with a fire in the middle, dressed like the region they
## stopped in (theme) and with the things of everyone who is there (who). Set both before build().
## It lies around x = 600. The way in is on the +Z side.

const X := 600.0
const C := Vector2(X, 0)
const R := 8.2
const ENTRY := Vector2(X, 6.6)
const OUT := Vector2(X, 8.6)
const BED := Vector2(X - 2.6, 3.4)
const THEMES := ["shore", "wood", "village", "hollow", "cave", "burrow", "cult", "meadow", "mill", "shack", "ruin", "bandit"]
const INDOORS := ["cave", "burrow", "cult"]
## Where everyone keeps to: [where they are, where their bed is, which way it lies], seen from the fire.
const PLACES := {
	"marta": [Vector2(-2.15, -0.5), Vector2(-4.9, 0.3), 1.35],
	"ismay": [Vector2(-0.7, -1.75), Vector2(-3.3, -4.5), 0.7],
	"oswin": [Vector2(1.7, -1.45), Vector2(3.1, -4.6), -0.6],
	"nettle": [Vector2(2.2, 1.1), Vector2(5.0, 1.0), -1.4],
	"nine": [Vector2(-0.2, -6.1), Vector2.ZERO, 0.0],
	"cael": [Vector2(5.9, -2.9), Vector2(6.6, -4.2), -1.0],
	"ilka": [Vector2(1.0, 2.15), Vector2(4.4, 4.2), -2.3],
	"sabeth": [Vector2(-5.6, -2.3), Vector2(-6.7, -2.7), 1.7],
}

var theme := "wood"
var who := []
var props = preload("res://scripts/world/ship_props.gd").new()
var spots := {}
var _tm := {}
var _still: Node3D              # simple shapes, joined into one at the end


func in_cave() -> bool:
	return theme in INDOORS


func height(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var o := p.distance_to(C) - R
	var h := 2.0 + n2.get_noise_2d(x * 1.3, z * 1.3) * 0.14
	if in_cave():
		return h
	h += n1.get_noise_2d(x, z) * 1.1 * smoothstep(-1.0, 5.0, o)
	if theme == "shore":
		h += 0.055 * -z * smoothstep(-2.0, 4.0, o) - 0.09 * maxf(0.0, z - 6.0)     # the sea is at the way in
		return h + 2.4 * smoothstep(3.0, 9.0, o) * smoothstep(1.0, -5.0, z)
	var lane := absf(x - X) - 1.6 if z > 0.0 else 9.0
	var bank := {"hollow": 3.0, "wood": 1.5, "bandit": 1.6, "shack": 1.0, "ruin": 0.7}.get(theme, 0.35) as float
	return h + bank * (1.0 - exp(-maxf(0.0, o) * 0.4)) * smoothstep(0.0, 2.5, lane)


func settle(p: Vector2, r: float = 0.32) -> Vector2:
	for n in 3:
		for b in cells.get(Vector2i(floori(p.x / 4.0), floori(p.y / 4.0)), []):
			var d: Vector2 = p - b[0]
			var lim: float = b[1] + r
			if d.length() < lim:
				p = b[0] + (d.normalized() if d.length() > 0.001 else Vector2.RIGHT) * lim
		if p.distance_to(C) > R:
			p = C + (p - C).normalized() * R
	return p


func surface_at(_p: Vector2) -> String:
	return "stone" if theme in ["cave", "cult"] else ("sand" if theme == "shore" else "leaf")


func at3(p: Vector2, up: float = 0.0) -> Vector3:
	return Vector3(p.x, height(p.x, p.y) + up, p.y)


func _at(off: Vector2, up: float = 0.0) -> Vector3:
	return at3(C + off, up)


# ---------------- building ----------------
func build(_outside: bool) -> void:
	_materials()
	rng.seed = 40 + THEMES.find(theme)
	out = Node3D.new()
	add_child(out)
	_still = Node3D.new()
	out.add_child(_still)
	if in_cave():
		_vault()
	else:
		ground_m.set_shader_parameter("shore", 1.0 if theme == "shore" else 0.0)
		if not theme in ["shore", "village", "meadow", "mill"]:
			ground_m.set_shader_parameter("floor_a", load("res://assets/nature/wood_floor.png"))
			ground_m.set_shader_parameter("floor_n", load("res://assets/nature/wood_floor_n.png"))
			ground_m.set_shader_parameter("wild", 1.0)
		_land()
		_green()
		_moon(Vector3(3.0, 15.0, -6.0), 16.0, 36.0)
	call("_" + theme)
	_fire()
	_bed(BED, 0.5, Color(0.2, 0.16, 0.13))
	spots["bed"] = BED
	for id in who:
		if PLACES.has(id):
			spots[id] = C + PLACES[id][0]
			call("_things_of_" + id, PLACES[id][0], PLACES[id][1], PLACES[id][2])
	Kit.bake(_still)


func _land() -> void:
	var step := 0.75
	var n := 88
	var o := X - step * n / 2.0
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	var ix := PackedInt32Array()
	for j in n + 1:
		for i in n + 1:
			var x := o + i * step
			var z := -step * n / 2.0 + j * step
			vs.append(Vector3(x, height(x, z), z))
			ns.append(normal_at(x, z))
			var d := Vector2(x, z).distance_to(C) + n2.get_noise_2d(x, z) * 2.0
			var lane := absf(x - X) + n2.get_noise_2d(x, z) if z > 0.0 else 9.0
			var mud := maxf(0.85 * (1.0 - smoothstep(2.0, 7.0, d)), 1.0 - smoothstep(0.6, 2.0, lane))
			cs.append(Color(1.0 if theme == "shore" else 0.0, 0.0 if theme == "shore" else mud, clampf(0.5 + n1.get_noise_2d(x * 2.4, z * 2.4) * 1.5, 0.0, 1.0)))
	for j in n:
		for i in n:
			var a := j * (n + 1) + i
			ix.append_array([a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1])
	_mesh(vs, ns, cs, ix, ground_m)


func _mesh(vs: PackedVector3Array, ns: PackedVector3Array, cs: PackedColorArray, ix: PackedInt32Array, m: Material) -> Mesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = ns
	arr[Mesh.ARRAY_COLOR] = cs
	arr[Mesh.ARRAY_INDEX] = ix
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	Kit.shape(out, am, Vector3.ZERO, m)
	return am


## What grows here: [trees, saplings and bushes, small plants], how close the trees stand, how many small ones.
func _green() -> void:
	for k in ["fern", "bracken", "nettle", "dock", "hazel", "bramble"]:   # withered, so that nothing outshines the fire
		var f: ShaderMaterial = fol_m[k]
		for q in ["tint", "dry"]:
			var c: Color = f.get_shader_parameter(q)
			var g := c.get_luminance() * 0.5
			f.set_shader_parameter(q, Color(g * 1.12, g * 0.98, g * 0.78).lerp(c * 0.5, 0.2))
		f.set_shader_parameter("glow", 0.15)
	var o: Array = {
		"shore": [["fir4", "wither3"], ["sapling1"], ["tallgrass", "dock"], 7.0, 260],
		"wood": [["fir1", "fir2", "fir3", "fir6"], ["fir7", "fir8", "fir9"], ["fern", "bracken", "branch", "toadstool"], 3.1, 900],
		"village": [["maple1", "maple2", "fir4"], ["sapling1", "sapling2"], ["grass", "tallgrass", "dock", "nettle"], 6.5, 1300],
		"hollow": [["wither1", "wither2", "wither3", "wither4", "wither7", "fir2"], ["fir8", "sapling3"], ["bracken", "tallgrass", "bramble", "toadstool"], 3.2, 900],
		"meadow": [["maple1", "maple2", "maple3"], ["sapling2"], ["grass", "tallgrass", "grass", "fern"], 9.0, 2200],
		"mill": [["maple2", "fir4"], ["sapling1"], ["tallgrass", "tallgrass", "grass", "dock"], 8.0, 2000],
		"shack": [["fir1", "fir2", "fir3", "wither3"], ["fir7", "fir9"], ["fern", "bracken", "branch"], 3.3, 800],
		"ruin": [["maple1", "fir2", "wither4"], ["sapling1", "sapling3"], ["fern", "bramble", "nettle", "grass"], 4.6, 1100],
		"bandit": [["fir1", "fir2", "maple1"], ["fir8", "sapling2"], ["fern", "branch", "nettle"], 3.4, 700],
	}[theme]
	var wood := {}
	var low := {}
	var put := func(sets: Dictionary, id: String, p: Vector2, size: float, sink: float, lean: float) -> void:
		var b := Basis.from_euler(Vector3(rng.randfn(0, lean), rng.randf() * TAU, rng.randfn(0, lean))).scaled(Vector3.ONE * size)
		(sets.get_or_add(id, []) as Array).append(Transform3D(b, at3(p, -sink)))
	var gap: float = o[3]
	var x := -27.0
	while x < 27.0:
		var z := -27.0
		while z < 27.0:
			var q := Vector2(x, z) + Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5)) * gap
			z += gap
			var d := q.length()
			if d < R + 1.4 or d > 27.0 or (absf(q.x) < 2.2 and q.y > 0.0) or (theme == "shore" and q.y > -3.0) or _kept(q):
				continue
			var id: String = o[0][rng.randi() % o[0].size()]
			var s := rng.randf_range(1.4, 2.1) if id.begins_with("fir") else rng.randf_range(0.75, 1.15)
			put.call(wood, id, C + q, s, 0.15, 0.05)
		x += gap
	for i in 260:
		var q := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(R + 0.5, 18.0)
		if (absf(q.x) < 1.8 and q.y > 0.0) or (theme == "shore" and q.y > -4.0) or _kept(q) or (theme in ["meadow", "mill", "shore"] and i % 5 > 0):
			continue
		put.call(wood, o[1][rng.randi() % o[1].size()], C + q, rng.randf_range(0.6, 1.3), 0.04, 0.09)
	Nature.scatter(out, wood)
	for i in int(o[4]):
		var q := Vector2.from_angle(rng.randf() * TAU) * (3.6 + 17.0 * sqrt(rng.randf()))
		if q.length() < R and rng.randf() < 0.75 or (absf(q.x) < 0.9 and q.y > 0.0) or (theme == "shore" and q.y > -2.0) or q.distance_to(BED - C) < 1.4 or _kept(q):
			continue
		if PLACES.values().any(func(v): return q.distance_to(v[1]) < 1.3 or q.distance_to(v[0]) < 0.8):
			continue
		put.call(low, o[2][rng.randi() % o[2].size()], C + q, rng.randf_range(0.5, 1.1), 0.03, 0.1)
	for id in low:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = prop_mesh(id, "old" if id == "branch" else "bark")
		mm.instance_count = low[id].size()
		for i in low[id].size():
			mm.set_instance_transform(i, low[id][i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		out.add_child(mi)


## Kept free of trees for what the region puts there.
func _kept(q: Vector2) -> bool:
	match theme:
		"village": return q.y < -8.0 and absf(q.x) < 14.0
		"mill": return q.distance_to(Vector2(-7, -14)) < 7.5
		"shack": return q.distance_to(Vector2(1, -11.5)) < 5.0
		"ruin": return absf(q.length() - 10.5) < 2.2
		"bandit": return q.length() < 11.5
	return false


func _moon(from: Vector3, power: float, angle: float) -> void:
	var l := SpotLight3D.new()
	out.add_child(l)
	var at := _at(Vector2.ZERO)
	l.look_at_from_position(at + from, at)
	l.light_color = Color(0.6, 0.76, 0.86)
	l.light_energy = power
	l.spot_range = from.length() * 1.6
	l.spot_angle = angle
	l.spot_attenuation = 0.6
	l.light_volumetric_fog_energy = 0.4


# ---------------- the caves ----------------
## A low round vault over the floor.
func _vault() -> void:
	var m: Material = Cave.rock(Color(0.62, 0.5, 0.4) if theme == "burrow" else Color(0.62, 0.56, 0.5) if theme == "cult" else Color(0.8, 0.78, 0.74))
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	var ix := PackedInt32Array()
	var tall := 3.6 if theme == "burrow" else 5.2
	var ups := 16
	var seg := 48
	for j in ups + 1:
		var e := PI / 2.0 * j / ups
		for i in seg + 1:
			var a := TAU * i / seg
			var dir := Vector2(cos(a), sin(a))
			var lump := 1.0 + 0.2 * n2.get_noise_3d(dir.x * 26.0, e * 22.0, dir.y * 26.0) + 0.14 * n1.get_noise_3d(dir.x * 60.0, e * 40.0, dir.y * 60.0)
			var wide := (R + 1.0) * cos(e) * lump
			vs.append(Vector3(X + dir.x * wide, 1.7 + tall * pow(sin(e), 0.8) * lump, dir.y * wide))
			ns.append(Vector3.ZERO)
			cs.append(Color(0, 1, 0.25))
	for j in ups:
		for i in seg:
			var a := j * (seg + 1) + i
			ix.append_array([a, a + seg + 1, a + 1, a + 1, a + seg + 1, a + seg + 2])
	for k in range(0, ix.size(), 3):
		var v := (vs[ix[k + 2]] - vs[ix[k]]).cross(vs[ix[k + 1]] - vs[ix[k]])
		for q in 3:
			ns[ix[k + q]] += v
	for i in ns.size():
		ns[i] = ns[i].normalized() if ns[i].length() > 0.0 else Vector3.DOWN
	var roof := _mesh(vs, ns, cs, ix, m)
	var floor_v := PackedVector3Array()
	var floor_n := PackedVector3Array()
	var floor_c := PackedColorArray()
	var floor_i := PackedInt32Array()
	var n := 40
	for j in n + 1:
		for i in n + 1:
			var p := C + (Vector2(i, j) / n - Vector2(0.5, 0.5)) * 25.0
			floor_v.append(at3(p))
			floor_n.append(normal_at(p.x, p.y))
			floor_c.append(Color(0, 1, 0.25))
	for j in n:
		for i in n:
			var a := j * (n + 1) + i
			floor_i.append_array([a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1])
	var ground := _mesh(floor_v, floor_n, floor_c, floor_i, _ground(1.0))
	var open := func(p: Vector2) -> float: return p.distance_to(C) - (R - 1.5)
	var bare := [[C + Vector2(0, R), 2.6]]     # the way out
	var few := theme == "burrow"
	Cave.drips(out, Cave.fill(out, roof, open, {"hang": 40 if few else 130, "grow": 0, "blocks": 0, "long": 1.0 if few else 2.2, "seed": 3, "pale": 0.45, "keep": bare}), 6)
	Cave.fill(out, ground, open, {"hang": 0, "grow": 8 if few else 34, "blocks": 40, "seed": 4, "pale": 0.45, "keep": bare})
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color(0.012, 0.014, 0.016)
	Kit.ball(out, 1.0, Vector3(X, 2.6, 9.0), black, Vector3(1.3, 1.7, 0.9))     # the way they came
	for i in 16:
		var a := TAU * (i + 0.5) / 16.0 + rng.randf_range(-0.1, 0.1)
		var q := Vector2.from_angle(a) * (R + 0.4)
		if absf(q.x) > 1.6 or q.y < 0.0:
			_rock(out, _at(q, -0.1), rng.randf_range(0.5, 1.2), false)
	Kit.lamp(out, _at(Vector2(0, 0), 3.2), Color(0.42, 0.5, 0.55), 0.9, 12.0)


## Where roof and floor have grown together, at the angles given.
func _drip(at: Array) -> void:
	for a: float in at:
		var q := Vector2.from_angle(a) * rng.randf_range(6.8, 7.6)
		Cave.column(out, _at(q, -0.05), 5.4 * sqrt(maxf(0.1, 1.0 - pow(q.length() / (R + 1.0), 2.0))) + 0.7, rng.randf_range(0.7, 1.3), 0.4)
		block(C + q, 0.6)


func _cave() -> void:
	_drip([-2.62, -2.38, -0.55])
	for q in [Vector2(-5.6, -5.0), Vector2(6.2, 3.8)]:
		_rock(out, _at(q, -0.15), 0.8)
	_moon(Vector3(-1.0, 6.4, -3.4), 12.0, 20.0)


func _burrow() -> void:
	for i in 16:       # roots through the roof, along the walls
		var q := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(5.0, 7.2)
		plant(out, "roots_hang", _at(q, rng.randf_range(2.5, 3.1)), rng.randf() * TAU, rng.randf_range(0.18, 0.3), "wetroot")
	var leather := Kit.mat(Color(0.17, 0.11, 0.07), 0.55, 0.0, "grain_n", 2.0)
	for i in 9:     # it kept everybody's boots
		for s in [-0.09, 0.09]:
			(load("res://scripts/world/hollow.gd")).boot(_still, _at(Vector2(-7.0 + 0.36 * i + s, -5.6 + 0.02 * i * i)), rng.randf_range(-0.3, 0.3), leather)
	_moon(Vector3(-1.5, 6.0, -3.0), 9.0, 24.0)


func _cult() -> void:
	_drip([-0.35, 3.5])
	var wax := Kit.mat(Color(0.5, 0.44, 0.32), 0.6)
	var flame := Kit.glow(Color(1.0, 0.55, 0.2), 4.0)
	for g in [Vector2(-6.4, -2.6), Vector2(-5.2, -5.2), Vector2(4.6, -5.8), Vector2(7.0, 1.6), Vector2(-7.0, 2.2)]:
		for i in 6:
			var q: Vector2 = g + Vector2(rng.randfn(0, 0.24), rng.randfn(0, 0.24))
			var h := rng.randf_range(0.07, 0.24)
			Kit.cyl(_still, 0.026, 0.034, h, _at(q, h / 2.0), wax, Vector3.ZERO, 8)
			Kit.ball(out, 0.014, _at(q, h + 0.025), flame, Vector3(0.8, 2.0, 0.8))
		Kit.lamp(out, _at(g, 0.55), Color(1.0, 0.55, 0.24), 0.9, 4.5)
	# signs in red ochre, and somebody's idea of decoration
	var ochre := Kit.mat(Color(0.22, 0.035, 0.022), 0.95)
	for s in [Vector2(-3.0, -7.3), Vector2(3.4, -7.2)]:
		var n := Node3D.new()
		_still.add_child(n)
		n.position = _at(s, 1.7)
		n.look_at_from_position(n.position, _at(Vector2.ZERO, 1.7), Vector3.UP, true)
		for k in 14:
			var a := TAU * k / 14.0
			Kit.beam(n, Vector3(cos(a), sin(a), 0) * 0.62, Vector3(cos(a + TAU / 14.0), sin(a + TAU / 14.0), 0) * 0.62, 0.02, ochre, 4)
		for q in [[Vector2(-0.3, 0.5), Vector2(0, -0.5)], [Vector2(0.3, 0.5), Vector2(0, -0.5)], [Vector2(-0.3, 0.5), Vector2(-0.5, 0.1)], [Vector2(0.3, 0.5), Vector2(0.5, 0.1)]]:
			Kit.beam(n, Vector3(q[0].x, q[0].y, 0), Vector3(q[1].x, q[1].y, 0), 0.02, ochre, 4)
	for i in 4:
		var q := Vector2(-5.4 + i * 3.6, -6.2)
		GoatHead.hang(out, _at(q, 3.4), 1.2, atan2(-q.x, -q.y), 1.1, i, 0.3)
	# an empty cell cut into the rock
	for i in 9:
		Kit.beam(_still, _at(Vector2(-7.6, 0.2 + i * 0.16), 0.0), _at(Vector2(-7.4, 0.2 + i * 0.16), 2.1), 0.016, props.iron, 6)
	Kit.box(_still, Vector3(0.9, 0.08, 2.6), _at(Vector2(6.0, 3.9), 0.72), props.dark, Vector3(0, 20, 0))      # nobody wants to eat at it
	for k in [-1.0, 1.0]:
		Kit.box(_still, Vector3(0.7, 0.7, 0.1), _at(Vector2(6.0 + 0.3 * k, 3.9 + 0.95 * k), 0.35), props.dark, Vector3(0, 20, 0))
	block(C + Vector2(6.0, 3.9), 1.0)


# ---------------- under the sky ----------------
func _shore() -> void:
	Kit.sea(out, Vector2(90, 60), Vector3(X, 1.15, 42.0), 1.4)
	for i in 9:         # ribs of the ship, standing in the sand like something's lunch
		var a := Vector2(-9.6 + i * 0.95, -5.0 - 0.45 * i)
		Kit.beam(_still, _at(a, -0.4), _at(a + Vector2(-0.25, 0.5), 1.5 + 0.7 * sin(i * 0.9)), 0.085, props.dark, 7)
		Kit.beam(_still, _at(a + Vector2(-0.25, 0.5), 1.5 + 0.7 * sin(i * 0.9)), _at(a + Vector2(0.15, 1.0), 2.3 + 0.8 * sin(i * 0.9)), 0.06, props.dark, 7)
	for i in 12:
		var q := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(5.0, 8.4)
		Kit.box(_still, Vector3(0.18, 0.04, rng.randf_range(0.7, 1.9)), _at(q, 0.03), props.wood, Vector3(rng.randf_range(-4, 4), rng.randf() * 360, 0))
	props.chest(out, _at(Vector2(6.4, 2.6)), -1.9)
	block(C + Vector2(6.4, 2.6), 0.5)
	props.coil(_still, _at(Vector2(5.6, 3.5)))
	for q in [Vector2(-9.5, 2.0), Vector2(9.4, -2.6), Vector2(10.5, 0.5), Vector2(-10.2, -0.4)]:
		_rock(out, _at(q, -0.3), rng.randf_range(1.2, 2.2), false)


func _wood() -> void:
	plant(out, "log", _at(Vector2(-6.2, -4.6), 0.1), 0.7, 1.0)
	for q in [Vector2(7.4, -5.0), Vector2(-8.4, 2.4), Vector2(8.3, 3.4)]:
		_rock(out, _at(q, -0.25), rng.randf_range(0.9, 1.6), false)
	Nature.one(out, "witchstump", _at(Vector2(7.0, 5.4), -0.1), 0.6, 0.9)
	_lean_to(Vector2(0.4, -6.9), 0.0)


func _hollow() -> void:
	Nature.one(out, "witchtree", _at(Vector2(-10.6, -6.6), -0.4), 0.9, 1.1)
	Nature.one(out, "wither7", _at(Vector2(7.2, -5.4), -0.1), 0.4, 0.95)
	Nature.one(out, "wither7", _at(Vector2(-7.3, 4.0), -0.1), 2.4, 0.85)
	for i in 6:
		var q: Vector2 = [Vector2(-6.4, -6.4), Vector2(-7.6, -4.4), Vector2(6.3, -6.0), Vector2(8.2, -4.4), Vector2(-7.9, 4.6), Vector2(8.6, 2.0)][i]
		GoatHead.hang(out, _at(q, 4.3), rng.randf_range(1.4, 2.0), atan2(-q.x, -q.y), rng.randf_range(1.1, 1.35), i)
	Nature.mist(out, Rect2(X - 26, -26, 52, 52), height, 0.03, 1.2, Color(0.56, 0.66, 0.68))


func _village() -> void:
	# outside the palisade: near enough to see the lamps, too far to be asked in
	for i in 46:
		var p := Vector2(-14.0 + i * 0.62, -13.2 + 0.4 * sin(i * 0.31))
		var h := 2.9 + rng.randf_range(-0.25, 0.3)
		Kit.cyl(_still, 0.1, 0.17, h, _at(p, h / 2.0 - 0.1), props.dark, Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-3, 3)), 7)
	for q in [Vector2(-6.0, -12.6), Vector2(5.0, -12.6)]:
		_village_prop("p_post", q, 0.0)
		_lantern(q + Vector2(0.43, 0.0), 2.05)
	_village_prop("p_hay", Vector2(7.2, -5.4), 0.6, 1.2)
	_village_prop("p_fence_a", Vector2(-7.6, -5.2), 0.9, 0.5)
	_village_prop("p_fence_b", Vector2(-8.2, 3.6), 1.5, 0.5)
	_village_prop("p_trough", Vector2(6.8, 3.6), 1.2, 0.7)
	_village_prop("p_goods_b", Vector2(-5.6, -6.2), 0.4, 0.6)


func _meadow() -> void:
	Nature.one(out, "maple1", _at(Vector2(-10.4, -5.0), -0.2), 0.5, 1.5)
	for i in 34:
		var q := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(4.8, 16.0)
		if absf(q.x) > 1.2 or q.y < 0.0:
			Nature.one(out, "daisy%d" % (1 + i % 3), _at(q), rng.randf() * TAU, rng.randf_range(0.8, 1.4))
	for q in [Vector2(7.6, -4.6), Vector2(9.2, -2.8), Vector2(6.6, -7.0)]:      # stones somebody set up, very long ago
		var s := _rock(out, _at(q, 0.1), 0.9, false)
		s.scale *= Vector3(0.7, 2.0, 0.6)
	_lean_to(Vector2(-0.6, -7.0), 0.1)


func _mill() -> void:
	_village_prop("v_mill", Vector2(-7, -14), 0.5)
	_village_prop("p_cart", Vector2(6.9, -4.6), 0.8, 1.1)
	_village_prop("p_goods", Vector2(-6.4, -5.4), 0.3, 0.8)
	_village_prop("p_wheel", Vector2(7.6, 3.0), 1.3, 0.5)
	for i in 5:
		props.sack(_still, _at(Vector2(4.9 + 0.35 * i, -6.4 + 0.18 * (i % 2))), rng.randf_range(0.9, 1.1), i % 3 == 2)
	var stalk := Kit.mat(Color(0.34, 0.27, 0.13), 1.0)
	for q in [Vector2(8.6, 0.4), Vector2(-8.6, 1.2), Vector2(9.4, -1.6), Vector2(-9.4, -1.4)]:      # sheaves nobody came back for
		for i in 26:
			var a := rng.randf() * TAU
			Kit.beam(_still, _at(q + Vector2.from_angle(a) * 0.3 * rng.randf(), 0.0), _at(q + Vector2.from_angle(a + 0.6) * 0.34 * rng.randf(), 1.15 + rng.randf() * 0.2), 0.012, stalk, 4)


func _shack() -> void:
	var n := props.group(out, _at(Vector2(1.0, -11.2), 0.0), 0.08) as Node3D
	for s in [[Vector3(4.4, 2.3, 0.14), Vector3(0, 1.1, -1.6)], [Vector3(0.14, 2.3, 3.2), Vector3(-2.2, 1.1, 0)], [Vector3(0.14, 2.3, 3.2), Vector3(2.2, 1.1, 0)], [Vector3(1.6, 2.3, 0.14), Vector3(-1.4, 1.1, 1.6)], [Vector3(1.8, 2.3, 0.14), Vector3(1.3, 1.1, 1.6)]]:
		Kit.box(n, s[0], s[1], props.wood)
	for k in [-1.0, 1.0]:
		Kit.box(n, Vector3(2.7, 0.1, 4.0), Vector3(1.22 * k, 2.72, 0), props.dark, Vector3(0, 0, -27.0 * k))
	Kit.box(n, Vector3(0.9, 1.95, 0.07), Vector3(-0.1, 0.95, 1.72), props.dark, Vector3(0, 14, 0))
	Kit.bake(n)
	_village_prop("p_rack", Vector2(-5.6, -6.4), 0.4, 1.0)
	_village_prop("p_chop", Vector2(6.6, -4.4), 0.6, 0.4)
	_village_prop("p_pile_a", Vector2(5.4, -7.2), 0.2, 0.9)
	var bone := Kit.mat(Color(0.42, 0.37, 0.28), 0.8)
	for i in 6:
		Kit.ball(_still, 0.07, _at(Vector2(-0.7 + i * 0.62, -9.42), 1.95), bone, Vector3(0.8, 1.3, 0.7))


func _ruin() -> void:
	var stone := Kit.surface("rock", 0.45, Color(0.62, 0.6, 0.57), 0.3)
	for i in 30:        # what is left of a round tower, with sky where the floors were
		var a := TAU * i / 30.0
		var q := Vector2.from_angle(a)
		if absf(wrapf(a - PI / 2.0, -PI, PI)) < 0.32 or i in [2, 13]:
			continue
		var h := clampf(1.5 + 2.4 * n1.get_noise_2d(i * 17.0, 4.0) * 2.0 + (2.4 if i in range(17, 27) else 0.0), 0.5, 5.2)
		for k in ceili(h / 0.55):
			var up := 0.27 + k * 0.55
			Kit.box(_still, Vector3(1.05, 0.53, 2.25 + rng.randf_range(-0.1, 0.15)), _at(q * (10.4 + rng.randf_range(-0.05, 0.05)), up - 0.15), stone, Vector3(0, -rad_to_deg(a) + rng.randf_range(-2, 2), 0))
	for i in 14:
		var q := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(6.4, 8.6)
		if absf(q.x) > 1.6 or q.y < 0.0:
			Kit.box(_still, Vector3(0.5, 0.4, 0.8) * rng.randf_range(0.6, 1.2), _at(q, 0.1), stone, Vector3(rng.randf_range(-20, 20), rng.randf() * 360, rng.randf_range(-20, 20)))
	for q in [Vector2(-6.4, -5.2), Vector2(6.8, -4.2)]:
		Kit.cyl(_still, 0.42, 0.46, 2.6, _at(q, 1.2), stone, Vector3(0, 0, 3), 14)
		Kit.box(_still, Vector3(1.15, 0.25, 1.15), _at(q, 0.1), stone)
		block(C + q, 0.7)
	Kit.cyl(_still, 0.4, 0.42, 2.8, _at(Vector2(6.2, 4.4), 0.32), stone, Vector3(90, 50, 0), 14)
	block(C + Vector2(6.2, 4.4), 0.9)


func _bandit() -> void:
	for i in 30:        # stakes, pointing at anyone who might want something back
		var a := TAU * i / 30.0
		if absf(wrapf(a - PI / 2.0, -PI, PI)) < 0.3:
			continue
		var q := Vector2.from_angle(a + rng.randf_range(-0.04, 0.04))
		Kit.cyl(_still, 0.015, 0.1, 2.3, _at(q * 9.3, 0.85), props.dark, Vector3(26.0 * q.y, 0, -26.0 * q.x), 7)
	_lean_to(Vector2(-5.6, -5.6), 0.8)
	_lean_to(Vector2(4.4, -6.6), -0.55)
	props.chest(out, _at(Vector2(6.9, 2.9)), -1.8)
	block(C + Vector2(6.9, 2.9), 0.5)
	for i in 3:
		props.sack(_still, _at(Vector2(6.6 + 0.4 * i, 4.0)), 1.0, i == 1)
	_village_prop("p_goods_b", Vector2(-7.0, 3.2), 1.2, 0.6)
	_village_prop("p_post", Vector2(-3.4, -7.6), 0.0, 0.15)
	_lantern(Vector2(-2.97, -7.6), 2.05)


# ---------------- things every camp has ----------------
func _fire() -> void:
	var stone := Kit.surface("rock", 0.6, Color(0.5, 0.48, 0.46))
	for i in 11:
		var a := TAU * i / 11.0
		Kit.shape(_still, Kit.rock_mesh(i % 5 + 20, 0.4, 12), _at(Vector2.from_angle(a) * 0.62, 0.03), stone).scale = Vector3.ONE * rng.randf_range(0.13, 0.19)
	for i in 7:
		var a := i * 0.9
		Kit.beam(_still, _at(Vector2.from_angle(a) * 0.42, 0.03), _at(Vector2.from_angle(a + PI) * 0.06, 0.32), 0.045, bark_m["dead"], 7)
	var hot := Kit.glow(Color(1.0, 0.24, 0.04), 2.6)
	for i in 12:
		Kit.ball(out, rng.randf_range(0.02, 0.045), _at(Vector2.from_angle(rng.randf() * TAU) * rng.randf() * 0.34, 0.05), hot)
	Mood.fire(out, _at(Vector2.ZERO, 0.16), 1.3, 3.4, 12.0)
	for a in [0.5, 2.6, 4.7]:      # a pot on three sticks
		Kit.beam(_still, _at(Vector2.from_angle(a) * 0.85, -0.05), _at(Vector2.ZERO, 1.55), 0.022, bark_m["dead"])
	Kit.beam(_still, _at(Vector2.ZERO, 1.5), _at(Vector2.ZERO, 1.05), 0.007, props.iron)
	Kit.ball(_still, 0.19, _at(Vector2.ZERO, 0.9), props.iron, Vector3(1, 0.8, 1))
	block(C, 0.75)
	for i in 5:
		Kit.beam(_still, _at(Vector2(-1.5 + 0.12 * i, 5.2), 0.07 + 0.1 * (i % 2)), _at(Vector2(-1.4 + 0.12 * i, 6.0), 0.07 + 0.1 * (i % 2)), 0.05, bark_m["dead"], 7)


func _cloth(c: Color) -> StandardMaterial3D:
	var k := c.to_html()
	if not _tm.has(k):
		var m := Kit.mat(c, 1.0, 0.0, "grain_n", 1.3)
		m.albedo_texture = load("res://assets/characters/tex/M_Wool.webp")
		m.metallic_specular = 0.08      # wool, not wet leather
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_tm[k] = m
	return _tm[k]


func _bed(p: Vector2, yaw: float, c: Color) -> void:
	var b := Basis(Vector3.UP, yaw)
	var at := at3(p, 0.05)
	c = Color(c.r * 2.2, c.g * 2.2, c.b * 2.2)      # the weave darkens it
	var m := _cloth(c)
	var s := Kit.shape(_still, CapsuleMesh.new(), at, m)
	s.transform = Transform3D(b * Basis(Vector3.RIGHT, PI / 2.0) * Basis.from_scale(Vector3(0.66, 0.98, 0.17)), at)
	var fold := Kit.shape(_still, CapsuleMesh.new(), at, m)
	fold.transform = Transform3D(b * Basis(Vector3.RIGHT, PI / 2.0) * Basis.from_scale(Vector3(0.74, 0.55, 0.22)), at + b * Vector3(0, 0.03, 0.35))
	Kit.cyl(_still, 0.12, 0.12, 0.6, at + b * Vector3(0, 0.1, -0.8), _cloth(c.lightened(0.12)), Vector3(0, rad_to_deg(yaw), 90))


func _log(off: Vector2, yaw: float, long: float = 1.5) -> void:
	var d := Vector3(cos(yaw), 0, -sin(yaw)) * long / 2.0
	Kit.beam(_still, _at(off, 0.24) - d, _at(off, 0.26) + d, 0.25, bark_m["old"], 11)
	block(C + off, 0.4)


## A sheet over a pole, tied down behind.
func _lean_to(off: Vector2, yaw: float) -> void:
	var n := props.group(_still, _at(off), yaw) as Node3D
	for k in [-1.2, 1.2]:
		Kit.beam(n, Vector3(k, -0.1, 0.6), Vector3(k, 1.7, 0.6), 0.035, bark_m["dead"])
	Kit.beam(n, Vector3(-1.4, 1.66, 0.6), Vector3(1.4, 1.66, 0.6), 0.03, bark_m["dead"])
	Kit.shape(n, props.drape(2.7, 2.2, func(_x, z): return clampf(0.8 + z * 0.78, 0.06, 1.68) - 0.07 * sin((z + 1.1) * 1.4), 1.0), Vector3(0, 0, -0.45), props.canvas)
	Kit.beam(n, Vector3(1.2, 1.66, 0.6), Vector3(1.5, 0.0, 1.7), 0.008, props.rope, 4)
	Kit.beam(n, Vector3(-1.2, 1.66, 0.6), Vector3(-1.5, 0.0, 1.7), 0.008, props.rope, 4)
	block(C + off, 1.1)


var _town: Node3D

## Something out of Dunmarrow's yards.
func _village_prop(id: String, off: Vector2, yaw: float, solid: float = 0.0) -> void:
	if _town == null:
		_town = (load("res://scripts/world/dunmarrow.gd")).new()
		_town.visible = false
		add_child(_town)      # only for its models and what they are made of
	var mi: MeshInstance3D = _town.put(out, id, _at(off), yaw)
	mi.visibility_range_end = 0.0
	if solid > 0.0:
		block(C + off, solid)


func _lantern(off: Vector2, up: float) -> void:
	var p := _at(off, up)
	Kit.box(_still, Vector3(0.13, 0.02, 0.13), p + Vector3(0, 0.11, 0), props.iron)
	Kit.box(_still, Vector3(0.13, 0.02, 0.13), p - Vector3(0, 0.11, 0), props.iron)
	Kit.box(out, Vector3(0.08, 0.17, 0.08), p, Kit.glow(Color(1.0, 0.5, 0.16), 2.6))
	Kit.lamp(out, p + Vector3(0, 0, 0.15), Color(1.0, 0.56, 0.24), 1.3, 6.0)


# ---------------- what everyone brings ----------------
func _seat_yaw(off: Vector2) -> float:
	return atan2(-off.x, -off.y)


## A log, pelts, and the skulls with the names on them.
func _things_of_marta(at: Vector2, bed: Vector2, yaw: float) -> void:
	_log(at + at.normalized() * 0.12, _seat_yaw(at), 1.6)
	_bed(C + bed, yaw, Color(0.17, 0.13, 0.1))
	var pelt := Kit.surface("fur", 1.1, Color(0.5, 0.45, 0.4))
	Kit.ball(_still, 0.5, _at(bed, 0.14), pelt, Vector3(1.0, 0.2, 1.5)).rotation.y = yaw
	var bone := Kit.mat(Color(0.42, 0.37, 0.28), 0.75)
	var a := _at(bed + Vector2(-1.2, -1.1))
	var b := _at(bed + Vector2(-0.9, 1.2))
	for p in [a, b]:
		Kit.beam(_still, p - Vector3(0, 0.2, 0), p + Vector3(0, 1.7, 0), 0.03, bark_m["dead"])
	Kit.beam(_still, a + Vector3(0, 1.62, 0), b + Vector3(0, 1.62, 0), 0.008, props.rope, 4)
	for i in 11:
		var p := a.lerp(b, (i + 0.8) / 12.5) + Vector3(0, 1.45, 0)
		Kit.beam(_still, p, p + Vector3(0, 0.17, 0), 0.004, props.rope, 4)
		Kit.ball(_still, 0.052, p, bone, Vector3(1.0, 0.85, 0.9))
		Kit.ball(_still, 0.034, p + Vector3(0.07, -0.02, 0), bone, Vector3(1.7, 0.7, 0.75))


## Bottles, most of them empty, and one candle that he does not let go out.
func _things_of_oswin(at: Vector2, bed: Vector2, yaw: float) -> void:
	_bed(C + bed, yaw, Color(0.1, 0.095, 0.09))
	var c := at + Vector2(0.95, -0.35)
	Kit.box(_still, Vector3(0.6, 0.42, 0.45), _at(c, 0.21), props.wood, Vector3(0, 20, 0))
	block(C + c, 0.4)
	var glass := Kit.mat(Color(0.05, 0.075, 0.045), 0.15, 0.1)
	for i in 5:
		var q := c + Vector2(-0.2 + i * 0.1, -0.1 + 0.12 * (i % 2)) if i < 3 else c + Vector2(0.45, 0.1 + 0.16 * (i - 3))
		Kit.shape(_still, props.lathe([[0.0, 0.0], [0.045, 0.0], [0.048, 0.16], [0.017, 0.22], [0.017, 0.29], [0.0, 0.29]], 12), _at(q, 0.42 if i < 3 else 0.0), glass)
	Kit.cyl(_still, 0.03, 0.035, 0.12, _at(c + Vector2(0.18, 0.08), 0.48), Kit.mat(Color(0.5, 0.44, 0.32), 0.6), Vector3.ZERO, 8)
	Kit.ball(out, 0.013, _at(c + Vector2(0.18, 0.08), 0.57), Kit.glow(Color(1.0, 0.6, 0.25), 4.0), Vector3(0.8, 2.0, 0.8))
	Kit.lamp(out, _at(c + Vector2(0.18, 0.08), 0.75), Color(1.0, 0.6, 0.3), 0.5, 2.6)


## Turnips, and everybody's mending on a line.
func _things_of_ismay(at: Vector2, bed: Vector2, yaw: float) -> void:
	_bed(C + bed, yaw, Color(0.2, 0.19, 0.15))
	props.sack(_still, _at(at + Vector2(-0.95, -0.35)), 0.8)
	props.bucket(_still, _at(at + Vector2(-0.75, 0.2)))
	block(C + at + Vector2(-0.95, -0.2), 0.32)
	var root := Kit.mat(Color(0.3, 0.2, 0.22), 0.8)
	for i in 6:
		Kit.ball(_still, 0.05, _at(at + Vector2(-0.6 + rng.randf_range(-0.3, 0.2), -0.6 + rng.randf_range(-0.2, 0.2)), 0.04), root, Vector3(1, 0.9, 1))
	var a := _at(bed + Vector2(-1.9, 0.9))
	var b := _at(bed + Vector2(1.3, -1.2))
	for p in [a, b]:
		Kit.beam(_still, p - Vector3(0, 0.2, 0), p + Vector3(0, 1.75, 0), 0.03, bark_m["dead"])
	Kit.beam(_still, a + Vector3(0, 1.68, 0), b + Vector3(0, 1.68, 0), 0.007, props.rope, 4)
	for i in 4:
		var p := a.lerp(b, 0.2 + i * 0.2) + Vector3(0, 1.3 - 0.06 * (i % 2), 0)
		Kit.box(_still, Vector3(0.42, 0.66 + 0.12 * (i % 2), 0.012), p, _cloth([Color(0.2, 0.17, 0.13), Color(0.15, 0.1, 0.08), Color(0.24, 0.22, 0.18), Color(0.1, 0.1, 0.1)][i]), Vector3(rng.randf_range(-4, 4), rad_to_deg(-atan2(b.z - a.z, b.x - a.x)), 0))


## A crate that is not hers, on it every lock she has not opened today.
func _things_of_nettle(at: Vector2, bed: Vector2, yaw: float) -> void:
	_bed(C + bed, yaw, Color(0.22, 0.12, 0.06))
	var y := _seat_yaw(at)
	Kit.box(_still, Vector3(0.62, 0.46, 0.5), _at(at + at.normalized() * 0.1, 0.23), props.pale, Vector3(0, rad_to_deg(y), 0))
	block(C + at, 0.35)
	var c := at + Vector2(0.75, 0.75)
	for i in 6:
		var q := c + Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.25, 0.25))
		Kit.box(_still, Vector3(0.09, 0.08, 0.035), _at(q, 0.03), props.iron if i % 2 else props.rust, Vector3(80, rng.randf() * 360, 0))
		props.ring(_still, 0.03, 0.007, _at(q + Vector2(0.0, -0.06), 0.03), props.iron)
	# the box
	Kit.box(_still, Vector3(0.24, 0.16, 0.17), _at(at + Vector2(0.62, -0.1), 0.08), props.iron, Vector3(0, 30, 0))


## Four hundred and twelve books weigh a lot. He brought nine. And a frame, for a bell he does not have.
func _things_of_nine(at: Vector2, _bed_at: Vector2, _yaw: float) -> void:
	var f := at + Vector2(1.35, -0.35)
	for k in [-0.5, 0.5]:
		Kit.beam(_still, _at(f + Vector2(k, 0), -0.1), _at(f + Vector2(k, 0), 1.9), 0.045, props.dark)
	Kit.beam(_still, _at(f + Vector2(-0.66, 0), 1.85), _at(f + Vector2(0.66, 0), 1.85), 0.05, props.dark)
	Kit.beam(_still, _at(f, 1.82), _at(f, 1.4), 0.01, props.rope, 5)
	block(C + f, 0.5)
	var o := at + Vector2(-0.95, 0.15)
	for i in 9:
		Kit.box(_still, Vector3(0.26, 0.05, 0.19), _at(o + Vector2(0.35 * floorf(i / 5.0), 0.02), 0.03 + 0.052 * (i % 5)), Kit.mat([Color(0.12, 0.045, 0.03), Color(0.05, 0.07, 0.06), Color(0.14, 0.1, 0.05)][i % 3], 0.8), Vector3(0, rng.randf_range(-14, 14), 0))
	block(C + o + Vector2(0.15, 0), 0.35)


## As far from the fire as he can sit and still be in the light. The keys lie where he can see them.
func _things_of_cael(at: Vector2, bed: Vector2, yaw: float) -> void:
	_bed(C + bed, yaw, Color(0.14, 0.09, 0.08))
	var k := at + Vector2(-0.75, 0.35)
	props.ring(_still, 0.09, 0.008, _at(k, 0.02), props.iron)
	for i in 9:
		var d := Vector2.from_angle(TAU * i / 9.0)
		Kit.beam(_still, _at(k + d * 0.09, 0.02), _at(k + d * 0.21, 0.02), 0.008, props.iron, 5)
	var soot := Kit.mat(Color(0.012, 0.01, 0.01), 1.0)
	for i in 5:
		Kit.cyl(_still, rng.randf_range(0.08, 0.2), 0.2, 0.012, _at(at + Vector2(rng.randf_range(-0.7, 0.9), rng.randf_range(-0.9, 0.9)), 0.012), soot, Vector3.ZERO, 9)


## Her father's scissors and razor on a clean cloth, and the spade. She has not thrown it away.
func _things_of_ilka(at: Vector2, bed: Vector2, yaw: float) -> void:
	_bed(C + bed, yaw, Color(0.19, 0.09, 0.07))
	var y := _seat_yaw(at)
	Kit.box(_still, Vector3(0.6, 0.44, 0.46), _at(at + at.normalized() * 0.1, 0.22), props.wood, Vector3(0, rad_to_deg(y), 0))
	block(C + at, 0.35)
	var c := at + Vector2(0.72, 0.1)
	Kit.box(_still, Vector3(0.42, 0.01, 0.3), _at(c, 0.03), _cloth(Color(0.24, 0.22, 0.19)), Vector3(0, 24, 0))
	for k in [-1.0, 1.0]:
		Kit.beam(_still, _at(c + Vector2(-0.1, 0.01 * k), 0.045), _at(c + Vector2(0.06, 0.018 * k), 0.045), 0.005, props.iron, 5)
		props.ring(_still, 0.02, 0.004, _at(c + Vector2(0.08, 0.026 * k), 0.045), props.iron)
	Kit.box(_still, Vector3(0.15, 0.012, 0.02), _at(c + Vector2(0.02, 0.09), 0.045), props.dark, Vector3(0, 16, 0))
	var s := bed + Vector2(1.05, 0.2)
	Kit.beam(_still, _at(s, -0.1), _at(s + Vector2(0.12, 0.05), 1.25), 0.018, bark_m["dead"], 7)
	Kit.box(_still, Vector3(0.2, 0.28, 0.02), _at(s, 0.08), props.rust, Vector3(4, 20, -5))


## A dark blanket and a mirror. Three nests, made of other people's things.
func _things_of_sabeth(at: Vector2, bed: Vector2, yaw: float) -> void:
	_bed(C + bed, yaw, Color(0.09, 0.05, 0.08))
	var c := at + Vector2(-0.2, 1.3)
	Kit.box(_still, Vector3(0.4, 0.26, 0.3), _at(c, 0.13), props.dark, Vector3(0, 70, 0))
	Kit.cyl(_still, 0.09, 0.09, 0.012, _at(c, 0.36), Kit.mat(Color(0.3, 0.32, 0.36), 0.08, 0.95), Vector3(80, 60, 0), 18)
	block(C + c, 0.3)
	for i in 3:
		var q := bed + Vector2(0.4 + 0.75 * i, -1.35 - 0.2 * (i % 2))
		var m := _cloth([Color(0.2, 0.13, 0.08), Color(0.13, 0.12, 0.1), Color(0.07, 0.07, 0.08)][i])
		for k in 7:
			var a := TAU * k / 7.0
			Kit.ball(_still, 0.12, _at(q + Vector2.from_angle(a) * 0.2, 0.04), m, Vector3(1.2, 0.5, 1.0)).rotation.y = -a
	Kit.shape(_still, props.lathe([[0.0, 0.0], [0.05, 0.0], [0.055, 0.1], [0.04, 0.13], [0.0, 0.13]], 12), _at(bed + Vector2(0.4, -1.35), 0.05), props.iron)
