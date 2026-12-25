class_name Nature
## Trees, dead trees, saplings and ground fog that any outdoor place can use.
##   Nature.scatter(parent, {"fir1": [Transform3D, ...], "witchtree": [...]})   many plants, cheap to draw
##   Nature.one(parent, "witchtree", pos, yaw, size)                            a single one
##   Nature.mist(parent, Rect2(x, z, w, d), height_func, thick, depth, col)      fog that hugs the land
## The models come from assets/nature (made by tools/make_nature.py; authors in assets/nature/CREDITS.md).

## near: up to this many metres the full model is drawn; far: beyond this, nothing.
## trunk: how much room the trunk takes at size 1.
const KINDS := {
	"fir1": {"near": 26.0, "far": 95.0, "trunk": 0.3, "shade": "fir"}, "fir2": {"near": 26.0, "far": 95.0, "trunk": 0.3, "shade": "fir"},
	"fir3": {"near": 26.0, "far": 95.0, "trunk": 0.3, "shade": "fir"}, "fir6": {"near": 26.0, "far": 95.0, "trunk": 0.25, "shade": "fir"},
	"fir4": {"near": 20.0, "far": 70.0, "trunk": 0.2, "shade": "fir"}, "fir5": {"near": 20.0, "far": 70.0, "trunk": 0.2, "shade": "fir"},
	"fir7": {"near": 14.0, "far": 46.0, "trunk": 0.1, "shade": ""}, "fir8": {"near": 14.0, "far": 46.0, "trunk": 0.1, "shade": ""}, "fir9": {"near": 14.0, "far": 46.0, "trunk": 0.1, "shade": ""},
	"maple1": {"near": 26.0, "far": 90.0, "trunk": 0.25, "shade": "round"}, "maple2": {"near": 26.0, "far": 90.0, "trunk": 0.25, "shade": "round"},
	"maple3": {"near": 20.0, "far": 70.0, "trunk": 0.15, "shade": "round"}, "maple4": {"near": 20.0, "far": 70.0, "trunk": 0.15, "shade": "round"},
	"sapling1": {"near": 16.0, "far": 44.0, "trunk": 0.05, "shade": ""}, "sapling2": {"near": 16.0, "far": 44.0, "trunk": 0.05, "shade": ""}, "sapling3": {"near": 16.0, "far": 44.0, "trunk": 0.05, "shade": ""},
	"wither1": {"near": 28.0, "far": 95.0, "trunk": 0.95, "shade": "bare"}, "wither2": {"near": 28.0, "far": 95.0, "trunk": 0.85, "shade": "bare"},
	"wither3": {"near": 28.0, "far": 95.0, "trunk": 0.45, "shade": "bare"}, "wither4": {"near": 28.0, "far": 95.0, "trunk": 0.45, "shade": "bare"},
	"wither5": {"near": 28.0, "far": 95.0, "trunk": 1.0, "shade": "bare"}, "wither6": {"near": 28.0, "far": 95.0, "trunk": 1.4, "shade": "bare"},
	"wither7": {"near": 24.0, "far": 80.0, "trunk": 0.2, "shade": "bare"},
	"witchtree": {"near": 32.0, "far": 95.0, "trunk": 1.35, "shade": "self"}, "witchstump": {"near": 16.0, "far": 50.0, "trunk": 0.75, "shade": "self"},
	"daisy1": {"near": 18.0, "far": 0.0, "trunk": 0.0, "shade": ""}, "daisy2": {"near": 18.0, "far": 0.0, "trunk": 0.0, "shade": ""}, "daisy3": {"near": 18.0, "far": 0.0, "trunk": 0.0, "shade": ""}}
const CELL := 14.0

static var _mats := {}
static var _meshes := {}
static var _shades := {}


static func _pic(id: String) -> Texture2D:
	return load("res://assets/nature/%s.png" % id)


