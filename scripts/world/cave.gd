class_name Cave
## Caves for any place underground. The floor of a cave is at y = 0.
##   Cave.shell(parent, "den") -> Mesh                    the rock itself, carved by tools/make_cave.py from a plan
##   Cave.fill(parent, mesh, open, {"hang": 120, ...})    stalactites, stalagmites and fallen blocks where there is room for them
##   Cave.column(parent, pos, height, thick)              dripstone from the floor to the roof
##   Cave.drips(parent, points)                           drops that fall from the tips
##   Cave.rock() / Cave.dripstone()                       the materials, for cave walls you build yourself
## open: func(Vector2(x, z)) -> float, metres outside where feet can go (negative inside), in the parent's own space.

const CLEAR := 2.3         # nothing hangs lower than this over a path
const CELL := 9.0          # a cave is cut into pieces this long: the simple renderer lights each piece with a few lamps only

static var _mats := {}
static var _parts := {}


static func rock(tint := Color(0.8, 0.78, 0.74), wet: float = 0.6, drip: float = 0.0, pale: float = 1.0) -> ShaderMaterial:
	var key := [tint, wet, drip, pale]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/cave.gdshader")
		for p in [["rock_a", "rock_albedo"], ["rock_n", "rock_normal"], ["silt_a", "mud_albedo"], ["silt_n", "mud_normal"]]:
			m.set_shader_parameter(p[0], load("res://assets/textures/%s.png" % p[1]))
		m.set_shader_parameter("noise", Kit.noise())
		m.set_shader_parameter("tint", tint)
		m.set_shader_parameter("wet", wet)
		m.set_shader_parameter("drip", drip)
		m.set_shader_parameter("pale", pale)
		_mats[key] = m
	return _mats[key]


static func dripstone(tint := Color(0.8, 0.78, 0.74), wet: float = 0.8, pale: float = 1.0) -> ShaderMaterial:
	return rock(tint, wet, 1.0, pale)


static func shell(parent: Node3D, id: String, m: Material = null) -> Mesh:
	var sc: Node = (load("res://assets/caves/cave_%s.glb" % id) as PackedScene).instantiate()
	var mesh := (HeroModel._find(sc, "MeshInstance3D") as MeshInstance3D).mesh
	sc.free()
	var arr := mesh.surface_get_arrays(0)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var cells := {}
	for i in range(0, ix.size(), 3):
		var c := _cell(vs[ix[i]])
		if not cells.has(c):
			cells[c] = PackedInt32Array()
		cells[c].append_array(ix.slice(i, i + 3))
	for c in cells:
		var at := {}
		var v2 := PackedVector3Array()
		var n2 := PackedVector3Array()
		var i2 := PackedInt32Array()
		for k in cells[c]:
			if not at.has(k):
				at[k] = v2.size()
				v2.append(vs[k])
				n2.append(ns[k])
			i2.append(at[k])
		var out := []
		out.resize(Mesh.ARRAY_MAX)
		out[Mesh.ARRAY_VERTEX] = v2
		out[Mesh.ARRAY_NORMAL] = n2
		out[Mesh.ARRAY_INDEX] = i2
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
		var mi := MeshInstance3D.new()
		mi.mesh = am
		mi.material_override = m if m else rock()
		mi.set_meta("shell", true)      # floor and roof in one: its shader opens it, it never fades as a whole
		parent.add_child(mi)
	return mesh


static func _cell(v: Vector3) -> Vector2i:
	return Vector2i(floori(v.x / CELL), floori(v.z / CELL))


static func part(id: String) -> Mesh:
	if _parts.is_empty():
		var sc: Node = (load("res://assets/caves/cave_parts.glb") as PackedScene).instantiate()
		for n in HeroModel._all(sc, "MeshInstance3D"):
			_parts[String(n.name)] = (n as MeshInstance3D).mesh
		sc.free()
	return _parts[id]


