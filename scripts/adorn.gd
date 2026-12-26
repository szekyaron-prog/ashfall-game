class_name Adorn
## Things on someone's body that are made here and not worn from a file: a character entry names them in
## "adorn" ("brow_chain", "wings"). HeroModel.dress_as puts them on.

const GOLD := Color(0.2, 0.17, 0.13)


static func put(h: HeroModel, what: Array) -> void:
	for id in what:
		match id:
			"brow_chain": _brow_chain(_on(h, "Head"))
			"wings": _wings(_on(h, "Spine2"))


## A holder that follows a bone but hangs upright, in metres, as the body stands at rest.
static func _on(h: HeroModel, bone: String) -> Node3D:
	var b := BoneAttachment3D.new()
	b.name = "Adorn" + bone
	h.skeleton.add_child(b)
	b.bone_name = People.P + bone
	var n := Node3D.new()
	b.add_child(n)
	var rest := h.skeleton.get_bone_global_rest(h.skeleton.find_bone(People.P + bone))
	n.transform = Transform3D(rest.basis.inverse().orthonormalized(), Vector3.ZERO)
	return n


## A fine chain round the head, under the hair, with a dark stone on the forehead.
static func _brow_chain(n: Node3D) -> void:
	var metal := Kit.mat(GOLD, 0.35, 0.9)
	var last := Vector3.ZERO
	for i in 25:
		var a := lerpf(-1.75, 1.75, i / 24.0)
		var p := Vector3(sin(a) * 0.0775, 0.164 + 0.006 * absf(sin(a)) - 0.012 * exp(-a * a * 10.0), 0.008 + cos(a) * 0.098)
		if i > 0:
			Kit.beam(n, last, p, 0.0011, metal, 5)
		last = p
	var stone := Kit.mat(Color(0.03, 0.004, 0.016), 0.08, 0.2)
	Kit.ball(n, 0.0065, Vector3(0, 0.144, 0.108), stone, Vector3(0.75, 1.25, 0.55))
	for k in [-1.0, 1.0]:
		Kit.ball(n, 0.0032, Vector3(0.026 * k, 0.161, 0.103), stone, Vector3(0.8, 1.2, 0.6))


# ---------------- wings ----------------
## Where the bones of a wing end, seen from between the shoulders: out, up, back.
const WRIST := Vector3(0.42, 0.62, -0.3)
const TIPS := [Vector3(1.3, 0.95, -0.42), Vector3(1.42, 0.25, -0.5), Vector3(1.08, -0.42, -0.46), Vector3(0.55, -0.72, -0.34), Vector3(0.1, -0.42, -0.16)]


static func _wings(n: Node3D) -> void:
	for side in [-1.0, 1.0]:
		var hinge := Node3D.new()
		hinge.position = Vector3(0.05 * side, 0.02, -0.1)
		n.add_child(hinge)
		_wing(hinge, side)
		var tw := hinge.create_tween().set_loops()
		tw.tween_property(hinge, "rotation:y", 0.16 * side, 2.6).set_trans(Tween.TRANS_SINE)
		tw.tween_property(hinge, "rotation:y", -0.1 * side, 3.2).set_trans(Tween.TRANS_SINE)


static func _wing(n: Node3D, side: float) -> void:
	var at := func(p: Vector3) -> Vector3: return Vector3(p.x * side, p.y, p.z)
	var bone := Kit.mat(Color(0.035, 0.022, 0.032), 0.5)
	var skin := Kit.mat(Color(0.05, 0.02, 0.04), 0.55, 0.0, "grain_n", 3.0)
	skin.cull_mode = BaseMaterial3D.CULL_DISABLED
	skin.backlight_enabled = true
	skin.backlight = Color(0.12, 0.02, 0.09)
	Kit.beam(n, Vector3.ZERO, at.call(WRIST), 0.024, bone, 8)
	Kit.beam(n, at.call(WRIST), at.call(WRIST + Vector3(0.02, 0.13, 0.05)), 0.009, bone, 6)      # the claw
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f in TIPS.size():
		var fingers := 9
		for i in fingers:      # each finger bends a little
			Kit.beam(n, at.call(_finger(f, i / float(fingers))), at.call(_finger(f, (i + 1) / float(fingers))), lerpf(0.013, 0.003, i / float(fingers)), bone, 6)
		if f == 0:
			continue
		var rows := 12
		var cols := 10
		var grid := []
		for i in rows + 1:
			for j in cols + 1:
				var t := i / float(rows)
				var u := j / float(cols)
				var reach := t * (1.0 - 0.24 * sin(u * PI))      # the edge hangs in between the fingers
				var p := _finger(f - 1, reach).lerp(_finger(f, reach), u)
				p.z -= 0.07 * sin(u * PI) * t
				grid.append(at.call(p))
		for i in rows:
			for j in cols:
				var a := i * (cols + 1) + j
				for k in [a, a + 1, a + cols + 1, a + 1, a + cols + 2, a + cols + 1]:
					st.set_uv(Vector2(grid[k].x, grid[k].y))
					st.add_vertex(grid[k])
	st.index()
	st.generate_normals()
	st.generate_tangents()
	Kit.shape(n, st.commit(), Vector3.ZERO, skin)


static func _finger(f: int, t: float) -> Vector3:
	var end: Vector3 = TIPS[f]
	return WRIST.lerp(end, t) + Vector3(0.1, 0.09, 0.0) * sin(t * PI) * (1.0 - f * 0.22)
