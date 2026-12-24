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
		"tunic":
			var path := HeroModel.outfit_for("ragged", "human", "male")
			if path == "":
				_cloak(n, col)
			else:
				n.add_child((load(path) as PackedScene).instantiate())
				turn = Vector3(0, 0.35, 0)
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
