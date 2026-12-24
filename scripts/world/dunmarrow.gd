extends Wilds
## Dunmarrow: mud, thatch, a fence, and a gate nobody looks at. North is -Z, the green is at 0, 0.
## The layout follows the map in the story guide.

const FENCE := [Vector2(-31, -2.5), Vector2(-31, -13), Vector2(-21, -24), Vector2(-5.5, -28), Vector2(1.5, -28), Vector2(25, -25), Vector2(51, -14), Vector2(53, 8), Vector2(38, 20), Vector2(31.5, 22), Vector2(28, 23), Vector2(7, 26), Vector2(-22, 22), Vector2(-31, 15), Vector2(-31, 8.5)]
const GAPS := [9, 14]            # stretches of fence that are open: the wicket to the barn, the way in by the mill
const NORTH := Vector2(-2, -28)
const LONG := Vector2(18, -15)   # the longhouse
const LONG_YAW := -0.88
const LONG_W := 13.0
const LONG_D := 6.6
const CHAPEL := Vector2(28, 1)
const BARN := Vector2(33, 36)
const MILL := Vector2(-25.5, 11.5)
const GRAVE := Vector2(38, 9.5)
const WELL := Vector2(-1.5, 0.5)
const CAMP := Vector2(-9, 4.5)
const LANES := [[Vector2(-58, -9), Vector2(-42, 1.5), 1.6], [Vector2(-42, 1.5), Vector2(-24, 3), 1.8], [Vector2(-24, 3), Vector2(4, 1), 2.6], [Vector2(4, 1), Vector2(14, -10), 1.8], [Vector2(4, 1), Vector2(24, 3), 1.8],
	[Vector2(24, 4.5), Vector2(38, 8), 1.6], [Vector2(-2, 0), Vector2(-2, -26), 1.2], [Vector2(4, 1), Vector2(12, 14), 1.4], [Vector2(12, 14), Vector2(29.7, 20), 1.4], [Vector2(29.7, 20), Vector2(32, 31), 1.4]]
## door side faces: [centre, yaw, width, depth, wall height, lit]
const HOUSES := [
	{"id": "bett", "at": Vector2(-1.5, 15.5), "yaw": PI, "w": 8.0, "d": 5.2, "t": 2.0},
	{"id": "weaver", "at": Vector2(-15, -11.5), "yaw": 0.55, "w": 6.4, "d": 4.6, "t": 1.8},
	{"id": "smith", "at": Vector2(-14.5, 14.5), "yaw": 2.75, "w": 6.8, "d": 4.8, "t": 1.9},
	{"id": "carter", "at": Vector2(6.5, -20), "yaw": 0.25, "w": 6.0, "d": 4.6, "t": 1.7},
	{"id": "old", "at": Vector2(19.0, 11.0), "yaw": 0.3, "w": 6.2, "d": 4.4, "t": 1.7},
	{"id": "baker", "at": Vector2(-9.5, -20), "yaw": 0.1, "w": 5.8, "d": 4.4, "t": 1.7},
]

var rects := []               # [centre, half size, yaw]: walls and houses
var wheel: Node3D
var built := false            # from then on feet stay on the bridge's planks
var spots := {}               # places other scripts need: door_{id}, sill_{id}, ...
var night_only: Array[Node3D] = []
var flames: Array[Node3D] = []
var windows: Array[StandardMaterial3D] = []
var sheep: Array[Node3D] = []
var wood: Material
var dark: Material
var daub: Material
var stone: StandardMaterial3D
var thatch_m: StandardMaterial3D
var iron: Material
var cloth: Material


# ---------------- the lie of the land ----------------
static func stream_x(z: float) -> float:
	return -37.5 + 1.6 * sin(z * 0.11)


static func lane_d(p: Vector2) -> float:
	var d := 1e9
	for l in LANES:
		d = minf(d, seg_d(p, l[0], l[1]) - l[2])
	return d


## Distance to the fence line, negative inside it.
static func fence_d(p: Vector2) -> float:
	var d := 1e9
	var inside := false
	for i in FENCE.size():
		var a: Vector2 = FENCE[i]
		var b: Vector2 = FENCE[(i + 1) % FENCE.size()]
		d = minf(d, seg_d(p, a, b))
		if (a.y > p.y) != (b.y > p.y) and p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x:
			inside = not inside
	return -d if inside else d


static func walk_d(p: Vector2) -> float:
	var d := fence_d(p) + 0.75
	for i in [0, 1, 9]:   # the path from the hill, the bridge, the wicket
		d = minf(d, seg_d(p, LANES[i][0], LANES[i][1]) - (1.9 if i != 1 else 1.3))
	return minf(d, p.distance_to(BARN + Vector2(-1, -4)) - 9.5)


