extends Wilds
## The Hollow Wood, west of Dunmarrow: a sunken way between high banks, a camp nobody came back to,
## a clearing, and a burrow under an old tree. The way back to the village is +Z, deeper in is -Z.
## The burrow is a separate cave around z = -400. Everything lies around x = 300, so that its map
## and its quest marks do not fall on those of the other places.

const X := 300.0
const WAY := [Vector2(X, 9), Vector2(X + 1, -4), Vector2(X - 5, -16), Vector2(X + 3, -30), Vector2(X - 2, -43), Vector2(X, -60), Vector2(X + 1, -81.2)]
const WIDE := [2.3, 2.6, 3.2, 3.4, 2.8, 2.0]
const SIDE := [[Vector2(X + 3, -30), Vector2(X + 13, -34), 2.8], [Vector2(X - 5, -16), Vector2(X - 14.5, -21), 2.4]]
const GLADE := Vector2(X, -62)
const GLADE_R := 12.0
const BIVOUAC := Vector2(X + 13, -34)       # where the two soldiers slept
const RUBBED := Vector2(X - 14.5, -21)      # the tree it sheds its antlers on
const MOUTH := Vector2(X + 1, -84.2)
const STANDS := Vector2(X - 4.6, -44.6)     # where it stands among the dead trees, the first time
const HOLE := Vector2(X, -400)              # the burrow's own middle line starts here
const TUNNEL := [Vector2(0, 1.5), Vector2(0, 0), Vector2(-1.6, -6), Vector2(1.2, -12), Vector2(0, -18), Vector2(0, -26), Vector2(0, -32.5)]
const CHAMBER := Vector2(0, -26)
const CHAMBER_R := 6.2
const SOLDIER := Vector2(X + 3.3, -429.6)
const NEST := Vector2(X - 1.6, -427.0)

var bone_m: StandardMaterial3D
var cloth_m: StandardMaterial3D


static func way_d(p: Vector2) -> float:
	var d := 1e9
	for i in WAY.size() - 1:
		d = minf(d, seg_d(p, WAY[i], WAY[i + 1]))
	return d


static var _line := PackedVector2Array()


## The middle of the tunnel, as its walls and the one who walks in it both follow it.
static func line() -> PackedVector2Array:
	if _line.is_empty():
		for i in TUNNEL.size() - 1:
			var n := maxi(2, int((TUNNEL[i] as Vector2).distance_to(TUNNEL[i + 1]) / 0.42))
			for k in n:
				_line.append((TUNNEL[i] as Vector2).cubic_interpolate(TUNNEL[i + 1], TUNNEL[maxi(i - 1, 0)], TUNNEL[mini(i + 2, TUNNEL.size() - 1)], float(k) / n))
	return _line


## How far outside the ground one can walk on, negative inside it.
static func room(p: Vector2) -> float:
	if p.y < -300.0:
		var q := p - HOLE
		var e := q.distance_to(CHAMBER) - (CHAMBER_R - 1.1)
		var l := line()
		for i in l.size() - 1:
			if l[i].y <= 0.0 and l[i].y > CHAMBER.y:
				e = minf(e, seg_d(q, l[i], l[i + 1]) - 0.7)
		return e
	var d := p.distance_to(GLADE) - GLADE_R
	for i in WAY.size() - 1:
		d = minf(d, seg_d(p, WAY[i], WAY[i + 1]) - WIDE[i])
	for t in SIDE:
		d = minf(d, seg_d(p, t[0], t[1]) - t[2])
	return d


func height(x: float, z: float) -> float:
	if z < -300.0:
		return 0.02 + n2.get_noise_2d(x * 2.0, z * 2.0) * 0.06
	var p := Vector2(x, z)
	var o := room(p)
	var h := 2.0 + n1.get_noise_2d(x, z) * 1.3 + n2.get_noise_2d(x, z) * 0.35
	h += 3.4 * (1.0 - exp(-maxf(0.0, o) * 0.42)) + minf(6.0, 0.012 * pow(maxf(0.0, o - 4.0), 2.0))      # the banks
	h -= 0.35 * (1.0 - smoothstep(0.5, 2.0, way_d(p)))
	var cl := p.distance_to(GLADE)
	h = lerpf(1.5 + n2.get_noise_2d(x, z) * 0.16, h, smoothstep(GLADE_R - 3.0, GLADE_R + 1.5, cl))
	var hill := p.distance_to(MOUTH + Vector2(0, -7.0))
	h += (1.0 - smoothstep(3.0, 13.0, hill)) * 4.2 * (smoothstep(1.4, 3.6, way_d(p)) if z > MOUTH.y + 0.4 else 1.0)
	# the hollow that runs into the hill, and ends in the hole
	var cut := smoothstep(1.25, 2.5, seg_d(p, Vector2(MOUTH.x, -79.5), MOUTH + Vector2(0, -1.6)))
	return lerpf(minf(h, 1.55 + n2.get_noise_2d(x, z) * 0.15), h, cut)