static func _bark(albedo: String, normal: String, tint: Color, moss: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/bark.gdshader")
	m.set_shader_parameter("albedo_t", _pic(albedo))
	m.set_shader_parameter("normal_t", _pic(normal))
	m.set_shader_parameter("moss_t", load("res://assets/textures/moss_albedo.png"))
	m.set_shader_parameter("noise", Kit.noise())
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("moss", moss)
	return m


static func _leaf(card: String, normal: String, o: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/leafcard.gdshader")
	m.set_shader_parameter("card", _pic(card))
	if normal != "":
		m.set_shader_parameter("card_n", _pic(normal))
		m.set_shader_parameter("bumpy", 0.8)
	for k in o:
		m.set_shader_parameter(k, o[k])
	return m


static func material(id: String) -> Material:
	if _mats.is_empty():
		_mats = {
			"nbark": _bark("nbark", "nbark_n", Color(0.62, 0.58, 0.54), 0.48),
			"mbark": _bark("mbark", "mbark_n", Color(0.5, 0.48, 0.45), 0.85),
			"dbark": _bark("dbark", "dbark_n", Color(0.95, 0.9, 0.84), 0.5),
			"witch": _bark("witch", "witch_n", Color(0.52, 0.47, 0.42), 0.62),
			"rotten": _bark("dbark", "dbark_n", Color(0.7, 0.5, 0.36), 0.3),
			"needles": _leaf("needles", "needles_n", {"tint": Color(0.5, 0.56, 0.5), "dry": Color(0.62, 0.5, 0.34), "dryness": 0.45, "sway": 0.045, "glow": 0.16, "up": 0.3, "reach": 2.1}),
			"needles_small": _leaf("needles", "needles_n", {"tint": Color(0.62, 0.68, 0.56), "dry": Color(0.66, 0.54, 0.36), "dryness": 0.5, "sway": 0.03, "glow": 0.3, "up": 0.6, "reach": 0.5}),
			"maple": _leaf("maple", "maple_n", {"tint": Color(0.92, 0.8, 0.5), "dry": Color(1.0, 0.5, 0.24), "dryness": 0.9, "sway": 0.07, "glow": 0.4, "up": 0.35, "reach": 1.6}),
			"twigs": _leaf("twigs", "", {"tint": Color(0.62, 0.58, 0.52), "dry": Color(0.4, 0.36, 0.32), "dryness": 0.6, "sway": 0.05, "glow": 0.0, "up": 0.1, "reach": 0.6, "cut": 0.3}),
			"daisy": _leaf("daisy", "", {"tint": Color(0.56, 0.58, 0.52), "dry": Color(0.5, 0.44, 0.34), "dryness": 0.5, "sway": 0.02, "glow": 0.2, "up": 0.6, "reach": 0.12})}
	return _mats.get(id, _mats["dbark"])


## The mesh of a plant with the game's materials. lod 1 is close by, lod 2 from afar.
static func mesh(id: String, lod: int = 1) -> ArrayMesh:
	var key := "%s_%d" % [id, lod]
	if _meshes.has(key):
		return _meshes[key]
	var path := "res://assets/nature/%s.glb" % key
	if not ResourceLoader.exists(path):
		path = "res://assets/nature/%s.glb" % id
	var sc: Node = (load(path) as PackedScene).instantiate()
	var am := ((HeroModel._find(sc, "MeshInstance3D") as MeshInstance3D).mesh as ArrayMesh).duplicate() as ArrayMesh
	for s in am.get_surface_count():
		var had := am.surface_get_material(s)
		var what: String = had.resource_name if had else am.surface_get_name(s)
		am.surface_set_material(s, material("needles_small" if what == "needles" and id in ["fir7", "fir8", "fir9"] else what))
	sc.free()
	_meshes[key] = am
	return am


static func trunk(id: String, size: float = 1.0) -> float:
	return KINDS[id]["trunk"] * size


## Plants many at once. sets: {kind: [Transform3D, ...]}. Far plants use the light model, the farthest are left out.
static func scatter(parent: Node3D, sets: Dictionary) -> void:
	var k := 0.7 if Mood.plain() else 1.0
	for id in sets:
		var cells := {}
		for t: Transform3D in sets[id]:
			var c := Vector2i(floori(t.origin.x / CELL), floori(t.origin.z / CELL))
			if not cells.has(c):
				cells[c] = []
			cells[c].append(t)
		var o: Dictionary = KINDS[id]
		for c in cells:
			var ts: Array = cells[c]
			var near := _many(parent, mesh(id, 1), ts)
			near.visibility_range_end = o["near"] * k
			near.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if o["far"] > 0.0:
				var far := _many(parent, mesh(id, 2), ts)
				far.visibility_range_begin = o["near"] * k
				far.visibility_range_end = o["far"] * k
				far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if o["shade"] != "":
				var sh := _many(parent, mesh(id, 2) if o["shade"] == "self" else shade(id, o["shade"]), ts)
				sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


static func one(parent: Node3D, id: String, pos: Vector3, yaw: float = 0.0, size: float = 1.0) -> void:
	scatter(parent, {id: [Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), pos)]})


