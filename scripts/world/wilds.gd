class_name Wilds
extends Node3D
## The shore, the forest and the beast's den: ground, plants, rocks, wreck, and where one can walk.
## The sea lies toward +Z, the way inland is -Z. The den is a separate cave around z = -400.

const PATH := [Vector2(2, -3), Vector2(0, -16), Vector2(1, -30), Vector2(-7, -44), Vector2(-3, -60), Vector2(5, -70), Vector2(0, -84), Vector2(0, -104), Vector2(0, -113)]
const TRAILS := [[Vector2(-5, -52), Vector2(-22, -52), 3.2], [Vector2(2, -66), Vector2(19, -66), 3.2], [Vector2(6, -88), Vector2(16, -92), 3.6], [Vector2(-6, -88), Vector2(-17, -92), 3.6], [Vector2(4, -36), Vector2(13, -38), 3.6]]
const CLEARING := Vector2(0, -84)
const LAIR := Vector3(0, 0, -400)
const DEN := [Vector2(0, 0), Vector2(-3, -9), Vector2(2, -19), Vector2(0, -30), Vector2(0, -40)]
const DEN_OUT := [Vector2(0, -54), Vector2(4, -65), Vector2(2, -74)]
const ARENA := Vector2(0, -447)
const ARENA_R := 10.5
const STRAW := [Vector2(-1.9, -104.9), Vector2(1.8, -105.8), Vector2(-1.5, -106.9), Vector2(2.0, -107.8), Vector2(-2.0, -108.8), Vector2(1.5, -109.7), Vector2(-1.4, -110.6)]
const RHYME := Vector2(-3.1, -99.6)
const WITCH := [Vector3(-10.8, -35.5, 0.95), Vector3(3.6, -50.5, 1.1), Vector3(-5.2, -71.5, 1.0), Vector3(12.8, -76.8, 1.15), Vector3(-13.2, -80.5, 1.05), Vector3(9.6, -99.0, 1.0)]   # x, z, size
const FAINT := 0.5            # glow of an unlit rune
const WATER := 6.35          # creek level

var n1 := FastNoiseLite.new()
var n2 := FastNoiseLite.new()
var blocks := []             # [Vector2, radius]
var cells := {}              # blocks by 4 m cell
var net_shut := true
var gate_shut := true
var dam_shut := true
var ship: Ship
var net: Node3D
var gate: Node3D
var dam: Node3D
var stones := {}             # id -> {node, glyph, light}
var hung: Array[Node3D] = []   # the straw figures, swaying
var flood: Node3D
var eyes := []               # what looks back out of the dark: {node, away}
var bark_m := {}
var fol_m := {}
var rock_m: StandardMaterial3D
var ground_m: ShaderMaterial
var out: Node3D
var den: Node3D
var rng := RandomNumberGenerator.new()


func _init() -> void:
	n1.seed = 3
	n1.frequency = 0.03
	n1.fractal_octaves = 3
	n2.seed = 8
	n2.frequency = 0.16
	n2.fractal_octaves = 3
	rng.seed = 77


# ---------------- shape of the land ----------------
static func seg_d(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	return p.distance_to(a + ab * clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0))


static func path_d(p: Vector2) -> float:
	var d := 1e9
	for i in PATH.size() - 1:
		d = minf(d, seg_d(p, PATH[i], PATH[i + 1]))
	return d


## Signed distance to where one can walk: negative inside.
static func open_d(p: Vector2) -> float:
	if p.y < -300.0:
		var q := Vector2(p.x, p.y + 400.0)
		var e := p.distance_to(ARENA) - ARENA_R
		for i in DEN.size() - 1:
			e = minf(e, seg_d(q, DEN[i], DEN[i + 1]) - 1.35)
		for i in DEN_OUT.size() - 1:
			e = minf(e, seg_d(q, DEN_OUT[i], DEN_OUT[i + 1]) - 1.35)
		return e
	var k := Vector2(absf(p.x) - 31.0, absf(p.y - 6.8) - 9.8)
	var d := Vector2(maxf(k.x, 0.0), maxf(k.y, 0.0)).length() + minf(maxf(k.x, k.y), 0.0)
	for i in PATH.size() - 1:
		var r := 1.7 if i < 1 else (2.6 if i == 1 else (5.5 if i < 7 else 1.9))
		d = minf(d, seg_d(p, PATH[i], PATH[i + 1]) - r)
	for t in TRAILS:
		d = minf(d, seg_d(p, t[0], t[1]) - t[2])
	return minf(d, p.distance_to(CLEARING) - 10.5)


static func _creek_z(x: float) -> float:
	return -62.0 + 2.5 * sin(x * 0.09)


func path_y(z: float) -> float:
	return lerpf(2.0, 8.0, smoothstep(-2.0, -29.0, z)) + (n1.get_noise_2d(40.0, z) * 1.6 * smoothstep(-26.0, -40.0, z))


func height(x: float, z: float) -> float:
	if z < -300.0:
		return 0.04
	var p := Vector2(x, z)
	var d := path_d(p)
	var beach := 1.75 - 0.105 * maxf(z, -7.0) + n1.get_noise_2d(x * 1.5, z * 1.5) * 0.5 + n2.get_noise_2d(x, z) * 0.12
	var top := 8.0 + n1.get_noise_2d(x, z) * 3.0 + n2.get_noise_2d(x, z) * 0.55
	var o := open_d(p)
	if z < -20.0:
		top += minf(11.0, 0.05 * pow(maxf(0.0, o - 1.0), 2.0))
	var edge := -5.6 + n1.get_noise_2d(x * 2.2, 90.0) * 5.0
	var b := smoothstep(edge, edge - 4.4 - n2.get_noise_2d(x, 7.0) * 2.0, z)
	var h := lerpf(beach, top, b)
	h += smoothstep(33.0, 50.0, absf(x)) * (10.0 + n1.get_noise_2d(x, z) * 9.0) * (1.0 - smoothstep(20.0, 34.0, z) * 0.7)
	var wide := lerpf(4.4, 9.0, smoothstep(-22.0, -40.0, z))
	var w := (1.0 - smoothstep(1.5, wide, d)) * smoothstep(1.0, -5.0, z)
	h = lerpf(h, path_y(z) + n2.get_noise_2d(x * 1.3, z * 1.3) * 0.22, w)
	var c := absf(z - _creek_z(x))
	h = lerpf(h, minf(h, WATER - 0.38 + n2.get_noise_2d(x * 2.0, z * 2.0) * 0.4), 1.0 - smoothstep(1.2, 5.2, c))
	var cl := p.distance_to(CLEARING)
	h = lerpf(h, 7.9 + n2.get_noise_2d(x, z) * 0.18, 1.0 - smoothstep(8.0, 13.0, cl))
	# the den is a mound with a dark mouth
	var md := p.distance_to(Vector2(0, -119))
	h += (1.0 - smoothstep(4.0, 17.0, md)) * 9.0 * (smoothstep(1.7, 3.8, d) if z > -114.5 else 1.0)
	return h


func normal_at(x: float, z: float) -> Vector3:
	return Vector3(height(x - 0.5, z) - height(x + 0.5, z), 1.0, height(x, z - 0.5) - height(x, z + 0.5)).normalized()


func block(p: Vector2, r: float) -> void:
	var b := [p, r]
	blocks.append(b)
	var c := Vector2i(floori(p.x / 4.0), floori(p.y / 4.0))
	for i in range(-1, 2):
		for j in range(-1, 2):
			var k := c + Vector2i(i, j)
			if not cells.has(k):
				cells[k] = []
			cells[k].append(b)


## Feet may go again where something stood exactly there.
func unblock(p: Vector2) -> void:
	var gone := func(b: Array) -> bool: return not (b[0] as Vector2).is_equal_approx(p)
	blocks = blocks.filter(gone)
	var c := Vector2i(floori(p.x / 4.0), floori(p.y / 4.0))
	for i in range(-1, 2):
		for j in range(-1, 2):
			var k := c + Vector2i(i, j)
			if cells.has(k):
				cells[k] = cells[k].filter(gone)


## Pushes a wished-for position back to where feet can go.
func settle(p: Vector2, r: float = 0.32) -> Vector2:
	for pass_n in 3:
		for b in cells.get(Vector2i(floori(p.x / 4.0), floori(p.y / 4.0)), []):
			var d: Vector2 = p - b[0]
			var lim: float = b[1] + r
			if d.length() < lim:
				p = b[0] + (d.normalized() if d.length() > 0.001 else Vector2.RIGHT) * lim
		var o := open_d(p)
		if o > 0.0:
			var e := 0.15
			var g := Vector2(open_d(p + Vector2(e, 0)) - open_d(p - Vector2(e, 0)), open_d(p + Vector2(0, e)) - open_d(p - Vector2(0, e)))
			if g.length() > 0.0001:
				p -= g.normalized() * o
	if net_shut and p.y < -7.6 and p.y > -300.0:
		p.y = -7.6
	if gate_shut and p.y < -101.8 and p.y > -300.0:
		p.y = -101.8
	if dam_shut and p.y < -455.6:
		p.y = -455.6
	return p