func settle(p: Vector2, r: float = 0.32) -> Vector2:
	for n in 3:
		for b in cells.get(Vector2i(floori(p.x / 4.0), floori(p.y / 4.0)), []):
			var d: Vector2 = p - b[0]
			var lim: float = b[1] + r
			if d.length() < lim:
				p = b[0] + (d.normalized() if d.length() > 0.001 else Vector2.RIGHT) * lim
		var o := room(p)
		if o > 0.0:
			var e := 0.15
			var g := Vector2(room(p + Vector2(e, 0)) - room(p - Vector2(e, 0)), room(p + Vector2(0, e)) - room(p - Vector2(0, e)))
			if g.length() > 0.0001:
				p -= g.normalized() * o
	return p


func surface_at(p: Vector2) -> String:
	return "stone" if p.y < -300.0 else "leaf"


func at3(p: Vector2, up: float = 0.0) -> Vector3:
	return Vector3(p.x, height(p.x, p.y) + up, p.y)


# ---------------- building ----------------
func build(outside: bool) -> void:
	_materials()
	bone_m = Kit.mat(Color(0.5, 0.45, 0.37), 0.78, 0.0, "grain_n", 4.0)
	bone_m.vertex_color_use_as_albedo = true
	bone_m.vertex_color_is_srgb = false
	cloth_m = Kit.mat(Color(0.16, 0.12, 0.1), 1.0, 0.0, "grain_n", 1.3)
	cloth_m.albedo_texture = load("res://assets/characters/tex/M_Wool.webp")
	cloth_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if not outside:
		den = Node3D.new()
		den.position = Vector3(HOLE.x, 0, HOLE.y)
		add_child(den)
		_burrow()
		return
	ground_m.set_shader_parameter("shore", 0.0)
	ground_m.set_shader_parameter("floor_a", load("res://assets/nature/wood_floor.png"))
	ground_m.set_shader_parameter("floor_n", load("res://assets/nature/wood_floor_n.png"))
	ground_m.set_shader_parameter("wild", 1.0)
	out = Node3D.new()
	add_child(out)
	_land()
	_wood()
	_mouth()
	_bivouac()
	_signs()
	_gap(at3(STANDS, 1.8), Vector3(-1.5, 7.5, -4.0), 34.0, 24.0, 0.7)       # from behind it
	_gap(at3(STANDS, 3.1), Vector3(4.0, 4.5, 5.5), 7.0, 9.0, 0.0)
	_gap(at3(GLADE), Vector3(3.0, 16.0, -5.0), 26.0, 34.0, 0.3)
	for m in [[-108.0, 31.0, 0.08], [-77.0, 29.0, 0.018], [-48.0, 64.0, 0.075]]:      # thin in the glade, so that one sees what is coming
		Nature.mist(out, Rect2(X - 40, m[0], 80, m[1]), height, m[2], 1.4, Color(0.56, 0.66, 0.68))


func _land() -> void:
	var step := 0.8
	var x0 := X - 46.0
	var z0 := -112.0
	var nx := 116
	var nz := 164
	var hs := PackedFloat32Array()
	hs.resize(nx * nz)
	for j in nz:
		for i in nx:
			hs[j * nx + i] = height(x0 + i * step, z0 + j * step)
	for k in 4:
		var j0 := k * (nz - 1) / 4
		var j1 := (k + 1) * (nz - 1) / 4
		var vs := PackedVector3Array()
		var ns := PackedVector3Array()
		var cs := PackedColorArray()
		var ix := PackedInt32Array()
		for j in range(j0, j1 + 1):
			for i in nx:
				var x := x0 + i * step
				var z := z0 + j * step
				vs.append(Vector3(x, hs[j * nx + i], z))
				ns.append(Vector3(hs[j * nx + maxi(i - 1, 0)] - hs[j * nx + mini(i + 1, nx - 1)], 2.0 * step, hs[maxi(j - 1, 0) * nx + i] - hs[mini(j + 1, nz - 1) * nx + i]).normalized())
				var mud := 1.0 - smoothstep(0.6, 2.4, way_d(Vector2(x, z)) + n2.get_noise_2d(x, z) * 1.3)
				mud = maxf(mud, 0.7 * (1.0 - smoothstep(4.0, 9.0, Vector2(x, z).distance_to(GLADE))))
				cs.append(Color(0.0, mud, clampf(0.5 + n1.get_noise_2d(x * 2.4 + 50.0, z * 2.4) * 1.5, 0.0, 1.0)))
		for j in j1 - j0:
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


static func _kept_clear(p: Vector2) -> bool:
	return p.distance_to(BIVOUAC) < 3.4 or p.distance_to(RUBBED) < 3.0 or p.distance_to(MOUTH + Vector2(0, -2)) < 5.0 or p.distance_to(STANDS) < 1.6 or seg_d(p, STANDS, Vector2(X + 1.0, -33.0)) < 3.4 or absf(p.x - X) < 4.0 and p.y > 6.0


