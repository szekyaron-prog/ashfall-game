extends Node3D
## The valley under the den: the stream, the mill with its turning wheel, and the first roofs of
## the village. Seen once, from the hillside, when the opening ends.

var wheel: Node3D
var n := FastNoiseLite.new()
var rng := RandomNumberGenerator.new()


static func bed(z: float) -> float:
	return 2.2 * sin(z * 0.13) - 0.6


func height(x: float, z: float) -> float:
	var h := lerpf(8.0, 0.0, smoothstep(1.0, -27.0, z)) + n.get_noise_2d(x, z) * 0.9
	h += smoothstep(15.0, 46.0, absf(x)) * 15.0 + smoothstep(-62.0, -95.0, z) * 16.0
	return h - 1.1 * exp(-pow((x - bed(z)) / 1.7, 2.0))


func build(land: Wilds) -> void:
	n.seed = 21
	n.frequency = 0.05
	rng.seed = 5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz in 66:
		for ix in 61:
			var x := (ix - 30) * 2.0
			var z := 8.0 - iz * 1.6
			st.set_uv(Vector2(x, z) * 0.2)
			st.add_vertex(Vector3(x, height(x, z), z))
	for iz in 65:
		for ix in 60:
			var a := iz * 61 + ix
			for k in [a, a + 61, a + 1, a + 1, a + 61, a + 62]:
				st.add_index(k)
	st.generate_normals()
	st.generate_tangents()
	Kit.shape(self, st.commit(), Vector3.ZERO, Kit.surface("litter", 0.3, Color(0.42, 0.42, 0.36), 0.35))
	_stream()
	_mill(Vector3(bed(-27.0), 0, -27.0))
	var i := 0
	for q in [Vector3(-9, 0, -43), Vector3(8, 0, -45), Vector3(-15, 0, -52), Vector3(1.5, 0, -54), Vector3(14, 0, -56), Vector3(-5, 0, -62)]:
		_house(q, rng.randf_range(-0.6, 0.6) + PI, rng.randf_range(0.9, 1.15), i % 3 != 2)
		i += 1
	_church(Vector3(6.5, 0, -66))
	# lanterns on tall posts, a line nobody crosses after dark
	for k in 9:
		var x := -20.0 + k * 5.0
		if absf(x - bed(-36.0)) < 2.4:
			continue
		var y := height(x, -36.0)
		var wood := Kit.mat(Color(0.07, 0.055, 0.045), 0.9)
		Kit.cyl(self, 0.06, 0.09, 3.0, Vector3(x, y + 1.4, -36.0), wood, Vector3(0, 0, rng.randf_range(-4, 4)), 6)
		Kit.box(self, Vector3(0.2, 0.3, 0.2), Vector3(x, y + 2.95, -36.0), Kit.glow(Color(1.0, 0.5, 0.16), 3.0))
		if k % 2 == 0:
			Kit.lamp(self, Vector3(x, y + 2.8, -35.6), Color(1.0, 0.55, 0.22), 1.6, 8.0)
	for k in 210:
		var p := Vector2(rng.randf_range(-46, 46), rng.randf_range(-88, 2))
		if absf(p.x) < 13.0 + 9.0 * smoothstep(-30.0, -45.0, p.y) and p.y > -72.0:
			continue
		land.plant(self, ["fir_a", "fir_b", "fir_c", "dead_tree"][rng.randi() % 4], Vector3(p.x, height(p.x, p.y) - 0.3, p.y), rng.randf() * TAU, rng.randf_range(0.8, 1.25))
	for k in 60:
		var z := rng.randf_range(-24, 1)
		var x := bed(z) + rng.randf_range(1.8, 9.0) * (1 if k % 2 else -1)
		land.plant(self, ["fern", "grass", "bush"][k % 3], Vector3(x, height(x, z) - 0.03, z), rng.randf() * TAU, rng.randf_range(0.7, 1.2))


func _stream() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 81:
		var z := 6.0 - i * 1.0
		for s in [-1.0, 1.0]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(s, z))
			st.add_vertex(Vector3(bed(z) + s * 1.35, lerpf(8.0, 0.0, smoothstep(1.0, -27.0, z)) - 0.62 + n.get_noise_2d(bed(z), z) * 0.9, z))
	for i in 80:
		for k in [0, 2, 1, 1, 2, 3]:
			st.add_index(i * 2 + k)
	var w := Kit.sea(self, Vector2(2, 2), Vector3.ZERO)
	w.mesh = st.commit()
	var m := w.material_override as ShaderMaterial
	m.set_shader_parameter("swell", 0.0)
	m.set_shader_parameter("foam_amount", 0.0)
	m.set_shader_parameter("pool", 1.0)


## A gabled roof along X: w wide, d deep, h high, sitting on y = 0.
func _roof(parent: Node3D, w: float, d: float, h: float, y: float, m: Material) -> void:
	var pr := PrismMesh.new()
	pr.size = Vector3(d, h, w)
	Kit.shape(parent, pr, Vector3(0, y + h / 2.0, 0), m, Vector3(0, 90, 0))


func _walls(h: Node3D, w: float, d: float, t: float) -> void:
	Kit.box(h, Vector3(w, 1.4, d), Vector3(0, 0.1, 0), Kit.surface("rock", 0.5, Color(0.4, 0.4, 0.38)))
	Kit.box(h, Vector3(w * 0.97, t, d * 0.97), Vector3(0, 0.8 + t / 2.0, 0), Kit.mat(Color(0.2, 0.18, 0.15), 0.95, 0.0, "rock_n", 0.6))
	var beam := Kit.mat(Color(0.045, 0.034, 0.027), 0.9)
	for x in [-0.49, -0.16, 0.16, 0.49]:
		for s in [-1, 1]:
			Kit.box(h, Vector3(0.14, t, 0.08), Vector3(x * w, 0.8 + t / 2.0, s * d * 0.49), beam)
	for s in [-1, 1]:
		Kit.box(h, Vector3(w, 0.14, 0.09), Vector3(0, 0.8 + t * 0.55, s * d * 0.49), beam)


