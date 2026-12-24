extends RefCounted
## Everything that is lying, hanging or lashed down on the Contrition: the deck and the hold.
## Built from simple shapes and joined per group, so a full deck costs only a few draws.

var wood: ShaderMaterial
var dark: ShaderMaterial
var pale: ShaderMaterial
var iron: StandardMaterial3D
var rust: StandardMaterial3D
var rope: StandardMaterial3D
var sack_m: StandardMaterial3D
var canvas: StandardMaterial3D
var tar: StandardMaterial3D
var bone: StandardMaterial3D
var clay: StandardMaterial3D
var stain: StandardMaterial3D
var net_m: StandardMaterial3D
var straw: StandardMaterial3D
var r := RandomNumberGenerator.new()
var wheel: Node3D


func _init() -> void:
	r.seed = 31
	wood = Kit.planks(1, Color(0.22, 0.135, 0.08), Color(0.08, 0.05, 0.032), 0.13, 0.4)
	dark = Kit.planks(1, Color(0.12, 0.07, 0.042), Color(0.045, 0.027, 0.018), 0.11, 0.45)
	pale = Kit.planks(2, Color(0.27, 0.2, 0.13), Color(0.12, 0.085, 0.055), 0.16, 0.55)
	iron = Kit.mat(Color(0.085, 0.08, 0.078), 0.45, 0.85)
	rust = Kit.mat(Color(0.16, 0.085, 0.05), 0.8, 0.5, "grain_n", 3.0)
	rope = Kit.mat(Color(0.23, 0.18, 0.115), 0.95, 0.0, "grain_n", 6.0)
	sack_m = Kit.mat(Color(0.24, 0.195, 0.135), 1.0, 0.0, "grain_n", 5.0)
	canvas = Kit.mat(Color(0.25, 0.225, 0.18), 0.95, 0.0, "grain_n", 3.0)
	canvas.cull_mode = BaseMaterial3D.CULL_DISABLED
	tar = Kit.mat(Color(0.03, 0.027, 0.025), 0.35)
	bone = Kit.mat(Color(0.42, 0.37, 0.28), 0.8)
	clay = Kit.mat(Color(0.2, 0.105, 0.065), 0.6)
	stain = Kit.mat(Color(0.045, 0.012, 0.01), 0.75)
	straw = Kit.mat(Color(0.25, 0.195, 0.1), 1.0)
	net_m = Kit.mat(Color(0.2, 0.17, 0.12), 1.0)
	net_m.albedo_texture = _net_tex()
	net_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	net_m.alpha_scissor_threshold = 0.35
	net_m.cull_mode = BaseMaterial3D.CULL_DISABLED


static func _net_tex() -> Texture2D:
	var img := Image.new()
	img.load_svg_from_string("<svg xmlns='http://www.w3.org/2000/svg' width='128' height='128'><path d='M0 0 L128 128 M128 0 L0 128' stroke='white' stroke-width='11'/><circle cx='64' cy='64' r='11' fill='white'/></svg>", 1.0)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func group(parent: Node3D, pos: Vector3, yaw: float = 0.0) -> Node3D:
	var g := Node3D.new()
	g.position = pos
	g.rotation.y = yaw
	parent.add_child(g)
	return g