func _wood() -> void:
	var wood := {}
	var low := {}
	var turn := func(size: float, lean: float) -> Basis:
		return Basis.from_euler(Vector3(rng.randfn(0, lean), rng.randf() * TAU, rng.randfn(0, lean))).scaled(Vector3(size, size * rng.randf_range(0.92, 1.12), size))
	var grow := func(id: String, p: Vector2, size: float, sink: float, lean: float) -> void:
		if not wood.has(id):
			wood[id] = []
		wood[id].append(Transform3D(turn.call(size, lean), Vector3(p.x, height(p.x, p.y) - sink, p.y)))
	var put := func(id: String, p: Vector2, size: float, lean: float) -> void:
		var k := "%s|%d|%d" % [id, floori(p.x / 22.0), floori(p.y / 22.0)]
		if not low.has(k):
			low[k] = []
		low[k].append(Transform3D(turn.call(size, lean), Vector3(p.x, height(p.x, p.y) - 0.03, p.y)))
	# the old trees that hold the place: one over the way, one by the glade, one on top of the burrow
	for w in [Vector3(X - 8.5, -9.0, 0.95), Vector3(X + 13.5, -52.0, 1.1), Vector3(X - 14.5, -70.0, 1.0)]:
		grow.call("witchtree", Vector2(w.x, w.y), w.z, 0.3, 0.05)
		block(Vector2(w.x, w.y), Nature.trunk("witchtree", w.z))
	# dead trees about as tall as a man with a deer's head, where it stands among them
	for q in [Vector2(-2.2, 0.4), Vector2(-3.8, 1.9), Vector2(1.5, -2.6), Vector2(-1.2, -3.0), Vector2(-3.4, -1.4)]:
		grow.call("wither7", STANDS + q, rng.randf_range(0.5, 0.72), 0.1, 0.1)
	var x := X - 40.0
	while x < X + 40.0:
		var z := -108.0
		while z < 16.0:
			var p := Vector2(x + rng.randf_range(-1.5, 1.5), z + rng.randf_range(-1.5, 1.5))
			z += 3.3
			var o := room(p)
			if _kept_clear(p) or o < 0.3 and (p.distance_to(GLADE) < GLADE_R + 0.3 or way_d(p) < 1.9 or rng.randf() < 0.6):
				continue
			if o > 28.0 or o > 15.0 and rng.randf() < 0.35:
				continue
			var k := rng.randf()
			if o < 2.4:
				if k < 0.5:
					var id: String = ["wither1", "wither2", "wither3", "wither4", "wither7", "wither7"][rng.randi() % 6]
					var s := rng.randf_range(0.55, 0.8) if id in ["wither1", "wither2"] else rng.randf_range(0.7, 1.15)
					grow.call(id, p, s, 0.12, 0.09)
					block(p, Nature.trunk(id, s))
				else:
					var s := rng.randf_range(1.5, 2.1)
					grow.call("fir2", p, s, 0.1, 0.035)
					block(p, Nature.trunk("fir2", s))
			elif k < 0.26:
				var id: String = ["wither1", "wither2", "wither5", "wither6", "wither3", "wither4"][rng.randi() % 6]
				grow.call(id, p, rng.randf_range(0.5, 0.72) if id in ["wither5", "wither6"] else rng.randf_range(0.7, 1.1), 0.15, 0.09)
			elif k < 0.4:
				grow.call(["fir4", "fir5"][rng.randi() % 2], p, rng.randf_range(1.2, 2.0), 0.15, 0.05)
			else:
				grow.call(["fir1", "fir2", "fir3", "fir6"][rng.randi() % 4], p, rng.randf_range(1.45, 2.25), 0.2, 0.035)
		x += 3.3
	for i in 1500:      # what closes the gaps between them
		var p := Vector2(X + rng.randf_range(-32, 32), rng.randf_range(-104, 14))
		var o := room(p)
		if o < 0.4 or o > 11.0 or _kept_clear(p) or rng.randf() < 0.3:
			continue
		if rng.randf() < 0.6:
			grow.call(["fir7", "fir8", "fir9"][rng.randi() % 3], p, rng.randf_range(0.7, 1.4 + minf(o, 4.0) * 0.28), 0.05, 0.08)
		else:
			grow.call(["sapling1", "sapling2", "sapling3"][rng.randi() % 3], p, rng.randf_range(0.5, 1.15), 0.03, 0.12)
	for i in 5200:
		var p := Vector2(X + rng.randf_range(-30, 30), rng.randf_range(-100, 13))
		var o := room(p)
		var wd := way_d(p)
		if o > 11.0 or wd < 1.0 or p.distance_to(GLADE) < 8.5 or p.distance_to(MOUTH) < 2.6 or p.distance_to(BIVOUAC) < 2.6:
			continue
		var patch := n1.get_noise_2d(p.x * 2.3 + 200.0, p.y * 2.3)
		var k := rng.randf()
		if patch > -0.02 and k < 0.6:
			put.call("bracken", p, rng.randf_range(0.6, 1.2) * (1.0 if wd > 2.0 else 0.6), 0.1)
		elif k < 0.72:
			put.call("tallgrass", p, rng.randf_range(0.45, 0.95), 0.1)
		elif k < 0.84:
			put.call("fern", p, rng.randf_range(0.6, 1.2), 0.12)
		elif k < 0.92 and o > 0.4:
			put.call("bramble", p, rng.randf_range(0.7, 1.25), 0.05)
		elif k < 0.97:
			put.call("branch", p, rng.randf_range(0.5, 1.3), 0.05)
		else:
			put.call("toadstool", p, rng.randf_range(0.8, 1.8), 0.05)
	for i in 30:        # a ring of pale things round the glade, broken where the way comes in
		var a := TAU * i / 30.0
		var p := GLADE + Vector2(cos(a), sin(a)) * (GLADE_R - 1.6 + rng.randf_range(-0.3, 0.3))
		if way_d(p) > 1.6:
			put.call("toadstool", p, rng.randf_range(1.2, 2.4), 0.08)
	for i in 16:
		var p := Vector2(X + rng.randf_range(-20, 20), rng.randf_range(-96, 6))
		var o := room(p)
		if o > 0.8 and o < 9.0 and not _kept_clear(p):
			grow.call("witchstump", p, rng.randf_range(0.6, 1.1), 0.08, 0.08)
	for key in low:
		var id: String = key.get_slice("|", 0)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = prop_mesh(id, "old" if id == "branch" else "bark")
		mm.instance_count = low[key].size()
		for i in low[key].size():
			mm.set_instance_transform(i, low[key][i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.visibility_range_end = SMALL[id] * (0.75 if Mood.plain() else 1.0)
		mi.visibility_range_end_margin = 5.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		out.add_child(mi)
	Nature.scatter(out, wood)
	_heads(wood)


## Goats' heads on ropes, from the bare branches over the way.
func _heads(wood: Dictionary) -> void:
	var bare := {}
	for id in wood:
		if id.begins_with("wither") or id == "witchtree":
			bare[id] = wood[id].duplicate()
	bare["witchtree"].append(Transform3D(Basis(Vector3.UP, 2.1).scaled(Vector3.ONE * 1.25), Vector3(MOUTH.x + 0.4, height(MOUTH.x, MOUTH.y - 5.6) - 0.5, MOUTH.y - 5.6)))     # the one on the burrow
	var at := func(p: Vector3) -> bool:
		var q := Vector2(p.x, p.z)
		if p.z > -7.0 or p.z < MOUTH.y - 0.5 or q.distance_to(STANDS) < 3.0 or q.distance_to(GLADE) < 7.5 or room(q) > 1.6:
			return false
		var up := p.y - height(p.x, p.z)
		return up > 2.7 and up < 6.5
	var i := 0
	for p in GoatHead.boughs(bare, at, 14, 2.4):
		var low := height(p.x, p.z) + rng.randf_range(2.15, 2.75)
		var to := Vector2(X, p.z + 7.0) - Vector2(p.x, p.z)      # most of them look at who is coming
		GoatHead.hang(out, p, maxf(0.25, p.y - low), atan2(to.x, to.y) + rng.randfn(0.0, 0.7), rng.randf_range(1.1, 1.4), i)
		i += 1
	# crooked dead trees that lean over the way: from, over, and where on them something hangs
	for b in [[Vector2(X + 3.9, -11.5), Vector2(X - 5.0, -13.8), [0.5, 0.66, 0.8, 0.95]], [Vector2(X - 5.6, -25.6), Vector2(X + 2.4, -23.6), [0.52, 0.7, 0.92]],
			[Vector2(X + 4.2, -50.0), Vector2(X - 3.6, -48.6), [0.5, 0.63, 0.78, 0.93]], [Vector2(X - 4.6, -76.0), Vector2(X + 3.8, -75.0), [0.48, 0.64, 0.8, 0.95]]]:
		var line := _bough(b[0], b[1])
		for k in b[2]:
			var p: Vector3 = line[int(k * (line.size() - 1))]
			var low := height(p.x, p.z) + rng.randf_range(2.1, 2.9)
			GoatHead.hang(out, p, maxf(0.3, p.y - low), rng.randf_range(-1.7, 1.7), rng.randf_range(1.15, 1.45), i)
			i += 1


## A dead trunk that comes up at one place and bends over to another, about four and a half metres up. Returns the line it follows.
func _bough(from: Vector2, to: Vector2) -> PackedVector3Array:
	var a := at3(from, -0.4)
	var c := Vector3(to.x, height((from.x + to.x) / 2.0, (from.y + to.y) / 2.0) + 4.3, to.y)
	var side := Vector3(-(c - a).z, 0, (c - a).x).normalized()
	var line := PackedVector3Array()
	var n := 22
	for i in n + 1:
		var k := float(i) / n
		var p := a.lerp(c, pow(k, 1.25))
		p.y = lerpf(a.y, c.y + 0.5 * sin(k * 9.0) * k, 1.0 - pow(1.0 - minf(k * 1.5, 1.0), 2.2))
		line.append(p + side * (0.35 * sin(k * 7.0 + a.x) + rng.randf_range(-0.07, 0.07)) * minf(1.0, k * 4.0) + Vector3(0, rng.randf_range(-0.06, 0.06), 0))
	var m: Material = Nature.material("witch")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_limb(st, line, 0.24, 0.022, 10)
	for i in range(6, n, 1):       # smaller ones off it, and smaller ones off those
		var d := (line[i + 1] - line[i]).normalized()
		var o := (side * (1.0 if i % 2 else -1.0) + d * 0.7 + Vector3(0, rng.randf_range(-0.35, 0.8), 0)).normalized()
		var tw := PackedVector3Array([line[i]])
		for j in 6:
			o = (o + Vector3(rng.randfn(0, 0.28), rng.randfn(-0.05, 0.25), rng.randfn(0, 0.28))).normalized()
			tw.append(tw[j] + o * rng.randf_range(0.2, 0.34) * (1.25 - 0.4 * i / n))
		_limb(st, tw, 0.035, 0.005, 5)
		for j in [2, 3, 4]:
			var e := (o + Vector3(rng.randfn(0, 0.7), rng.randfn(0, 0.5), rng.randfn(0, 0.7))).normalized()
			_limb(st, PackedVector3Array([tw[j], tw[j] + e * 0.25, tw[j] + e * 0.45 + Vector3(rng.randfn(0, 0.08), rng.randfn(0, 0.08), 0)]), 0.012, 0.003, 4)
	st.generate_tangents()
	Kit.shape(out, st.commit(), Vector3.ZERO, m)
	block(from, 0.35)
	return line


## A round, knotty limb along a line.
func _limb(st: SurfaceTool, line: PackedVector3Array, r0: float, r1: float, seg: int) -> void:
	var up := Vector3(0.31, 0.2, 0.93)
	var ring := func(i: int, k: int) -> Array:
		var d := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		var x := up.cross(d).normalized()
		var an := TAU * k / seg
		var nrm := x * cos(an) + d.cross(x) * sin(an)
		var r := lerpf(r0, r1, pow(float(i) / (line.size() - 1), 0.75)) * (1.0 + 0.16 * sin(i * 2.3 + (k % seg) * 1.9))
		return [line[i] + nrm * r, nrm, Vector2(2.0 * k / seg, i * 0.35)]
	for i in line.size() - 1:
		for k in seg:
			for q in [[i, k], [i + 1, k], [i, k + 1], [i, k + 1], [i + 1, k], [i + 1, k + 1]]:
				var v: Array = ring.call(q[0], q[1])
				st.set_normal(v[1])
				st.set_uv(v[2])
				st.add_vertex(v[0])


## A hole under the roots of the oldest tree.
func _mouth() -> void:
	var g := height(MOUTH.x, MOUTH.y)
	_gap(Vector3(MOUTH.x, g + 1.0, MOUTH.y + 1.4), Vector3(-2.0, 7.0, 6.5), 13.0, 20.0, 0.4)
	Nature.one(out, "witchtree", Vector3(MOUTH.x + 0.4, height(MOUTH.x, MOUTH.y - 5.6) - 0.5, MOUTH.y - 5.6), 2.1, 1.25)
	var dark_m := StandardMaterial3D.new()
	dark_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark_m.albedo_color = Color.BLACK
	Kit.ball(out, 1.0, Vector3(MOUTH.x, g + 0.5, MOUTH.y - 1.3), dark_m, Vector3(1.9, 1.35, 1.2))
	for r in [[-1.75, 0.35, 1.5], [1.8, 0.3, 1.6], [-1.25, 1.55, 1.25], [1.3, 1.5, 1.3], [0.05, 2.1, 1.7], [-2.3, 1.5, 1.6], [2.4, 1.6, 1.5], [0.6, 2.9, 1.6], [-0.9, 2.8, 1.5]]:
		_rock(out, Vector3(MOUTH.x + r[0], g + r[1], MOUTH.y - 0.75 - 0.25 * r[1]), r[2] * 0.62, false)
	for i in 11:         # roots down over it, like fingers over a mouth
		var x := MOUTH.x + (i - 5) * 0.36 + rng.randf_range(-0.08, 0.08)
		var a := absf(i - 5) / 5.0
		var top := Vector3(x * 0.9 + MOUTH.x * 0.1, g + 2.75 - a * 0.7, MOUTH.y - 0.75)
		var mid := Vector3(x, g + 1.75 - a * 0.35, MOUTH.y + 0.1)
		var tip := Vector3(x + (i - 5) * 0.09, g + (1.15 + rng.randf_range(-0.25, 0.15) if a < 0.7 else -0.2), MOUTH.y + 0.22 + 0.25 * a)
		var thick := 0.05 + 0.07 * a
		Kit.beam(out, top, mid, thick * 1.25, bark_m["old"], 7)
		Kit.ball(out, thick * 1.15, mid, bark_m["old"])
		Kit.beam(out, mid, tip, thick, bark_m["old"], 7)
	for side in [-1.0, 1.0]:
		plant(out, "roots_hang", Vector3(MOUTH.x + side * 1.3, g + 1.35, MOUTH.y - 0.1), side, 0.2, "wetroot")

## Two bedrolls, one fire, and everything left as it was.
func _bivouac() -> void:
	var c := at3(BIVOUAC)
	for i in 9:
		var a := TAU * i / 9.0
		_rock(out, at3(BIVOUAC + Vector2(cos(a), sin(a)) * 0.55, -0.02), 0.17, false)
	var char_m := Kit.mat(Color(0.02, 0.018, 0.017), 0.95)
	for i in 5:
		var a := i * 1.3
		Kit.beam(out, c + Vector3(cos(a) * 0.42, 0.04, sin(a) * 0.42), c + Vector3(-cos(a) * 0.1, 0.16, -sin(a) * 0.1), 0.035, char_m)
	block(BIVOUAC, 0.55)
	for s in [Vector3(1.5, 0.3, 0.2), Vector3(0.3, 1.6, 1.75)]:
		var p := at3(BIVOUAC + Vector2(s.x, s.y), 0.05)
		var b := Basis(Vector3.UP, s.z)
		var r := Kit.shape(out, CapsuleMesh.new(), p, cloth_m)
		r.transform = Transform3D(b * Basis(Vector3.RIGHT, PI / 2.0) * Basis.from_scale(Vector3(0.62, 0.95, 0.16)), p)
		Kit.cyl(out, 0.13, 0.13, 0.62, p + b * Vector3(0, 0.1, -0.85), cloth_m, Vector3(0, rad_to_deg(s.z), 90))
	# a pot, still hung over the ashes
	var iron_m := Kit.mat(Color(0.04, 0.038, 0.037), 0.5, 0.7)
	for a in [0.4, 2.5, 4.6]:
		Kit.beam(out, c + Vector3(cos(a) * 0.75, -0.05, sin(a) * 0.75), c + Vector3(0, 1.35, 0), 0.02, bark_m["dead"])
	Kit.beam(out, c + Vector3(0, 1.32, 0), c + Vector3(0, 0.78, 0), 0.006, iron_m)
	Kit.ball(out, 0.17, c + Vector3(0, 0.62, 0), iron_m, Vector3(1, 0.85, 1))
	_gap(c, Vector3(2.2, 9.0, -2.0), 14.0, 19.0, 2.5)


## A gap in the trees, and the moon through it.
func _gap(at: Vector3, from: Vector3, power: float, angle: float, haze: float) -> void:
	var l := SpotLight3D.new()
	out.add_child(l)
	l.position = at + from
	l.look_at(out.global_transform * at)
	l.light_color = Color(0.6, 0.76, 0.86)
	l.light_energy = power
	l.spot_range = from.length() * 1.5
	l.spot_angle = angle
	l.spot_attenuation = 0.6
	l.light_volumetric_fog_energy = haze


## What it leaves about: its antlers under one tree, and boots, in pairs, in a row.
func _signs() -> void:
	Nature.one(out, "wither3", at3(RUBBED + Vector2(-0.8, -0.8), -0.15), 0.4, 0.8)
	block(RUBBED + Vector2(-0.8, -0.8), 0.5)
	var raw := Kit.mat(Color(0.3, 0.12, 0.07), 0.35)
	for i in 14:
		var a := i * 0.45
		var o := Vector3(sin(a) * 0.33, 0, cos(a) * 0.33) + at3(RUBBED + Vector2(-0.8, -0.8))
		Kit.beam(out, o + Vector3(0, 2.9 - 0.06 * (i % 4), 0), o + Vector3(0.03, 1.4 + 0.1 * (i % 3), 0), 0.012, raw)
	for i in 11:
		var q := RUBBED + Vector2(rng.randf_range(-1.6, 1.4), rng.randf_range(-1.3, 1.6))
		antler(out, at3(q, 0.06), rng.randf() * TAU, rng.randf_range(0.7, 1.1), true)
	var leather := Kit.mat(Color(0.17, 0.11, 0.07), 0.55, 0.0, "grain_n", 2.0)
	for i in 7:
		for s in [-0.09, 0.09]:
			boot(out, at3(Vector2(X + 2.2 + i * 0.42 + s, -72.6 - 0.05 * i)), 0.0, leather)


static func boot(parent: Node3D, at: Vector3, yaw: float, m: Material) -> void:
	var n := Node3D.new()
	parent.add_child(n)
	n.position = at
	n.rotation.y = yaw
	Kit.cyl(n, 0.062, 0.052, 0.27, Vector3(0, 0.17, -0.03), m, Vector3(-4, 0, 0), 12)
	Kit.ball(n, 0.055, Vector3(0, 0.04, 0.0), m, Vector3(0.9, 0.85, 1.4))
	Kit.ball(n, 0.05, Vector3(0, 0.035, 0.09), m, Vector3(0.95, 0.72, 1.7))


## A shed antler, lying or standing.
func antler(parent: Node3D, at: Vector3, yaw: float, size: float, lying: bool) -> void:
	var n := _bone(parent, "antler", at, size)
	n.rotation = Vector3(PI / 2.0 - 0.2 if lying else 0.0, yaw, 0)


static var _bones := {}

## One of the bones made by tools/make_bones.py: antler, bone (a metre long) or rib.
func _bone(parent: Node3D, what: String, at: Vector3, size: float) -> MeshInstance3D:
	if _bones.is_empty():
		var s: Node3D = (load("res://assets/props/bones.glb") as PackedScene).instantiate()
		for m in s.find_children("*", "MeshInstance3D", true, false):
			_bones[String(m.name)] = m.mesh
		s.free()
	var n := Kit.shape(parent, _bones[what], at, bone_m)
	n.scale = Vector3.ONE * size
	return n

# ---------------- the burrow ----------------
func _burrow() -> void:
	var cm := _ground(1.0)
	# a soft tube along the middle line, wide where the chamber is
	var pts := line()
	var seg := 34
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for i in pts.size():
		var c: Vector2 = pts[i]
		var dv: Vector2 = ((pts[mini(i + 1, pts.size() - 1)] as Vector2) - (pts[maxi(i - 1, 0)] as Vector2)).normalized()
		var across := Vector2(-dv.y, dv.x)
		var off := c.y - CHAMBER.y
		var big := sqrt(maxf(0.0, CHAMBER_R * CHAMBER_R - off * off))
		var wide := maxf(1.5, big)
		var tall := maxf(2.35, lerpf(2.35, 4.3, big / CHAMBER_R))
		if c.y < CHAMBER.y - CHAMBER_R + 0.6:
			wide = maxf(0.05, big)
			tall = maxf(0.3, big)
		for k in seg:
			var a := TAU * k / seg
			var lump := 1.0 + 0.16 * n2.get_noise_3d(c.x * 5.0 + cos(a) * 9.0, sin(a) * 9.0, c.y * 5.0) + 0.1 * n1.get_noise_3d(cos(a) * 30.0, sin(a) * 30.0, c.y * 8.0)
			var y := sin(a) * tall * lump if sin(a) > 0.0 else sin(a) * 0.25
			var s := cos(a) * wide * lump
			if sin(a) <= 0.0:
				y = height(HOLE.x + c.x + across.x * s, HOLE.y + c.y + across.y * s) - 0.02
				y += 0.5 * smoothstep(0.82, 1.0, absf(cos(a)))
			st.add_vertex(Vector3(c.x + across.x * s, y, c.y + across.y * s))
	for i in pts.size() - 1:
		for k in seg:
			var a := i * seg + k
			var b := i * seg + (k + 1) % seg
			for v in [a, a + seg, b, b, a + seg, b + seg]:
				st.add_index(v)
	st.generate_normals()
	Kit.shape(den, st.commit(), Vector3.ZERO, cm)
	var faint := StandardMaterial3D.new()
	faint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	faint.albedo_color = Color(0.02, 0.028, 0.032)
	faint.disable_fog = true
	Kit.box(den, Vector3(6, 6, 0.1), Vector3(0, 1.5, 1.35), faint)
	Kit.lamp(den, Vector3(0, 1.5, 0.4), Color(0.42, 0.55, 0.66), 2.6, 8.0)
	for q in [Vector3(-1.3, 1.6, -6), Vector3(1.0, 1.6, -12.5), Vector3(0, 1.8, -18)]:
		Kit.lamp(den, q, Color(0.36, 0.48, 0.52), 1.4, 7.0)
	# moonlight through the roof, on the one who sits there
	for l in [[Vector3(3.0, 4.0, -29.3), 26.0, 32.0], [Vector3(-2.6, 4.2, -26.2), 9.0, 36.0]]:
		var sp := SpotLight3D.new()
		den.add_child(sp)
		sp.position = l[0]
		sp.rotation_degrees = Vector3(-90, 0, 0)
		sp.light_color = Color(0.6, 0.74, 0.86)
		sp.light_energy = l[1]
		sp.spot_range = 9.0
		sp.spot_angle = l[2]
		sp.spot_attenuation = 0.7
		sp.light_volumetric_fog_energy = 5.0
		sp.shadow_enabled = l[1] > 5.0
	Kit.lamp(den, Vector3(0, 2.6, -26), Color(0.4, 0.52, 0.56), 2.6, 10.0)
	# roots through the roof, and what hangs on them
	for i in 15:
		var q := _along(TUNNEL, rng.randf_range(0.1, 0.72))
		plant(den, "roots_hang", Vector3(q.x + (-0.95 if i % 2 else 0.95), 1.15 + rng.randf_range(0.0, 0.3), q.y), rng.randf() * TAU, rng.randf_range(0.16, 0.25), "wetroot")
	for i in 7:
		var a := rng.randf() * TAU
		var q := CHAMBER + Vector2(cos(a), sin(a)) * rng.randf_range(3.6, 5.0)
		plant(den, "roots_hang", Vector3(q.x, rng.randf_range(2.0, 2.5), q.y), a, rng.randf_range(0.28, 0.4), "wetroot")
	for i in 9:
		var a := TAU * i / 9.0 + 0.2
		var q := CHAMBER + Vector2(cos(a), sin(a)) * rng.randf_range(1.6, 3.6)
		var y := rng.randf_range(2.1, 2.7)
		GoatHead.hang(den, Vector3(q.x, 4.4, q.y), 4.4 - y, rng.randf() * TAU if i % 3 else atan2(-q.x, CHAMBER.y + 7.0 - q.y), rng.randf_range(0.95, 1.2), i, 0.35)
	# where it sleeps: branches trodden round, with its own antlers for a rail
	var nest := NEST - HOLE
	for i in 60:
		var a := TAU * i / 60.0 + rng.randf_range(-0.1, 0.1)
		var r := rng.randf_range(1.0, 1.9)
		var p := Vector3(nest.x + cos(a) * r, 0.08 + 0.13 * rng.randf(), nest.y + sin(a) * r)
		var t := Vector3(-sin(a), rng.randf_range(-0.15, 0.2), cos(a)) * rng.randf_range(0.4, 0.8)
		Kit.beam(den, p - t, p + t, rng.randf_range(0.012, 0.035), bark_m[["old", "dead"][i % 2]], 5)
	for i in 14:
		var a := TAU * i / 14.0
		antler(den, Vector3(nest.x + cos(a) * 1.9, 0.02, nest.y + sin(a) * 1.9), -a + PI, rng.randf_range(0.7, 1.1), false)
	block(NEST, 0.9)
	# bones and boots
	for i in 60:
		var q := CHAMBER + Vector2(rng.randfn(0, 2.4), rng.randfn(0, 2.4)) if i > 14 else _along(TUNNEL, rng.randf_range(0.1, 0.7)) + Vector2(rng.randf_range(-0.8, 0.8), 0)
		if q.distance_to(CHAMBER) > 5.0 and i > 14:
			continue
		var L := rng.randf_range(0.1, 0.42)
		var dv := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.05, 0.2), rng.randf_range(-1, 1)).normalized() * L
		var b0 := Vector3(q.x, 0.04, q.y)
		var b := _bone(den, "rib" if i % 3 == 0 else "bone", b0, L)
		b.basis = (Basis(Quaternion(Vector3.UP, dv.normalized())) * Basis(Vector3.UP, rng.randf() * TAU)).scaled(Vector3.ONE * L)
	var leather := Kit.mat(Color(0.17, 0.11, 0.07), 0.55, 0.0, "grain_n", 2.0)
	for i in 6:
		for s in [-0.08, 0.08]:
			boot(den, Vector3(-4.3 + 0.25 * i, 0.02, -29.7 - 0.28 * i + s * 1.2), 0.7, leather)
	_letters()
	if not Mood.plain():
		Mood.smoke(den, Vector3(0, 0.5, -26), 10, 4.0, Vector3(4, 0.3, 4), Color(0.5, 0.56, 0.58, 0.05), 0.2, 12.0).preprocess = 12.0