## Looks over the shell and puts things where they belong. o: hang, grow, blocks (how many), long (longest stalactite), seed,
## pale (how light the dripstone is, 1 = as in the den; less where the air itself is bright),
## keep: [[Vector2(x, z), radius], ...] left bare.
## Nothing it places reaches into the open ground. Returns the tips that drops fall from.
static func fill(parent: Node3D, mesh: Mesh, open: Callable, o: Dictionary = {}) -> Array[Vector3]:
	var r := RandomNumberGenerator.new()
	r.seed = o.get("seed", 9)
	var arr := mesh.surface_get_arrays(0)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var sets := {}
	var tips: Array[Vector3] = []
	var want := {"hang": int(o.get("hang", 120)), "grow": int(o.get("grow", 50)), "blocks": int(o.get("blocks", 60))}
	var keep: Array = o.get("keep", [])
	var longest: float = o.get("long", 2.6)
	var used := {"hang": [], "grow": [], "blocks": []}
	for i in 60000:
		if want["hang"] + want["grow"] + want["blocks"] <= 0:
			break
		var k := r.randi() % vs.size()
		var v := vs[k]
		var n := ns[k]
		if keep.any(func(q: Array) -> bool: return q[0].distance_to(Vector2(v.x, v.z)) < q[1]):
			continue
		var d: float = open.call(Vector2(v.x, v.z))
		if n.y < -0.55 and v.y > 1.6 and want["hang"] > 0:
			var room := v.y - CLEAR if d < 0.5 else v.y - 0.5
			if room < 0.25 or _near(used["hang"], v, 0.45):
				continue
			var L := minf(room, longest * pow(r.randf(), 1.6) + 0.25)
			var id: String = ["hang1", "hang1", "hang2", "hang2", "hang3", "hang3", "hang4", "hang5"][r.randi() % 8]
			if id == "hang5" and (n.y > -0.85 or L < 0.7):
				id = "hang2"
			if id == "hang4":
				L = minf(L, 0.9)
			var w := L * r.randf_range(0.55, 1.0) if L > 1.0 else r.randf_range(0.5, 1.0) * lerpf(0.7, 1.0, L)
			_put(sets, id, v + Vector3(0, 0.05 + 0.05 * L, 0), r, Vector3(w, L, w))
			used["hang"].append(v)
			want["hang"] -= 1
			if L > 0.6 and id != "hang5" and d < 3.0:
				tips.append(v - Vector3(0, L, 0))
			# what drips above grows below
			if d > 0.75 and L > 0.5 and r.randf() < 0.6 and want["grow"] > 0:
				var h := minf(v.y - L - 0.1, L * r.randf_range(0.4, 0.9))
				if h > 0.15:
					_put(sets, "grow%d" % r.randi_range(1, 3), Vector3(v.x, 0.05, v.z), r, Vector3(h * 0.9, h, h * 0.9))
					used["grow"].append(Vector3(v.x, 0, v.z))
					want["grow"] -= 1
		elif n.y > 0.5 and v.y < 1.3 and d > 0.55:
			if want["grow"] > 0 and d > 0.7 and r.randf() < 0.5 and not _near(used["grow"], v, 0.7):
				var h := r.randf_range(0.25, 1.0) * (1.0 if r.randf() < 0.75 else 1.9)
				_put(sets, "grow%d" % r.randi_range(1, 3), v, r, Vector3(h * 0.8 + 0.1, h, h * 0.8 + 0.1))
				used["grow"].append(v)
				want["grow"] -= 1
			elif want["blocks"] > 0 and not _near(used["blocks"], v, 0.5):
				var q := r.randf_range(0.18, 0.55) if r.randf() < 0.8 else r.randf_range(0.7, 1.2)
				q = minf(q, (d - 0.15) * 1.7)      # never reaching into the path
				var t := Transform3D(Basis.from_euler(Vector3(r.randf() * TAU, r.randf() * TAU, r.randf() * TAU)).scaled(Vector3.ONE * q), v + Vector3(0, q * 0.12, 0))
				_add(sets, "block%d" % r.randi_range(1, 4), t)
				used["blocks"].append(v)
				want["blocks"] -= 1
	for id: String in sets:
		var cells := {}
		for t: Transform3D in sets[id]:
			var c := _cell(t.origin)
			if not cells.has(c):
				cells[c] = []
			cells[c].append(t)
		for c in cells:
			many(parent, id, cells[c], o.get("pale", 1.0))
	return tips


static func many(parent: Node3D, id: String, ts: Array, pale: float = 1.0) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = part(id)
	mm.instance_count = ts.size()
	for i in ts.size():
		mm.set_instance_transform(i, ts[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = rock() if id.begins_with("block") else dripstone(Color(0.8, 0.78, 0.74), 0.8, pale)
	parent.add_child(mi)
	return mi


static func column(parent: Node3D, pos: Vector3, height: float, thick: float = 1.0, pale: float = 1.0) -> void:
	var w := height * 0.42 * thick
	many(parent, "column%d" % (1 + absi(int(pos.x * 7.0)) % 2), [Transform3D(Basis(Vector3.UP, pos.x * 3.0).scaled(Vector3(w, height, w)), pos)], pale)


## Height of the roof over a spot, from the shell's own points.
static func roof(mesh: Mesh, p: Vector2, reach: float = 0.6) -> float:
	var top := 0.0
	for v in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
		if absf(v.x - p.x) < reach and absf(v.z - p.y) < reach:
			top = maxf(top, v.y)
	return top


static func drips(parent: Node3D, points: Array, most: int = 10) -> void:
	var m := ParticleProcessMaterial.new()
	m.gravity = Vector3(0, -9.8, 0)
	m.initial_velocity_max = 0.0
	for i in mini(most, points.size()):
		var p: Vector3 = points[i * points.size() / mini(most, points.size())]
		var fall := sqrt(maxf(0.2, p.y) * 2.0 / 9.8)
		var g := Kit.particles(parent, p, 1, fall, m, Vector2(0.012, 0.07), Kit.dot(), false, Color(0.6, 0.72, 0.76, 0.55))
		g.one_shot = false
		g.explosiveness = 1.0
		g.visibility_range_end = 14.0


static func _near(xs: Array, v: Vector3, d: float) -> bool:
	for x: Vector3 in xs:
		if x.distance_squared_to(v) < d * d:
			return true
	return false


static func _add(sets: Dictionary, id: String, t: Transform3D) -> void:
	if not sets.has(id):
		sets[id] = []
	sets[id].append(t)


static func _put(sets: Dictionary, id: String, v: Vector3, r: RandomNumberGenerator, size: Vector3) -> void:
	_add(sets, id, Transform3D(Basis(Vector3.UP, r.randf() * TAU) * Basis.from_scale(size), v))