func height(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var h := 0.35 + n1.get_noise_2d(x, z) * 0.55 + n2.get_noise_2d(x, z) * 0.1
	var o := maxf(0.0, fence_d(p) - 1.0)
	if o > 0.0:
		h += minf(14.0, 0.012 * o * o) * smoothstep(6.0, 16.0, p.distance_to(BARN) - 6.0) + n1.get_noise_2d(x * 1.4, z * 1.4) * smoothstep(0.0, 12.0, o) * 1.6
	var ln := lane_d(p)
	h -= 0.13 * (1.0 - smoothstep(-0.6, 0.8, ln))
	var to := (p - LONG).rotated(LONG_YAW)
	var hall := maxf(absf(to.x) - LONG_W / 2.0, absf(to.y) - LONG_D / 2.0)
	h = lerpf(0.36, h, smoothstep(0.3, 2.6, hall))
	var wide := absf(x - stream_x(z))
	h = lerpf(minf(h, 0.25), h, smoothstep(2.0, 7.0, wide))
	h -= 1.25 * exp(-pow(wide / 1.75, 4.0))
	if built and absf(x - stream_x(2.0)) < 3.6 and absf(z - _bridge_z(x)) < 1.4:
		h = maxf(h, 0.52)
	return h


static func _bridge_z(x: float) -> float:
	return lerpf(1.5, 3.0, clampf((x + 42.0) / 18.0, 0.0, 1.0))


func wall(at: Vector2, half: Vector2, yaw: float) -> void:
	rects.append([at, half, yaw])


func settle(p: Vector2, r: float = 0.32) -> Vector2:
	for n in 3:
		for b in cells.get(Vector2i(floori(p.x / 4.0), floori(p.y / 4.0)), []):
			var d: Vector2 = p - b[0]
			var lim: float = b[1] + r
			if d.length() < lim:
				p = b[0] + (d.normalized() if d.length() > 0.001 else Vector2.RIGHT) * lim
		for q in rects:
			var to: Vector2 = p - q[0]
			if to.length() > q[1].length() + r:
				continue
			var l := to.rotated(q[2])
			var over := Vector2(q[1].x + r - absf(l.x), q[1].y + r - absf(l.y))
			if over.x > 0.0 and over.y > 0.0:
				if over.x < over.y:
					l.x += over.x * (1.0 if l.x >= 0.0 else -1.0)
				else:
					l.y += over.y * (1.0 if l.y >= 0.0 else -1.0)
				p = q[0] + l.rotated(-q[2])
		var o := walk_d(p)
		if o > 0.0:
			var e := 0.15
			var g := Vector2(walk_d(p + Vector2(e, 0)) - walk_d(p - Vector2(e, 0)), walk_d(p + Vector2(0, e)) - walk_d(p - Vector2(0, e)))
			if g.length() > 0.0001:
				p -= g.normalized() * o
	return p


## Low things like the fire and the benches are no trouble for a camera, only walls and the fence.
func lens_fits(p: Vector2) -> bool:
	for q in rects:
		var l: Vector2 = (p - q[0]).rotated(q[2])
		if absf(l.x) < q[1].x + 0.12 and absf(l.y) < q[1].y + 0.12:
			return false
	return walk_d(p) < 0.4


func surface_at(p: Vector2) -> String:
	if absf(p.x - stream_x(p.y)) < 3.2 and absf(p.y - _bridge_z(p.x)) < 1.4:
		return "wood"
	var to := (p - LONG).rotated(LONG_YAW)
	if absf(to.x) < LONG_W / 2.0 and absf(to.y) < LONG_D / 2.0:
		return "leaf"
	return "sand"


func at3(p: Vector2, up: float = 0.0) -> Vector3:
	return Vector3(p.x, height(p.x, p.y) + up, p.y)


## A point given in a building's own frame (x along the wall, y towards the door side).
static func out_of(at: Vector2, yaw: float, l: Vector2) -> Vector2:
	return at + l.rotated(-yaw)


# ---------------- building ----------------
func build(_with_out: bool) -> void:
	_materials()
	ground_m.set_shader_parameter("shore", 0.0)
	out = Node3D.new()
	add_child(out)
	wood = Kit.planks(1, Color(0.17, 0.125, 0.085), Color(0.07, 0.052, 0.038), 0.22, 0.25, 0.05)
	dark = Kit.mat(Color(0.06, 0.044, 0.033), 0.85, 0.0, "grain_n", 1.2)
	daub = Kit.mat(Color(0.2, 0.165, 0.125), 0.97, 0.0, "grain_n", 0.7)
	var wall_t := _wall_tex()
	stone = StandardMaterial3D.new()
	stone.albedo_texture = wall_t[0]
	stone.normal_enabled = true
	stone.normal_texture = wall_t[1]
	stone.normal_scale = 1.4
	stone.roughness = 0.95
	stone.uv1_triplanar = true
	stone.uv1_world_triplanar = true
	stone.uv1_scale = Vector3.ONE * 0.5
	iron = Kit.mat(Color(0.07, 0.07, 0.072), 0.55, 0.7)
	cloth = Kit.mat(Color(0.12, 0.09, 0.065), 1.0, 0.0, "grain_n", 2.0)
	thatch_m = StandardMaterial3D.new()
	thatch_m.vertex_color_use_as_albedo = true
	thatch_m.roughness = 1.0
	thatch_m.normal_enabled = true
	var straw := _straw_tex()
	thatch_m.albedo_texture = straw[0]
	thatch_m.normal_texture = straw[1]
	thatch_m.normal_scale = 1.3
	thatch_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_land()
	_water()
	_palisade()
	_north_gate()
	for h in HOUSES:
		_house(h)
	_longhouse()
	_chapel()
	_graves()
	_barn()
	_mill()
	_green()
	_trees()
	built = true


func _land() -> void:
	var step := 0.8
	var x0 := -78.0
	var z0 := -66.0
	var nx := 196
	var nz := 165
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
				var p := Vector2(x, z)
				var mud := 1.0 - smoothstep(-0.4, 3.2, lane_d(p) + n2.get_noise_2d(x, z) * 1.8)
				for h in HOUSES:
					mud = maxf(mud, 0.8 * (1.0 - smoothstep(3.4, 5.6, p.distance_to(h["at"]))))
				mud = maxf(mud, 1.0 - smoothstep(2.0, 4.5, absf(x - stream_x(z))))
				var to := (p - LONG).rotated(LONG_YAW)
				if absf(to.x) < LONG_W / 2.0 + 0.2 and absf(to.y) < LONG_D / 2.0 + 0.2:
					mud = 0.25
				cs.append(Color(0.0, mud, clampf(0.42 + n1.get_noise_2d(x * 2.4 + 50.0, z * 2.4) * 1.4, 0.0, 1.0) * (1.0 - mud * 0.7) * 0.6))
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


func _water() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 100:
		var z := -64.0 + i * 1.3
		for s in [-1.0, 1.0]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(s, z))
			st.add_vertex(Vector3(stream_x(z) + s * 2.6, -0.28, z))
	for i in 99:
		for k in [0, 1, 2, 1, 3, 2]:
			st.add_index(i * 2 + k)
	var w := Kit.sea(out, Vector2(2, 2), Vector3.ZERO)
	w.mesh = st.commit()
	var m := w.material_override as ShaderMaterial
	m.set_shader_parameter("swell", 0.0)
	m.set_shader_parameter("foam_amount", 0.0)
	m.set_shader_parameter("pool", 1.0)
	# the bridge: split logs on two trunks
	var b := Node3D.new()
	out.add_child(b)
	var bx := stream_x(2.0)
	for s in [-0.85, 0.85]:
		Kit.beam(b, Vector3(bx - 3.6, 0.32, _bridge_z(bx - 3.6) + s), Vector3(bx + 3.6, 0.32, _bridge_z(bx + 3.6) + s), 0.15, dark, 8)
	for i in 24:
		var x := bx - 3.4 + i * 0.295
		Kit.box(b, Vector3(0.27, 0.07, 2.3 + rng.randf() * 0.25), Vector3(x, 0.485 + rng.randf() * 0.015, _bridge_z(x)), wood, Vector3(0, rng.randf_range(-3, 3), rng.randf_range(-1, 1)))
	Kit.bake(b)


## A log with a sharpened top.
func _stake() -> ArrayMesh:
	var st := SurfaceTool.new()
	for part in [[0.105, 0.12, 2.3, 1.15], [0.0, 0.105, 0.3, 2.45]]:
		var c := CylinderMesh.new()
		c.top_radius = part[0]
		c.bottom_radius = part[1]
		c.height = part[2]
		c.radial_segments = 7
		c.rings = 1
		st.append_from(c, 0, Transform3D(Basis.IDENTITY, Vector3(0, part[3], 0)))
	return st.commit()