static func _many(parent: Node3D, m: Mesh, ts: Array) -> MultiMeshInstance3D:
	# the picture is measured from the middle of the group, so that near and far models change over at the right distance
	var mid := Vector3.ZERO
	for t: Transform3D in ts:
		mid += t.origin / ts.size()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = m
	mm.instance_count = ts.size()
	for i in ts.size():
		mm.set_instance_transform(i, Transform3D(ts[i].basis, ts[i].origin - mid))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.position = mid
	parent.add_child(mi)
	return mi


## A few dozen big triangles in the shape of a tree: enough for dappled shade, almost free to draw.
static func shade(id: String, form: String) -> ArrayMesh:
	if _shades.has(id):
		return _shades[id]
	var b := mesh(id, 2).get_aabb()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := b.end.y
	var wide := maxf(b.size.x, b.size.z) * 0.5
	var fir := form == "fir"
	var g := RandomNumberGenerator.new()
	g.seed = hash(id)
	for i in 5:
		var a := TAU * i / 5.0
		var a2 := TAU * (i + 1) / 5.0
		var r: float = maxf(KINDS[id]["trunk"] * 0.8, 0.1)
		for v in [Vector3(cos(a) * r, 0, sin(a) * r), Vector3(cos(a2) * r, 0, sin(a2) * r), Vector3(0, top * 0.92, 0)]:
			st.add_vertex(v)
	for i in {"fir": 54, "round": 40, "bare": 20}[form]:
		var h := g.randf_range(0.08, 0.97) if fir else g.randf_range(0.4, 0.95)
		var far := wide * (1.05 - h) * 1.2 if fir else wide * g.randf_range(0.4, 0.95)
		var a := g.randf() * TAU
		var d := Vector3(cos(a), 0, sin(a))
		var side: Vector3 = Vector3(-d.z, 0, d.x) * far * {"fir": 0.36, "round": 0.34, "bare": 0.05}[form]
		var root := Vector3(0, top * h, 0) + (Vector3.ZERO if fir else d * far * 0.3)
		var tip := d * far + Vector3(0, top * h - far * (0.25 if fir else -0.1), 0)
		for v in [root, tip + side, tip - side]:
			st.add_vertex(v)
	st.generate_normals()
	var m := StandardMaterial3D.new()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(m)
	_shades[id] = st.commit()
	return _shades[id]


## Fog that lies in the hollows of the land and drifts. rect: x, z, width and depth; height: func(x, z) -> float.
## thick is how dense it gets (0.05 thin, 0.2 a wall), depth how high it stands in metres.
## Returns null on simple renderers, which get a few soft clouds instead. The screen's Mood needs "volumetric" above 0.
static func mist(parent: Node3D, rect: Rect2, height: Callable, thick: float = 0.12, depth: float = 1.6, col := Color(0.62, 0.7, 0.7), drift: float = 1.0) -> FogVolume:
	var n := 96
	var lo := 1e9
	var hi := -1e9
	var img := Image.create(n, n, false, Image.FORMAT_RF)
	for j in n:
		for i in n:
			var y: float = height.call(rect.position.x + rect.size.x * (i + 0.5) / n, rect.position.y + rect.size.y * (j + 0.5) / n)
			lo = minf(lo, y)
			hi = maxf(hi, y)
			img.set_pixel(i, j, Color(y, 0, 0))
	if Mood.plain():
		var r := RandomNumberGenerator.new()
		r.seed = 5
		for i in 5:
			var q := rect.position + rect.size * Vector2(0.5, (i + 0.5) / 5.0)
			Mood.smoke(parent, Vector3(q.x, height.call(q.x, q.y) + 0.8, q.y), 10, 9.0, Vector3(13, 0.6, 9), Color(col.r, col.g, col.b, 0.05), 0.2, 14.0).preprocess = 14.0
		return null
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/mist.gdshader")
	m.set_shader_parameter("ground", ImageTexture.create_from_image(img))
	m.set_shader_parameter("noise", Kit.noise())
	m.set_shader_parameter("rect", Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y))
	m.set_shader_parameter("col", col)
	m.set_shader_parameter("thick", thick)
	m.set_shader_parameter("depth", depth)
	m.set_shader_parameter("drift", drift)
	var v := FogVolume.new()
	v.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	v.size = Vector3(rect.size.x, hi - lo + depth * 6.0, rect.size.y)
	v.position = Vector3(rect.get_center().x, lo + v.size.y * 0.5 - 0.5, rect.get_center().y)
	v.material = m
	parent.add_child(v)
	return v
