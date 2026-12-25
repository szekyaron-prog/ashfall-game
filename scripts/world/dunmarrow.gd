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
	[Vector2(24, 4.5), Vector2(38, 8), 1.6], [Vector2(-2, 0), Vector2(-2, -26), 1.2], [Vector2(4, 1), Vector2(12, 14), 1.4], [Vector2(12, 14), Vector2(29.7, 20), 1.4], [Vector2(29.7, 20), Vector2(32, 31), 1.4],
	[Vector2(32, 31), Vector2(46, 31.5), 1.5], [Vector2(46, 31.5), Vector2(60, 34), 1.5], [Vector2(60, 34), Vector2(84, 40), 1.5], [Vector2(24, 3), Vector2(22, -6), 0.5], [Vector2(22, -6), Vector2(33.4, -9.2), 0.5]]
const RANCH := Rect2(42, 20.5, 32, 34.5)      # the horse farm on the east road, all of it open to walk
const PADDOCK := Rect2(53, 40.5, 18, 13)
const STABLE := Vector2(57, 24)
const EXTRA := [      # houses nobody has a quest in: model, where, facing, width, depth, smoke
	["v_ranch", Vector2(46.6, 43.5), 2.75, 8.4, 5.0, Vector3(-2.9, 5.4, -0.3)], ["v_widow", Vector2(35.6, -12.6), -0.55, 5.4, 4.4, Vector3(1.5, 4.9, -0.5)], ["v_widow", Vector2(69.5, 28.0), -0.35, 5.4, 4.4, Vector3(1.5, 4.9, -0.5)]]