## Whether a camera can be at this spot, or a wall is there.
func lens_fits(p: Vector2) -> bool:
	return settle(p, 0.12).distance_to(p) < 0.01


func surface_at(p: Vector2) -> String:
	if p.y < -300.0:
		return "stone"
	if absf(p.y - _creek_z(p.x)) < 2.2 and height(p.x, p.y) < WATER + 0.05:
		return "splash"
	if p.y > 14.2:
		return "splash"
	return "sand" if p.y > -5.0 else "leaf"


# ---------------- building ----------------
func _tex(id: String) -> Texture2D:
	return load("res://assets/textures/%s.png" % id)


func _materials() -> void:
	for spec in [["bark", Color(0.42, 0.36, 0.31), 0.55], ["old", Color(0.36, 0.33, 0.29), 0.85], ["dead", Color(0.3, 0.27, 0.24), 0.25], ["cut", Color(0.5, 0.36, 0.22), 0.1], ["wetroot", Color(0.26, 0.2, 0.16), 0.2]]:
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/bark.gdshader")
		m.set_shader_parameter("albedo_t", _tex("bark_albedo"))
		m.set_shader_parameter("normal_t", _tex("bark_normal"))
		m.set_shader_parameter("orm_t", _tex("bark_orm"))
		m.set_shader_parameter("moss_t", _tex("moss_albedo"))
		m.set_shader_parameter("noise", Kit.noise())
		m.set_shader_parameter("tint", spec[1])
		m.set_shader_parameter("moss", spec[2])
		bark_m[spec[0]] = m
	for spec in [["fir", Color(0.34, 0.42, 0.34), Color(0.3, 0.27, 0.2), 0.1, 0.25, 0.35], ["leaves", Color(0.42, 0.45, 0.28), Color(0.5, 0.3, 0.16), 0.13, 0.5, 0.3], ["fern", Color(1.0, 1.0, 0.92), Color(0.95, 0.8, 0.64), 0.05, 0.25, 0.32], ["grass", Color(0.4, 0.42, 0.27), Color(0.45, 0.38, 0.22), 0.07, 0.4, 0.7],
			["bracken", Color(1.0, 0.95, 0.88), Color(0.86, 0.76, 0.68), 0.04, 0.25, 0.32], ["nettle", Color(0.5, 0.54, 0.45), Color(0.4, 0.35, 0.26), 0.05, 0.2, 0.3], ["tallgrass", Color(0.4, 0.38, 0.29), Color(0.42, 0.34, 0.21), 0.09, 0.25, 0.7],
			["hazel", Color(0.5, 0.49, 0.4), Color(0.6, 0.4, 0.27), 0.07, 0.25, 0.25], ["bramble", Color(0.48, 0.48, 0.42), Color(0.54, 0.35, 0.27), 0.03, 0.2, 0.3], ["dock", Color(0.46, 0.48, 0.38), Color(0.44, 0.31, 0.2), 0.02, 0.18, 0.3]]:
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/foliage.gdshader")
		m.set_shader_parameter("card", _tex(spec[0]))
		m.set_shader_parameter("tint", spec[1])
		m.set_shader_parameter("dry", spec[2])
		m.set_shader_parameter("dryness", 0.8)
		m.set_shader_parameter("sway", spec[3])
		m.set_shader_parameter("glow", spec[4])
		m.set_shader_parameter("up", spec[5])
		fol_m[spec[0]] = m
	rock_m = Kit.surface("rock", 0.32, Color(0.36, 0.36, 0.35), 0.35)
	ground_m = _ground(0.0)


func _ground(cave: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/terrain.gdshader")
	for id in ["sand", "litter", "earth", "rock"]:
		var f: String = "mud" if id == "earth" else id
		m.set_shader_parameter(id + "_a", _tex(f + "_albedo"))
		m.set_shader_parameter(id + "_n", _tex(f + "_normal"))
	m.set_shader_parameter("moss_a", _tex("moss_albedo"))
	m.set_shader_parameter("noise", Kit.noise())
	m.set_shader_parameter("cave", cave)
	m.set_shader_parameter("shore", 0.0 if cave > 0.0 else 1.0)
	return m


## The puddles mirror this air (the same settings that Mood.make gets).
func mirror(o: Dictionary, bright: float = 0.17) -> void:
	var f: Color = o.get("fog", Color(0.1, 0.12, 0.13))
	var g: Color = o.get("glow", Color.BLACK)
	var k: float = o.get("glow_power", 0.2)
	var s: Color = o.get("sun", Color(0.6, 0.7, 0.85))
	f = f.lerp(Color(s.r, s.g, s.b) * f.get_luminance() * 1.2, 0.45)   # the sun warms the haze
	ground_m.set_shader_parameter("sky_c", Vector3(f.r, f.g, f.b) * bright)
	ground_m.set_shader_parameter("glow_c", Vector3(g.r, g.g, g.b) * k * 0.7 * bright / 0.17)
	ground_m.set_shader_parameter("glow_dir", o.get("sun_dir", Vector3.UP))


## Ruts, puddles and trodden mud from a map drawn by tools/make_village_textures.py.
func road(id: String, rect: Rect2) -> void:
	ground_m.set_shader_parameter("road_t", _tex(id))
	ground_m.set_shader_parameter("road_rect", Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y))
	ground_m.set_shader_parameter("road_on", 1.0)


func build(with_out: bool) -> void:
	_materials()
	road("forest_road", Rect2(-30, -126, 60, 124))
	ground_m.set_shader_parameter("floor_a", load("res://assets/nature/wood_floor.png"))
	ground_m.set_shader_parameter("floor_n", load("res://assets/nature/wood_floor_n.png"))
	ground_m.set_shader_parameter("wild", 1.0)
	if with_out:
		out = Node3D.new()
		add_child(out)
		_terrain()
		_shore()
		_forest()
		_landmarks()
	else:
		den = Node3D.new()
		den.position = LAIR
		add_child(den)
		_den()


func _terrain() -> void:
	var step := 0.8
	var x0 := -62.0
	var z0 := -134.0
	var nx := 156
	var nz := 226
	var hs := PackedFloat32Array()
	hs.resize(nx * nz)
	for j in nz:
		for i in nx:
			hs[j * nx + i] = height(x0 + i * step, z0 + j * step)
	# four pieces, so what is behind the camera is not drawn
	var pieces := 4
	for k in pieces:
		var j0 := k * (nz - 1) / pieces
		var j1 := (k + 1) * (nz - 1) / pieces
		var vs := PackedVector3Array()
		var ns := PackedVector3Array()
		var cs := PackedColorArray()
		var ix := PackedInt32Array()
		for j in range(j0, j1 + 1):
			for i in nx:
				var x := x0 + i * step
				var z := z0 + j * step
				var h := hs[j * nx + i]
				vs.append(Vector3(x, h, z))
				var l := hs[j * nx + maxi(i - 1, 0)]
				var r := hs[j * nx + mini(i + 1, nx - 1)]
				var u := hs[maxi(j - 1, 0) * nx + i]
				var d := hs[mini(j + 1, nz - 1) * nx + i]
				ns.append(Vector3(l - r, 2.0 * step, u - d).normalized())
				var p := Vector2(x, z)
				var pd := path_d(p)
				var sand := smoothstep(-9.0, -4.5, z + n1.get_noise_2d(x * 2.0, 5.0) * 5.0) * (1.0 - smoothstep(3.6, 5.2, h))
				var mud := (1.0 - smoothstep(0.7, 2.3, pd + n2.get_noise_2d(x, z) * 1.2)) * (1.0 - sand)
				mud = maxf(mud, 1.0 - smoothstep(2.0, 4.5, absf(z - _creek_z(x))) if z < -40.0 else 0.0)
				var moss := clampf(0.5 + n1.get_noise_2d(x * 2.4 + 50.0, z * 2.4) * 1.5, 0.0, 1.0) * (1.0 - sand)
				cs.append(Color(sand, mud, moss))
		var rows := j1 - j0 + 1
		for j in rows - 1:
			for i in nx - 1:
				var a := j * nx + i
				ix.append_array([a, a + 1, a + nx, a + 1, a + nx + 1, a + nx])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = vs
		arr[Mesh.ARRAY_NORMAL] = ns
		arr[Mesh.ARRAY_COLOR] = cs
		arr[Mesh.ARRAY_INDEX] = ix
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		Kit.shape(out, am, Vector3.ZERO, ground_m)


## Puts game materials on a prop's surfaces and returns its mesh.
func prop_mesh(id: String, bark: String = "bark") -> ArrayMesh:
	var key := id + "|" + bark
	if Kit._tex.has(key) and Kit._tex[key][1] == bark_m:
		return Kit._tex[key][0]
	var sc: Node = (load("res://assets/props/%s.glb" % id) as PackedScene).instantiate()
	var mi := HeroModel._find(sc, "MeshInstance3D") as MeshInstance3D
	var am := (mi.mesh as ArrayMesh).duplicate() as ArrayMesh
	for s in am.get_surface_count():
		var nm := am.surface_get_material(s).resource_name if am.surface_get_material(s) else am.surface_get_name(s)
		if fol_m.has(nm):
			am.surface_set_material(s, fol_m[nm])
		elif nm == "cut":
			am.surface_set_material(s, bark_m["cut"])
		else:
			am.surface_set_material(s, bark_m[bark])
	sc.free()
	Kit._tex[key] = [am, bark_m]
	return am