func _house(at: Vector3, yaw: float, k: float, lit: bool) -> void:
	var h := Node3D.new()
	add_child(h)
	h.position = Vector3(at.x, height(at.x, at.z), at.z)
	h.rotation.y = yaw
	h.scale = Vector3.ONE * k
	_walls(h, 6.0, 4.2, 2.1)
	_roof(h, 6.9, 5.4, 3.0, 2.8, Kit.mat(Color(0.075, 0.066, 0.05), 1.0, 0.0, "grain_n", 1.4))
	Kit.box(h, Vector3(0.7, 3.4, 0.7), Vector3(2.0, 4.6, 0.4), Kit.surface("rock", 0.5, Color(0.3, 0.3, 0.29)))
	Kit.bake(h)
	Kit.box(h, Vector3(0.95, 1.8, 0.1), Vector3(0.0, 1.2, -2.08), Kit.mat(Color(0.05, 0.036, 0.026), 0.9))
	for x in [-1.9, 1.9]:
		Kit.box(h, Vector3(0.6, 0.65, 0.08), Vector3(x, 1.8, -2.1), Kit.glow(Color(1.0, 0.48, 0.14), 1.7) if lit else Kit.mat(Color(0.02, 0.02, 0.02)))
		Kit.box(h, Vector3(0.05, 0.65, 0.1), Vector3(x, 1.8, -2.12), Kit.mat(Color(0.03, 0.02, 0.02)))
	if lit:
		Mood.smoke(h, Vector3(2.0, 6.6, 0.4), 16, 1.3, Vector3(0.15, 0.1, 0.15), Color(0.2, 0.21, 0.22, 0.2), 0.7, 6.0).preprocess = 6.0


func _church(at: Vector3) -> void:
	var h := Node3D.new()
	add_child(h)
	h.position = Vector3(at.x, height(at.x, at.z), at.z)
	h.rotation.y = PI + 0.2
	var stone := Kit.surface("rock", 0.4, Color(0.34, 0.34, 0.33))
	Kit.box(h, Vector3(3.4, 11.0, 3.4), Vector3(0, 5.0, 0), stone)
	var cap := CylinderMesh.new()
	cap.top_radius = 0.0
	cap.bottom_radius = 2.8
	cap.height = 5.5
	cap.radial_segments = 4
	Kit.shape(h, cap, Vector3(0, 13.2, 0), Kit.mat(Color(0.06, 0.055, 0.05), 0.9), Vector3(0, 45, 0))
	Kit.box(h, Vector3(1.3, 1.9, 0.1), Vector3(0, 8.8, -1.72), Kit.mat(Color(0.01, 0.01, 0.01)))


func _mill(at: Vector3) -> void:
	var y := height(at.x + 5.0, at.z)
	var h := Node3D.new()
	add_child(h)
	h.position = Vector3(at.x + 5.2, y, at.z)
	h.rotation.y = PI
	_walls(h, 6.2, 5.4, 3.4)
	_roof(h, 7.2, 6.8, 3.8, 4.1, Kit.mat(Color(0.08, 0.07, 0.052), 1.0, 0.0, "grain_n", 1.4))
	for x in [-1.7, 1.5]:
		Kit.box(h, Vector3(0.6, 0.75, 0.1), Vector3(x, 2.4, -2.68), Kit.glow(Color(1.0, 0.48, 0.14), 1.9))
	Kit.box(h, Vector3(0.6, 0.75, 0.1), Vector3(-0.2, 2.4, 2.68), Kit.glow(Color(1.0, 0.48, 0.14), 1.9))
	Kit.lamp(self, h.position + Vector3(-0.2, 2.4, 3.6), Color(1.0, 0.55, 0.22), 2.2, 9.0)
	# the wheel
	wheel = Node3D.new()
	add_child(wheel)
	wheel.position = Vector3(at.x + 0.7, 1.75, at.z)
	var wood := Kit.mat(Color(0.075, 0.055, 0.04), 0.55, 0.0, "grain_n", 1.0)
	Kit.cyl(wheel, 0.16, 0.16, 2.4, Vector3(0.6, 0, 0), wood, Vector3(0, 0, 90), 10)
	for i in 14:
		var a := TAU * i / 14.0
		var b := TAU * (i + 1) / 14.0
		var o := Vector3(0, cos(a), sin(a))
		var p := Vector3(0, cos(b), sin(b))
		for x in [-0.55, 0.55]:
			Kit.beam(wheel, Vector3(x, 0, 0) + o * 2.25, Vector3(x, 0, 0) + p * 2.25, 0.085, wood)
			if i % 2 == 0:
				Kit.beam(wheel, Vector3(x, 0, 0), Vector3(x, 0, 0) + o * 2.25, 0.06, wood)
		Kit.box(wheel, Vector3(1.15, 0.5, 0.05), o * 2.3, wood, Vector3(rad_to_deg(a), 0, 0))


	Kit.bake(wheel)


var spin := 0.0

func _process(dt: float) -> void:
	spin = move_toward(spin, 0.55, dt * 0.13)
	if wheel:
		wheel.rotation.x -= spin * dt