## A turned shape from [radius, height] pairs, pushed about by `lump`.
func lathe(profile: Array, seg: int = 16, lump: float = 0.0, flat: float = 1.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ph := r.randf() * 9.0
	for i in profile.size():
		for j in seg + 1:
			var a := TAU * (j % seg) / seg
			var q := 1.0 + lump * (sin(a * 2.0 + ph + i * 0.5) * 0.5 + sin(a * 5.0 + ph * 2.0 + i) * 0.3 + sin(a * 3.0 - i * 0.9) * 0.3)
			st.set_uv(Vector2(float(j) / seg, float(i) / profile.size()))
			st.add_vertex(Vector3(cos(a) * profile[i][0] * q, profile[i][1], sin(a) * profile[i][0] * q * flat))
	for i in profile.size() - 1:
		for j in seg:
			var a := i * (seg + 1) + j
			for q in [a, a + 1, a + seg + 1, a + 1, a + seg + 2, a + seg + 1]:
				st.add_index(q)
	st.generate_normals()
	return st.commit()


## Cloth or net laid over something: height is a func(x, z) -> y.
func drape(w: float, d: float, height: Callable, tiles: float = 0.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 22
	for j in n + 1:
		for i in n + 1:
			var x := (float(i) / n - 0.5) * w
			var z := (float(j) / n - 0.5) * d
			var y := 0.0
			for o in [Vector2.ZERO, Vector2(0.07, 0), Vector2(-0.07, 0), Vector2(0, 0.07), Vector2(0, -0.07)]:
				y += float(height.call(x + o.x, z + o.y)) / 5.0
			st.set_uv(Vector2(x, z) * tiles)
			st.add_vertex(Vector3(x, y + 0.02 + 0.012 * sin(x * 17.0 + z * 6.0) + 0.012 * sin(z * 21.0 - x * 5.0), z))
	for j in n:
		for i in n:
			var a := j * (n + 1) + i
			for q in [a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1]:
				st.add_index(q)
	st.generate_normals()
	return st.commit()


func ring(p: Node3D, rad: float, thick: float, pos: Vector3, m: Material, rot := Vector3.ZERO, scale := Vector3.ONE) -> void:
	var t := TorusMesh.new()
	t.inner_radius = rad - thick
	t.outer_radius = rad + thick
	t.rings = 22
	t.ring_segments = 6
	Kit.shape(p, t, pos, m, rot).scale = scale


# ---------------- single things ----------------
func sack(p: Node3D, pos: Vector3, s: float = 1.0, lying: bool = false) -> void:
	var m := lathe([[0.0, 0.0], [0.2, 0.01], [0.25, 0.09], [0.255, 0.22], [0.22, 0.36], [0.12, 0.45], [0.045, 0.48], [0.075, 0.54], [0.05, 0.56], [0.0, 0.55]], 16, 0.09, 0.82)
	var mi := Kit.shape(p, m, pos + (Vector3(0, 0.19 * s, 0) if lying else Vector3.ZERO), sack_m, Vector3(84 if lying else 0, r.randf() * 360.0, r.randf_range(-5, 5)))
	mi.scale = Vector3.ONE * s


func bucket(p: Node3D, pos: Vector3, full: bool = true) -> void:
	Kit.shape(p, lathe([[0.0, 0.01], [0.115, 0.0], [0.15, 0.28], [0.13, 0.28], [0.11, 0.05], [0.0, 0.05]], 14), pos, dark)
	for y in [0.05, 0.22]:
		ring(p, 0.12 + y * 0.12, 0.008, pos + Vector3(0, y, 0), iron)
	if full:
		Kit.cyl(p, 0.13, 0.13, 0.01, pos + Vector3(0, 0.22, 0), tar)
	ring(p, 0.145, 0.007, pos + Vector3(0, 0.3, 0), rope, Vector3(62, 0, 0), Vector3(1, 1, 1))


func jug(p: Node3D, pos: Vector3, s: float = 1.0) -> void:
	Kit.shape(p, lathe([[0.0, 0.0], [0.055, 0.0], [0.09, 0.09], [0.075, 0.17], [0.032, 0.22], [0.04, 0.27], [0.03, 0.26], [0.0, 0.2]], 14), pos, clay).scale = Vector3.ONE * s


func coil(p: Node3D, pos: Vector3, rad: float = 0.24, turns: int = 5) -> void:
	for i in turns:
		ring(p, rad - (i % 2) * 0.035 + r.randf_range(-0.01, 0.01), 0.024, pos + Vector3(r.randf_range(-0.02, 0.02), 0.024 + i * 0.04, r.randf_range(-0.02, 0.02)), rope, Vector3(r.randf_range(-3, 3), 0, r.randf_range(-3, 3)))
	Kit.beam(p, pos + Vector3(rad, 0.02, 0), pos + Vector3(rad + 0.3, 0.015, 0.22), 0.021, rope)


## A hank of rope hung from a pin.
func hank(p: Node3D, pos: Vector3, side: float) -> void:
	Kit.cyl(p, 0.022, 0.016, 0.34, pos + Vector3(0, 0.03, 0), dark, Vector3.ZERO, 8)
	for i in 3:
		ring(p, 0.1, 0.016, pos + Vector3(side * (0.03 + i * 0.024), -0.22 - r.randf() * 0.04, r.randf_range(-0.02, 0.02)), rope, Vector3(0, 0, 90), Vector3(2.3, 1, 1))


func shield(p: Node3D, pos: Vector3, rot: Vector3, rad: float = 0.36) -> void:
	var h := group(p, pos)
	h.rotation_degrees = rot
	Kit.cyl(h, rad, rad, 0.03, Vector3.ZERO, wood, Vector3(90, 0, 0), 26)
	ring(h, rad, 0.014, Vector3(0, 0, 0.004), iron, Vector3(90, 0, 0))
	Kit.ball(h, 0.075, Vector3(0, 0, 0.02), iron, Vector3(1, 1, 0.7))
	for i in 4:
		var a := TAU * i / 4.0 + 0.78
		Kit.beam(h, Vector3(cos(a) * 0.07, sin(a) * 0.07, 0.02), Vector3(cos(a) * rad, sin(a) * rad, 0.02), 0.012, iron, 4)
	Kit.bake(h)


func pike(p: Node3D, a: Vector3, b: Vector3) -> void:
	Kit.beam(p, a, b, 0.017, dark, 7)
	var d := (b - a).normalized()
	var tip := Kit.cyl(p, 0.0, 0.03, 0.26, b + d * 0.13, iron, Vector3.ZERO, 4)
	tip.basis = Basis(Quaternion(Vector3.UP, d))


func chain(p: Node3D, a: Vector3, b: Vector3, sag: float = 0.0) -> void:
	var n := maxi(2, int(a.distance_to(b) / 0.055))
	for i in n:
		var t := float(i) / (n - 1)
		ring(p, 0.026, 0.007, a.lerp(b, t) - Vector3(0, sag * sin(t * PI), 0), rust, Vector3(90 if i % 2 else 0, 0, 90))


func anchor(p: Node3D, pos: Vector3, rot: Vector3) -> void:
	var h := group(p, pos)
	h.rotation_degrees = rot
	Kit.cyl(h, 0.045, 0.06, 1.7, Vector3(0, 0.85, 0), rust, Vector3.ZERO, 8)
	Kit.beam(h, Vector3(0, 1.55, -0.62), Vector3(0, 1.55, 0.62), 0.06, dark, 8)
	ring(h, 0.13, 0.022, Vector3(0, 1.82, 0), rust, Vector3(90, 0, 0))
	for s in [-1.0, 1.0]:
		var last := Vector3(0, 0.02, 0)
		for i in 5:
			var a := (i + 1) * 0.24
			var q := Vector3(s * sin(a) * 0.62, 0.62 - cos(a) * 0.6, 0)
			Kit.beam(h, last, q, 0.05 - i * 0.004, rust, 8)
			last = q
		Kit.box(h, Vector3(0.05, 0.26, 0.2), last + Vector3(-s * 0.03, -0.02, 0), rust, Vector3(0, 0, s * -28.0))
	Kit.bake(h)


## The headsman's block, set down where the lads can see.
func block(p: Node3D, pos: Vector3) -> void:
	var h := group(p, pos, 0.4)
	Kit.shape(h, lathe([[0.0, 0.0], [0.27, 0.0], [0.245, 0.06], [0.225, 0.2], [0.235, 0.36], [0.225, 0.4], [0.0, 0.405]], 18, 0.05), Vector3.ZERO, wood)
	Kit.shape(h, lathe([[0.15, 0.0], [0.1, 0.003], [0.0, 0.004]], 32, 0.16), Vector3(0.02, 0.404, 0.04), stain)
	for i in 6:   # old cuts
		Kit.box(h, Vector3(0.2 + r.randf() * 0.1, 0.012, 0.01), Vector3(r.randf_range(-0.05, 0.05), 0.405, r.randf_range(-0.12, 0.12)), tar, Vector3(0, r.randf_range(-24, 24), 0))
	ring(h, 0.236, 0.011, Vector3(0, 0.1, 0), iron)
	Kit.bake(h)


## The ship's boat, keel up on two chocks.
func boat(p: Node3D, pos: Vector3, yaw: float, len: float = 3.9) -> void:
	var h := group(p, pos, yaw)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nz := 22
	var nu := 14
	var at := func(i: int, j: int) -> Vector3:
		var t := float(i) / nz * 2.0 - 1.0
		var half := 0.68 * sqrt(maxf(0.0, 1.0 - pow(absf(t), 3.0))) + 0.02
		var a := PI * j / nu
		return Vector3(-cos(a) * half, 0.18 + pow(sin(a), 0.75) * (0.52 - 0.1 * t * t) - 0.12 * absf(t) ** 3, t * len / 2.0)
	for i in nz + 1:
		for j in nu + 1:
			st.add_vertex(at.call(i, j))
	for i in nz:
		for j in nu:
			var a := i * (nu + 1) + j
			for q in [a, a + nu + 1, a + 1, a + 1, a + nu + 1, a + nu + 2]:
				st.add_index(q)
	st.generate_normals()
	Kit.shape(h, st.commit(), Vector3.ZERO, pale)
	for i in nz:
		Kit.beam(h, at.call(i, nu / 2) + Vector3(0, 0.03, 0), at.call(i + 1, nu / 2) + Vector3(0, 0.03, 0), 0.035, dark, 5)
		for j in [0, 3, 11, nu]:
			Kit.beam(h, at.call(i, j), at.call(i + 1, j), 0.026, dark, 5)
	for z in [-1.0, 1.0]:
		Kit.box(h, Vector3(1.5, 0.2, 0.16), Vector3(0, 0.1, z), dark)
		Kit.beam(h, Vector3(-0.8, 0.02, z * 1.1), Vector3(-0.42, 0.74, z * 1.1), 0.016, rope, 5)
		Kit.beam(h, Vector3(-0.42, 0.74, z * 1.1), Vector3(0.42, 0.74, z * 1.1), 0.016, rope, 5)
		Kit.beam(h, Vector3(0.42, 0.74, z * 1.1), Vector3(0.8, 0.02, z * 1.1), 0.016, rope, 5)
	for s in [-0.2, 0.18]:   # oars on top
		Kit.beam(h, Vector3(s, 0.79, -1.7), Vector3(s * 0.7, 0.8, 1.3), 0.026, pale, 7)
		Kit.box(h, Vector3(0.15, 0.022, 0.6), Vector3(s * 0.64, 0.8, 1.55), pale)
	Kit.bake(h)


## An iron cage hung from the rigging: what becomes of prisoners on longer voyages.
func gibbet(p: Node3D, pos: Vector3, up: float) -> void:
	var h := group(p, pos, 0.3)
	for spec in [[0.0, 0.3], [0.75, 0.34], [1.45, 0.24]]:
		ring(h, spec[1], 0.018, Vector3(0, spec[0], 0), rust)
	for i in 8:
		var a := TAU * i / 8.0
		var d := Vector3(cos(a), 0, sin(a))
		Kit.beam(h, d * 0.3, d * 0.34 + Vector3(0, 0.75, 0), 0.012, rust, 5)
		Kit.beam(h, d * 0.34 + Vector3(0, 0.75, 0), d * 0.24 + Vector3(0, 1.45, 0), 0.012, rust, 5)
		Kit.beam(h, d * 0.24 + Vector3(0, 1.45, 0), Vector3(0, 1.75, 0), 0.012, rust, 5)
		Kit.beam(h, d * 0.3, Vector3.ZERO, 0.012, rust, 5)
	Kit.shape(h, lathe([[0.0, 0.0], [0.2, 0.0], [0.17, 0.1], [0.06, 0.17], [0.0, 0.18]], 14, 0.3), Vector3(0.02, 0.02, 0), canvas)   # a rag, no owner
	chain(h, Vector3(0, 1.76, 0), Vector3(0, up, 0))
	Kit.bake(h)


## There will be no one at it later.
func _wheel(p: Node3D, pos: Vector3) -> void:
	var h := group(p, pos)
	for z in [-0.42, 0.18]:
		Kit.box(h, Vector3(0.24, 1.05, 0.12), Vector3(0, 0.52, z), dark)
		Kit.box(h, Vector3(0.7, 0.1, 0.18), Vector3(0, 0.05, z), dark)
	Kit.cyl(h, 0.13, 0.13, 0.5, Vector3(0, 0.98, -0.12), wood, Vector3(90, 0, 0), 14)
	for i in 6:
		ring(h, 0.145, 0.016, Vector3(0, 0.98, -0.3 + i * 0.07), rope, Vector3(90, 0, 0))
	Kit.bake(h)
	wheel = group(h, Vector3(0, 0.98, 0.32))
	for rad in [0.56, 0.44]:
		ring(wheel, rad, 0.034, Vector3.ZERO, dark, Vector3(90, 0, 0))
	Kit.cyl(wheel, 0.1, 0.1, 0.12, Vector3.ZERO, iron, Vector3(90, 0, 0), 14)
	for i in 8:
		var a := TAU * i / 8.0
		var d := Vector3(cos(a), sin(a), 0)
		Kit.beam(wheel, d * 0.08, d * 0.62, 0.022, dark, 7)
		Kit.beam(wheel, d * 0.62, d * 0.8, 0.03, wood, 8)
	Kit.bake(wheel)


func fish(p: Node3D, a: Vector3, b: Vector3, n: int) -> void:
	Kit.beam(p, a, b, 0.009, rope, 4)
	for i in n:
		var q := a.lerp(b, (i + 0.5) / n)
		var m := Kit.ball(p, 0.05, q - Vector3(0, 0.17, 0), bone, Vector3(0.45, 3.0, 1.0))
		m.rotation_degrees = Vector3(r.randf_range(-10, 10), r.randf() * 90.0, 0)
		Kit.box(p, Vector3(0.01, 0.07, 0.1), q - Vector3(0, 0.33, 0), bone, Vector3(0, m.rotation_degrees.y, 0))


func chest(p: Node3D, pos: Vector3, yaw: float) -> void:
	var h := group(p, pos, yaw)
	Kit.box(h, Vector3(0.8, 0.34, 0.46), Vector3(0, 0.17, 0), wood)
	Kit.cyl(h, 0.23, 0.23, 0.8, Vector3(0, 0.34, 0), wood, Vector3(0, 0, 90), 16)
	for x in [-0.33, 0.0, 0.33]:
		ring(h, 0.235, 0.012, Vector3(x, 0.34, 0), iron, Vector3(0, 0, 90))
		Kit.box(h, Vector3(0.05, 0.34, 0.48), Vector3(x, 0.17, 0), iron)
	Kit.box(h, Vector3(0.12, 0.14, 0.03), Vector3(0, 0.32, 0.24), iron)
	Kit.bake(h)


# ---------------- the deck ----------------
func deck(ship: Node3D, aft: Node3D, fore: Node3D) -> void:
	var a := group(aft, Vector3.ZERO)
	var f := group(fore, Vector3.ZERO)
	block(aft, Vector3(0.02, 0, -1.2))
	_wheel(aft, Vector3(0, 2.3, -7.6))
	# rope on pins all along both rails
	for s in [-1.0, 1.0]:
		var z := -5.2
		while z < 7.0:
			var x: float = s * (Ship.half_width(z) - 0.2)
			if not (s < 0 and absf(z - 0.5) < 0.6):
				hank(a if z < Ship.BREAK_Z else f, Vector3(x, Ship.rail_y(z) - 0.04, z), -s)
			z += 0.62
	# port, by the stairs: cargo under a net, sacks, the crate someone is sitting on
	for spec in [[Vector3(-2.95, 0, -2.75), 0.72, 0.1], [Vector3(-2.3, 0, -2.9), 0.5, -0.3], [Vector3(-2.95, 0.72, -2.75), 0.5, 0.5]]:
		Ship.crate(aft, spec[0], spec[1], spec[2])
	Ship.crate(aft, Vector3(-2.72, 0, -1.55), 0.52, 0.25)
	for spec in [[Vector3(-3.15, 0, -2.05), 1.0, false], [Vector3(-2.98, 0, -0.95), 1.05, false], [Vector3(-2.6, 0, -0.72), 0.9, true]]:
		sack(a, spec[0], spec[1], spec[2])
	Kit.shape(a, drape(1.5, 1.35, func(x, z): return 1.25 if absf(x + 0.06) < 0.27 and absf(z) < 0.27 else (0.74 if x < 0.32 and absf(z) < 0.38 else (0.5 if x > 0.3 and x < 0.86 and absf(z + 0.13) < 0.27 else 0.02)), 9.0), Vector3(-2.88, 0, -2.75), net_m)
	# port waist: barrels, a scuttled bucket, coils under the shrouds
	for spec in [[Vector3(-2.95, 0, 1.5), 0.3], [Vector3(-2.3, 0, 1.75), 1.3]]:
		Ship.barrel(aft, spec[0], spec[1])
	Ship.barrel(fore, Vector3(-2.9, 0, 2.6), 0.6)
	Ship.barrel(fore, Vector3(-2.35, 0.0, 3.0), 0.5, true)
	bucket(a, Vector3(-1.75, 0, 1.55))
	coil(a, Vector3(-2.1, 0, -0.15), 0.25, 5)
	# starboard: the hauled rope runs down here, a brazier for the watch, more cargo
	coil(a, Vector3(2.35, 0, -2.25), 0.27, 6)
	brazier(aft, Vector3(2.75, 0, -0.75))
	Ship.crate(aft, Vector3(2.95, 0, 0.35), 0.74, 0.2)
	Ship.crate(aft, Vector3(2.9, 0.74, 0.3), 0.5, 0.7)
	Ship.crate(aft, Vector3(2.85, 0, 1.25), 0.6, 0.1)
	sack(a, Vector3(2.9, 0.6, 1.25), 0.85, true)
	sack(a, Vector3(2.4, 0, 0.75), 0.9)
	for spec in [Vector3(2.95, 0, 2.7), Vector3(2.9, 0, 3.45), Vector3(2.35, 0, 3.15)]:
		Ship.barrel(fore, spec, r.randf() * TAU)
	Kit.shape(f, drape(1.5, 1.7, func(x, z): return 0.98 if x > -0.5 and absf(z) < 0.72 else 0.03), Vector3(2.75, 0, 3.08), canvas)
	bucket(f, Vector3(1.95, 0, 2.55), false)
	# against the aft castle: pikes, shields, the captain's sea chest
	for s in [-1.0, 1.0]:
		Kit.box(a, Vector3(1.0, 0.07, 0.1), Vector3(s * 1.25, 1.35, -5.68), dark)
		for i in 4:
			var x: float = s * (0.86 + i * 0.25)
			pike(a, Vector3(x, 0.02, -5.38), Vector3(x + r.randf_range(-0.03, 0.03), 1.95, -5.66))
	shield(aft, Vector3(-1.2, 0.52, -5.28), Vector3(-16, 8, 0))
	shield(aft, Vector3(1.45, 0.5, -5.24), Vector3(-18, -10, 0), 0.34)
	shield(aft, Vector3(0, 2.1, -5.74), Vector3.ZERO, 0.17)
	chest(aft, Vector3(-1.05, 0, -4.75), 0.35)
	Ship.barrel(aft, Vector3(1.55, 0, -4.7), 0.8)
	jug(a, Vector3(1.55, 0.92, -4.7))
	# forward: the boat, an anchor, spare spars and rolled sail
	boat(fore, Vector3(0.1, 0, 6.35), PI / 2)
	anchor(fore, Vector3(2.55, 0.0, 5.3), Vector3(12, 60, 14))
	coil(f, Vector3(1.75, 0, 5.2), 0.3, 7)
	coil(f, Vector3(-1.5, 0, 5.05), 0.25, 4)
	Ship.barrel(fore, Vector3(-2.75, 0, 5.2), 1.0)
	sack(f, Vector3(-2.55, 0, 4.6), 1.05)
	sack(f, Vector3(-2.95, 0, 4.25), 0.95)
	for i in 3:
		Kit.beam(f, Vector3(-3.05 + i * 0.14, 0.1 + (i % 2) * 0.12, 3.3), Vector3(-2.7 + i * 0.12, 0.1 + (i % 2) * 0.12, 6.9), 0.07, pale, 9)
	# overhead: fish drying, the cage, blocks and loose ends
	fish(f, Vector3(-3.0, 2.35, 4.2), Vector3(-1.2, 2.1, 7.2), 9)
	gibbet(fore, Vector3(-1.75, 2.3, 3.5), 9.0)
	for spec in [Vector3(-1.5, 3.0, 0.75), Vector3(1.7, 2.7, 0.6), Vector3(2.3, 3.3, 2.5), Vector3(-2.2, 3.5, -2.4), Vector3(1.0, 3.6, -3.6)]:
		var g := a if spec.z < Ship.BREAK_Z else f
		Kit.beam(g, spec, Vector3(spec.x * 0.45, 10.8, Ship.MAIN_Z), 0.012, rope, 4)
		Kit.ball(g, 0.075, spec, dark, Vector3(0.6, 1.2, 1))
		Kit.beam(g, spec - Vector3(0, 0.08, 0), Vector3(signf(spec.x) * (Ship.half_width(spec.z) - 0.18), Ship.rail_y(spec.z), spec.z + 0.35), 0.012, rope, 4)
	# straw, chips, puddles of tar trodden into the planks
	for i in 90:
		var z := r.randf_range(-5.2, 1.7)
		var x := r.randf_range(-0.95, 0.95) * Ship.half_width(z)
		Kit.box(a, Vector3(0.007, 0.004, r.randf_range(0.08, 0.24)), Vector3(x, 0.006, z), straw, Vector3(0, r.randf() * 360.0, 0))
	Kit.bake(a)
	Kit.bake(f)


func brazier(p: Node3D, pos: Vector3) -> void:
	var h := group(p, pos)
	Kit.shape(h, lathe([[0.0, 0.5], [0.14, 0.52], [0.23, 0.68], [0.25, 0.7], [0.21, 0.68], [0.12, 0.56], [0.0, 0.55]], 16), Vector3.ZERO, iron)
	for i in 3:
		var a := TAU * i / 3.0
		Kit.beam(h, Vector3(cos(a) * 0.17, 0.6, sin(a) * 0.17), Vector3(cos(a) * 0.27, 0, sin(a) * 0.27), 0.016, iron, 6)
	ring(h, 0.2, 0.011, Vector3(0, 0.25, 0), iron)
	for i in 14:
		Kit.ball(h, r.randf_range(0.03, 0.05), Vector3(r.randf_range(-0.13, 0.13), 0.62 + r.randf() * 0.04, r.randf_range(-0.13, 0.13)), tar)
	var hot := Kit.glow(Color(1.0, 0.24, 0.04), 3.2)
	for i in 9:
		Kit.ball(h, r.randf_range(0.018, 0.034), Vector3(r.randf_range(-0.11, 0.11), 0.65, r.randf_range(-0.11, 0.11)), hot)
	Kit.bake(h)
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 0.1
	m.direction = Vector3(0.3, 1, 0)
	m.spread = 22.0
	m.initial_velocity_min = 0.4
	m.initial_velocity_max = 1.1
	m.gravity = Vector3(0.5, 0.4, 0)
	Kit.particles(h, Vector3(0, 0.68, 0), 22, 1.3, m, Vector2(0.018, 0.018), null, true, Color(1.0, 0.4, 0.1))
	ship_lamp = Kit.lamp(h, Vector3(0, 0.95, 0), Color(1.0, 0.42, 0.16), 1.9, 5.0)


var ship_lamp: OmniLight3D


# ---------------- the hold ----------------
func hold(h: Node3D) -> void:
	var g := group(h, Vector3(0, -2.6, 0))
	# the cell: what a prisoner is allowed
	bucket(g, Vector3(-2.05, 0, -4.9))
	Kit.shape(g, lathe([[0.0, 0.0], [0.05, 0.0], [0.1, 0.055], [0.09, 0.055], [0.0, 0.015]], 14), Vector3(0.75, 0, -3.05), wood)
	jug(g, Vector3(0.98, 0, -3.2), 0.85)
	Kit.shape(g, drape(1.7, 0.95, func(x, z): return 0.04 + 0.05 * sin(x * 4.0) * cos(z * 5.0) + (0.1 if x > 0.5 else 0.0)), Vector3(1.55, 0, -4.7), canvas)
	for x in [-0.9, 0.9]:   # irons on the wall
		chain(g, Vector3(x, 1.75, -5.3), Vector3(x + 0.05, 1.05, -5.26))
		ring(g, 0.06, 0.011, Vector3(x + 0.05, 0.97, -5.26), rust, Vector3(70, 0, 0))
	chain(g, Vector3(-0.9, 0.05, -5.2), Vector3(-0.4, 0.02, -4.2), -0.02)
	for i in 5:   # someone counted days
		Kit.box(g, Vector3(0.012, 0.16, 0.01), Vector3(0.2 + i * 0.05, 1.2, -5.32), bone)
	Kit.box(g, Vector3(0.27, 0.012, 0.01), Vector3(0.3, 1.2, -5.315), bone, Vector3(0, 0, 24))
	# the gaolers' corner: an upturned barrel for a table, stools, a candle, dice
	var t := Vector3(-2.0, 0, -1.55)
	Ship.barrel(h, t + Vector3(0, -2.6, 0), 0.4)
	Kit.cyl(g, 0.42, 0.42, 0.04, t + Vector3(0, 0.95, 0), pale, Vector3.ZERO, 20)
	jug(g, t + Vector3(0.18, 0.97, -0.2))
	for q in [Vector3(-0.15, 0.97, 0.18), Vector3(0.26, 0.97, 0.14)]:
		Kit.cyl(g, 0.036, 0.032, 0.09, t + q + Vector3(0, 0.045, 0), dark, Vector3.ZERO, 12)
	for q in [Vector3(0.05, 0.985, 0.06), Vector3(0.11, 0.985, 0.1)]:
		Kit.box(g, Vector3.ONE * 0.022, t + q, bone, Vector3(0, r.randf() * 90.0, 0))
	Kit.cyl(g, 0.022, 0.026, 0.1, t + Vector3(-0.18, 1.02, -0.12), bone, Vector3.ZERO, 10)
	Kit.ball(g, 0.011, t + Vector3(-0.18, 1.1, -0.12), Kit.glow(Color(1.0, 0.62, 0.25), 9.0), Vector3(1, 2.2, 1))
	Kit.lamp(g, t + Vector3(-0.1, 1.2, -0.05), Color(1.0, 0.56, 0.24), 0.9, 2.8)
	for q in [Vector3(-2.2, 0, -0.75)]:
		Kit.cyl(g, 0.17, 0.17, 0.045, q + Vector3(0, 0.42, 0), wood, Vector3.ZERO, 16)
		for i in 3:
			var a := TAU * i / 3.0
			Kit.beam(g, q + Vector3(cos(a) * 0.1, 0.42, sin(a) * 0.1), q + Vector3(cos(a) * 0.17, 0, sin(a) * 0.17), 0.018, dark, 6)
	# stores along the starboard side and forward, behind the stairs
	for spec in [[Vector3(2.05, 0, -1.15), 1.0, false], [Vector3(1.85, 0.7, -1.9), 0.8, true]]:
		sack(g, spec[0], spec[1], spec[2])
	Ship.barrel(h, Vector3(-1.3, -2.6, 5.3), 0.2)
	Ship.barrel(h, Vector3(1.35, -2.6, 5.35), 1.1)
	coil(g, Vector3(1.25, 0, -0.35), 0.22, 5)
	# hung from the beams: onions, hams, tools, a hammock no one came back to
	for spec in [[Vector3(1.3, 2.3, -1.0), 7], [Vector3(1.55, 2.3, 0.05), 6]]:
		Kit.beam(g, spec[0], spec[0] - Vector3(0, 0.62, 0), 0.007, rope, 4)
		for i in spec[1]:
			var a: float = i * 2.3
			Kit.ball(g, 0.038, spec[0] + Vector3(cos(a) * 0.04, -0.2 - i * 0.065, sin(a) * 0.04), clay, Vector3(1, 0.9, 1))
	for spec in [Vector3(-1.15, 2.32, 0.05), Vector3(-1.35, 2.32, 1.1)]:
		Kit.beam(g, spec, spec - Vector3(0, 0.25, 0), 0.007, rope, 4)
		Kit.ball(g, 0.1, spec - Vector3(0, 0.42, 0), clay, Vector3(0.9, 1.7, 0.75))
		Kit.beam(g, spec - Vector3(0, 0.55, 0), spec - Vector3(0, 0.66, 0), 0.014, clay, 6)
	for i in 3:   # boots left standing by the bunks
		var b := Vector3(-1.42 + r.randf() * 0.06, 0, 0.7 + i * 1.6)
		for e in [-0.06, 0.07]:
			Kit.box(g, Vector3(0.22, 0.07, 0.08), b + Vector3(0.04, 0.035, e), tar)
			Kit.cyl(g, 0.05, 0.045, 0.2, b + Vector3(-0.03, 0.15, e), tar, Vector3.ZERO, 10)
	Kit.bake(g)