func plant(parent: Node3D, id: String, pos: Vector3, yaw: float, size: float = 1.0, bark: String = "bark", tilt := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = prop_mesh(id, bark)
	mi.transform = Transform3D(Basis.from_euler(Vector3(tilt.x, yaw, tilt.z)).scaled(Vector3.ONE * size), pos)
	parent.add_child(mi)
	return mi


## Low plants and how far off they are still drawn.
const SMALL := {"grass": 32.0, "fern": 42.0, "bush": 42.0, "bracken": 40.0, "nettle": 32.0, "tallgrass": 34.0, "hazel": 52.0, "bramble": 42.0, "dock": 20.0, "branch": 28.0, "toadstool": 14.0}


func _forest() -> void:
	var sets := {}   # "id|bark|cell" -> [Transform3D]
	var put := func(id: String, bark: String, x: float, z: float, size: float, sink: float, lean: float) -> void:
		var cell := "%s|%s|%d|%d" % [id, bark, floori(x / 22.0), floori(z / 22.0)]
		if not sets.has(cell):
			sets[cell] = []
		var b := Basis.from_euler(Vector3(rng.randfn(0, lean), rng.randf() * TAU, rng.randfn(0, lean))).scaled(Vector3(size, size * rng.randf_range(0.92, 1.1), size))
		sets[cell].append(Transform3D(b, Vector3(x, height(x, z) - sink, z)))
	var wood := {}   # what Nature plants: kind -> [Transform3D]
	var grow := func(id: String, x: float, z: float, size: float, sink: float, lean: float) -> void:
		if not wood.has(id):
			wood[id] = []
		var b := Basis.from_euler(Vector3(rng.randfn(0, lean), rng.randf() * TAU, rng.randfn(0, lean))).scaled(Vector3(size, size * rng.randf_range(0.92, 1.12), size))
		wood[id].append(Transform3D(b, Vector3(x, height(x, z) - sink, z)))
	for w: Vector3 in WITCH:
		grow.call("witchtree", w.x, w.y, w.z, 0.25, 0.03)
		block(Vector2(w.x, w.y), Nature.trunk("witchtree", w.z))
	# trees: bare trunks where one walks, then a wall of boughs down to the ground
	var x := -44.0
	while x < 44.0:
		var z := -128.0
		while z < -6.0:
			var px := x + rng.randf_range(-1.6, 1.6)
			var pz := z + rng.randf_range(-1.6, 1.6)
			var p := Vector2(px, pz)
			var o := open_d(p)
			var pd := path_d(p)
			z += 3.7
			if pz > -11.0 and rng.randf() < 0.45:
				continue
			if absf(pz - _creek_z(px)) < 2.2 or p.distance_to(Vector2(0, -119)) < 8.0 and absf(px) < 3.5:
				continue
			if p.distance_to(CLEARING) < 11.0 or pd < 2.9:
				continue
			if WITCH.any(func(w): return p.distance_to(Vector2(w.x, w.y)) < 4.6 * w.z):
				continue
			var inside := o < 0.4
			if inside and (rng.randf() < 0.55 or _near_mark(p)):
				continue
			if o > 16.0 and rng.randf() < 0.35 or o > 30.0:
				continue
			var k := rng.randf()
			var near_shore: bool = pz > -20.0
			if near_shore and k < 0.4 or not near_shore and k < 0.05:
				put.call(["gnarl_a", "gnarl_b"][rng.randi() % 2], "old", px, pz, rng.randf_range(0.95, 1.6), 0.1, 0.09)
				if o < 3.0:
					block(p, 0.55)
			elif o < 2.4:
				# standing by the way: dead wood and high-boughed firs
				if k < 0.42:
					var id: String = ["wither1", "wither2", "wither3", "wither4", "wither7", "wither3"][rng.randi() % 6]
					var s := rng.randf_range(0.6, 0.85) if id in ["wither1", "wither2"] else rng.randf_range(0.85, 1.25)
					grow.call(id, px, pz, s, 0.12, 0.07)
					block(p, Nature.trunk(id, s))
				elif k < 0.7:
					put.call(["fir_a", "fir_b", "fir_c"][rng.randi() % 3], "bark", px, pz, rng.randf_range(0.8, 1.15), 0.12, 0.025)
					block(p, 0.6)
				else:
					var s := rng.randf_range(1.5, 2.1)
					grow.call("fir2", px, pz, s, 0.1, 0.03)
					block(p, Nature.trunk("fir2", s))
			elif k < 0.2:
				var id: String = ["wither1", "wither2", "wither5", "wither6", "wither3", "wither4"][rng.randi() % 6]
				grow.call(id, px, pz, rng.randf_range(0.5, 0.75) if id in ["wither5", "wither6"] else rng.randf_range(0.7, 1.15), 0.15, 0.08)
			elif k < 0.29:
				grow.call(["maple1", "maple2", "maple3", "maple4"][rng.randi() % 4], px, pz, rng.randf_range(0.9, 1.3), 0.1, 0.05)
			elif k < 0.42:
				grow.call(["fir4", "fir5"][rng.randi() % 2], px, pz, rng.randf_range(1.2, 2.0), 0.15, 0.05)
			else:
				grow.call(["fir1", "fir2", "fir3", "fir6"][rng.randi() % 4], px, pz, rng.randf_range(1.45, 2.25), 0.2, 0.035)
		x += 3.7
	# thicket: young firs and maples that close the gaps between the trunks
	for i in 1500:
		var p := Vector2(rng.randf_range(-32, 32), rng.randf_range(-124, -10))
		var o := open_d(p)
		if o < 0.5 or o > 11.0 or path_d(p) < 2.4 or _near_mark(p) or height(p.x, p.y) < WATER + 0.2:
			continue
		if n1.get_noise_2d(p.x * 3.0 - 90.0, p.y * 3.0) < -0.12 or rng.randf() < 0.35:
			continue
		if rng.randf() < 0.62:
			grow.call(["fir7", "fir8", "fir9"][rng.randi() % 3], p.x, p.y, rng.randf_range(0.7, 1.4 + minf(o, 4.0) * 0.28), 0.05, 0.08)
		else:
			grow.call(["sapling1", "sapling2", "sapling3"][rng.randi() % 3], p.x, p.y, rng.randf_range(0.5, 1.15), 0.03, 0.12)
	# pale flowers in rings under the old trees and round the clearing
	for w: Vector3 in WITCH:
		for i in 26:
			var a := TAU * i / 26.0 + rng.randf_range(-0.07, 0.07)
			var q := Vector2(w.x, w.y) + Vector2(cos(a), sin(a)) * (4.9 + rng.randf_range(-0.25, 0.25)) * w.z
			if height(q.x, q.y) < WATER + 0.2:
				continue
			if i % 3 == 0:
				grow.call(["daisy1", "daisy2", "daisy3"][rng.randi() % 3], q.x, q.y, rng.randf_range(0.5, 0.85), 0.03, 0.15)
			else:
				put.call("toadstool", "bark", q.x, q.y, rng.randf_range(1.0, 2.0), 0.0, 0.08)
	for i in 60:
		var a := rng.randf() * TAU
		var q := CLEARING + Vector2(cos(a), sin(a)) * rng.randf_range(6.5, 10.5)
		if path_d(q) > 1.8:
			grow.call(["daisy1", "daisy2", "daisy3"][rng.randi() % 3], q.x, q.y, rng.randf_range(0.45, 0.85), 0.03, 0.15)
	# undergrowth: seas of bracken, nettles in the wet, dry grass where light falls, thorns along the edges
	for i in 9800:
		var px := rng.randf_range(-36, 36)
		var pz := rng.randf_range(-123, -7)
		var p := Vector2(px, pz)
		var o := open_d(p)
		var pd := path_d(p)
		if o > 15.0 or pd < 1.2 or height(px, pz) < WATER + 0.15:
			continue
		if p.distance_to(CLEARING) < 7.0 and rng.randf() < 0.8:
			continue
		var patch := n1.get_noise_2d(px * 2.3 + 200.0, pz * 2.3)
		var wet := absf(pz - _creek_z(px)) < 8.0
		var k := rng.randf()
		var big := pd > 2.4 and o > 0.5 and not _near_mark(p)
		if patch > 0.02 and k < 0.6:
			put.call("bracken", "bark", px, pz, rng.randf_range(0.55, 1.15) * (1.0 if pd > 2.0 else 0.65), 0.03, 0.1)
		elif wet and k < 0.55 or patch < -0.22 and k < 0.35:
			put.call("nettle", "bark", px, pz, rng.randf_range(0.55, 1.05), 0.03, 0.06)
		elif patch < 0.06 and k < 0.72:
			put.call("tallgrass", "bark", px, pz, rng.randf_range(0.45, 0.95), 0.03, 0.1)
		elif k < 0.78:
			put.call("dock", "bark", px, pz, rng.randf_range(0.7, 1.3), 0.01, 0.08)
		elif k < 0.84:
			put.call("fern", "bark", px, pz, rng.randf_range(0.6, 1.2), 0.03, 0.12)
		elif k < 0.89:
			if big:
				put.call("hazel", "bark", px, pz, rng.randf_range(0.8, 1.5), 0.05, 0.08)
		elif k < 0.94:
			if big:
				put.call("bramble", "bark", px, pz, rng.randf_range(0.7, 1.25), 0.03, 0.05)
		elif k < 0.955:
			if big:
				put.call("fir_young" if k < 0.948 else "bush", "bark", px, pz, rng.randf_range(0.5, 1.1), 0.05, 0.06)
		elif k < 0.98:
			put.call("branch", "old", px, pz, rng.randf_range(0.5, 1.3), 0.0, 0.05)
		else:
			put.call("toadstool", "bark", px, pz, rng.randf_range(0.8, 1.6), 0.0, 0.05)
	for i in 34:
		var px := rng.randf_range(-24, 24)
		var pz := rng.randf_range(-112, -30)
		var o := open_d(Vector2(px, pz))
		if o < 0.8 or o > 11.0:
			continue
		if rng.randf() < 0.6:
			put.call("log", "old", px, pz, rng.randf_range(0.6, 1.1), 0.12, 0.06)
		else:
			grow.call("witchstump", px, pz, rng.randf_range(0.7, 1.25), 0.08, 0.06)
	for key in sets:
		var id: String = key.get_slice("|", 0)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = prop_mesh(id, key.get_slice("|", 1))
		mm.instance_count = sets[key].size()
		for i in sets[key].size():
			mm.set_instance_transform(i, sets[key][i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		if SMALL.has(id):
			mi.visibility_range_end = SMALL[id] * (0.75 if Mood.plain() else 1.0)
			mi.visibility_range_end_margin = 5.0
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		out.add_child(mi)
		if id in ["fir_a", "fir_b", "fir_c", "gnarl_a", "gnarl_b", "fir_young"]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var sm := MultiMesh.new()
			sm.transform_format = MultiMesh.TRANSFORM_3D
			sm.mesh = _shade(id, mm.mesh.get_aabb())
			sm.instance_count = mm.instance_count
			for i in mm.instance_count:
				sm.set_instance_transform(i, sets[key][i])
			var si := MultiMeshInstance3D.new()
			si.multimesh = sm
			si.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			out.add_child(si)
	Nature.scatter(out, wood)
	_charms()
	_eyes()
	# creek
	var w := Kit.sea(out, Vector2(110, 16), Vector3(0, WATER, -62), 2.0)
	var wm := w.material_override as ShaderMaterial
	wm.set_shader_parameter("swell", 0.0)
	wm.set_shader_parameter("foam_amount", 0.35)
	wm.set_shader_parameter("deep", Color(0.006, 0.012, 0.012))
	wm.set_shader_parameter("shallow", Color(0.018, 0.026, 0.022))
	plant(out, "log", Vector3(-8.5, height(-8.5, -59.4) + 0.1, -61.5), 1.25, 1.25, "old")
	for i in 26:
		var px := rng.randf_range(-20, 20)
		_rock(out, Vector3(px, WATER - 0.35, _creek_z(px) + rng.randf_range(-3.0, 3.0)), rng.randf_range(0.18, 0.55), absf(px + 2) > 2.5)
	Nature.mist(out, Rect2(-46, -130, 92, 124), height, 0.085, 1.5)


## Three crossed sticks and a twist of hair, hung where the old trees reach over the way.
func _charms() -> void:
	var stick := Kit.mat(Color(0.13, 0.1, 0.075), 0.95, 0.0, "grain_n", 4.0)
	var cord := Kit.mat(Color(0.2, 0.17, 0.12), 1.0)
	var bone := Kit.mat(Color(0.4, 0.36, 0.28), 0.7)
	var n := 0
	for w: Vector3 in WITCH:
		for i in 4:
			var a := rng.randf() * TAU
			var q := Vector2(w.x, w.y) + Vector2(cos(a), sin(a)) * rng.randf_range(2.2, 3.6) * w.z
			var f := Node3D.new()
			out.add_child(f)
			f.position = Vector3(q.x, height(q.x, q.y) + rng.randf_range(3.4, 4.4), q.y)
			f.rotation.y = rng.randf() * TAU
			var y := -rng.randf_range(0.7, 1.5)
			var r := rng.randf_range(0.16, 0.3)
			Kit.beam(f, Vector3(0, 0.9, 0), Vector3(0, y, 0), 0.006, cord, 4)
			var c := Vector3(0, y - r, 0)
			var pts := []
			for k in 3:
				pts.append(c + Vector3(sin(TAU * k / 3.0), cos(TAU * k / 3.0), 0) * r)
			for k in 3:
				var d: Vector3 = (pts[(k + 1) % 3] - pts[k]) * 0.16
				Kit.beam(f, pts[k] - d, pts[(k + 1) % 3] + d, 0.011, stick, 5)
				Kit.ball(f, 0.02, pts[k], cord)
			if n % 2 == 0:   # some wear a little figure: a body, two arms, two legs
				Kit.beam(f, c + Vector3(0, r * 1.5, 0.01), c - Vector3(0, r * 0.35, -0.01), 0.009, stick, 5)
				Kit.beam(f, c + Vector3(-r * 0.6, r * 0.7, 0.01), c + Vector3(r * 0.6, r * 0.25, 0.01), 0.008, stick, 5)
				for s in [-1, 1]:
					Kit.beam(f, c - Vector3(0, r * 0.3, -0.01), c + Vector3(s * r * 0.45, -r * 1.25, 0.01), 0.008, stick, 5)
			else:
				for k in 3:
					Kit.beam(f, pts[1 + k % 2] + Vector3(0.03 * k, 0, 0), pts[1 + k % 2] + Vector3(0.03 * k, -0.18 - 0.05 * k, 0), 0.003, cord, 3)
					Kit.beam(f, pts[1 + k % 2] + Vector3(0.03 * k, -0.18 - 0.05 * k, 0), pts[1 + k % 2] + Vector3(0.03 * k, -0.27 - 0.05 * k, 0.01), 0.009, bone, 5)
			Kit.bake(f)
			hung.append(f)
			n += 1


## Pairs of eyes back among the trees. They go out before one can come near.
func _eyes() -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.75, 0.8, 0.6) * 1.6
	for q: Vector3 in [Vector3(-15.5, 1.9, -42), Vector3(11.5, 2.5, -57), Vector3(-15, 1.2, -62), Vector3(16, 2.3, -83), Vector3(-10.5, 2.7, -100), Vector3(11.5, 1.6, -106), Vector3(-9.5, 2.2, -28), Vector3(13, 2.6, -29)]:
		var e := Node3D.new()
		out.add_child(e)
		e.position = Vector3(q.x, height(q.x, q.z) + q.y, q.z)
		for s in [-1, 1]:
			Kit.ball(e, 0.021, Vector3(s * 0.062, 0.012 * s, 0), m, Vector3(1.0, 0.75, 1.0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		e.visible = false
		eyes.append({"node": e, "away": rng.randf_range(0.0, 12.0)})


func _look_back(dt: float) -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return
	var t := Time.get_ticks_msec() * 0.001
	for i in eyes.size():
		var e: Dictionary = eyes[i]
		var n: Node3D = e["node"]
		var d := cam.global_position.distance_to(n.global_position)
		e["away"] -= dt
		if d < 11.0:
			e["away"] = 25.0   # gone, and in no hurry to come back
		n.visible = e["away"] <= 0.0 and d < 34.0 and fposmod(t + i * 1.9, 5.3) > 0.16 and fposmod(t * 0.05 + i * 0.37, 1.0) > 0.4
		if n.visible:
			n.look_at(cam.global_position, Vector3.UP)


## A few dozen big triangles in the shape of a tree: enough for dappled shade, almost free to draw.
func _shade(id: String, b: AABB) -> ArrayMesh:
	if Kit._tex.has("shade_" + id):
		return Kit._tex["shade_" + id]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := b.end.y
	var wide := maxf(b.size.x, b.size.z) * 0.5
	var fir := id.begins_with("fir")
	var g := RandomNumberGenerator.new()
	g.seed = hash(id)
	for i in 5:
		var a := TAU * i / 5.0
		var a2 := TAU * (i + 1) / 5.0
		var r := top * 0.018 + 0.06
		var q := [Vector3(cos(a) * r, 0, sin(a) * r), Vector3(cos(a2) * r, 0, sin(a2) * r), Vector3(0, top * 0.92, 0)]
		for v in q:
			st.add_vertex(v)
	for i in (46 if fir else (14 if id == "dead_tree" else 34)):
		var h := g.randf_range(0.3, 0.97) if fir else g.randf_range(0.5, 0.95)
		var reach := wide * (1.05 - h) * 1.35 if fir else wide * g.randf_range(0.4, 0.95)
		var a := g.randf() * TAU
		var d := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-d.z, 0, d.x) * reach * (0.1 if id == "dead_tree" else 0.36)
		var root := Vector3(0, top * h, 0)
		if not fir:
			root += d * reach * 0.4
		var tip := d * reach + Vector3(0, top * h - reach * (0.25 if fir else -0.1), 0)
		for v in [root, tip + side, tip - side]:
			st.add_vertex(v)
	st.generate_normals()
	var m := StandardMaterial3D.new()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(m)
	Kit._tex["shade_" + id] = st.commit()
	return Kit._tex["shade_" + id]


static func _near_mark(p: Vector2) -> bool:
	for q in [Vector2(-22, -52), Vector2(19, -66), Vector2(16, -92), Vector2(-17, -92), Vector2(13, -38), Vector2(0, -102)]:
		if p.distance_to(q) < 4.2:
			return true
	return false


func _rock(parent: Node3D, pos: Vector3, size: float, solid: bool = true) -> MeshInstance3D:
	var r := Kit.shape(parent, Kit.rock_mesh(1 + rng.randi() % 6, 0.5, 24), pos, rock_m)
	r.scale = Vector3(rng.randf_range(0.8, 1.4), rng.randf_range(0.6, 1.0), rng.randf_range(0.8, 1.3)) * size
	r.rotation = Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-0.4, 0.4))
	if solid and size > 0.5:
		block(Vector2(pos.x, pos.z), size * 0.85)
	return r


func _shore() -> void:
	var s := Kit.sea(out, Vector2(220, 150), Vector3(0, 0, 80), 1.5)
	var sm := s.material_override as ShaderMaterial
	sm.set_shader_parameter("shore_calm", 1.0)
	sm.set_shader_parameter("shore_z", 15.0)
	sm.set_shader_parameter("swell", 0.7)
	sm.set_shader_parameter("foam_amount", 0.9)
	# rocks: scattered on the sand, piled under the bluff and at both headlands
	for i in 46:
		var p := Vector2(rng.randf_range(-31, 31), rng.randf_range(-3, 17))
		if absf(p.x - 1.0) < 3.2 and p.y < 12.0 or _near_loot(p):
			continue
		var z := rng.randf_range(0.15, 0.75)
		_rock(out, Vector3(p.x, height(p.x, p.y) - z * 0.15, p.y), z)
	for i in 34:
		var x := rng.randf_range(-36, 36)
		if absf(x - 1.0) < 4.5:
			continue
		var z := -5.0 + rng.randf_range(-1.5, 1.2)
		var k := rng.randf_range(0.6, 1.9)
		_rock(out, Vector3(x, height(x, z), z), k)
	for side in [-1, 1]:
		for i in 13:
			var x: float = side * rng.randf_range(33, 46)
			var z := rng.randf_range(2, 34)
			_rock(out, Vector3(x, height(x, z) - 0.6, z), rng.randf_range(1.4, 4.2), false)
	for q in [Vector3(-9, 0, 34), Vector3(15, 0, 41), Vector3(24, 0, 30), Vector3(-26, 0, 44)]:
		var r := _rock(out, q + Vector3(0, -0.6, 0), 3.2, false)
		r.scale.y *= 2.2
	# roots breaking out of the bluff
	for spec in [[-8.0, 0.1], [9.5, -0.15], [-20.0, 0.2], [22.0, 0.0]]:
		var z := -4.4
		while height(spec[0], z) < 4.2 and z > -13.0:
			z -= 0.25
		var r := plant(out, "roots_hang", Vector3(spec[0], height(spec[0], z + 2.4) - 0.15, z + 0.3), spec[1], 1.25, "wetroot")
		r.position.y = height(spec[0], z + 2.8) + 0.1
	# the wreck, in two halves
	ship = Ship.make(true)
	out.add_child(ship)
	ship.aft.position = Vector3(-15.5, 2.5, 15.5)
	ship.aft.rotation = Vector3(-0.1, 2.25, 0.42)
	ship.fore.position = Vector3(23, 0.6, 25)
	ship.fore.rotation = Vector3(0.2, -0.7, -0.62)
	ship.mast_main.rotation = Vector3(0.5, 0.0, 0.95)
	for i in 9:
		var q: Vector3 = ship.aft.transform * Vector3(0, 0, 1.5 - i * 1.7)
		block(Vector2(q.x, q.z), 3.3)
	var wood := Kit.planks(2, Color(0.2, 0.13, 0.085), Color(0.07, 0.045, 0.03), 0.22, 0.6, 0.1)
	for i in 70:
		var p := Vector2(rng.randf_range(-27, 27), rng.randf_range(3, 17.5))
		var b := Kit.box(out, Vector3(rng.randf_range(0.16, 0.3), 0.05, rng.randf_range(0.6, 2.6)), Vector3(p.x, height(p.x, p.y) + 0.03, p.y), wood)
		b.rotation = Vector3(rng.randf_range(-0.15, 0.15), rng.randf() * TAU, rng.randf_range(-0.3, 0.3))
	for q in [Vector2(4.5, 11), Vector2(-5.5, 13.5), Vector2(12, 8)]:
		Ship.barrel(out, Vector3(q.x, height(q.x, q.y) - 0.1, q.y), rng.randf() * TAU, rng.randf() < 0.7)
		block(q, 0.4)
	for q in [Vector2(7, 14), Vector2(-3, 9.5)]:
		Ship.crate(out, Vector3(q.x, height(q.x, q.y) - 0.18, q.y), 0.7, rng.randf() * 3.0)
		block(q, 0.5)
	# the torn-off top mast with the dagger in it
	Kit.beam(out, Vector3(-3.4, height(-3.4, 7.2) + 0.2, 7.2), Vector3(3.8, height(3.8, 4.6) + 0.22, 4.6), 0.19, Kit.planks(1, Color(0.24, 0.15, 0.09), Color(0.1, 0.06, 0.04), 0.4, 0.5), 12)
	for i in 8:
		block(Vector2(-3.4, 7.2).lerp(Vector2(3.8, 4.6), i / 7.0), 0.18)
	_make_net()


static func _near_loot(p: Vector2) -> bool:
	for q in [Vector2(-9, 9), Vector2(0.2, 5.9), Vector2(8.5, 15.6), Vector2(14.5, 4.5), Vector2(-24, 1.5), Vector2(25, 9), Vector2(0, 13.5)]:
		if p.distance_to(q) < 2.0:
			return true
	return false


func _make_net() -> void:
	net = Node3D.new()
	out.add_child(net)
	var y := height(1.0, -8.6)
	net.position = Vector3(1.1, y, -8.7)
	var rope := Kit.mat(Color(0.2, 0.155, 0.1), 0.95)
	var spar := Kit.planks(1, Color(0.24, 0.15, 0.09), Color(0.1, 0.06, 0.04), 0.4, 0.5)
	for q in [[Vector3(-3.2, -0.3, 0.3), Vector3(2.4, 3.6, -0.3)], [Vector3(3.0, -0.2, 0.1), Vector3(-2.2, 3.1, 0.2)], [Vector3(-3.0, 1.9, -0.2), Vector3(3.2, 1.3, 0.3)]]:
		Kit.beam(net, q[0], q[1], 0.12, spar, 9)
	for i in 13:
		var x := -2.6 + i * 0.42
		Kit.beam(net, Vector3(x, 0.0, rng.randf_range(-0.15, 0.15)), Vector3(x + rng.randf_range(-0.4, 0.4), 3.0, rng.randf_range(-0.2, 0.2)), 0.022, rope, 5)
	for j in 8:
		Kit.beam(net, Vector3(-2.7, 0.2 + j * 0.38, rng.randf_range(-0.1, 0.1)), Vector3(2.7, 0.2 + j * 0.38 + rng.randf_range(-0.3, 0.3), rng.randf_range(-0.1, 0.1)), 0.022, rope, 5)


func cut_net(at_once: bool) -> void:
	net_shut = false
	if at_once:
		net.visible = false
		return
	var tw := create_tween().set_parallel()
	for ch in net.get_children():
		tw.tween_property(ch, "position:y", 0.05 + rng.randf() * 0.12, 0.7 + rng.randf() * 0.4).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(ch, "rotation:x", PI / 2.0 * signf(rng.randf() - 0.5), 0.9)
	tw.chain().tween_interval(0.2)


# ---------------- landmarks ----------------
static func glyph(id: String) -> Texture2D:
	var body: String = {
		"wave": "<path d='M20 150 Q50 90 85 130 T150 120 Q190 60 226 110 Q205 100 196 128 M20 190 Q60 150 100 180 T226 170'/>",
		"root": "<path d='M128 24 V120 M128 80 Q90 90 74 60 M128 70 Q168 80 184 48 M128 120 Q90 150 60 228 M128 120 Q128 170 120 232 M128 120 Q166 150 196 226 M92 160 Q70 170 40 176 M164 158 Q190 168 216 172'/>",
		"claw": "<path d='M60 30 Q40 130 78 224 M110 22 Q92 130 122 234 M160 24 Q148 130 168 230 M206 34 Q202 130 208 214'/>",
		"moon": "<path d='M170 40 Q90 60 90 128 Q90 196 170 216 Q60 226 52 128 Q60 30 170 40 M120 128 Q160 160 210 128 M140 146 L134 164 M165 152 V170 M190 146 L198 162'/>",
	}[id]
	var svg := "<svg xmlns='http://www.w3.org/2000/svg' width='256' height='256' viewBox='0 0 256 256'><g fill='none' stroke='#ffffff' stroke-width='11' stroke-linecap='round'>%s</g></svg>" % body
	var img := Image.new()
	img.load_svg_from_string(svg, 1.0)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _landmarks() -> void:
	for spec in [["wave", -22.0, -52.0, 1.2], ["root", 19.0, -66.0, -1.5], ["claw", 16.0, -92.0, -1.2], ["moon", -17.0, -92.0, 1.1]]:
		var h := Node3D.new()
		out.add_child(h)
		h.position = Vector3(spec[1], height(spec[1], spec[2]) - 0.15, spec[2])
		h.rotation.y = spec[3]
		var body := Kit.shape(h, Kit.rock_mesh(int(absf(spec[1])), 0.28, 26), Vector3(0, 1.1, 0), rock_m)
		body.scale = Vector3(0.62, 1.55, 0.34)
		var gm := StandardMaterial3D.new()
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gm.albedo_texture = glyph(spec[0])
		gm.albedo_color = Color(0.5, 0.4, 0.3, 0.9)
		gm.emission_enabled = true
		gm.emission = Color(1.0, 0.42, 0.12)
		gm.emission_texture = gm.albedo_texture
		gm.emission_energy_multiplier = FAINT
		gm.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		var q := QuadMesh.new()
		q.size = Vector2(0.62, 0.62)
		Kit.shape(h, q, Vector3(0, 1.4, 0.47), gm)
		var l := Kit.lamp(h, Vector3(0, 1.4, 0.9), Color(1.0, 0.45, 0.16), 0.3, 5.0)
		# a lamp of old wax at its foot
		Kit.cyl(h, 0.07, 0.1, 0.2, Vector3(0.34, 0.42, 0.62), Kit.mat(Color(0.5, 0.46, 0.38), 0.6), Vector3.ZERO, 10)
		Kit.shape(h, Kit.rock_mesh(4, 0.2, 16), Vector3(0.34, 0.22, 0.62), rock_m).scale = Vector3(0.24, 0.16, 0.2)
		var flame := Node3D.new()
		h.add_child(flame)
		flame.visible = false
		Mood.fire(flame, Vector3(0.34, 0.56, 0.62), 0.22, 0.8, 4.0)
		stones[spec[0]] = {"node": h, "mat": gm, "light": l, "flame": flame}
		block(Vector2(spec[1], spec[2]), 0.6)
	# shrine
	var s := Node3D.new()
	out.add_child(s)
	s.position = Vector3(0.0, height(0, -87), -87.0)
	for spec in [[Vector3(0, 0.15, 0), Vector3(1.5, 0.35, 1.0), 2], [Vector3(0, 0.5, -0.1), Vector3(1.0, 0.35, 0.7), 4]]:
		Kit.shape(s, Kit.rock_mesh(spec[2], 0.18, 26), spec[0], rock_m).scale = spec[1]
	var slab := Kit.shape(s, Kit.rock_mesh(9, 0.12, 26), Vector3(0, 1.35, -0.2), rock_m)
	slab.scale = Vector3(0.72, 1.0, 0.16)
	slab.rotation.x = -0.14
	var ids := ["wave", "root", "claw", "moon"]
	for i in 4:
		var gm := StandardMaterial3D.new()
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gm.albedo_texture = glyph(ids[i])
		gm.albedo_color = Color(0.01, 0.01, 0.01, 0.9)
		var q := QuadMesh.new()
		q.size = Vector2(0.27, 0.27)
		Kit.shape(s, q, Vector3(0, 1.94 - i * 0.33, 0.02 - i * 0.045), gm, Vector3(-8, 0, 0))
	for x in [-0.95, 1.0]:
		var wax := Kit.mat(Color(0.5, 0.46, 0.38), 0.6)
		Kit.cyl(s, 0.05, 0.06, 0.24, Vector3(x, 0.52, 0.25), wax, Vector3.ZERO, 10)
		Mood.fire(s, Vector3(x, 0.68, 0.25), 0.22, 0.9, 6.0)
	block(Vector2(0, -87), 1.35)
	for a in 7:
		var an := TAU * a / 7.0 + 0.3
		var q := CLEARING + Vector2(cos(an), sin(an)) * 9.6
		if absf(q.x) > 3.5:
			var r := _rock(out, Vector3(q.x, height(q.x, q.y) + 0.2, q.y), 0.9)
			r.scale = Vector3(0.5, rng.randf_range(0.9, 1.6), 0.4)
	# the root gate: thick living ropes across a gap in the bank
	gate = Node3D.new()
	out.add_child(gate)
	gate.position = Vector3(0, height(0, -103.2), -103.2)
	for i in 15:
		var x := -2.5 + i * 0.36 + rng.randf_range(-0.1, 0.1)
		var pts := []
		var ph := rng.randf() * 9.0
		for k in 9:
			pts.append(Vector3(x + 0.35 * sin(k * 0.9 + ph), -0.4 + k * 0.5, 0.25 * cos(k * 1.2 + ph)))
		for k in 8:
			Kit.beam(gate, pts[k], pts[k + 1] + (pts[k + 1] - pts[k]) * 0.08, 0.15 - k * 0.011, bark_m["old"], 8)
	for side in [-1, 1]:
		plant(out, "gnarl_a", Vector3(side * 3.6, height(side * 3.6, -103.4) - 0.2, -103.4), 1.0 + side, 1.35, "old")
		block(Vector2(side * 3.6, -103.4), 1.0)
	# the mouth of the den: felled trunks leaning over the dark
	var my := height(0, -112.0)
	for i in 11:
		var a := PI * i / 10.0
		var foot := Vector3(cos(a) * 2.9, my + sin(a) * 2.7 - 0.2, -112.6)
		var t := plant(out, "log", foot, 0.0, 0.62, "dead")
		t.rotation = Vector3(rng.randf_range(-0.25, 0.25), PI / 2.0 + rng.randf_range(-0.25, 0.25), rng.randf_range(-0.15, 0.15))
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.albedo_color = Color(0.0, 0.0, 0.0)
	Kit.ball(out, 2.7, Vector3(0, my + 0.7, -115.3), dark, Vector3(1, 1, 0.7))
	_camp()
	_straw()
	# something large has been through here
	for i in 9:
		var q := Vector2(rng.randf_range(-5, 5), -98.0 - i * 1.2)
		if open_d(q) < -0.5 or absf(q.x) > 3.0:
			plant(out, "stump", Vector3(q.x, height(q.x, q.y), q.y), rng.randf() * 6.0, 0.5, "cut") if absf(q.x) > 1.6 else null


func _camp() -> void:
	var c := Node3D.new()
	out.add_child(c)
	c.position = Vector3(13.0, height(13, -38), -38.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 9:
		for i in 9:
			var u := i / 8.0
			var v := j / 8.0
			st.set_uv(Vector2(u, v))
			st.add_vertex(Vector3((u - 0.5) * 3.2, 1.75 - v * 1.7 - sin(u * PI) * sin(v * PI) * 0.18, -v * 1.9))
	for j in 8:
		for i in 8:
			var a := j * 9 + i
			for q in [a, a + 1, a + 9, a + 1, a + 10, a + 9]:
				st.add_index(q)
	st.generate_normals()
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/sail.gdshader")
	m.set_shader_parameter("noise", Kit.noise())
	m.set_shader_parameter("emblem", ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGBA8)))
	m.set_shader_parameter("torn", 0.45)
	m.set_shader_parameter("wind", 0.4)
	m.set_shader_parameter("cloth", Color(0.27, 0.23, 0.17))
	Kit.shape(c, st.commit(), Vector3(0.6, 0, -0.4), m)
	var pole := Kit.mat(Color(0.17, 0.12, 0.08), 0.9, 0.0, "grain_n", 2.0)
	for x in [-1.0, 2.2]:
		Kit.beam(c, Vector3(x, -0.2, -0.35), Vector3(x, 1.85, -0.4), 0.045, pole)
	Kit.beam(c, Vector3(-1.2, 1.78, -0.4), Vector3(2.4, 1.78, -0.4), 0.04, pole)
	var cloth := Kit.mat(Color(0.16, 0.11, 0.075), 1.0, 0.0, "soft", 1.0)
	var bed := Kit.ball(c, 0.5, Vector3(0.7, 0.05, -1.2), cloth, Vector3(1.8, 0.22, 0.75))
	bed.rotation.y = 0.2
	for i in 9:
		var a := TAU * i / 9.0
		_rock(c, Vector3(-1.4 + cos(a) * 0.5, 0.03, 0.9 + sin(a) * 0.5), 0.15, false)
	for i in 5:
		Kit.beam(c, Vector3(-1.4 + cos(i * 1.3) * 0.4, 0.05, 0.9 + sin(i * 1.3) * 0.4), Vector3(-1.4 - cos(i * 1.3) * 0.1, 0.16, 0.9), 0.045, Kit.mat(Color(0.02, 0.018, 0.016), 1.0))
	Kit.ball(c, 0.16, Vector3(-1.4, 0.05, 0.9), Kit.glow(Color(1.0, 0.25, 0.05), 1.1), Vector3(1.2, 0.3, 1.2))
	Kit.lamp(c, Vector3(-1.4, 0.4, 0.9), Color(1.0, 0.4, 0.14), 0.7, 5.0)
	block(Vector2(13.6, -39.4), 1.0)


