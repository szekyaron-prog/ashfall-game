class_name GoatHead
extends Node3D
## A severed goat's head on a rope, for any place that could do with one. It turns a little in the wind.
##   GoatHead.hang(parent, Vector3(top of the rope), 1.4, yaw, 1.1, 0)     kind: 0 black, 1 pale, 2 brown with a broken horn
## Along the branches of trees that already stand there:
##   for v in GoatHead.boughs(trees, ok, 14, 1.8): GoatHead.hang(...)      see hollow.gd
## The heads are made by tools/make_goats.py.

static var _meshes := {}
static var _mats := {}
static var _rope: Material

var t := 0.0
var wind := 1.0


static func _load() -> void:
	var look := {"hide": [0.85, 0.9], "wet": [0.24, 2.2], "horn": [0.5, 1.4], "bone": [0.45, 0.8], "eye": [0.16, 0.0], "rope": [0.95, 1.6], "hair": [0.6, 0.0]}
	for k in look:
		var m := Kit.mat(Color(0.7, 0.68, 0.66) if k != "wet" else Color(0.62, 0.55, 0.55), look[k][0], 0.0, "grain_n" if look[k][1] > 0.0 else "", 9.0)
		m.uv1_world_triplanar = false
		m.normal_scale = look[k][1]
		m.vertex_color_use_as_albedo = true
		_mats[k] = m
	_mats["hair"].cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats["hair"].backlight_enabled = true
	_mats["hair"].backlight = Color(0.02, 0.018, 0.016)
	_rope = Kit.mat(Color(0.1, 0.078, 0.05), 0.95, 0.0, "grain_n", 6.0)
	var s: Node3D = (load("res://assets/props/goat_heads.glb") as PackedScene).instantiate()
	for mi: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
		var am := mi.mesh as ArrayMesh
		for i in am.get_surface_count():
			am.surface_set_material(i, _mats.get(am.surface_get_material(i).resource_name, _mats["hide"]))
		_meshes[String(mi.name)] = am
	s.free()


## top is where the rope is tied, drop how long it is; the head hangs about half a metre below that.
static func hang(parent: Node3D, top: Vector3, drop: float, yaw: float, size: float = 1.0, kind: int = 0, windy: float = 1.0) -> GoatHead:
	if _meshes.is_empty():
		_load()
	var g := GoatHead.new()
	parent.add_child(g)
	g.position = top
	g.t = top.x * 3.1 + top.z * 1.7
	g.wind = windy
	Kit.beam(g, Vector3.ZERO, Vector3(0, -drop, 0), 0.0075, _rope, 6)
	Kit.ball(g, 0.016, Vector3(0, -drop, 0), _rope)
	var n := Node3D.new()
	g.add_child(n)
	n.position.y = -drop
	n.rotation = Vector3(0.22 + 0.2 * sin(g.t * 5.0), yaw, 0.1 * sin(g.t * 9.0))
	n.scale = Vector3.ONE * size
	var id: String = ["goat_a", "goat_b", "goat_c"][posmod(kind, 3)]
	for part in [id, id + "_hair"]:
		var mi := MeshInstance3D.new()
		mi.mesh = _meshes[part]
		n.add_child(mi)
		mi.visibility_range_end = 48.0
		if windy > 0.9:      # outdoors nobody sees their shadows
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if part != id:       # single hairs only show close by
			mi.visibility_range_end = 9.0 if Mood.plain() else 16.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return g


func _process(dt: float) -> void:
	t += dt
	rotation = Vector3(0.035 * sin(t * 0.9) + 0.02 * sin(t * 2.3), 0.35 * sin(t * 0.21), 0.04 * sin(t * 0.7 + 1.0)) * wind


## Places on real branches to tie a rope to. trees: {kind: [Transform3D, ...]} as for Nature.scatter,
## ok: func(p: Vector3) -> bool says whether one may hang there, apart: metres between them.
static func boughs(trees: Dictionary, ok: Callable, count: int, apart: float) -> Array[Vector3]:
	var all: Array[Vector3] = []
	for id in trees:
		var m := Nature.mesh(id, 2)
		var vs := PackedVector3Array()
		for s in m.get_surface_count():
			if m.surface_get_material(s) != Nature.material("twigs"):
				vs.append_array(m.surface_get_arrays(s)[Mesh.ARRAY_VERTEX])
		for tr: Transform3D in trees[id]:
			for i in range(0, vs.size(), 3):
				var p := tr * vs[i]
				if ok.call(p):
					all.append(p)
	var g := RandomNumberGenerator.new()
	g.seed = 13
	var out: Array[Vector3] = []
	for n in 4000:
		if out.size() >= count or all.is_empty():
			break
		var p: Vector3 = all[g.randi() % all.size()]
		if out.all(func(q): return Vector2(p.x - q.x, p.z - q.z).length() > apart):
			out.append(p)
	return out