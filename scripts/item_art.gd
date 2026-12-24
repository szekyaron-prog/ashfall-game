class_name ItemArt
extends Node
## Takes the pictures of things for the pack: each is a small 3D model, photographed once and remembered.
## get_icon() gives null until the picture is ready.

const SIZE := 256
static var _done := {}          # id -> Texture2D, kept for the whole game

var view: SubViewport
var stand: Node3D
var _want := []
var _busy := false


func _ready() -> void:
	view = SubViewport.new()
	view.size = Vector2i(SIZE, SIZE)
	view.transparent_bg = true
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(view)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 1.0
	cam.near = 0.01
	cam.position = Vector3(0, 0, 5)
	view.add_child(cam)
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.5, 0.5, 0.56)
	e.ambient_light_energy = 0.7
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.25
	var we := WorldEnvironment.new()
	we.environment = e
	view.add_child(we)
	for l in [[Vector3(-2, 3, 3), Color(1.0, 0.9, 0.76), 2.4], [Vector3(3, 0.5, 1.2), Color(0.45, 0.6, 0.9), 1.1], [Vector3(1, -2, 2), Color(1.0, 0.6, 0.35), 0.5]]:
		var d := DirectionalLight3D.new()
		d.light_color = l[1]
		d.light_energy = l[2]
		view.add_child(d)
		d.look_at_from_position(l[0], Vector3.ZERO)


func get_icon(id: String) -> Texture2D:
	if id == "":
		return null
	if not _done.has(id) and not id in _want:
		_want.append(id)
		_work()
	return _done.get(id)


func _work() -> void:
	if _busy:
		return
	_busy = true
	while not _want.is_empty():
		var id: String = _want[0]
		stand = Node3D.new()
		view.add_child(stand)
		_model(id, Items.info(id))
		view.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		if not is_inside_tree():
			return
		var img := view.get_texture().get_image()
		if img and not img.is_empty():
			img.generate_mipmaps()
			_done[id] = ImageTexture.create_from_image(img)
		stand.free()
		_want.pop_front()
	_busy = false


## Puts a model in front of the camera, turned and sized to fill the picture.
func _model(id: String, o: Dictionary) -> void:
	var n := Node3D.new()
	stand.add_child(n)
	var col := Color.html(o.get("color", "#7a6a58"))
	var turn := Vector3(0.25, -0.5, 0)
	match String(o.get("look", "sack")):
		"weapon":
			var path := HeroModel.weapon_for(id)
			if path == "":
				_sack(n, col)
			else:
				var w: Node3D = (load(path) as PackedScene).instantiate()
				n.add_child(w)
				var s := Kit.bounds(w).size
				# lay the long side up the picture, the flat side to the eye
				var b := Basis.IDENTITY
				if s.x >= s.y and s.x >= s.z:
					b = Basis(Vector3.BACK, PI / 2.0)
				elif s.z >= s.y:
					b = Basis(Vector3.RIGHT, -PI / 2.0)
				w.transform = Transform3D(b) * w.transform
				var s2 := Kit.bounds(w).size
				if s2.z > s2.x:
					w.transform = Transform3D(Basis(Vector3.UP, PI / 2.0)) * w.transform
				if Kit.bounds(w).get_center().y < 0.0:
					w.transform = Transform3D(Basis(Vector3.BACK, PI)) * w.transform
				var wide := Kit.bounds(w).size
				if wide.x < wide.y * 0.3:   # a long blade would be a hair on so small a picture
					w.transform = Transform3D(Basis.from_scale(Vector3(minf(1.9, wide.y * 0.3 / wide.x), 1.0, 1.0))) * w.transform
				turn = Vector3(0, -0.35, -0.72)
		"bottle": _bottle(n, col)
		"flask": _flask(n, col)
		"key": _key(n, col)
		"letter": _letter(n, col)
		"scroll":
			_scroll(n, col)
			turn = Vector3(0.2, 0.3, -0.5)
		"tunic":
			n.add_child(HeroModel.garment("ragged"))
			turn = Vector3(0, 0.35, 0)
		"garment":
			turn = _garment(n, o)
		"coins": _coins(n, col)
		"ring", "locket": _ring(n, col, o["look"] == "locket")
		"claw": _claw(n, col)
		"pelt":
			_pelt(n, col)
			turn = Vector3(0.45, 0.55, 0.12)
		"mug": _mug(n, col)
		"kit": _kit(n, col)
		"feather": _feather(n, col)
		"spoon": _spoon(n, col)
		"candle": _candle(n, col)
		"biscuit":
			Kit.cyl(n, 0.5, 0.5, 0.13, Vector3.ZERO, Kit.mat(col, 0.95, 0.0, "rock_n", 1.2), Vector3(90, 0, 0), 28)
			for q in [[0, 0], [0.22, 0.1], [-0.2, 0.14], [0.08, -0.25], [-0.12, -0.2], [0.02, 0.3]]:
				Kit.cyl(n, 0.025, 0.025, 0.02, Vector3(q[0], q[1], 0.07), Kit.mat(col.darkened(0.65), 1.0), Vector3(90, 0, 0), 8)
		"cloak":
			_cloak(n, col)
			turn = Vector3(0.1, -0.3, 0)
		"nail": _nail(n, col)
		"pie":
			_pie(n, col)
			turn = Vector3(0.6, 0.7, 0)
		"loaf":
			Kit.ball(n, 0.5, Vector3.ZERO, Kit.mat(col, 0.85, 0.0, "grain_n", 2.0), Vector3(1.25, 0.72, 1.0))
		_: _sack(n, col)
	n.rotation = turn
	var box := Kit.bounds(n)
	var k := 0.95 / maxf(0.001, maxf(box.size.x, box.size.y))
	stand.scale = Vector3.ONE * k
	stand.position = -box.get_center() * k