## Lights a rune stone, or lets it go dark.
## Seven figures of straw in sheepskin, hung over the last of the path.
func _straw() -> void:
	var hide := Kit.mat(Color(0.12, 0.105, 0.085), 1.0)
	var straw := Kit.mat(Color(0.17, 0.125, 0.055), 1.0, 0.0, "grain_n", 5.0)
	var rope := Kit.mat(Color(0.16, 0.13, 0.09), 1.0)
	var bread := Kit.mat(Color(0.3, 0.17, 0.07), 0.9)
	var thread := Kit.mat(Color(0.02, 0.015, 0.012), 0.9)
	var i := 0
	for q in STRAW:
		var side := signf(q.x)
		var g := height(0.0, q.y)
		var top := Vector3(q.x, g + 4.6, q.y)
		# the rope goes up into the dark of the boughs
		if i % 2 == 0:
			var tx: float = side * 4.4
			Nature.one(out, "wither3", Vector3(tx, height(tx, q.y) - 0.3, q.y), i * 1.3, 1.0)
		var f := Node3D.new()
		out.add_child(f)
		f.position = top
		f.rotation = Vector3(0, -side * 0.5 + i * 0.35, 0.03 * side)
		hung.append(f)
		Kit.beam(f, Vector3(0, 5.5, 0), Vector3(0, -1.0, 0), 0.016, rope)
		var head := Kit.ball(f, 0.135, Vector3(0.03, -1.17, 0.03), straw, Vector3(0.9, 1.12, 0.95))
		head.rotation.z = 0.35 * side
		Kit.ball(f, 0.045, Vector3(0.03, -1.22, 0.15), bread, Vector3(1.25, 0.75, 0.8))
		for k in 5:
			Kit.beam(f, Vector3(-0.03 + k * 0.03, -1.17, 0.165), Vector3(-0.025 + k * 0.03, -1.265, 0.165), 0.0035, thread, 4)
		Kit.ball(f, 0.25, Vector3(0, -1.62, 0), hide, Vector3(0.95, 1.35, 0.7))
		Kit.ball(f, 0.27, Vector3(0, -1.95, 0), hide, Vector3(0.95, 1.0, 0.75))
		for s in [-1, 1]:
			var hand := Vector3(s * 0.4, -2.0 - 0.06 * ((i + s) % 3), 0.05)
			Kit.beam(f, Vector3(s * 0.2, -1.42, 0), hand, 0.075, hide, 8)
			var foot := Vector3(s * 0.12, -2.75, 0.02)
			Kit.beam(f, Vector3(s * 0.1, -2.05, 0), foot, 0.085, hide, 8)
			for k in 9:
				var o := Vector3(rng.randf_range(-0.07, 0.07), -rng.randf_range(0.1, 0.24), rng.randf_range(-0.07, 0.07))
				Kit.beam(f, hand, hand + o, 0.006, straw, 4)
				Kit.beam(f, foot, foot + o, 0.006, straw, 4)
		for k in 14:
			var a := TAU * k / 14.0
			var o := Vector3(cos(a) * 0.11, -1.31, sin(a) * 0.1)
			Kit.beam(f, o, o + Vector3(cos(a) * 0.06, -0.1, sin(a) * 0.06), 0.006, straw, 4)
		# matted fleece
		for k in 240:
			var a := rng.randf() * TAU
			var y := rng.randf_range(-2.2, -1.36)
			var wide := 0.245 * sqrt(maxf(0.05, 1.0 - pow((y + 1.75) / 0.52, 2.0)))
			var o := Vector3(cos(a) * wide, y, sin(a) * wide * 0.74)
			if k % 3 == 0:   # along the arms and legs
				var s := 1.0 if k % 2 else -1.0
				var u := rng.randf()
				var limb := Vector3(s * 0.2, -1.42, 0).lerp(Vector3(s * 0.4, -2.03, 0.05), u) if k % 4 < 2 else Vector3(s * 0.1, -2.05, 0).lerp(Vector3(s * 0.12, -2.78, 0.02), u)
				o = limb + Vector3(cos(a), 0, sin(a)) * 0.075
			Kit.beam(f, o, o + Vector3(cos(a) * 0.045, -rng.randf_range(0.05, 0.13), sin(a) * 0.045), rng.randf_range(0.012, 0.026), hide, 4)
		Kit.bake(f)
		i += 1
	# the rhyme, cut into a trunk beside them
	var t := RHYME
	var sap := Kit.mat(Color(0.62, 0.42, 0.22), 0.6)
	plant(out, "fir_a", Vector3(t.x, height(t.x, t.y) - 0.1, t.y), 0.4, 1.1)
	block(t, 0.6)
	var pts := (prop_mesh("fir_a").surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var cut := Node3D.new()
	out.add_child(cut)
	for k in 4:
		var y := height(t.x, t.y) + 1.85 - k * 0.16
		for j in 13:
			if (j * 7 + k * 3) % 5 == 0:
				continue
			var a := 1.42 - j * 0.085
			var thick := 0.3   # the trunk is not round: find its skin here
			for v in pts:
				if absf(v.y * 1.1 - 1.7 + k * 0.16) < 0.22 and absf(angle_difference(atan2(v.x, v.z) + 0.4, a)) < 0.3:
					thick = maxf(thick, Vector2(v.x, v.z).length() * 1.1)
			var o := Vector3(sin(a), 0, cos(a)) * (minf(thick, 0.75) + 0.004)
			var across := Vector3(cos(a), 0, -sin(a)) * 0.022 * ((j * 3 + k) % 3 - 1)
			var at := Vector3(t.x, y, t.y) + o
			Kit.beam(cut, at + across, at - across + Vector3(0, -0.085, 0), 0.007, sap, 4)
			if (j + k) % 3 == 0:
				Kit.beam(cut, at - Vector3(0, 0.045, 0), at + Vector3(cos(a), -0.6, -sin(a)) * 0.03 - Vector3(0, 0.03, 0), 0.006, sap, 4)
	Kit.bake(cut)


func _process(dt: float) -> void:
	_look_back(dt)
	var t := Time.get_ticks_msec() * 0.001
	for i in hung.size():
		hung[i].rotation.x = 0.05 * sin(t * 0.9 + i * 1.7)
		hung[i].rotation.z = 0.04 * sin(t * 0.7 + i * 2.3)


func light_stone(id: String, on: bool, secs: float = 0.8) -> void:
	var s: Dictionary = stones[id]
	var tw := create_tween().set_parallel()
	(s["flame"] as Node3D).visible = on
	tw.tween_property(s["mat"], "emission_energy_multiplier", 5.0 if on else FAINT, secs)
	tw.tween_property(s["light"], "light_energy", 1.8 if on else 0.3, secs)
	(s["mat"] as StandardMaterial3D).albedo_color = Color(1.0, 0.6, 0.3) if on else Color(0.5, 0.4, 0.3, 0.9)


func open_gate(at_once: bool) -> void:
	gate_shut = false
	if at_once:
		gate.position.y -= 5.0
		return
	create_tween().tween_property(gate, "position:y", gate.position.y - 5.0, 4.5).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)