const ORCHARD := [Vector2(41.5, -13.2), Vector2(45.2, -13.4), Vector2(48.6, -12.2), Vector2(43.6, 53.2), Vector2(47.4, 53.6), Vector2(51.0, 52.6)]
## The door is on the side that yaw faces. yard: how far the front fence stands from the wall.
const HOUSES := [
	{"id": "bett", "at": Vector2(-1.5, 15.5), "yaw": PI, "w": 8.0, "d": 5.2, "yard": 3.0, "smoke": Vector3(-2.2, 5.3, -0.6)},
	{"id": "weaver", "at": Vector2(-15, -11.5), "yaw": 0.55, "w": 6.4, "d": 4.6, "yard": 2.6, "smoke": Vector3(-1.7, 6.2, -0.3)},
	{"id": "smith", "at": Vector2(-14.5, 14.5), "yaw": 2.75, "w": 6.8, "d": 4.8, "yard": 2.8, "smoke": Vector3(-2.4, 6.3, -0.4)},
	{"id": "carter", "at": Vector2(6.5, -20), "yaw": 0.25, "w": 6.0, "d": 4.6, "yard": 2.8, "smoke": Vector3(-1.5, 5.2, -0.8)},
	{"id": "old", "at": Vector2(19.0, 11.0), "yaw": 0.3, "w": 6.2, "d": 4.4, "yard": 2.4, "smoke": Vector3(1.4, 5.1, -0.9)},
	{"id": "baker", "at": Vector2(-9.5, -20), "yaw": 0.1, "w": 5.8, "d": 4.4, "yard": 2.8, "smoke": Vector3(-1.9, 5.3, -0.6)},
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
var cloth: StandardMaterial3D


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


## Distance to the horse farm, negative on it.
static func ranch_d(p: Vector2) -> float:
	var k := (p - RANCH.get_center()).abs() - RANCH.size / 2.0
	return Vector2(maxf(k.x, 0.0), maxf(k.y, 0.0)).length() + minf(maxf(k.x, k.y), 0.0)


static func walk_d(p: Vector2) -> float:
	var d := fence_d(p) + 0.75
	for i in [0, 1, 9, 10]:   # the path from the hill, the bridge, the wicket, the east road
		d = minf(d, seg_d(p, LANES[i][0], LANES[i][1]) - (1.9 if i != 1 else 1.3))
	d = minf(d, ranch_d(p))
	return minf(d, p.distance_to(BARN + Vector2(-1, -4)) - 9.5)


func height(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var h := 0.35 + n1.get_noise_2d(x, z) * 0.55 + n2.get_noise_2d(x, z) * 0.1
	var o := maxf(0.0, fence_d(p) - 1.0)
	if o > 0.0:
		h += minf(14.0, 0.012 * o * o) * lerpf(1.0, 0.4, smoothstep(34.0, 50.0, x) * smoothstep(8.0, 24.0, z)) * smoothstep(6.0, 16.0, p.distance_to(BARN) - 6.0) * smoothstep(1.0, 14.0, minf(ranch_d(p), seg_d(p, LANES[12][0], LANES[12][1]) - 3.0)) + n1.get_noise_2d(x * 1.4, z * 1.4) * smoothstep(0.0, 12.0, o) * 1.6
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
		return "wood"
	return "sand"


func at3(p: Vector2, up: float = 0.0) -> Vector3:
	return Vector3(p.x, height(p.x, p.y) + up, p.y)


## A point given in a building's own frame (x along the wall, y towards the door side).
static func out_of(at: Vector2, yaw: float, l: Vector2) -> Vector2:
	return at + l.rotated(-yaw)


# ---------------- building ----------------
func _stuffs() -> void:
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
	cloth = Kit.mat(Color(0.34, 0.27, 0.2), 1.0, 0.0, "grain_n", 1.3)
	cloth.albedo_texture = load("res://assets/characters/tex/M_Wool.webp")
	cloth.normal_texture = load("res://assets/characters/tex/M_Wool_normal.webp")
	cloth.metallic_specular = 0.1
	thatch_m = StandardMaterial3D.new()
	thatch_m.vertex_color_use_as_albedo = true
	thatch_m.roughness = 1.0
	thatch_m.normal_enabled = true
	var straw := _straw_tex()
	thatch_m.albedo_texture = straw[0]
	thatch_m.normal_texture = straw[1]
	thatch_m.normal_scale = 1.3
	thatch_m.cull_mode = BaseMaterial3D.CULL_DISABLED


func build(_with_out: bool) -> void:
	_stuffs()
	_more_leaves()
	road("village_road", Rect2(-60, -32, 144, 92))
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
	_ranch()
	_green()
	_trees()
	built = true


func _land() -> void:
	var step := 0.8
	var x0 := -78.0
	var z0 := -66.0
	var nx := 226
	var nz := 185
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
				for e in EXTRA:
					mud = maxf(mud, 0.8 * (1.0 - smoothstep(3.4, 5.6, p.distance_to(e[1]))))
				mud = maxf(mud, 0.9 * (1.0 - smoothstep(4.0, 7.0, p.distance_to(STABLE + Vector2(0, 4.5)))))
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
	var xs := [[], [], [], []]
	for i in FENCE.size():
		if i in GAPS or i == 3:   # 3 is the north gate itself
			continue
		var a: Vector2 = FENCE[i]
		var b: Vector2 = FENCE[(i + 1) % FENCE.size()]
		var n := int(a.distance_to(b) / 0.225)
		for k in n + 1:
			var p := a.lerp(b, float(k) / n) + Vector2(rng.randfn(0, 0.025), rng.randfn(0, 0.025))
			var s := rng.randf_range(0.8, 1.16)
			var lean := 0.035 if rng.randf() < 0.94 else 0.13
			xs[rng.randi() % 4].append(Transform3D(Basis.from_euler(Vector3(rng.randfn(0, lean), rng.randf() * TAU, rng.randfn(0, lean))).scaled(Vector3(1, s, 1)), Vector3(p.x, height(p.x, p.y) - 0.1, p.y)))
	for i in 4:
		many("p_stake_" + "abcd"[i], xs[i])
	# rails that hold it together, props behind, and posts either side of the openings
	var r := Node3D.new()
	out.add_child(r)
	var wd := timber_m("pole")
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
				Kit.beam(r, Vector3(p.x, height(p.x, p.y) + y, p.y), Vector3(q.x, height(q.x, q.y) + y, q.y), 0.055, wd)
			if k > 0:
				Kit.beam(r, at3(p, 1.65), at3(p + side * 7.0, -0.1), 0.06, wd)
	for i in GAPS:
		for k in [i, (i + 1) % FENCE.size()]:
			var p: Vector2 = FENCE[k]
			Kit.cyl(r, 0.17, 0.2, 3.6, at3(p, 1.6), wd, Vector3.ZERO, 8)
			lantern(p + (Vector2(0.3, 0) if i == 14 else Vector2(0, -0.3)), 2.5, k == i)
	Kit.bake(r)


## A lantern on a post or a wall. lit: with a real light.
func lantern(p: Vector2, up: float, lit: bool = true, parent: Node3D = null) -> void:
	var n := Node3D.new()
	(parent if parent else out).add_child(n)
	n.position = at3(p, up) if parent == null else Vector3(p.x, up, p.y)
	put(n, "p_lantern", Vector3.ZERO, 0.0)
	var f := Node3D.new()
	n.add_child(f)
	Kit.ball(f, 0.028, Vector3(0, -0.005, 0), Kit.glow(Color(1.0, 0.5, 0.17), 6.0), Vector3(1, 2.0, 1))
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


# ---------------- models from tools/make_village.py ----------------
var _tm := {}

func timber_m(id: String) -> Material:
	if _tm.has(id):
		return _tm[id]
	if id == "glow":
		var g := Kit.glow(Color(1.0, 0.46, 0.14), 1.5)
		windows.append(g)
		_tm[id] = g
		return g
	if id == "pole":   # for shapes made in the game, which carry no shade of their own
		var q := timber_m("timber").duplicate() as ShaderMaterial
		q.set_shader_parameter("tint", Vector3(0.3, 0.27, 0.24))
		_tm[id] = q
		return q
	if id == "water":
		_tm[id] = Kit.mat(Color(0.006, 0.007, 0.008), 0.05)
		return _tm[id]
	# albedo, normal, tint, grey, moss, wet, roughness, relief
	var o: Array = {
		"timber": ["timber", "timber", Color(0.78, 0.71, 0.63), 0.45, 0.45, 0.6, 1.0, 1.4],
		"pale": ["timber", "timber", Color(1.15, 0.92, 0.66), 0.0, 0.0, 0.3, 1.0, 1.0],
		"shingle": ["timber", "timber", Color(0.5, 0.475, 0.45), 0.7, 0.85, 0.7, 0.95, 1.5],
		"endgrain": ["endgrain", "endgrain", Color(0.8, 0.76, 0.7), 0.6, 0.1, 0.3, 1.0, 1.0],
		"stone": ["rock", "rock", Color(0.62, 0.61, 0.59), 0.3, 0.6, 0.6, 0.85, 1.5],
		"mortar": ["mud", "mud", Color(0.6, 0.57, 0.53), 0.3, 0.2, 0.4, 1.0, 1.0],
		"straw": ["timber", "timber", Color(0.95, 0.78, 0.46), 0.0, 0.1, 0.3, 1.0, 0.6],
		"herb": ["timber", "timber", Color(0.42, 0.4, 0.22), 0.0, 0.0, 0.0, 1.0, 0.4],
		"leaf": ["moss", "moss", Color(0.5, 0.62, 0.42), 0.1, 0.0, 0.3, 0.7, 0.6],
		"root": ["mud", "mud", Color(1.6, 1.1, 0.7), 0.0, 0.0, 0.0, 0.8, 0.6],
		"rope": ["timber", "timber", Color(0.7, 0.58, 0.4), 0.2, 0.0, 0.2, 1.0, 1.0],
		"cloth": ["timber", "timber", Color(0.5, 0.42, 0.32), 0.3, 0.0, 0.2, 1.0, 0.4],
		"bone": ["timber", "timber", Color(1.3, 1.18, 0.95), 0.5, 0.0, 0.1, 0.8, 0.3],
		"chalk": ["timber", "timber", Color(2.6, 2.5, 2.35), 0.9, 0.0, 0.0, 1.0, 0.2],
		"iron": ["rock", "rock", Color(0.2, 0.18, 0.17), 0.6, 0.0, 0.5, 0.5, 0.6],
	}.get(id, ["timber", "timber", Color(0.6, 0.55, 0.5), 0.4, 0.3, 0.5, 1.0, 1.2])
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/timber.gdshader")
	m.set_shader_parameter("albedo_t", _tex(o[0] + "_albedo"))
	m.set_shader_parameter("normal_t", _tex(o[1] + "_normal"))
	m.set_shader_parameter("rough_t", _tex("timber_rough"))
	m.set_shader_parameter("moss_t", _tex("moss_albedo"))
	m.set_shader_parameter("noise", Kit.noise())
	m.set_shader_parameter("tint", Vector3(o[2].r, o[2].g, o[2].b))
	var k := 3
	for id2 in ["grey", "moss", "wet", "rough", "bump"]:
		m.set_shader_parameter(id2, o[k])
		k += 1
	_tm[id] = m
	return m


var _models := {}

func model(id: String) -> ArrayMesh:
	if not _models.has(id):
		var sc: Node = (load("res://assets/village/%s.glb" % id) as PackedScene).instantiate()
		var am := ((HeroModel._find(sc, "MeshInstance3D") as MeshInstance3D).mesh as ArrayMesh).duplicate() as ArrayMesh
		for s in am.get_surface_count():
			var m := am.surface_get_material(s)
			am.surface_set_material(s, timber_m(m.resource_name if m else am.surface_get_name(s)))
		sc.free()
		_models[id] = am
	return _models[id]


func put(parent: Node3D, id: String, pos: Vector3, yaw: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = model(id)
	mi.position = pos
	mi.rotation.y = yaw
	parent.add_child(mi)
	if id.begins_with("p_") and parent == out:   # small things are not worth drawing from afar
		mi.visibility_range_end = 60.0
		mi.visibility_range_end_margin = 5.0
	return mi


## A prop on the ground that feet go round.
func stand(id: String, p: Vector2, yaw: float, r: float = 0.0) -> MeshInstance3D:
	if r > 0.0:
		block(p, r)
	return put(out, id, at3(p), yaw)


func many(id: String, xs: Array) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = model(id)
	mm.instance_count = xs.size()
	for i in xs.size():
		mm.set_instance_transform(i, xs[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	out.add_child(mi)


## What people leave lying about.
func _props() -> void:
	for q in [["p_goods", Vector2(4.2, 11.9), PI + 0.1, 0.75], ["p_goods_b", Vector2(-10.6, -9.6), 0.5, 0.6], ["p_goods", Vector2(-20.4, 9.0), 1.7, 0.8], ["p_goods_b", Vector2(10.9, -10.4), -0.9, 0.6],
			["p_goods", Vector2(12.6, 9.2), 0.4, 0.8], ["p_goods_b", Vector2(-5.6, -17.2), 0.2, 0.6], ["p_goods_b", Vector2(23.2, -3.2), -1.5, 0.6],
			["p_cart", Vector2(9.4, 5.2), 0.5, 1.0], ["p_hay", Vector2(27.5, 30.5), 0.0, 1.3], ["p_hay", Vector2(24.6, 25.3), 1.0, 1.3], ["p_hay", Vector2(-24.5, -9.0), 2.0, 1.3],
			["p_chop", Vector2(4.9, 15.6), 0.6, 0.35], ["p_chop", Vector2(-19.6, -11.0), 2.2, 0.35], ["p_pile_a", Vector2(5.9, 17.2), PI / 2, 0.9], ["p_pile_a", Vector2(-20.5, -12.8), 0.5, 1.0], ["p_pile_b", Vector2(2.2, -15.0), 0.3, 0.7],
			["p_rack", Vector2(-19.0, -1.6), 0.25, 1.1], ["p_rack", Vector2(10.4, -15.2), -0.7, 1.1], ["p_trough", Vector2(-6.4, 7.4), 0.4, 0.7], ["p_trough", Vector2(29.0, 28.0), 1.2, 0.7],
			["p_garden", Vector2(-20.0, -18.0), 0.5, 0.0], ["p_garden", Vector2(11.5, 19.4), 0.2, 0.0], ["p_garden", Vector2(25.5, 13.5), 0.1, 0.0], ["p_garden", Vector2(0.4, -20.8), 0.05, 0.0],
			["p_shrine", Vector2(6.9, -2.2), -2.4, 0.3], ["p_shrine", Vector2(-27.0, -0.6), 1.2, 0.3], ["p_crow", Vector2(22.6, 15.2), -2.0, 0.2], ["p_crow", Vector2(-17.4, -19.6), 0.6, 0.2],
			["p_bench", Vector2(-3.7, -2.2), 0.6, 0.45], ["p_bench", Vector2(22.6, -4.6), 0.1, 0.45], ["p_wheel", Vector2(-19.4, 11.6), 0.4, 0.3], ["p_grind", Vector2(12.9, -5.6), 0.5, 0.35]]:
		stand(q[0], q[1], q[2], q[3])
	# the hunter's horse at the trough, and a dog that will not stop watching the trees
	Livestock.add(out, "horse", at3(Vector2(-5.86, 8.68)), 0.4 + PI)
	for d in [-0.55, 0.0, 0.55]:
		block(Vector2(-5.86, 8.68) + Vector2(sin(0.4), cos(0.4)) * d, 0.36)
	Livestock.add(out, "dog", at3(Vector2(-22.4, 5.9)), -PI / 2 - 0.15)
	block(Vector2(-22.4, 5.9), 0.36)
	# rails along the open side of the road in
	for i in 6:
		var a: Vector2 = LANES[0][0].lerp(LANES[0][1], 0.1 + i * 0.16)
		var dv: Vector2 = (LANES[0][1] - LANES[0][0]).normalized()
		if i != 3:
			stand("p_rail", a + dv.orthogonal() * -2.5, -dv.angle())
	# stones trodden into the edges of the lanes, and a paved patch by the well and the chapel
	var sets := [[], [], [], []]
	for i in 900:
		var p := Vector2(rng.randf_range(-56, 40), rng.randf_range(-26, 32))
		var d := lane_d(p)
		var paved := p.distance_to(WELL) < 2.9 or p.distance_to(Vector2(23.2, 1.0)) < 2.4
		if not paved and (d < -0.35 or d > 0.9 or rng.randf() < 0.25) or p.distance_to(WELL) < 1.0 or absf(p.x - stream_x(p.y)) < 4.0:
			continue
		var k := rng.randf_range(0.1, 0.24)
		sets[i % 4].append(Transform3D(Basis.from_euler(Vector3(rng.randfn(0, 0.1), rng.randf() * TAU, rng.randfn(0, 0.1))).scaled(Vector3(k, k * 0.45, k * 0.8)), at3(p, -0.015)))
	for i in 220:   # paving
		var c := WELL if i % 2 else Vector2(23.2, 1.0)
		var p := c + Vector2.from_angle(rng.randf() * TAU) * (2.7 * sqrt(rng.randf()))
		if p.distance_to(WELL) < 1.05:
			continue
		var k := rng.randf_range(0.17, 0.3)
		sets[i % 4].append(Transform3D(Basis.from_euler(Vector3(rng.randfn(0, 0.05), rng.randf() * TAU, rng.randfn(0, 0.05))).scaled(Vector3(k, 0.09, k * 0.8)), at3(p, -0.03)))
	for i in 4:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Kit.rock_mesh(30 + i, 0.3, 12)
		mm.instance_count = sets[i].size()
		for k in sets[i].size():
			mm.set_instance_transform(k, sets[i][k])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = rock_m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		out.add_child(mi)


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
	var at: Vector2 = o["at"]
	var yaw: float = o["yaw"]
	var low := 1e9
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var q := out_of(at, yaw, c * Vector2(w, d) / 2.0)
		low = minf(low, height(q.x, q.y))
	var h := Node3D.new()
	out.add_child(h)
	h.position = Vector3(at.x, low, at.y)
	h.rotation.y = yaw
	put(h, "v_" + o["id"], Vector3.ZERO, 0.0)
	var z := d / 2.0
	Mood.smoke(h, o["smoke"], 14, 1.2, Vector3(0.12, 0.1, 0.12), Color(0.24, 0.25, 0.265, 0.2), 0.9, 7.0).preprocess = 7.0
	# tonight's loaf, on the sill
	var bread := Node3D.new()
	h.add_child(bread)
	bread.position = Vector3(w * 0.31, 1.27, z + 0.2)
	Kit.ball(bread, 0.1, Vector3.ZERO, Kit.mat(Color(0.3, 0.16, 0.065), 0.85, 0.0, "grain_n", 6.0), Vector3(1.35, 0.72, 1.0))
	night_only.append(bread)
	spots["loaf_" + o["id"]] = bread
	spots["sill_" + o["id"]] = out_of(at, yaw, Vector2(w * 0.31, z + 0.15))
	spots["door_" + o["id"]] = out_of(at, yaw, Vector2(0, z + 0.1))
	spots["step_" + o["id"]] = out_of(at, yaw, Vector2(0, z + 1.5))
	wall(at, Vector2(w / 2.0 + 0.15, d / 2.0 + 0.15), yaw)
	wall(out_of(at, yaw, Vector2(w / 2.0 + 0.42, -0.25)), Vector2(0.28, 0.85), yaw)
	match o["id"]:
		"smith":
			wall(out_of(at, yaw, Vector2(-w / 2.0 - 0.7, -0.45)), Vector2(0.6, 0.8), yaw)
			stand("p_anvil", out_of(at, yaw, Vector2(-w / 2.0 - 1.1, 1.0)), yaw + 0.4, 0.3)
			stand("p_grind", out_of(at, yaw, Vector2(-w / 2.0 - 1.9, 2.4)), yaw + 1.2, 0.4)
			Kit.ball(h, 0.3, Vector3(-w / 2.0 - 0.65, 0.84, -0.45), Kit.glow(Color(1.0, 0.24, 0.04), 1.6), Vector3(1.1, 0.25, 1.3))
			Kit.lamp(h, Vector3(-w / 2.0 - 0.8, 1.25, -0.4), Color(1.0, 0.42, 0.14), 1.3, 5.0)
		"baker":
			block(out_of(at, yaw, Vector2(-w / 2.0 - 0.55, -0.6)), 1.05)
		"carter":
			wall(out_of(at, yaw, Vector2(-w / 2.0 - 0.3, 0)), Vector2(0.3, 1.5), yaw)
	_yard(o)


## Pales, wattle and firewood round a front yard, with a way in opposite the door.
func _yard(o: Dictionary) -> void:
	var w: float = o["w"]
	var z: float = o["d"] / 2.0
	var f: float = z + o["yard"]
	var x: float = w / 2.0 + 1.3
	var kinds: Array = {"bett": ["p_fence_a", "p_pile_a"], "weaver": ["p_wattle"], "smith": ["p_fence_b"], "carter": ["p_fence_b", "p_fence_c"], "old": ["p_wattle", "p_fence_b"], "baker": ["p_fence_c", "p_pile_a"]}[o["id"]]
	var i := 0
	for side in [[Vector2(-x, f), Vector2(-1.25, f)], [Vector2(x, f), Vector2(1.25, f)], [Vector2(-x, z - 0.6), Vector2(-x, f)], [Vector2(x, z - 0.2), Vector2(x, f)]]:
		var a: Vector2 = side[0]
		var b: Vector2 = side[1]
		var n := maxi(1, roundi(a.distance_to(b) / 2.3))
		for k in n:
			var m := a.lerp(b, (k + 0.5) / n)
			var p := out_of(o["at"], o["yaw"], m)
			var part := a.distance_to(b) / n
			i += 1
			if lane_d(p) < 0.35 or p.distance_to(WELL) < 3.0 or (p - LONG).length() < 7.8 or p.distance_to(CHAPEL) < 7.0:
				continue
			var kind: String = kinds[i % kinds.size()]
			var yaw: float = o["yaw"] + atan2(-(b - a).y, (b - a).x)
			var g := put(out, kind, at3(p), yaw)
			g.scale.x = part / (2.4 if kind.begins_with("p_f") else (2.0 if kind == "p_wattle" else 2.5))
			wall(p, Vector2(part / 2.0, 0.24 if kind == "p_pile_a" else 0.1), yaw)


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
		wall(out_of(LONG, LONG_YAW, s[0]), s[1] / 2.0, LONG_YAW)
	put(h, "v_longhouse", Vector3.ZERO, 0.0)
	wall(out_of(LONG, LONG_YAW, Vector2(-4.2, d / 2.0 + 0.5)), Vector2(1.25, 0.25), LONG_YAW)
	Mood.smoke(h, Vector3(2.6, t + d * 0.5 + 1.0, 0), 16, 1.4, Vector3(0.2, 0.1, 0.2), Color(0.24, 0.25, 0.265, 0.2), 0.9, 7.0).preprocess = 7.0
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
	put(h, "v_chapel", Vector3.ZERO, 0.0)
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
	put(h, "v_barn", Vector3.ZERO, 0.0)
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
	put(h, "v_mill", Vector3.ZERO, 0.0)
	wall(at, Vector2(3.3, 2.9), PI)
	spots["mill_door"] = out_of(at, PI, Vector2(0.6, 2.9))
	var wd := timber_m("pole")
	# a race cut from the stream turns the wheel
	wheel = Node3D.new()
	out.add_child(wheel)
	wheel.position = Vector3(stream_x(at.y) + 0.9, 1.25, at.y)
	Kit.cyl(wheel, 0.15, 0.15, absf(at.x - 3.0 - wheel.position.x) * 2.0, Vector3.ZERO, wd, Vector3(0, 0, 90), 10)
	for i in 18:
		var o := Vector3(0, cos(TAU * i / 18.0), sin(TAU * i / 18.0))
		var p := Vector3(0, cos(TAU * (i + 1) / 18.0), sin(TAU * (i + 1) / 18.0))
		for x in [-0.55, 0.55]:
			Kit.beam(wheel, Vector3(x, 0, 0) + o * 2.0, Vector3(x, 0, 0) + p * 2.0, 0.08, wd)
			if i % 3 == 0:
				Kit.beam(wheel, Vector3(x, 0, 0), Vector3(x, 0, 0) + o * 2.0, 0.055, wd)
		Kit.box(wheel, Vector3(1.15, 0.45, 0.05), o * 2.05, wood, Vector3(rad_to_deg(TAU * i / 18.0), 0, 0))
	Kit.bake(wheel)


func _green() -> void:
	var g := Node3D.new()
	out.add_child(g)
	# the well
	put(out, "p_well", at3(WELL), 0.0)
	block(WELL, 1.0)
	# the hunter's cart and her eleven skulls
	var c := at3(CAMP + Vector2(-2.2, 0.6))
	put(out, "p_cart_b", c, 0.0)
	var pelt := Kit.surface("fur", 1.1, Color(0.55, 0.5, 0.46))   # what she has been paid for, and a sack
	for q in [[-0.5, 0.8, 0.05, 1.15, 12.0], [-0.42, 0.9, -0.04, 1.0, -20.0], [-0.55, 0.99, 0.03, 0.85, 35.0], [-0.45, 1.07, 0.0, 0.7, -8.0]]:
		Kit.ball(g, 0.4, c + Vector3(q[0], q[1], q[2]), pelt, Vector3(1.35 * q[3], 0.2, 0.95 * q[3])).rotation_degrees.y = q[4]
	Kit.ball(g, 0.2, c + Vector3(0.42, 0.93, -0.12), cloth, Vector3(1.0, 1.15, 0.9))
	Kit.ball(g, 0.07, c + Vector3(0.42, 1.18, -0.12), cloth, Vector3(1.0, 0.9, 1.0))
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
		put(out, "p_post", at3(p), 0.0)
		lantern(p + Vector2(0.43, 0), 2.09)
		block(p, 0.1)
	_props()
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
	for i in 620:
		var p := Vector2(rng.randf_range(-76, 100), rng.randf_range(-64, 80))
		if fence_d(p) < 5.0 or walk_d(p) < 2.6 or lane_d(p) < 2.0 or absf(p.x - stream_x(p.y)) < 3.6 or p.distance_to(BARN) < 9.0 or p.distance_to(BARN + Vector2(-9.6, -6.5)) < 5.0:
			continue
		if p.y < -30.0 and absf(p.x + 2.0) < 9.0:
			continue   # the road nobody takes
		put.call(["fir_a", "fir_b", "fir_c", "fir_b", "dead_tree", "gnarl_a"][i % 6], p.x, p.y, rng.randf_range(0.75, 1.25), 0.3)
	for i in 6600:
		var p := Vector2(rng.randf_range(-62, 88), rng.randf_range(-40, 60))
		var ld := lane_d(p)
		if ld < 0.25 or absf(p.x - stream_x(p.y)) < 2.2 or (p - LONG).length() < 7.8 or p.distance_to(BARN) < 5.6 or p.distance_to(GRAVE) < 2.4 or p.distance_to(CAMP) < 1.8:
			continue
		var near := false
		for h in HOUSES:
			near = near or p.distance_to(h["at"]) < 4.6
		if _in_rect(p, 0.35) or near or p.distance_to(MILL) < 5.0 or p.distance_to(CHAPEL + Vector2(1.6, 0)) < 5.4:
			continue
		# inside the pales feet and sheep keep it low; weeds stand along the fence
		var fd := fence_d(p)
		var k := rng.randf()
		if fd < -1.3:
			if ld < 0.9 and k < 0.55 or k < 0.3:
				continue
			var id: String = "tallgrass" if k < 0.72 else ("dock" if k < 0.86 else "nettle")
			put.call(id, p.x, p.y, rng.randf_range(0.28, 0.6), 0.02)
		elif absf(fd) <= 1.3:
			put.call("nettle" if k < 0.5 else ("bramble" if k < 0.6 and fd > 0.6 else "tallgrass"), p.x, p.y, rng.randf_range(0.5, 0.95), 0.03)
		elif ranch_d(p) < 0.0:      # grazed, except along the rails
			if PADDOCK.has_point(p) and k < 0.4:
				continue
			put.call("tallgrass" if k < 0.75 else ("oxeye" if k < 0.93 else "dock"), p.x, p.y, rng.randf_range(0.3, 0.7), 0.02)
		else:
			put.call("bracken" if k < 0.3 else ("tallgrass" if k < 0.72 else ("nettle" if k < 0.84 else ("hazel" if k < 0.9 and ld > 2.0 else "fern"))), p.x, p.y, rng.randf_range(0.5, 1.05), 0.03)
	_blooms(put)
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
		var most: float = SMALL.get(cell.split("|")[0], FAR.get(cell.split("|")[0], 0.0))
		if most > 0.0:
			mi.visibility_range_end = most * (0.7 if Mood.plain() else 1.0)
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


## What people grow by their doors, and what grows there without asking.
func _blooms(put: Callable) -> void:
	for h in HOUSES.map(func(q): return [q["at"], q["yaw"], q["w"], q["d"]]) + EXTRA.map(func(q): return [q[1], q[2], q[3], q[4]]):
		for i in 46:      # a bed along the front wall on either side of the door, and the corners of the yard
			var x := rng.randf_range(1.0, h[2] / 2.0 + 0.9) * (1.0 if i % 2 else -1.0)
			var z: float = h[3] / 2.0 + rng.randf_range(0.35, 0.95) if i < 30 else rng.randf_range(-h[3] / 2.0, h[3] / 2.0 + 1.0)
			if i >= 30:
				x = (h[2] / 2.0 + rng.randf_range(0.75, 1.5)) * signf(x)
			var p := out_of(h[0], h[1], Vector2(x, z))
			if lane_d(p) < 0.3 or _in_rect(p, 0.1):
				continue
			put.call(["lupin", "oxeye", "poppy", "oxeye", "lupin", "tallgrass"][(i / 3 + int(absf(h[0].x))) % 6], p.x, p.y, rng.randf_range(0.6, 1.0), 0.02)
	for i in 1500:      # drifts of them in the grass, away from feet
		var p := Vector2(rng.randf_range(-34, 84), rng.randf_range(-28, 58))
		var q := n1.get_noise_2d(p.x * 2.2 + 400.0, p.y * 2.2)
		if q < 0.12 or lane_d(p) < 0.9 or minf(fence_d(p), ranch_d(p)) > 3.0 or _in_rect(p, 0.4) or (p - LONG).length() < 7.8 or absf(p.x - stream_x(p.y)) < 2.4 or p.distance_to(GRAVE) < 2.6:
			continue
		put.call("oxeye" if q < 0.22 else ("poppy" if q < 0.29 else "lupin"), p.x, p.y, rng.randf_range(0.55, 0.95), 0.02)
	for i in 70:      # reeds along the stream
		var z := rng.randf_range(-40, 40)
		if absf(z - 2.0) > 4.0 and absf(z - MILL.y) > 4.0:
			var x := stream_x(z) + rng.randf_range(1.9, 2.6) * (1.0 if i % 2 else -1.0)
			put.call("reed", x, z, rng.randf_range(0.7, 1.1), 0.05)


func _in_rect(p: Vector2, more: float) -> bool:
	for q in rects:
		var l: Vector2 = (p - q[0]).rotated(q[2])
		if absf(l.x) < q[1].x + more and absf(l.y) < q[1].y + more:
			return true
	return false


## The horse farm on the east road, two more cottages and an orchard.
func _ranch() -> void:
	for e in EXTRA:
		var h := put(out, e[0], at3(e[1], -0.05), e[2])
		wall(e[1], Vector2(e[3] / 2.0 + 0.15, e[4] / 2.0 + 0.15), e[2])
		Mood.smoke(h, e[5], 14, 1.2, Vector3(0.12, 0.1, 0.12), Color(0.24, 0.25, 0.265, 0.2), 0.9, 7.0).preprocess = 7.0
	# the stable: a back and two sides are walls, the front is open
	put(out, "v_stable", at3(STABLE, -0.03), 0.0)
	wall(STABLE + Vector2(0, -2.2), Vector2(5.4, 0.2), 0.0)
	for x in [-5.25, 5.25]:
		wall(STABLE + Vector2(x, 0), Vector2(0.2, 2.2), 0.0)
	for i in range(-1, 3):
		wall(STABLE + Vector2(-1.05 + i * 2.1 - 1.05 + 1.05, -0.4), Vector2(0.1, 1.7), 0.0)
	for q in [[Vector2(-4.2, -0.6), 0.1], [Vector2(2.1, -0.5), -0.15]]:
		_horse(STABLE + q[0], q[1])
	spots["stable"] = STABLE + Vector2(0, 3.4)
	lantern(STABLE + Vector2(-5.3, 2.5), 2.05)
	# the paddock
	var a := PADDOCK.position
	var b := PADDOCK.end
	for side in [[a, Vector2(b.x, a.y)], [Vector2(b.x, a.y), b], [b, Vector2(a.x, b.y)], [Vector2(a.x, b.y), a]]:
		var n := roundi((side[0] as Vector2).distance_to(side[1]) / 2.55)
		var dir := ((side[1] - side[0]) as Vector2).normalized()
		for k in n:
			var p: Vector2 = (side[0] as Vector2).lerp(side[1], (k + 0.5) / n)
			put(out, "p_rail", at3(p), -dir.angle())
		wall((side[0] + side[1]) / 2.0, Vector2((side[0] as Vector2).distance_to(side[1]) / 2.0, 0.12), -dir.angle())
	for q in [[Vector2(58.0, 42.6), 3.3], [Vector2(62.5, 47.0), 1.9], [Vector2(67.2, 43.4), -2.7], [Vector2(64.6, 51.0), 0.5]]:
		_horse(q[0], q[1])
	spots["horse"] = Vector2(58.0, 41.4)
	stand("p_trough", Vector2(61.5, 41.6), 0.0)
	stand("p_hay", Vector2(56.0, 49.5), 1.1)
	# the gate on the road, with a wheel over it, and what lies about in the yard
	put(out, "v_gatepost", at3(Vector2(44.2, 31.4)), PI / 2.0 - 0.05)
	for z in [-1.9, 1.9]:
		block(Vector2(44.2, 31.4 + z), 0.17)
	for q in [["p_hay", Vector2(64.6, 24.6), 0.4, 1.3], ["p_hay", Vector2(66.0, 26.6), 1.8, 0.0], ["p_cart", Vector2(50.2, 36.4), 0.5, 1.0], ["p_trough", Vector2(53.4, 28.4), 0.05, 0.7], ["p_wheel", Vector2(50.6, 25.8), 0.4, 0.3],
			["p_pile_a", Vector2(51.8, 45.4), PI / 2.0 + 0.2, 0.9], ["p_chop", Vector2(52.0, 42.2), 0.6, 0.35], ["p_garden", Vector2(44.6, 50.0), 0.1, 0.0], ["p_garden", Vector2(48.4, 50.4), 0.2, 0.0], ["p_rack", Vector2(45.0, 38.0), 2.8, 1.0],
			["p_goods", Vector2(61.6, 28.0), 0.4, 0.8], ["p_garden", Vector2(71.0, 23.5), 0.1, 0.0], ["p_garden", Vector2(39.6, -8.2), 0.3, 0.0], ["p_goods_b", Vector2(32.0, -11.2), 1.0, 0.6], ["p_crow", Vector2(46.4, 47.9), 2.4, 0.2]]:
		stand(q[0], q[1], q[2], q[3])
	for q in [Vector2(48.6, 34.4), Vector2(64.6, 38.0), Vector2(31.0, -7.4)]:
		put(out, "p_post", at3(q), 0.0)
		lantern(q + Vector2(0.43, 0), 2.09)
		block(q, 0.1)
	# rails along the road out
	for i in 8:
		var p: Vector2 = LANES[12][0].lerp(LANES[12][1], 0.3 + i * 0.1)
		var dv: Vector2 = (LANES[12][1] - LANES[12][0]).normalized()
		if i != 4:
			put(out, "p_rail", at3(p + dv.orthogonal() * (2.4 if i % 2 else -2.4)), -dv.angle())
	spots["east_road"] = Vector2(72.4, 37.1)
	var fruit := []
	for p in ORCHARD:
		var size := rng.randf_range(0.62, 0.8)
		fruit.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size), at3(p, -0.08)))
		block(p, 0.2)
	Nature.scatter(out, {"maple3": fruit.slice(0, 3), "maple4": fruit.slice(3)})


func _horse(p: Vector2, yaw: float) -> void:
	Livestock.add(out, "horse", at3(p), yaw)
	for d in [-0.55, 0.0, 0.55]:
		block(p + Vector2(sin(yaw), cos(yaw)) * d, 0.36)


func _more_leaves() -> void:
	for spec in [["ivy", Color(0.42, 0.5, 0.36), Color(0.5, 0.36, 0.24), 0.012, 0.25, 0.25], ["lupin", Color(0.4, 0.4, 0.46), Color(0.36, 0.31, 0.34), 0.05, 0.18, 0.6], ["bluebell", Color(0.4, 0.42, 0.52), Color(0.34, 0.34, 0.44), 0.04, 0.18, 0.7],
			["oxeye", Color(0.42, 0.42, 0.38), Color(0.38, 0.33, 0.26), 0.06, 0.18, 0.7], ["poppy", Color(0.46, 0.36, 0.3), Color(0.38, 0.29, 0.23), 0.06, 0.18, 0.7], ["wheat", Color(0.42, 0.37, 0.29), Color(0.35, 0.28, 0.21), 0.07, 0.2, 0.7], ["reed", Color(0.4, 0.41, 0.32), Color(0.38, 0.31, 0.22), 0.06, 0.2, 0.5]]:
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/foliage.gdshader")
		m.set_shader_parameter("card", _tex(spec[0]))
		m.set_shader_parameter("tint", spec[1])
		m.set_shader_parameter("dry", spec[2])
		m.set_shader_parameter("dryness", 0.7)
		m.set_shader_parameter("sway", spec[3])
		m.set_shader_parameter("glow", spec[4])
		m.set_shader_parameter("up", spec[5])
		fol_m[spec[0]] = m


const FAR := {"lupin": 44.0, "bluebell": 38.0, "oxeye": 44.0, "poppy": 40.0, "wheat": 60.0, "reed": 48.0}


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