## A turned shape from a profile of [radius, height]. folds > 0 makes it hang like cloth.
static func turned(pts: Array, folds: int = 0, deep: float = 0.0, seg: int = 48) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in pts.size():
		var low: float = float(j) / (pts.size() - 1)
		for i in seg + 1:
			var a := TAU * i / seg
			var r: float = pts[j][0]
			if folds > 0:
				r *= 1.0 + deep * low * (0.6 * sin(a * folds) + 0.4 * sin(a * folds * 1.7 + 1.0))
			st.set_uv(Vector2(float(i) / seg * 3.0, low * 3.0))
			st.add_vertex(Vector3(sin(a) * r, pts[j][1], cos(a) * r))
	for j in pts.size() - 1:
		for i in seg:
			var q := j * (seg + 1) + i
			for v in [q, q + 1, q + seg + 1, q + 1, q + seg + 2, q + seg + 1]:
				st.add_index(v)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


static func _two_sided(m: StandardMaterial3D) -> StandardMaterial3D:
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _bottle(n: Node3D, col: Color) -> void:
	var glass := StandardMaterial3D.new()
	glass.albedo_color = col
	glass.roughness = 0.12
	glass.metallic_specular = 0.8
	glass.rim_enabled = true
	glass.rim = 0.7
	glass.emission_enabled = true
	glass.emission = col.darkened(0.45)
	_two_sided(glass)
	Kit.shape(n, turned([[0.0, 1.32], [0.13, 1.32], [0.13, 1.0], [0.16, 0.92], [0.36, 0.72], [0.42, 0.52], [0.42, 0.14], [0.36, 0.02], [0.0, 0.0]]), Vector3.ZERO, glass)
	Kit.cyl(n, 0.12, 0.1, 0.22, Vector3(0, 1.4, 0), Kit.mat(Color(0.42, 0.3, 0.18), 0.9))
	Kit.cyl(n, 0.155, 0.155, 0.08, Vector3(0, 1.2, 0), Kit.mat(Color(0.3, 0.05, 0.04), 0.45))
	Kit.cyl(n, 0.15, 0.15, 0.05, Vector3(0, 1.02, 0), Kit.mat(Color(0.45, 0.36, 0.22), 0.95))