## It has been practising: the same words, over and over, clawed into the clay behind the nest.
func _letters() -> void:
	var img := Image.create(1024, 512, true, Image.FORMAT_RGBA8)
	var strokes := {"A": [[0, 1, .5, 0], [.5, 0, 1, 1], [.2, .62, .8, .62]], "N": [[0, 1, 0, 0], [0, 0, 1, 1], [1, 1, 1, 0]], "S": [[1, .1, .2, 0], [.2, 0, .1, .45], [.1, .45, .9, .55], [.9, .55, .8, 1], [.8, 1, 0, .9]],
		"E": [[0, 0, 0, 1], [0, 0, 1, 0], [0, .5, .8, .5], [0, 1, 1, 1]], "L": [[0, 0, 0, 1], [0, 1, .9, 1]], "I": [[.5, 0, .5, 1]], "M": [[0, 1, .1, 0], [.1, 0, .5, .7], [.5, .7, .9, 0], [.9, 0, 1, 1]], "H": [[0, 0, 0, 1], [1, 0, 1, 1], [0, .5, 1, .5]], "R": [[0, 1, 0, 0], [0, 0, .9, .2], [.9, .2, 0, .5], [0, .5, 1, 1]]}
	var g := RandomNumberGenerator.new()
	g.seed = 5
	for row in 6:
		var x := 30.0 + g.randf() * 40.0
		var size := 44.0 + row * 5.0
		for ch in ("ANSEL IM IN HERE ANSEL IM IN HERE" if row % 2 == 0 else "IM IN HERE ANSEL ANSEL ANSEL"):
			if strokes.has(ch):
				for q in strokes[ch]:
					var a := Vector2(x + q[0] * size * 0.55 + g.randfn(0, 2.4), 24 + row * 80 + q[1] * size + g.randfn(0, 2.4))
					var b := Vector2(x + q[2] * size * 0.55 + g.randfn(0, 2.4), 24 + row * 80 + q[3] * size + g.randfn(0, 2.4))
					var n := int(a.distance_to(b)) + 1
					for i in n:
						var p := a.lerp(b, float(i) / n)
						var r := 1.6 + 1.6 * sin(PI * i / n)
						for dy in range(-3, 4):
							for dx in range(-3, 4):
								var px := int(p.x) + dx
								var py := int(p.y) + dy
								if px >= 0 and py >= 0 and px < 1024 and py < 512:
									var al := clampf(r + 0.7 - Vector2(dx, dy).length(), 0.0, 1.0)
									if al > img.get_pixel(px, py).a:
										img.set_pixel(px, py, Color(1, 1, 1, al))
			x += size * (0.8 if ch != " " else 0.55)
	img.generate_mipmaps()
	var d := Decal.new()
	d.texture_albedo = ImageTexture.create_from_image(img)
	d.modulate = Color(0.01, 0.006, 0.005)
	d.albedo_mix = 0.92
	d.size = Vector3(4.6, 3.0, 2.3)
	den.add_child(d)
	d.position = Vector3(-3.9, 1.5, -29.6)
	d.rotation = Vector3(PI / 2.0, 0, 0)
	d.rotation_degrees = Vector3(90, 40, 0)