func _palisade() -> void:
	var xs := []
	for i in FENCE.size():
		if i in GAPS or i == 3:   # 3 is the north gate itself
			continue
		var a: Vector2 = FENCE[i]
		var b: Vector2 = FENCE[(i + 1) % FENCE.size()]
		var n := int(a.distance_to(b) / 0.235)
		for k in n + 1:
			var p := a.lerp(b, float(k) / n)
			var s := rng.randf_range(0.86, 1.14)
			xs.append(Transform3D(Basis.from_euler(Vector3(rng.randfn(0, 0.03), rng.randf() * TAU, rng.randfn(0, 0.03))).scaled(Vector3(1, s, 1) * 1.02), Vector3(p.x, height(p.x, p.y) - 0.15, p.y)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _stake()
	mm.instance_count = xs.size()
	for i in xs.size():
		mm.set_instance_transform(i, xs[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = bark_m["dead"]
	out.add_child(mi)
	# rails that hold it together, and posts either side of the openings
	var r := Node3D.new()
	out.add_child(r)
	for i in FENCE.size():
		if i in GAPS or i == 3:
			continue
		var a: Vector2 = FENCE[i]
		var b: Vector2 = FENCE[(i + 1) % FENCE.size()]
		var m := (a + b) / 2.0
		var side := (b - a).normalized().rotated(PI / 2) * (0.17 if fence_d(m + (b - a).normalized().rotated(PI / 2)) < 0.0 else -0.17)
		var n := maxi(1, int(a.distance_to(b) / 4.0))
		for k in n:
			var p := a.lerp(b, float(k) / n) + side
			var q := a.lerp(b, float(k + 1) / n) + side
			for y in [0.7, 1.75]:
				Kit.beam(r, Vector3(p.x, height(p.x, p.y) + y, p.y), Vector3(q.x, height(q.x, q.y) + y, q.y), 0.055, dark)
	for i in GAPS:
		for k in [i, (i + 1) % FENCE.size()]:
			var p: Vector2 = FENCE[k]
			Kit.cyl(r, 0.17, 0.2, 3.6, at3(p, 1.6), dark, Vector3.ZERO, 8)
			lantern(p + (Vector2(0.3, 0) if i == 14 else Vector2(0, -0.3)), 2.5, k == i)
	Kit.bake(r)


## A lantern on a post or a wall. lit: with a real light.
func lantern(p: Vector2, up: float, lit: bool = true, parent: Node3D = null) -> void:
	var n := Node3D.new()
	(parent if parent else out).add_child(n)
	n.position = at3(p, up) if parent == null else Vector3(p.x, up, p.y)
	for x in [-0.075, 0.075]:
		for z in [-0.075, 0.075]:
			Kit.box(n, Vector3(0.018, 0.26, 0.018), Vector3(x, 0, z), iron)
	Kit.box(n, Vector3(0.2, 0.025, 0.2), Vector3(0, 0.14, 0), iron)
	Kit.box(n, Vector3(0.2, 0.025, 0.2), Vector3(0, -0.14, 0), iron)
	Kit.bake(n)
	var f := Node3D.new()
	n.add_child(f)
	Kit.box(f, Vector3(0.07, 0.13, 0.07), Vector3(0, -0.04, 0), Kit.glow(Color(1.0, 0.5, 0.17), 5.0))
	if lit:
		var l := Kit.lamp(f, Vector3(0, 0, 0), Color(1.0, 0.55, 0.23), 1.9, 9.0)
		l.distance_fade_enabled = true
		l.distance_fade_begin = 34.0
		l.distance_fade_length = 10.0
	night_only.append(f)


func _north_gate() -> void:
	var g := Node3D.new()
	out.add_child(g)
	g.position = at3(NORTH)
	for x in [-3.6, 3.6]:
		Kit.cyl(g, 0.24, 0.28, 5.0, Vector3(x, 2.0, 0), dark, Vector3.ZERO, 10)
	Kit.cyl(g, 0.17, 0.17, 8.2, Vector3(0, 4.1, 0), dark, Vector3(0, 0, 90), 8)
	for i in 23:
		if i == 11:
			continue   # the crack between the two leaves
		var x := -3.27 + i * 0.297
		Kit.box(g, Vector3(0.275, 3.5 + rng.randf_range(-0.1, 0.12), 0.09), Vector3(x, 1.75, rng.randf_range(-0.012, 0.012)), wood, Vector3(0, 0, rng.randf_range(-0.6, 0.6)))
	# boards nailed across it, by many hands
	for q in [[-1.2, 0.8, 7], [0.9, 1.35, -6], [-0.5, 1.95, 3], [0.6, 2.55, -11], [-1.0, 3.05, 5], [0.1, 0.45, -2]]:
		Kit.box(g, Vector3(5.2 + rng.randf() * 0.9, 0.24, 0.06), Vector3(q[0], q[1], 0.09), dark, Vector3(0, 0, q[2]))
		for k in 16:
			var u := -2.4 + k * 0.32
			var a := deg_to_rad(q[2])
			for v in [-0.05, 0.05]:
				Kit.cyl(g, 0.017, 0.017, 0.02, Vector3(q[0] + cos(a) * u, q[1] + sin(a) * u + v + rng.randf_range(-0.02, 0.02), 0.127), iron, Vector3(90, 0, 0), 6)
	Kit.bake(g)
	# through the crack: pale scratches on the far side, low down
	var pale := Kit.mat(Color(0.5, 0.42, 0.33), 0.9)
	var m := Node3D.new()
	g.add_child(m)
	for i in 60:
		var x := rng.randf_range(-3.0, 3.0)
		var y := rng.randf_range(0.25, 1.15)
		Kit.beam(m, Vector3(x, y, -0.062), Vector3(x + rng.randf_range(-0.04, 0.04), y - rng.randf_range(0.1, 0.3), -0.062), 0.005, pale, 4)
	Kit.bake(m)
	wall(NORTH, Vector2(3.9, 0.4), 0.0)


# ---------------- houses ----------------
## A thatched gable roof in rough courses, ridge along X.
func thatch(parent: Node3D, w: float, d: float, y_eave: float, y_ridge: float, dir_seed: int = 1) -> void:
	var rr := RandomNumberGenerator.new()
	rr.seed = dir_seed
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 7
	var cols := int(w / 0.14)
	var slope := Vector2(d / 2.0, y_ridge - y_eave)
	for side in [-1.0, 1.0]:
		var up := Vector3(0, slope.x, side * slope.y).normalized()
		for r in rows:
			var t0 := float(r) / rows
			var t1 := float(r + 1) / rows + (0.03 if r < rows - 1 else 0.0)
			var low := []
			var top := []
			for c in cols + 1:
				var x := -w / 2.0 + w * c / cols
				var sag := 0.16 * (1.0 - pow(2.0 * c / cols - 1.0, 2.0)) * t1
				var j := rr.randf_range(-0.03, 0.03) - (0.13 * rr.randf() if r == 0 else 0.0)
				low.append(Vector3(x, lerpf(y_eave, y_ridge, t0) + j - sag * 0.8, side * lerpf(d / 2.0, 0.0, t0)) + up * (0.17 + rr.randf() * 0.05))
				top.append(Vector3(x, lerpf(y_eave, y_ridge, t1) - sag, side * lerpf(d / 2.0, 0.0, t1)) + up * 0.09)
			for c in cols:
				var k := rr.randf_range(0.92, 1.06) * lerpf(0.75, 1.0, t0)
				var moss := smoothstep(0.05, 0.45, n1.get_noise_2d(c * 3.1 + dir_seed % 97, r * 9.0))
				var col := Color(1.0, 0.86, 0.62).lerp(Color(0.5, 0.58, 0.34), moss * 0.7) * k
				st.set_color(col)
				for v in [[low[c], 0.0, c], [low[c + 1], 0.0, c + 1], [top[c], 1.0, c], [low[c + 1], 0.0, c + 1], [top[c + 1], 1.0, c + 1], [top[c], 1.0, c]]:
					st.set_uv(Vector2(v[2] * 0.16, v[1] * 0.3 + r * 0.31))
					st.add_vertex(v[0])
				st.set_color(col * 0.45)
				var under0: Vector3 = low[c] - up * 0.24
				var under1: Vector3 = low[c + 1] - up * 0.24
				for v in [[low[c], 0.0, c], [under0, 1.0, c], [low[c + 1], 0.0, c + 1], [low[c + 1], 0.0, c + 1], [under0, 1.0, c], [under1, 1.0, c + 1]]:
					st.set_uv(Vector2(v[2] * 0.16, v[1] * 0.06))
					st.add_vertex(v[0])
	st.generate_normals()
	st.generate_tangents()
	Kit.shape(parent, st.commit(), Vector3.ZERO, thatch_m)
	# the solid slab under it, and the roll along the ridge
	var ang := rad_to_deg(atan2(slope.y, slope.x))
	var under := Kit.mat(Color(0.05, 0.04, 0.028), 1.0, 0.0, "grain_n", 2.0)
	for side in [-1.0, 1.0]:
		Kit.box(parent, Vector3(w * 0.985, 0.12, slope.length() * 0.98), Vector3(0, (y_eave + y_ridge) / 2.0 - 0.09, side * d / 4.0), under, Vector3(side * ang, 0, 0))
	for i in int(w / 0.5):
		Kit.cyl(parent, 0.17, 0.19, 0.55, Vector3(-w / 2.0 + 0.25 + i * w / int(w / 0.5), y_ridge + 0.02 - 0.13 * (1.0 - pow(2.0 * i / int(w / 0.5) - 1.0, 2.0)), 0), under, Vector3(0, 0, 90 + rr.randf_range(-3, 3)), 8)


## Fieldstones in mortar, two metres to a side: rows of uneven stones with worn edges.
static func _wall_tex() -> Array:
	if not Kit._tex.has("fieldstone"):
		var g := RandomNumberGenerator.new()
		g.seed = 9
		var img := Image.create(256, 256, true, Image.FORMAT_RGB8)
		var hi := Image.create(256, 256, true, Image.FORMAT_RGB8)
		var fine := FastNoiseLite.new()
		fine.frequency = 0.09
		img.fill(Color(0.085, 0.078, 0.068))
		hi.fill(Color(0.12, 0.12, 0.12))
		var y := 0
		for tall in [30, 38, 26, 34, 28, 40, 32, 28]:
			var x := g.randi_range(0, 40)
			var end := x + 256
			while x < end:
				var wide := g.randi_range(28, 62)
				if end - (x + wide) < 24:
					wide = end - x
				var c := Color(0.2, 0.195, 0.18).lerp(Color(0.17, 0.15, 0.125), g.randf()) * g.randf_range(0.65, 1.2)
				var r := Vector2(wide, tall) / 2.0 - Vector2(1.5, 1.5)
				var lift := g.randf_range(0.6, 0.85)
				for j in tall:
					for i in wide:
						var n := fine.get_noise_2d(x + i, y + j)
						var q := Vector2(i + 0.5 - wide / 2.0, j + 0.5 - tall / 2.0).abs()
						var edge := (q - r + Vector2(9, 9)).max(Vector2.ZERO).length() - 9.0 + n * 5.0
						if edge < 0.0:
							var up := smoothstep(0.0, 6.0, -edge)
							img.set_pixel(posmod(x + i, 256), y + j, c * (0.55 + 0.45 * up) * (1.0 + n * 0.5))
							hi.set_pixel(posmod(x + i, 256), y + j, Color.WHITE * clampf(0.12 + lift * up + n * 0.12, 0.0, 1.0))
				x += wide
			y += tall
		hi.bump_map_to_normal_map(4.0)
		img.generate_mipmaps()
		hi.generate_mipmaps()
		Kit._tex["fieldstone"] = [ImageTexture.create_from_image(img), ImageTexture.create_from_image(hi)]
	return Kit._tex["fieldstone"]


## Straws lying down the slope: colour and relief.
static func _straw_tex() -> Array:
	if not Kit._tex.has("straw"):
		var g := RandomNumberGenerator.new()
		g.seed = 4
		var img := Image.create(256, 256, true, Image.FORMAT_RGB8)
		var hi := Image.create(256, 256, true, Image.FORMAT_RGB8)
		img.fill(Color(0.07, 0.055, 0.035))
		hi.fill(Color(0.1, 0.1, 0.1))
		for i in 2600:
			var x := g.randf() * 256.0
			var y := g.randi() % 256
			var lean := g.randf_range(-0.09, 0.09)
			var up := float(i) / 2600.0
			var c := Color(0.27, 0.215, 0.135) * g.randf_range(0.45, 1.1)
			for k in g.randi_range(40, 120):
				var px := posmod(int(x + lean * k), 256)
				var py := posmod(y + k, 256)
				img.set_pixel(px, py, c * (0.6 + 0.4 * up))
				hi.set_pixel(px, py, Color.WHITE * (0.2 + 0.8 * up))
		hi.bump_map_to_normal_map(3.0)
		img.generate_mipmaps()
		hi.generate_mipmaps()
		Kit._tex["straw"] = [ImageTexture.create_from_image(img), ImageTexture.create_from_image(hi)]
	return Kit._tex["straw"]


func _gable(parent: Node3D, x: float, d: float, y0: float, y1: float, m: Material) -> void:
	var pr := PrismMesh.new()
	pr.size = Vector3(d, y1 - y0, 0.12)
	Kit.shape(parent, pr, Vector3(x, (y0 + y1) / 2.0, 0), m, Vector3(0, 90, 0))


func _window(h: Node3D, at: Vector3) -> void:
	var m := Kit.glow(Color(1.0, 0.46, 0.14), 1.5)
	windows.append(m)
	Kit.box(h, Vector3(0.44, 0.42, 0.04), at, m)
	for x in [-0.25, 0.0, 0.25]:
		Kit.box(h, Vector3(0.05, 0.5, 0.08), at + Vector3(x, 0, 0.02), dark)
	for y in [-0.24, 0.24]:
		Kit.box(h, Vector3(0.58, 0.06, 0.12), at + Vector3(0, y, 0.03), dark)


func _house(o: Dictionary) -> void:
	var w: float = o["w"]
	var d: float = o["d"]
	var t: float = o["t"]
	var at: Vector2 = o["at"]
	var h := Node3D.new()
	out.add_child(h)
	var low := 1e9
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var q := out_of(at, o["yaw"], c * Vector2(w, d) / 2.0)
		low = minf(low, height(q.x, q.y))
	h.position = Vector3(at.x, low, at.y)
	h.rotation.y = o["yaw"]
	Kit.box(h, Vector3(w + 0.15, 0.9, d + 0.15), Vector3(0, 0.0, 0), stone)
	Kit.box(h, Vector3(w, t, d), Vector3(0, 0.4 + t / 2.0, 0), daub)
	var top := 0.4 + t
	for x in [-w / 2.0 + 0.05, w / 2.0 - 0.05]:
		_gable(h, x, d, top, top + d * 0.52, daub)
	# crooked timber
	var n := int(w / 1.25)
	for i in n + 1:
		var x := -w / 2.0 + w * i / n
		for s in [-1, 1]:
			Kit.box(h, Vector3(0.16, t + 0.1, 0.1), Vector3(x, 0.4 + t / 2.0, s * (d / 2.0 + 0.015)), dark, Vector3(0, 0, rng.randf_range(-2.5, 2.5)))
	for s in [-1, 1]:
		Kit.box(h, Vector3(w + 0.2, 0.17, 0.13), Vector3(0, top - 0.04, s * (d / 2.0 + 0.03)), dark)
		Kit.beam(h, Vector3(-w / 2.0 + 0.1, 0.5, s * (d / 2.0 + 0.03)), Vector3(-w / 2.0 + 1.2, top - 0.1, s * (d / 2.0 + 0.03)), 0.06, dark)
		for z in [-0.33, 0.0, 0.33]:
			Kit.box(h, Vector3(0.1, t + 0.1, 0.15), Vector3(s * (w / 2.0 + 0.015), 0.4 + t / 2.0, z * d), dark, Vector3(rng.randf_range(-2, 2), 0, 0))
	thatch(h, w + 1.3, d + 1.7, top - 0.42, top + d * 0.62, hash(o["id"]))
	# the door, low enough to bow to
	var z := d / 2.0
	Kit.box(h, Vector3(1.0, 1.72, 0.1), Vector3(0, 1.2, z + 0.03), wood)
	for x in [-0.58, 0.58]:
		Kit.box(h, Vector3(0.15, 1.9, 0.2), Vector3(x, 1.25, z + 0.04), dark)
	Kit.box(h, Vector3(1.4, 0.17, 0.22), Vector3(0, 2.16, z + 0.05), dark)
	for y in [0.75, 1.65]:
		Kit.box(h, Vector3(0.7, 0.05, 0.02), Vector3(-0.13, y, z + 0.09), iron)
	Kit.box(h, Vector3(1.5, 0.22, 0.7), Vector3(0, 0.27, z + 0.4), stone, Vector3(0, 4, 0))
	for x in [-w * 0.31, w * 0.31]:
		_window(h, Vector3(x, 1.45, z + 0.0))
		Kit.box(h, Vector3(0.72, 0.06, 0.26), Vector3(x, 1.16, z + 0.12), dark)
	Kit.box(h, Vector3(0.75, 1.5, 0.75), Vector3(-w * 0.27, top + d * 0.62, -0.5), stone)
	# firewood against the end wall
	for i in 26:
		Kit.cyl(h, 0.07, 0.075, 0.55, Vector3(w / 2.0 + 0.36, 0.5 + (i / 7) * 0.135, -0.7 + (i % 7) * 0.145 + (i / 7) % 2 * 0.07), bark_wood(), Vector3(0, 0, 90), 7)
	Kit.bake(h)
	Mood.smoke(h, Vector3(-w * 0.27, top + d * 0.62 + 0.9, -0.5), 12, 1.1, Vector3(0.15, 0.1, 0.15), Color(0.2, 0.21, 0.22, 0.17), 0.7, 6.0).preprocess = 6.0
	# tonight's loaf, on the sill
	var bread := Node3D.new()
	h.add_child(bread)
	bread.position = Vector3(w * 0.31, 1.24, z + 0.15)
	Kit.ball(bread, 0.1, Vector3.ZERO, Kit.mat(Color(0.3, 0.16, 0.065), 0.85, 0.0, "grain_n", 6.0), Vector3(1.35, 0.72, 1.0))
	night_only.append(bread)
	spots["loaf_" + o["id"]] = bread
	spots["sill_" + o["id"]] = out_of(at, o["yaw"], Vector2(w * 0.31, z + 0.15))
	spots["door_" + o["id"]] = out_of(at, o["yaw"], Vector2(0, z + 0.1))
	spots["step_" + o["id"]] = out_of(at, o["yaw"], Vector2(0, z + 1.5))
	wall(at, Vector2(w / 2.0 + 0.1, d / 2.0 + 0.1), o["yaw"])
	wall(out_of(at, o["yaw"], Vector2(w / 2.0 + 0.36, -0.25)), Vector2(0.28, 0.6), o["yaw"])


var _bw: Material
func bark_wood() -> Material:
	if _bw == null:
		_bw = Kit.mat(Color(0.12, 0.085, 0.06), 0.95, 0.0, "grain_n", 2.0)
	return _bw


## The one house that is always open. Its frame: x along the hall, z towards the door.
func _longhouse() -> void:
	var h := Node3D.new()
	out.add_child(h)
	h.position = Vector3(LONG.x, 0.3, LONG.y)
	h.rotation.y = LONG_YAW
	var w := LONG_W
	var d := LONG_D
	var t := 2.3
	var ft := 0.26
	var sides := [[Vector2(0, -d / 2), Vector2(w, ft)], [Vector2(-w / 2, 0), Vector2(ft, d)], [Vector2(w / 2, 0), Vector2(ft, d)],
		[Vector2(-w / 4 - 0.36, d / 2), Vector2(w / 2 - 0.72, ft)], [Vector2(w / 4 + 0.36, d / 2), Vector2(w / 2 - 0.72, ft)]]
	for s in sides:
		Kit.box(h, Vector3(s[1].x, t, s[1].y), Vector3(s[0].x, t / 2.0, s[0].y), daub)
		Kit.box(h, Vector3(s[1].x + 0.14, 0.6, s[1].y + 0.14), Vector3(s[0].x, 0.0, s[0].y), stone)
		wall(out_of(LONG, LONG_YAW, s[0]), s[1] / 2.0, LONG_YAW)
	for x in [-w / 2.0, w / 2.0]:
		_gable(h, x, d, t, t + d * 0.5, daub)
	for i in 10:
		var x := -w / 2.0 + w * i / 9.0
		for s in [-1, 1]:
			if s == 1 and absf(x) < 1.0:
				continue
			for q in [ft / 2.0 + 0.02, -ft / 2.0 - 0.02]:
				Kit.box(h, Vector3(0.17, t, 0.08), Vector3(x, t / 2.0, s * (d / 2.0 + q)), dark, Vector3(0, 0, rng.randf_range(-1.5, 1.5)))
	for x in [-0.8, 0.8]:
		Kit.box(h, Vector3(0.2, 2.3, 0.42), Vector3(x, 1.1, d / 2.0), dark)
	Kit.box(h, Vector3(1.8, 0.2, 0.44), Vector3(0, 2.2, d / 2.0), dark)
	# the door stands open
	Kit.box(h, Vector3(0.09, 2.0, 1.3), Vector3(0.95, 1.05, d / 2.0 + 0.72), wood, Vector3(0, 14, 0))
	thatch(h, w + 1.6, d + 1.9, t - 0.38, t + d * 0.58, 77)
	for s in [-1, 1]:   # straw stuffed between wall and roof
		Kit.box(h, Vector3(w + 0.1, 0.75, 0.3), Vector3(0, t + 0.26, s * (d / 2.0 - 0.02)), dark)
	for i in 5:   # the roof's bones
		var x := -w / 2.0 + 1.3 + i * (w - 2.6) / 4.0
		Kit.box(h, Vector3(0.2, 0.2, d), Vector3(x, t + 0.05, 0), dark)
		for s in [-1, 1]:
			Kit.beam(h, Vector3(x, t, s * d * 0.5), Vector3(x, t + d * 0.5, 0), 0.08, dark)
			if absf(x) > 1.0:
				Kit.cyl(h, 0.1, 0.12, t, Vector3(x, t / 2.0, s * 1.95), dark, Vector3.ZERO, 8)
				block(out_of(LONG, LONG_YAW, Vector2(x, s * 1.95)), 0.1)
	# long table and benches
	Kit.box(h, Vector3(5.6, 0.09, 0.95), Vector3(-3.0, 0.78, -0.35), wood)
	for x in [-5.4, -3.0, -0.6]:
		Kit.box(h, Vector3(0.1, 0.72, 0.8), Vector3(x, 0.38, -0.35), dark)
	for z in [-1.2, 0.5]:
		Kit.box(h, Vector3(5.4, 0.08, 0.34), Vector3(-3.0, 0.48, z), wood)
		for x in [-5.2, -0.8]:
			Kit.box(h, Vector3(0.09, 0.44, 0.3), Vector3(x, 0.24, z), dark)
	wall(out_of(LONG, LONG_YAW, Vector2(-3.0, -0.35)), Vector2(2.75, 1.05), LONG_YAW)
	var clay := Kit.mat(Color(0.2, 0.135, 0.09), 0.7)
	for i in 7:
		var x := -5.3 + i * 0.75
		Kit.cyl(h, 0.1, 0.06, 0.06, Vector3(x, 0.86, -0.62 if i % 2 else -0.1), clay, Vector3.ZERO, 12)
		Kit.cyl(h, 0.04, 0.045, 0.12, Vector3(x + 0.2, 0.89, -0.55 if i % 2 else -0.05), dark, Vector3.ZERO, 9)
	# the hearth, and Bett's pot
	for i in 12:
		var a := TAU * i / 12.0
		Kit.shape(h, Kit.rock_mesh(i % 5 + 20, 0.4, 12), Vector3(2.6 + cos(a) * 0.72, 0.1, 0.0 + sin(a) * 0.72), stone).scale = Vector3.ONE * 0.17
	for s in [-1, 1]:
		Kit.beam(h, Vector3(2.6, 1.75, 0), Vector3(2.6 + s * 0.75, 0.05, 0.45), 0.03, iron)
	Kit.beam(h, Vector3(2.6, 1.75, 0), Vector3(2.6, 0.05, -0.85), 0.03, iron)
	Kit.beam(h, Vector3(2.6, 1.75, 0), Vector3(2.6, 0.95, 0), 0.012, iron)
	Kit.cyl(h, 0.26, 0.2, 0.32, Vector3(2.6, 0.8, 0), iron, Vector3.ZERO, 14)
	for i in 5:
		Kit.beam(h, Vector3(2.6, 0.1, 0) + Vector3(cos(i * 1.3), 0, sin(i * 1.3)) * 0.35, Vector3(2.6, 0.24, 0) - Vector3(cos(i * 1.3), 0, sin(i * 1.3)) * 0.2, 0.05, dark)
	Mood.fire(h, Vector3(2.6, 0.2, 0), 1.2, 3.4, 11.0)
	block(out_of(LONG, LONG_YAW, Vector2(2.6, 0)), 0.75)
	# beds behind a hanging cloth
	for z in [-2.35, 2.2]:
		Kit.box(h, Vector3(1.95, 0.34, 0.95), Vector3(5.3, 0.2, z), wood)
		Kit.box(h, Vector3(1.85, 0.14, 0.88), Vector3(5.3, 0.43, z), Kit.mat(Color(0.2, 0.155, 0.085), 1.0, 0.0, "grain_n", 5.0))
		Kit.box(h, Vector3(1.3, 0.07, 0.94), Vector3(5.02, 0.53, z), cloth, Vector3(0, 2, 0))
		wall(out_of(LONG, LONG_YAW, Vector2(5.3, z)), Vector2(0.95, 0.45), LONG_YAW)
	spots["bed"] = out_of(LONG, LONG_YAW, Vector2(4.9, -2.1))
	# forty-one clean bowls on the long wall
	var clean := Kit.mat(Color(0.44, 0.36, 0.26), 0.45)
	var n := 0
	for r in 3:
		Kit.box(h, Vector3(5.4, 0.05, 0.24), Vector3(-3.0, 1.22 + r * 0.33, -d / 2.0 + 0.26), dark)
		for i in 14:
			if n == 41:
				break
			n += 1
			Kit.cyl(h, 0.13, 0.07, 0.09, Vector3(-5.5 + i * 0.385, 1.295 + r * 0.33, -d / 2.0 + 0.27), clean, Vector3.ZERO, 14)
	spots["bowls"] = out_of(LONG, LONG_YAW, Vector2(-3.0, -d / 2.0 + 0.3))
	spots["hall_door"] = out_of(LONG, LONG_YAW, Vector2(0, d / 2.0 + 1.6))
	for i in 9:   # onions, herbs and a ham in the beams
		var x := -5.0 + i * 1.25
		Kit.beam(h, Vector3(x, t + 0.05, 0.6 - i % 3 * 0.7), Vector3(x, t - 0.3, 0.6 - i % 3 * 0.7), 0.008, dark, 4)
		Kit.ball(h, 0.07 if i % 3 else 0.13, Vector3(x, t - 0.36, 0.6 - i % 3 * 0.7), Kit.mat(Color(0.2, 0.1, 0.05), 0.7), Vector3(1, 1.5, 1))
	Kit.bake(h)
	lantern(Vector2(-3.0, 0.2), t - 0.25, true, h)
	Kit.cyl(h, 0.03, 0.035, 0.12, Vector3(6.2, 0.86, -1.6), Kit.mat(Color(0.5, 0.42, 0.28), 0.6), Vector3.ZERO, 8)
	Kit.box(h, Vector3(0.3, 0.05, 0.3), Vector3(6.2, 0.78, -1.6), dark)
	Kit.box(h, Vector3(0.05, 0.78, 0.05), Vector3(6.2, 0.39, -1.6), dark)
	Kit.box(h, Vector3(0.018, 0.045, 0.018), Vector3(6.2, 0.945, -1.6), Kit.glow(Color(1.0, 0.6, 0.25), 6.0))
	Kit.lamp(h, Vector3(6.1, 1.1, -1.6), Color(1.0, 0.58, 0.26), 1.1, 4.5)


func _chapel() -> void:
	var h := Node3D.new()
	out.add_child(h)
	h.position = at3(CHAPEL)
	h.rotation.y = -PI / 2.0
	Kit.box(h, Vector3(5.6, 4.0, 8.0), Vector3(0, 1.6, -1.6), stone)
	var pr := PrismMesh.new()
	pr.size = Vector3(6.4, 3.4, 8.6)
	Kit.shape(h, pr, Vector3(0, 5.3, -1.6), Kit.mat(Color(0.075, 0.066, 0.055), 0.95, 0.0, "grain_n", 1.4))
	Kit.box(h, Vector3(2.6, 7.6, 2.4), Vector3(0, 3.4, 2.2), stone)
	for x in [-1.05, 1.05]:   # an open belfry
		for z in [1.25, 3.15]:
			Kit.box(h, Vector3(0.24, 1.7, 0.24), Vector3(x, 8.0, z), dark)
	var cap := CylinderMesh.new()
	cap.top_radius = 0.0
	cap.bottom_radius = 2.2
	cap.height = 2.6
	cap.radial_segments = 4
	Kit.shape(h, cap, Vector3(0, 10.1, 2.2), Kit.mat(Color(0.06, 0.055, 0.05), 0.9), Vector3(0, 45, 0))
	Kit.cyl(h, 0.2, 0.42, 0.62, Vector3(0, 8.0, 2.2), iron, Vector3.ZERO, 16)
	Kit.box(h, Vector3(1.35, 2.2, 0.12), Vector3(0, 1.15, 3.4), wood)
	for x in [-0.8, 0.8]:
		Kit.box(h, Vector3(0.26, 2.6, 0.3), Vector3(x, 1.2, 3.42), Kit.surface("rock", 0.55, Color(0.34, 0.34, 0.32)))
	Kit.box(h, Vector3(1.9, 0.3, 0.34), Vector3(0, 2.5, 3.42), stone)
	Kit.box(h, Vector3(2.2, 0.24, 1.0), Vector3(0, 0.0, 3.9), stone)
	# a cross that somebody has turned to face south
	Kit.beam(h, Vector3(0, 11.2, 2.2), Vector3(0, 12.3, 2.2), 0.05, iron)
	Kit.beam(h, Vector3(-0.35, 11.95, 2.2), Vector3(0.35, 11.95, 2.2), 0.05, iron)
	Kit.bake(h)
	var m := Kit.glow(Color(1.0, 0.45, 0.13), 1.1)
	windows.append(m)
	for s in [-1, 1]:
		for z in [-3.6, -0.8]:
			Kit.box(h, Vector3(0.06, 1.3, 0.34), Vector3(s * 2.8, 1.9, z), m)
			for y in [1.25, 1.68, 2.12, 2.55]:
				Kit.box(h, Vector3(0.05, 0.05, 0.4), Vector3(s * 2.84, y, z), iron)
			Kit.box(h, Vector3(0.05, 1.3, 0.04), Vector3(s * 2.84, 1.9, z), iron)
	wall(out_of(CHAPEL, -PI / 2.0, Vector2(0, -1.6)), Vector2(2.8, 4.0), -PI / 2.0)
	wall(out_of(CHAPEL, -PI / 2.0, Vector2(0, 2.2)), Vector2(1.35, 1.25), -PI / 2.0)
	spots["chapel_door"] = out_of(CHAPEL, -PI / 2.0, Vector2(0, 3.5))
	spots["chapel_step"] = out_of(CHAPEL, -PI / 2.0, Vector2(1.7, 4.6))


func _mound(n: Node3D, p: Vector2, len: float, m: Material, cross: bool) -> void:
	var g := height(p.x, p.y)
	Kit.ball(n, 0.5, Vector3(p.x, g - 0.02, p.y), m, Vector3(len, 0.34, 0.62))
	if cross:
		var x := p.x + len * 0.55
		Kit.beam(n, Vector3(x, g - 0.1, p.y), Vector3(x + rng.randf_range(-0.06, 0.06), g + 0.72, p.y + rng.randf_range(-0.08, 0.08)), 0.026, dark)
		Kit.beam(n, Vector3(x, g + 0.52, p.y - 0.19), Vector3(x, g + 0.5 + rng.randf_range(-0.04, 0.04), p.y + 0.19), 0.022, dark)


func _graves() -> void:
	var n := Node3D.new()
	out.add_child(n)
	var turf := Kit.surface("moss", 0.6, Color(0.36, 0.4, 0.27))
	var fresh := Kit.surface("earth", 0.5, Color(0.45, 0.4, 0.35))
	# forty-one, all the same age
	var c := 0
	for r in 6:
		for k in 7:
			if c == 41:
				break
			c += 1
			_mound(n, Vector2(39.0 + k * 1.55 + rng.randf_range(-0.1, 0.1), -11.0 + r * 1.75 + (k * 0.25) + rng.randf_range(-0.1, 0.1)), 1.05, turf, true)
	spots["old_graves"] = Vector2(43.5, -0.6)
	# this month's
	_mound(n, GRAVE + Vector2(0.2, -3.4), 1.8, fresh, true)
	_mound(n, GRAVE + Vector2(0.1, -1.9), 1.8, fresh, true)
	var g := height(GRAVE.x, GRAVE.y)
	Kit.box(n, Vector3(2.2, 0.03, 0.95), Vector3(GRAVE.x, g + 0.05, GRAVE.y), Kit.mat(Color(0.006, 0.005, 0.004), 1.0))
	for q in [[0, -0.55, 2.4, 0.16], [0, 0.55, 2.4, 0.16], [-1.2, 0, 0.16, 1.1], [1.2, 0, 0.16, 1.1]]:
		Kit.box(n, Vector3(q[2], 0.12, q[3]), Vector3(GRAVE.x + q[0], g + 0.05, GRAVE.y + q[1]), fresh, Vector3(0, rng.randf_range(-3, 3), rng.randf_range(-3, 3)))
	for i in 9:
		Kit.shape(n, Kit.rock_mesh(40 + i % 4, 0.5, 14), Vector3(GRAVE.x + rng.randf_range(-0.9, 0.9), g + 0.1, GRAVE.y + 1.4 + rng.randf_range(-0.3, 0.3)), fresh).scale = Vector3(0.45, 0.28, 0.4) * rng.randf_range(0.7, 1.2)
	Kit.beam(n, Vector3(GRAVE.x + 0.7, g + 0.2, GRAVE.y + 1.4), Vector3(GRAVE.x + 1.0, g + 1.35, GRAVE.y + 1.55), 0.02, dark)
	Kit.bake(n)
	block(GRAVE + Vector2(-0.55, 0), 0.6)
	block(GRAVE + Vector2(0.55, 0), 0.6)
	# Sibb the carter, sewn into sacking, with bread on her chest
	var s := Node3D.new()
	out.add_child(s)
	s.position = Vector3(GRAVE.x, g, GRAVE.y - 0.1)
	for x in [-0.75, 0.75]:
		Kit.box(s, Vector3(0.1, 0.32, 1.3), Vector3(x, 0.18, 0), dark)
	Kit.box(s, Vector3(2.1, 0.06, 0.62), Vector3(0, 0.36, 0), wood)
	var sack := Kit.mat(Color(0.17, 0.135, 0.095), 1.0, 0.0, "grain_n", 3.0)
	Kit.ball(s, 0.2, Vector3(-0.1, 0.55, 0), sack, Vector3(3.2, 0.85, 1.15))
	Kit.ball(s, 0.14, Vector3(-0.78, 0.53, 0), sack, Vector3(1.2, 1, 1))
	Kit.ball(s, 0.13, Vector3(0.6, 0.5, 0), sack, Vector3(1.9, 0.85, 1.0))
	for x in [-0.6, -0.25, 0.12, 0.45]:
		Kit.cyl(s, 0.215, 0.215, 0.02, Vector3(x, 0.53, 0), dark, Vector3(0, 0, 90), 12)
	Kit.bake(s)
	Kit.ball(s, 0.1, Vector3(-0.25, 0.77, 0), Kit.mat(Color(0.34, 0.18, 0.07), 0.85, 0.0, "grain_n", 6.0), Vector3(1.35, 0.72, 1.0))
	var wax := Kit.mat(Color(0.5, 0.42, 0.28), 0.6)
	var fire := Kit.glow(Color(1.0, 0.6, 0.25), 7.0)
	for q in [Vector3(-1.25, 0, 0.5), Vector3(-1.3, 0, -0.45), Vector3(1.2, 0, 0.55), Vector3(1.25, 0, -0.5)]:
		Kit.cyl(s, 0.05, 0.06, 0.34, q + Vector3(0, 0.12, 0), wax, Vector3.ZERO, 8)
		Kit.box(s, Vector3(0.022, 0.06, 0.022), q + Vector3(0, 0.33, 0), fire)
	Kit.lamp(s, Vector3(0, 1.15, 0.2), Color(1.0, 0.58, 0.26), 2.6, 7.5)
	spots["bier"] = s


func _barn() -> void:
	var h := Node3D.new()
	out.add_child(h)
	h.position = at3(BARN)
	h.rotation.y = PI
	Kit.box(h, Vector3(9.0, 3.2, 6.0), Vector3(0, 1.4, 0), wood)
	for x in [-4.45, 4.45]:
		_gable(h, x, 6.0, 3.0, 6.0, dark)
	for i in 8:
		Kit.box(h, Vector3(0.16, 3.2, 0.12), Vector3(-4.4 + i * 1.257, 1.4, 3.03), dark)
	thatch(h, 10.0, 7.8, 2.65, 6.6, 9)
	# the doors: a bar, chains and far too many nails
	for x in [-0.75, 0.75]:
		Kit.box(h, Vector3(1.45, 2.7, 0.1), Vector3(x, 1.3, 3.1), wood)
	for q in [[0.75, 5], [1.35, -7], [2.05, 4], [2.4, -3]]:
		Kit.box(h, Vector3(3.5, 0.24, 0.07), Vector3(0, q[0], 3.2), dark, Vector3(0, 0, q[1]))
		for k in 22:
			Kit.cyl(h, 0.018, 0.018, 0.03, Vector3(-1.6 + k * 0.152, q[0] + tan(deg_to_rad(q[1])) * (-1.6 + k * 0.152) + rng.randf_range(-0.07, 0.07), 3.245), iron, Vector3(90, 0, 0), 6)
	# the boards bulge outwards, and splinters stand out from the inside
	for i in 14:
		var x := rng.randf_range(-1.3, 1.3)
		var y := rng.randf_range(0.7, 2.2)
		Kit.beam(h, Vector3(x, y, 3.14), Vector3(x + rng.randf_range(-0.08, 0.08), y + rng.randf_range(-0.15, 0.15), 3.27), 0.012, Kit.mat(Color(0.42, 0.33, 0.23), 0.9), 4)
	Kit.box(h, Vector3(0.9, 0.05, 1.8), Vector3(2.6, 0.1, 3.9), cloth, Vector3(0, 12, 0))   # where she sleeps
	Kit.bake(h)
	wall(BARN, Vector2(4.6, 3.1), PI)
	spots["barn_door"] = out_of(BARN, PI, Vector2(0, 3.2))
	spots["barn_side"] = out_of(BARN, PI, Vector2(2.4, 4.6))
	# the fold: hurdles, and six sheep that all face the barn
	var f := Node3D.new()
	out.add_child(f)
	var c := BARN + Vector2(-9.6, -6.5)
	for i in 14:
		var a := TAU * i / 14.0
		var b := TAU * (i + 1) / 14.0
		var p := c + Vector2(cos(a), sin(a)) * 3.0
		var q := c + Vector2(cos(b), sin(b)) * 3.0
		Kit.beam(f, at3(p, -0.1), at3(p, 1.1), 0.04, dark)
		for y in [0.35, 0.65, 0.95]:
			Kit.beam(f, at3(p, y), at3(q, y + rng.randf_range(-0.05, 0.05)), 0.026, dark)
	Kit.bake(f)
	block(c, 3.0)
	spots["fold"] = c + Vector2(2.6, 0.5)
	for i in 6:
		var p := c + Vector2.from_angle(i * 1.05) * (1.0 + (i % 2) * 0.75)
		_sheep(p, atan2(BARN.x - p.x, BARN.y - p.y))


func _sheep(p: Vector2, yaw: float) -> void:
	var s := Node3D.new()
	out.add_child(s)
	s.position = at3(p)
	s.rotation.y = yaw
	var wool := Kit.mat(Color(0.25, 0.225, 0.19), 1.0, 0.0, "grain_n", 7.0)
	var face := Kit.mat(Color(0.03, 0.026, 0.024), 0.8)
	Kit.ball(s, 0.3, Vector3(0, 0.62, 0), wool, Vector3(0.85, 0.85, 1.45))
	for i in 46:
		var a := rng.randf() * TAU
		var u := rng.randf_range(-0.95, 0.95)
		var r := sqrt(1.0 - u * u)
		Kit.ball(s, rng.randf_range(0.05, 0.085), Vector3(cos(a) * r * 0.25, 0.63 + sin(a) * r * 0.25, u * 0.42), wool)
	Kit.ball(s, 0.1, Vector3(0, 0.86, 0.53), face, Vector3(0.8, 0.95, 1.5))
	for x in [-1, 1]:
		Kit.ball(s, 0.04, Vector3(x * 0.12, 0.92, 0.44), face, Vector3(1.8, 0.5, 0.9))
		for z in [-0.27, 0.27]:
			Kit.beam(s, Vector3(x * 0.13, 0.45, z), Vector3(x * 0.13, 0, z), 0.032, face)
	Kit.bake(s)
	sheep.append(s)


func _mill() -> void:
	var at := MILL
	var h := Node3D.new()
	out.add_child(h)
	h.position = at3(at)
	h.rotation.y = PI
	Kit.box(h, Vector3(6.4, 3.0, 5.6), Vector3(0, 0.8, 0), stone)
	Kit.box(h, Vector3(6.2, 2.2, 5.4), Vector3(0, 3.3, 0), daub)
	for i in 6:
		for s in [-1, 1]:
			Kit.box(h, Vector3(0.16, 2.2, 0.1), Vector3(-3.05 + i * 1.22, 3.3, s * 2.72), dark, Vector3(0, 0, rng.randf_range(-2, 2)))
	for x in [-3.0, 3.0]:
		_gable(h, x, 5.4, 4.4, 7.2, daub)
	thatch(h, 7.4, 7.2, 4.0, 8.0, 31)
	Kit.box(h, Vector3(1.1, 1.9, 0.1), Vector3(0.6, 1.15, 2.84), wood)
	for x in [-1.8, 1.8]:
		_window(h, Vector3(x, 3.3, 2.72))
	Kit.bake(h)
	wall(at, Vector2(3.3, 2.9), PI)
	spots["mill_door"] = out_of(at, PI, Vector2(0.6, 2.9))
	# a race cut from the stream turns the wheel
	wheel = Node3D.new()
	out.add_child(wheel)
	wheel.position = Vector3(stream_x(at.y) + 0.9, 1.25, at.y)
	Kit.cyl(wheel, 0.15, 0.15, absf(at.x - 3.0 - wheel.position.x) * 2.0, Vector3.ZERO, dark, Vector3(0, 0, 90), 10)
	for i in 14:
		var o := Vector3(0, cos(TAU * i / 14.0), sin(TAU * i / 14.0))
		var p := Vector3(0, cos(TAU * (i + 1) / 14.0), sin(TAU * (i + 1) / 14.0))
		for x in [-0.55, 0.55]:
			Kit.beam(wheel, Vector3(x, 0, 0) + o * 2.0, Vector3(x, 0, 0) + p * 2.0, 0.08, wood)
			if i % 2 == 0:
				Kit.beam(wheel, Vector3(x, 0, 0), Vector3(x, 0, 0) + o * 2.0, 0.055, dark)
		Kit.box(wheel, Vector3(1.15, 0.45, 0.05), o * 2.05, wood, Vector3(rad_to_deg(TAU * i / 14.0), 0, 0))
	Kit.bake(wheel)


func _green() -> void:
	var g := Node3D.new()
	out.add_child(g)
	# the well
	var b := at3(WELL)
	for r in 3:
		for i in 11:
			var a := TAU * (i + r * 0.5) / 11.0
			Kit.shape(g, Kit.rock_mesh(60 + i % 6, 0.3, 12), b + Vector3(cos(a) * 0.8, 0.12 + r * 0.27, sin(a) * 0.8), stone, Vector3(0, -rad_to_deg(a), 0)).scale = Vector3(0.17, 0.17, 0.25)
	Kit.cyl(g, 0.66, 0.66, 0.05, b + Vector3(0, 0.35, 0), Kit.mat(Color(0.004, 0.005, 0.006), 0.1))
	for x in [-0.95, 0.95]:
		Kit.beam(g, b + Vector3(x, 0, 0), b + Vector3(x, 2.1, 0), 0.07, dark)
	Kit.beam(g, b + Vector3(-1.1, 2.05, 0), b + Vector3(1.1, 2.05, 0), 0.09, dark)
	Kit.beam(g, b + Vector3(0.1, 2.0, 0), b + Vector3(0.1, 1.15, 0), 0.012, dark, 4)
	Kit.cyl(g, 0.15, 0.12, 0.26, b + Vector3(0.1, 1.03, 0), wood, Vector3.ZERO, 10)
	block(WELL, 1.0)
	# the hunter's cart and her eleven skulls
	var c := at3(CAMP + Vector2(-2.2, 0.6))
	for s in [-1, 1]:
		for i in 12:
			var o := Vector3(sin(TAU * i / 12.0) * 0.55, cos(TAU * i / 12.0) * 0.55, 0)
			var p := Vector3(sin(TAU * (i + 1) / 12.0) * 0.55, cos(TAU * (i + 1) / 12.0) * 0.55, 0)
			Kit.beam(g, c + Vector3(0, 0.55, s * 0.72) + o, c + Vector3(0, 0.55, s * 0.72) + p, 0.045, dark)
			if i % 2 == 0:
				Kit.beam(g, c + Vector3(0, 0.55, s * 0.72), c + Vector3(0, 0.55, s * 0.72) + o, 0.025, dark)
		Kit.box(g, Vector3(2.3, 0.42, 0.05), c + Vector3(0, 0.98, s * 0.6), wood)
		Kit.beam(g, c + Vector3(1.0, 0.72, s * 0.4), c + Vector3(2.7, 0.12, s * 0.35), 0.045, dark)
	Kit.box(g, Vector3(2.3, 0.07, 1.2), c + Vector3(0, 0.78, 0), wood)
	Kit.ball(g, 0.42, c + Vector3(-0.3, 1.02, 0), cloth, Vector3(1.9, 0.75, 1.1))
	var bone := Kit.mat(Color(0.4, 0.36, 0.28), 0.7)
	Kit.beam(g, c + Vector3(-1.1, 1.9, -0.62), c + Vector3(1.1, 1.9, -0.62), 0.03, dark)
	for x in [-1.1, 1.1]:
		Kit.beam(g, c + Vector3(x, 0.8, -0.62), c + Vector3(x, 1.95, -0.62), 0.035, dark)
	for i in 11:
		var p := c + Vector3(-1.0 + i * 0.2, 1.72, -0.55)
		Kit.beam(g, p, p + Vector3(0, 0.18, -0.07), 0.006, dark, 4)
		Kit.ball(g, 0.055, p, bone, Vector3(0.9, 0.85, 1.0))
		Kit.ball(g, 0.036, p + Vector3(0, -0.02, 0.07), bone, Vector3(0.75, 0.7, 1.7))
		for s in [-1, 1]:
			Kit.ball(g, 0.012, p + Vector3(s * 0.022, 0.008, 0.045), Kit.mat(Color(0.01, 0.008, 0.006)))
	wall(CAMP + Vector2(-2.2, 0.6), Vector2(1.3, 0.85), 0.0)
	var f := at3(CAMP)
	for i in 9:
		Kit.shape(g, Kit.rock_mesh(i % 5 + 20, 0.4, 12), f + Vector3(cos(i * 0.7) * 0.42, 0.03, sin(i * 0.7) * 0.42), stone).scale = Vector3.ONE * 0.12
	for i in 5:
		Kit.beam(g, f + Vector3(cos(i * 1.26) * 0.3, 0.03, sin(i * 1.26) * 0.3), f + Vector3(0, 0.24, 0), 0.04, dark)
	Mood.fire(out, f + Vector3(0, 0.12, 0), 0.9, 2.6, 9.0)
	block(CAMP, 0.5)
	spots["skulls"] = CAMP + Vector2(-2.2, 0.1)
	# lamp posts by the lanes, barrels, troughs, a chopping log, washing dyed brown
	for p in [Vector2(5, -3.2), Vector2(-13, 0.2), Vector2(12.6, 5.4), Vector2(33.2, 13.6), Vector2(8.5, 12.2), Vector2(-4.6, -12), Vector2(-6.2, -24.2), Vector2(29.4, 30.6), Vector2(27.2, 19.6)]:
		Kit.cyl(g, 0.06, 0.085, 2.7, at3(p, 1.2), dark, Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-3, 3)), 7)
		Kit.beam(g, at3(p, 2.45), at3(p + Vector2(0.45, 0), 2.45), 0.035, dark)
		lantern(p + Vector2(0.42, 0), 2.24)
		block(p, 0.1)
	for p in [Vector2(3.1, 12.1), Vector2(3.9, 12.5), Vector2(-9.6, -9.9), Vector2(-20.6, 9.4), Vector2(12.4, -10.2), Vector2(10.6, 11.2), Vector2(-5.4, -16.8)]:
		Kit.cyl(g, 0.27, 0.27, 0.8, at3(p, 0.38), wood, Vector3.ZERO, 14)
		for y in [0.12, 0.38, 0.64]:
			Kit.cyl(g, 0.283, 0.283, 0.045, at3(p, y), iron, Vector3.ZERO, 14)
		block(p, 0.28)
	for q in [[Vector2(-19.5, -4.5), Vector2(-14.5, -5.6)], [Vector2(10.5, 8.6), Vector2(15.0, 10.2)]]:
		for p in q:
			Kit.beam(g, at3(p, 0), at3(p, 1.95), 0.045, dark)
			block(p, 0.08)
		Kit.beam(g, at3(q[0], 1.85), at3(q[1], 1.8), 0.01, dark, 4)
		for i in 5:
			var p: Vector2 = q[0].lerp(q[1], 0.14 + i * 0.17)
			Kit.box(g, Vector3(0.55, 0.75 + (i % 3) * 0.2, 0.015), at3(p, 1.42 - (i % 3) * 0.1), cloth, Vector3(rng.randf_range(-5, 5), -rad_to_deg((q[1] - q[0]).angle()), 0))
	Kit.bake(g)


func _trees() -> void:
	var sets := {}
	var put := func(id: String, x: float, z: float, size: float, sink: float) -> void:
		var cell := "%s|%d|%d" % [id, floori(x / 26.0), floori(z / 26.0)]
		if not sets.has(cell):
			sets[cell] = []
		sets[cell].append(Transform3D(Basis.from_euler(Vector3(rng.randfn(0, 0.03), rng.randf() * TAU, rng.randfn(0, 0.03))).scaled(Vector3.ONE * size), Vector3(x, height(x, z) - sink, z)))
	for i in 430:
		var p := Vector2(rng.randf_range(-76, 76), rng.randf_range(-64, 64))
		if fence_d(p) < 5.0 or walk_d(p) < 2.6 or lane_d(p) < 2.0 or absf(p.x - stream_x(p.y)) < 3.6 or p.distance_to(BARN) < 9.0 or p.distance_to(BARN + Vector2(-9.6, -6.5)) < 5.0:
			continue
		if p.y < -30.0 and absf(p.x + 2.0) < 9.0:
			continue   # the road nobody takes
		put.call(["fir_a", "fir_b", "fir_c", "fir_b", "dead_tree", "gnarl_a"][i % 6], p.x, p.y, rng.randf_range(0.75, 1.25), 0.3)
	for i in 900:
		var p := Vector2(rng.randf_range(-62, 62), rng.randf_range(-40, 48))
		if lane_d(p) < 0.5 or absf(p.x - stream_x(p.y)) < 2.2 or (p - LONG).length() < 7.8 or p.distance_to(BARN) < 5.6 or p.distance_to(GRAVE) < 2.4 or p.distance_to(CAMP) < 1.8:
			continue
		var near := false
		for h in HOUSES:
			near = near or p.distance_to(h["at"]) < 4.9
		if near or p.distance_to(MILL) < 5.0 or p.distance_to(CHAPEL + Vector2(1.6, 0)) < 5.4:
			continue
		put.call("grass" if i % 5 else "fern", p.x, p.y, rng.randf_range(0.45, 0.95), 0.03)
	for cell in sets:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = prop_mesh(cell.split("|")[0], "dead" if cell.begins_with("dead") else "bark")
		mm.instance_count = sets[cell].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i, sets[cell][i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		out.add_child(mi)
		if cell.begins_with("grass") or cell.begins_with("fern"):
			mi.visibility_range_end = 30.0
			mi.visibility_range_end_margin = 4.0
			continue
		var sm := MultiMesh.new()
		sm.transform_format = MultiMesh.TRANSFORM_3D
		sm.mesh = _shade(cell.split("|")[0], mm.mesh.get_aabb())
		sm.instance_count = mm.instance_count
		for i in mm.instance_count:
			sm.set_instance_transform(i, sets[cell][i])
		var si := MultiMeshInstance3D.new()
		si.multimesh = sm
		si.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		out.add_child(si)


## After the bell: lanterns lit, loaves out, windows bright.
func night(on: bool) -> void:
	for n in night_only:
		n.visible = on
	for m in windows:
		m.emission_energy_multiplier = 1.7 if on else 0.35
		m.albedo_color = Color(1.0, 0.46, 0.14) if on else Color(0.2, 0.1, 0.04)


func _process(dt: float) -> void:
	if wheel:
		wheel.rotation.x -= 0.5 * dt