func _flask(n: Node3D, col: Color) -> void:
	var tin := Kit.mat(col.lerp(Color(0.4, 0.36, 0.3), 0.55), 0.4, 0.75, "grain_n", 2.0)
	var b := Kit.shape(n, turned([[0.0, 1.05], [0.1, 1.05], [0.1, 0.9], [0.2, 0.82], [0.42, 0.62], [0.46, 0.4], [0.42, 0.18], [0.3, 0.04], [0.0, 0.0]]), Vector3.ZERO, _two_sided(tin))
	b.scale = Vector3(1.0, 1.0, 0.6)
	Kit.cyl(n, 0.1, 0.09, 0.16, Vector3(0, 1.12, 0), Kit.mat(Color(0.4, 0.28, 0.16), 0.9))
	var strap := Kit.mat(Color(0.16, 0.09, 0.05), 0.8)
	for s in [-1.0, 1.0]:
		Kit.beam(n, Vector3(0.12 * s, 0.94, 0), Vector3(0.45 * s, 0.6, 0), 0.03, strap)
		Kit.beam(n, Vector3(0.45 * s, 0.6, 0), Vector3(0.36 * s, 0.14, 0.02), 0.03, strap)


func _key(n: Node3D, col: Color) -> void:
	var brass := Kit.mat(col, 0.35, 0.85, "grain_n", 3.0)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.16
	ring.outer_radius = 0.27
	Kit.shape(n, ring, Vector3(0, 0.95, 0), brass, Vector3(90, 0, 0))
	Kit.cyl(n, 0.055, 0.055, 0.95, Vector3(0, 0.25, 0), brass)
	Kit.cyl(n, 0.09, 0.09, 0.07, Vector3(0, 0.66, 0), brass)
	Kit.box(n, Vector3(0.2, 0.09, 0.06), Vector3(0.13, -0.12, 0), brass)
	Kit.box(n, Vector3(0.26, 0.09, 0.06), Vector3(0.16, 0.04, 0), brass)
	n.rotation.z = 0.5


func _letter(n: Node3D, col: Color) -> void:
	var paper := Kit.mat(col, 0.95, 0.0, "grain_n", 1.5)
	Kit.box(n, Vector3(1.25, 0.86, 0.035), Vector3.ZERO, paper)
	for s in [-1.0, 1.0]:   # the folded flaps
		Kit.beam(n, Vector3(0.62 * s, 0.42, 0.022), Vector3(0, -0.02, 0.03), 0.008, Kit.mat(col.darkened(0.45), 0.95))
		Kit.beam(n, Vector3(0.62 * s, -0.42, 0.022), Vector3(0, -0.02, 0.03), 0.006, Kit.mat(col.darkened(0.35), 0.95))
	var wax := Kit.mat(Color(0.4, 0.03, 0.03), 0.3)
	Kit.ball(n, 0.15, Vector3(0, -0.02, 0.03), wax, Vector3(1.0, 0.95, 0.3))
	Kit.ball(n, 0.09, Vector3(0, -0.02, 0.06), Kit.mat(Color(0.3, 0.02, 0.02), 0.35), Vector3(1.0, 1.0, 0.25))


func _cloak(n: Node3D, col: Color) -> void:
	var wool := _two_sided(Kit.mat(col, 0.95, 0.0, "grain_n", 3.0))
	Kit.shape(n, turned([[0.1, 1.62], [0.2, 1.55], [0.23, 1.42], [0.19, 1.3], [0.38, 1.2], [0.47, 0.95], [0.52, 0.6], [0.58, 0.25], [0.62, 0.0]], 7, 0.16), Vector3.ZERO, wool)
	Kit.ball(n, 0.05, Vector3(0, 1.26, 0.25), Kit.mat(Color(0.5, 0.42, 0.28), 0.35, 0.8))


func _nail(n: Node3D, col: Color) -> void:
	var iron := Kit.mat(col, 0.4, 0.8, "rock_n", 1.0)
	Kit.cyl(n, 0.05, 0.045, 0.6, Vector3(0, 0.7, 0), iron, Vector3.ZERO, 4)
	Kit.cyl(n, 0.045, 0.008, 0.55, Vector3(0.1, 0.17, 0), iron, Vector3(0, 0, 22), 4)
	Kit.cyl(n, 0.13, 0.11, 0.06, Vector3(0, 1.02, 0), iron, Vector3(0, 0, 6), 7)
	n.rotation.z = -0.5