# ---------------- the den ----------------
func _den() -> void:
	var rock := Cave.shell(den, "den")
	var tips := Cave.fill(den, rock, func(p: Vector2) -> float: return open_d(p + Vector2(LAIR.x, LAIR.z)), {"hang": 330, "grow": 95, "blocks": 130, "long": 3.0, "seed": 21})
	for q in [Vector2(-10.9, -42.2), Vector2(9.6, -40.2), Vector2(11.2, -51.5), Vector2(-9.2, -54.4), Vector2(-11.6, -48.6)]:
		Cave.column(den, Vector3(q.x, -0.05, q.y), Cave.roof(rock, q) + 0.3, 0.9 + 0.12 * (int(absf(q.x) * 10.0) % 4))
	Cave.drips(den, tips)
	# pale day at the far end, faint grey at the mouth
	var white := StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.albedo_color = Color(0.1, 0.13, 0.14)
	white.disable_fog = true
	Kit.box(den, Vector3(9, 9, 0.1), Vector3(2, 2, -79.4), white)
	var black := white.duplicate() as StandardMaterial3D
	black.albedo_color = Color(0.03, 0.04, 0.042)
	Kit.box(den, Vector3(9, 9, 0.1), Vector3(0, 2, 1.4), black)
	Kit.lamp(den, Vector3(0, 1.8, 0.2), Color(0.5, 0.65, 0.72), 1.6, 9.0)
	Kit.lamp(den, Vector3(2.4, 1.8, -75), Color(0.6, 0.75, 0.8), 4.0, 16.0)
	# cold light falling through the roof of the lair
	for spec in [[Vector3(1.5, 7.4, -46), 6.5, 34.0], [Vector3(-7.5, 5.8, -53), 3.0, 26.0]]:
		var sp := SpotLight3D.new()
		sp.position = spec[0]
		sp.rotation_degrees = Vector3(-90 + rng.randf_range(-9, 9), 0, 0)
		sp.light_color = Color(0.62, 0.78, 0.86)
		sp.light_energy = spec[1]
		sp.spot_range = 14.0
		sp.spot_angle = spec[2]
		sp.spot_attenuation = 0.6
		sp.light_volumetric_fog_energy = 4.0
		sp.shadow_enabled = spec[1] > 5.0
		den.add_child(sp)
	for spec in [[Vector3(7, 3.6, -41), 4.2], [Vector3(-8, 3.6, -44), 3.8], [Vector3(5, 3.8, -55), 3.8], [Vector3(-3, 4.2, -51), 3.0], [Vector3(0.5, 2.6, -28), 0.9], [Vector3(-2, 2.0, -10), 1.5], [Vector3(-0.8, 2.0, -5), 1.0], [Vector3(1.5, 2.0, -19), 1.2], [Vector3(0.5, 2.0, -36), 0.9], [Vector3(0, 2.6, -55), 1.6]]:
		Kit.lamp(den, spec[0], Color(0.45, 0.6, 0.66), spec[1], 13.0)
	# lanterns of people who came before, still burning
	for q in [Vector3(-4.6, 0.0, -40.6), Vector3(5.2, 0.0, -49.5), Vector3(-6.5, 0.0, -51.0), Vector3(1.3, 0.0, -14.0)]:
		var iron := Kit.mat(Color(0.05, 0.045, 0.04), 0.5, 0.7)
		Kit.box(den, Vector3(0.18, 0.03, 0.18), q + Vector3(0, 0.05, 0), iron)
		Kit.box(den, Vector3(0.18, 0.03, 0.18), q + Vector3(0, 0.3, 0), iron)
		for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			Kit.box(den, Vector3(0.015, 0.25, 0.015), q + Vector3(c.x * 0.08, 0.17, c.y * 0.08), iron)
		Mood.fire(den, q + Vector3(0, 0.12, 0), 0.3, 3.4, 11.0).shadow_enabled = false
	# gnawed trunks: ribs of the tunnel and a heap round the walls
	for i in 13:
		var q := _along(DEN, i / 12.0 * 0.72)
		var side := 1.0 if i % 2 else -1.0
		var l := plant(den, "log", Vector3(q.x + side * 2.0, -0.2, q.y), 0.0, 0.5, ["dead", "cut", "old"][i % 3])
		l.rotation = Vector3(0, rng.randf() * 0.7, PI / 2.0 - side * rng.randf_range(0.1, 0.35))
	for i in 26:
		var a := TAU * i / 26.0 + rng.randf_range(-0.08, 0.08)
		var dirv := Vector2(sin(a), -cos(a))
		if absf(dirv.x) < 0.24:
			continue
		var q := Vector2(0, -47) + dirv * rng.randf_range(11.2, 12.4)
		var l := plant(den, "log", Vector3(q.x, rng.randf_range(-0.1, 0.5), q.y), 0.0, rng.randf_range(0.5, 0.95), ["dead", "cut", "old"][rng.randi() % 3])
		l.rotation = Vector3(rng.randf_range(-0.3, 0.3), -a + rng.randf_range(-0.5, 0.5), rng.randf_range(-0.15, 0.9))
	for i in 15:
		var a := rng.randf() * TAU
		var q := Vector2(0, -47) + Vector2(sin(a), cos(a)) * rng.randf_range(7.5, 10.8)
		plant(den, "stump", Vector3(q.x, -0.1, q.y), a, rng.randf_range(0.35, 0.7), "cut")
		block(q + Vector2(0, -400), 0.35)
	for spec in [[Vector3(-3.5, 6.2, -39), 0.0], [Vector3(5, 5.6, -44), 1.2], [Vector3(-6, 4.6, -48), 2.4]]:
		plant(den, "roots_hang", Vector3(spec[0].x, Cave.roof(rock, Vector2(spec[0].x, spec[0].z)) - 1.9, spec[0].z), spec[1], 0.9, "wetroot")
	# bones
	var bone := Kit.mat(Color(0.42, 0.37, 0.28), 0.7, 0.0, "grain_n", 4.0)
	for i in 95:
		var in_den := i > 38
		var q := Vector2(0, -47) + Vector2(rng.randfn(0, 4.6), rng.randfn(0, 4.6)) if in_den else _along(DEN, rng.randf()) + Vector2(rng.randf_range(-1.5, 1.5), 0)
		var L := rng.randf_range(0.14, 0.5)
		var dv := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.12, 0.25), rng.randf_range(-1, 1)).normalized() * L
		var b0 := Vector3(q.x, 0.05, q.y)
		Kit.beam(den, b0, b0 + dv, 0.014 + L * 0.03, bone, 5)
		if i % 2:
			Kit.ball(den, 0.022 + L * 0.05, b0, bone)
			Kit.ball(den, 0.022 + L * 0.05, b0 + dv, bone)
	for i in 5:
		var q := Vector2(rng.randf_range(-5, 5), -47 + rng.randf_range(-5, 5))
		var sk := Kit.ball(den, 0.12, Vector3(q.x, 0.1, q.y), bone, Vector3(0.85, 0.95, 1.1))
		Kit.ball(sk, 0.03, Vector3(0.045, 0.01, 0.1), Kit.mat(Color(0.01, 0.01, 0.01)))
		Kit.ball(sk, 0.03, Vector3(-0.045, 0.01, 0.1), Kit.mat(Color(0.01, 0.01, 0.01)))
	# standing water
	for spec in [[Vector3(-5.2, 0.09, -43), Vector2(6, 5)], [Vector3(6.5, 0.09, -52), Vector2(6, 7)], [Vector3(1, 0.08, -20), Vector2(4, 5)]]:
		var w := Kit.sea(den, spec[1], spec[0], 2.0)
		var wm := w.material_override as ShaderMaterial
		wm.set_shader_parameter("swell", 0.0)
		wm.set_shader_parameter("foam_amount", 0.0)
		wm.set_shader_parameter("pool", 1.0)
		wm.set_shader_parameter("deep", Color(0.006, 0.008, 0.007))
		wm.set_shader_parameter("shallow", Color(0.012, 0.014, 0.011))
	# the dam across the way out
	# the stream the dam was holding back
	flood = Node3D.new()
	den.add_child(flood)
	flood.visible = false
	for i in 9:
		var q := _along(DEN_OUT, clampf(i / 8.0, 0.0, 1.0))
		var w := Kit.sea(flood, Vector2(2.9, 3.6), Vector3(q.x, 0.1 - i * 0.002, q.y), 1.0)
		var wm := w.material_override as ShaderMaterial
		wm.set_shader_parameter("swell", 0.0)
		wm.set_shader_parameter("foam_amount", 0.0)
		wm.set_shader_parameter("pool", 1.0)
	dam = Node3D.new()
	den.add_child(dam)
	for i in 13:
		var l := plant(dam, "log", Vector3(rng.randf_range(-0.6, 0.6), 0.2 + i * 0.3, -58.6 + rng.randf_range(-0.4, 0.4)), rng.randf_range(-0.35, 0.35), 0.62, ["dead", "cut", "old"][i % 3])
		l.rotation.z = rng.randf_range(-0.25, 0.25)
	if not Mood.plain():
		Mood.smoke(den, Vector3(0, 0.7, -47), 14, 6.0, Vector3(9, 0.4, 9), Color(0.5, 0.56, 0.56, 0.06), 0.2, 12.0).preprocess = 12.0


static func _along(pts: Array, t: float) -> Vector2:
	var k := clampf(t, 0.0, 0.9999) * (pts.size() - 1)
	return (pts[int(k)] as Vector2).lerp(pts[int(k) + 1], k - int(k))


func break_dam(at_once: bool) -> void:
	dam_shut = false
	flood.visible = true
	if at_once:
		dam.visible = false
		return
	flood.position.y = -0.2
	create_tween().tween_property(flood, "position:y", 0.0, 3.5)
	var spray := Mood.smoke(den, Vector3(0, 0.6, -58.4), 40, 1.5, Vector3(2.0, 0.6, 0.5), Color(0.55, 0.62, 0.64, 0.3), 0.8, 1.6)
	spray.one_shot = true
	var tw := create_tween().set_parallel()
	for ch in dam.get_children():
		tw.tween_property(ch, "position", Vector3(rng.randf_range(-2.4, 2.4), -0.15, -57.5 + rng.randf_range(-3, 3)), 1.1).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(ch, "rotation", Vector3(0, rng.randf() * TAU, 0), 1.1)
	tw.chain().tween_property(dam, "position:y", -0.9, 2.0)