func _pie(n: Node3D, col: Color) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := 0.42
	var tip := Vector3(0, 0, -0.6)
	var l := Vector3(-sin(a), 0, cos(a) - 0.6)
	var r := Vector3(sin(a), 0, cos(a) - 0.6)
	var up := Vector3(0, 0.3, 0)
	for q in [[tip + up, r + up, l + up], [tip, l, l + up], [tip, l + up, tip + up], [r, tip, tip + up], [r, tip + up, r + up], [l, r, r + up], [l, r + up, l + up]]:
		st.set_smooth_group(-1)
		for v in q:
			st.set_uv(Vector2(v.x + v.y, v.z))
			st.add_vertex(v)
	st.generate_normals()
	Kit.shape(n, st.commit(), Vector3.ZERO, _two_sided(Kit.mat(Color(0.72, 0.55, 0.26), 0.55)))
	var crust := Kit.mat(col, 0.8, 0.0, "grain_n", 2.0)
	Kit.beam(n, l + up * 0.8, r + up * 0.8, 0.13, crust, 10)
	for i in 3:   # strips of pastry
		var t := 0.3 + i * 0.25
		Kit.beam(n, tip.lerp(l, t) + up * 1.05, tip.lerp(r, t) + up * 1.05, 0.045, crust, 6)


func _sack(n: Node3D, col: Color) -> void:
	Kit.shape(n, turned([[0.2, 1.0], [0.13, 0.86], [0.3, 0.72], [0.46, 0.45], [0.46, 0.2], [0.32, 0.02], [0.0, 0.0]], 6, 0.08), Vector3.ZERO, _two_sided(Kit.mat(col, 0.95, 0.0, "grain_n", 3.0)))
	Kit.cyl(n, 0.15, 0.15, 0.06, Vector3(0, 0.86, 0), Kit.mat(Color(0.3, 0.22, 0.12), 0.95))


## Clothes and armor as they are worn, with nobody in them. Returns how to turn them for the picture.
func _garment(n: Node3D, o: Dictionary) -> Vector3:
	n.add_child(HeroModel.garment(o.get("pic", o["wear"])))
	match String(o.get("slot", "")):
		"hands":   # one of the two is enough, fingers down
			_one_side(n)
			n.get_child(0).rotation = Vector3(0, 0, -PI / 2.0)
			return Vector3(0.1, 0.6, 0.25)
		"feet": return Vector3(0.3, 0.7, 0)
		"head": return Vector3(0.12, 0.5, 0)
		"shoulders":
			if String(o.get("pic", o["wear"])[0][0]) in ["Gear/Pauldrons", "War/PauldronSpiked", "War/PauldronGreat", "War/PauldronRound"]:   # a pair
				_one_side(n)
			return Vector3(0.25, 0.3, 0)
	return Vector3(0.05, 0.4, 0)


## Leaves only the left half of what comes in pairs.
static func _one_side(n: Node3D) -> void:
	for mi in HeroModel._all(n, "MeshInstance3D"):
		var m := mi as MeshInstance3D
		var cut := ArrayMesh.new()
		for s in m.mesh.get_surface_count():
			var a := m.mesh.surface_get_arrays(s)
			var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var ids: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var keep := PackedInt32Array()
			for i in range(0, ids.size(), 3):
				if at[ids[i]].x > 0.0:
					keep.append_array(ids.slice(i, i + 3))
			# only what is used, or the picture would leave room for the rest
			var place := {}
			var now := PackedInt32Array()
			for i in keep:
				if not place.has(i):
					place[i] = place.size()
				now.append(place[i])
			var b := []
			b.resize(Mesh.ARRAY_MAX)
			for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_COLOR]:
				if a[k] != null and a[k].size() == at.size():
					var out = a[k].duplicate()
					out.resize(place.size())
					for i in place:
						out[place[i]] = a[k][i]
					b[k] = out
			if a[Mesh.ARRAY_TANGENT] != null and a[Mesh.ARRAY_TANGENT].size() == at.size() * 4:
				var out := PackedFloat32Array()
				out.resize(place.size() * 4)
				for i in place:
					for j in 4:
						out[place[i] * 4 + j] = a[Mesh.ARRAY_TANGENT][i * 4 + j]
				b[Mesh.ARRAY_TANGENT] = out
			b[Mesh.ARRAY_INDEX] = now
			if not now.is_empty():
				cut.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
		m.mesh = cut


func _coins(n: Node3D, col: Color) -> void:
	var m := Kit.mat(col, 0.38, 0.9, "grain_n", 2.0)
	for q in [[0.0, 0.0, 0.0, 0.0], [0.02, 0.09, 0.01, 8.0], [-0.03, 0.18, 0.0, -5.0], [0.42, 0.03, 0.22, 14.0], [-0.4, 0.02, 0.26, -10.0], [0.1, 0.02, 0.52, 6.0]]:
		Kit.cyl(n, 0.27, 0.27, 0.06, Vector3(q[0], q[1], q[2]), m, Vector3(q[3], 0, q[3] * 0.6), 26)
		Kit.cyl(n, 0.2, 0.2, 0.075, Vector3(q[0], q[1], q[2]), Kit.mat(col.darkened(0.3), 0.5, 0.8, "rock_n", 3.0), Vector3(q[3], 0, q[3] * 0.6), 20)
	n.rotation.x = 0.8


func _ring(n: Node3D, col: Color, locket: bool) -> void:
	var gold := Kit.mat(col, 0.3, 0.9, "grain_n", 3.0)
	var t := TorusMesh.new()
	t.inner_radius = 0.36
	t.outer_radius = 0.38 if locket else 0.48
	Kit.shape(n, t, Vector3(0, 0.45, 0), gold, Vector3(90, 0, 0))
	if locket:
		Kit.ball(n, 0.27, Vector3(0, -0.15, 0), gold, Vector3(0.9, 1.1, 0.35))
		Kit.ball(n, 0.12, Vector3(0, -0.13, 0.08), Kit.mat(Color(0.12, 0.16, 0.18), 0.2), Vector3(1.0, 1.2, 0.3))
	else:
		Kit.cyl(n, 0.2, 0.16, 0.12, Vector3(0, 0.0, 0.0), gold, Vector3(0, 0, 0), 8)
		Kit.box(n, Vector3(0.22, 0.05, 0.22), Vector3(0, -0.07, 0), Kit.mat(Color(0.25, 0.03, 0.03), 0.15))


func _claw(n: Node3D, col: Color) -> void:
	var horn := Kit.mat(col.lightened(0.12), 0.35, 0.0, "grain_n", 2.0)
	var p := Vector3(0, 0.9, 0)
	for i in 10:
		var q := Vector3(sin(i * 0.17) * 0.55, 0.9 - (i + 1) * 0.12, 0)
		Kit.cyl(n, 0.17 * (1.0 - i / 10.0) + 0.012, 0.17 * (1.0 - (i + 1) / 10.0) + 0.012, p.distance_to(q) * 1.15, (p + q) / 2.0, horn, Vector3(0, 0, rad_to_deg(atan2(q.x - p.x, p.y - q.y))), 12)
		p = q
	Kit.ball(n, 0.2, Vector3(0, 0.95, 0), Kit.mat(Color(0.2, 0.09, 0.07), 0.7, 0.0, "rock_n", 2.0), Vector3(1.0, 0.7, 1.0))


func _pelt(n: Node3D, col: Color) -> void:
	var fur := Kit.surface("fur", 1.4, col.lightened(0.25))
	# rolled up, the bare side showing at the ends
	Kit.cyl(n, 0.3, 0.3, 1.1, Vector3.ZERO, fur, Vector3(0, 0, 90), 26)
	Kit.ball(n, 0.3, Vector3(0, 0.05, 0.1), fur, Vector3(1.75, 0.95, 1.0))
	var bare := Kit.mat(Color(0.5, 0.38, 0.27), 0.9, 0.0, "grain_n", 2.0)
	for s in [-1.0, 1.0]:
		for i in 3:
			var t := TorusMesh.new()
			t.inner_radius = 0.05 + i * 0.085
			t.outer_radius = t.inner_radius + 0.035
			Kit.shape(n, t, Vector3(0.55 * s, 0, 0), bare, Vector3(0, 0, 90))
		var cord := TorusMesh.new()
		cord.inner_radius = 0.315
		cord.outer_radius = 0.355
		Kit.shape(n, cord, Vector3(0.3 * s, 0.02, 0.02), Kit.mat(Color(0.34, 0.26, 0.16), 0.95), Vector3(0, 0, 90))
	var tuft := RandomNumberGenerator.new()
	tuft.seed = 4
	var hair := Kit.mat(col.lightened(0.12), 1.0)
	for i in 420:
		var a := tuft.randf() * TAU
		var o := Vector3(tuft.randf_range(-0.54, 0.54), cos(a) * 0.3, sin(a) * 0.3)
		Kit.beam(n, o, o * Vector3(1, 1.18, 1.18) + Vector3(0.07, -0.035, 0), 0.007, hair, 3)


func _mug(n: Node3D, col: Color) -> void:
	var clay := Kit.mat(col, 0.5, 0.0, "grain_n", 2.0)
	Kit.shape(n, turned([[0.0, 0.1], [0.3, 0.1], [0.33, 0.95], [0.38, 0.97], [0.4, 0.9], [0.36, 0.5], [0.4, 0.06], [0.36, 0.0], [0.0, 0.0]]), Vector3.ZERO, _two_sided(clay))
	Kit.cyl(n, 0.33, 0.33, 0.03, Vector3(0, 0.88, 0), Kit.mat(Color(0.5, 0.4, 0.26), 0.8, 0.0, "rock_n", 3.0))
	var t := TorusMesh.new()
	t.inner_radius = 0.17
	t.outer_radius = 0.25
	Kit.shape(n, t, Vector3(0.44, 0.5, 0), clay, Vector3(90, 0, 0)).scale = Vector3(1.0, 1.0, 1.35)
	n.rotation.x = 0.35


func _kit(n: Node3D, col: Color) -> void:
	var hide := Kit.mat(col, 0.8, 0.0, "grain_n", 2.0)
	Kit.box(n, Vector3(0.85, 0.06, 0.62), Vector3(-0.05, 0, 0), hide, Vector3(0, 14, 0))
	Kit.box(n, Vector3(0.7, 0.06, 0.5), Vector3(0.06, 0.06, 0.05), Kit.mat(col.lightened(0.15), 0.85, 0.0, "grain_n", 2.0), Vector3(0, -12, 0))
	var iron := Kit.mat(Color(0.5, 0.48, 0.45), 0.35, 0.85)
	for q in [[-0.2, 0.2], [-0.05, 0.26], [0.1, 0.18], [0.24, 0.24], [0.02, 0.1]]:
		Kit.ball(n, 0.05, Vector3(q[0], 0.12, q[1]), iron, Vector3(1.0, 0.7, 1.0))
	Kit.beam(n, Vector3(-0.45, 0.16, -0.05), Vector3(0.4, 0.16, -0.2), 0.035, Kit.mat(Color(0.3, 0.2, 0.12), 0.8))
	Kit.box(n, Vector3(0.14, 0.13, 0.3), Vector3(0.4, 0.17, -0.2), iron, Vector3(0, 10, 0))
	n.rotation.x = 0.9


func _feather(n: Node3D, col: Color) -> void:
	for k in 3:
		var f := Node3D.new()
		n.add_child(f)
		f.rotation.z = (k - 1) * 0.42
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 12:
			var a := i / 12.0
			var b := (i + 1) / 12.0
			var wa := 0.13 * sin(PI * pow(a, 0.7)) + 0.004
			var wb := 0.13 * sin(PI * pow(b, 0.7)) + 0.004
			for v in [[-wa, a], [wb, b], [-wb, b], [-wa, a], [wa, a], [wb, b]]:
				st.set_uv(Vector2(v[0] * 3.0, v[1] * 4.0))
				st.add_vertex(Vector3(v[0], -0.15 - v[1] * 1.0, absf(v[0]) * 0.5 + k * 0.02))
		st.generate_normals()
		Kit.shape(f, st.commit(), Vector3.ZERO, _two_sided(Kit.mat(col.lightened(0.08 * k), 0.35, 0.2)))
		Kit.beam(f, Vector3(0, 0, 0.03 + k * 0.02), Vector3(0, -1.1, 0.03 + k * 0.02), 0.012, Kit.mat(Color(0.45, 0.42, 0.36), 0.6))
	Kit.ball(n, 0.08, Vector3(0, -0.02, 0.03), Kit.mat(Color(0.4, 0.12, 0.08), 0.8, 0.0, "grain_n", 3.0))
	var t := TorusMesh.new()
	t.inner_radius = 0.15
	t.outer_radius = 0.18
	Kit.shape(n, t, Vector3(0, 0.18, 0), Kit.mat(Color(0.3, 0.2, 0.12), 0.9), Vector3(90, 0, 0))


func _spoon(n: Node3D, col: Color) -> void:
	var tin := Kit.mat(col, 0.4, 0.8, "rock_n", 1.5)
	Kit.ball(n, 0.2, Vector3(0, 0.5, 0), tin, Vector3(0.85, 1.25, 0.3))
	Kit.ball(n, 0.16, Vector3(0, 0.5, 0.045), Kit.mat(col.darkened(0.5), 0.5, 0.7), Vector3(0.85, 1.25, 0.15))
	Kit.beam(n, Vector3(0, 0.28, 0), Vector3(0.03, -0.55, 0.03), 0.032, tin)
	n.rotation.z = -0.6


func _candle(n: Node3D, col: Color) -> void:
	Kit.cyl(n, 0.15, 0.17, 0.75, Vector3(0, 0.37, 0), Kit.mat(col, 0.5, 0.0, "grain_n", 1.0), Vector3.ZERO, 18)
	for q in [[0.14, 0.62, 0.06], [-0.1, 0.55, 0.12], [0.03, 0.66, 0.16]]:
		Kit.ball(n, 0.05, Vector3(q[0], q[1], q[2]), Kit.mat(col, 0.45), Vector3(0.8, 3.0, 0.8))
	Kit.beam(n, Vector3(0, 0.74, 0), Vector3(0.03, 0.9, 0), 0.015, Kit.mat(Color(0.05, 0.04, 0.03), 0.9))
	n.rotation.z = -0.35


## Rolled up, tied and sealed. The colour is that of the seal and the ends.
func _scroll(n: Node3D, c: Color) -> void:
	var paper := Kit.mat(Color(0.5, 0.42, 0.29), 0.95, 0.0, "grain_n", 2.0)
	Kit.cyl(n, 0.12, 0.125, 1.0, Vector3.ZERO, paper, Vector3.ZERO, 24)
	Kit.cyl(n, 0.105, 0.11, 1.02, Vector3(0.05, 0.0, 0.045), paper, Vector3.ZERO, 24)
	for y in [-0.6, 0.6]:
		Kit.cyl(n, 0.045, 0.045, 0.22, Vector3(0.02, y * 0.92, 0.02), Kit.mat(Color(0.12, 0.075, 0.045), 0.7), Vector3.ZERO, 14)
		Kit.ball(n, 0.075, Vector3(0.02, y * 1.12, 0.02), Kit.mat(c.darkened(0.45), 0.6))
	for y in [-0.035, 0.035]:
		Kit.cyl(n, 0.142, 0.142, 0.018, Vector3(0.018, y, 0.016), Kit.mat(c.darkened(0.25), 0.8), Vector3.ZERO, 24)
	Kit.cyl(n, 0.085, 0.09, 0.03, Vector3(0.03, 0.0, 0.158), Kit.mat(c, 0.35), Vector3(90, 0, 0), 20)
