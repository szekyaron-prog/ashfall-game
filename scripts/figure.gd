class_name Figure
extends RefCounted
## A fuller figure for the ancestries that have one (People.FULLER) and muscles for a strong build. Everything a person wears is made on the
## same plain body, so body, clothes, armor and tail are pushed out by the same field, in the same place:
## whatever lay over something else still does, and every garment fits without a version of its own.

## Where the field pushes, on the plain female body (metres, facing +z, arms out). at: middle, mirrored to
## the other side; wide, up, down: how far it reaches; from, to: the depth over which it sets in.
const CHEST := {"at": Vector2(0.078, 1.297), "wide": 0.045, "up": 0.056, "down": 0.042, "from": 0.0, "to": 0.09}
const SEAT := {"at": Vector2(0.066, 0.918), "wide": 0.052, "up": 0.062, "down": 0.056, "from": 0.02, "to": 0.11}
const HIPS := {"y": 0.90, "tall": 0.085, "from": 0.07, "to": 0.17}
const HANG := Vector2(0.18, 0.26)      # cloth this far behind the body (cloaks, skirts) hangs straight down from where it is pushed
const REACH := 3.2      # beyond this many widths nothing moves

## Where a strong build is bigger (or, at the waist, flatter): soft hills on the plain female body in the
## same place as MUSCLES' relief on the skin (tools/characters/people/muscle.py). [middle, reach, push in metres]
const MUSCLES := [
	[Vector3(0.185, 1.455, -0.055), Vector3(0.055, 0.045, 0.060), Vector3(0.003, 0.010, 0.0)],      # shoulder
	[Vector3(0.305, 1.415, -0.010), Vector3(0.055, 0.045, 0.040), Vector3(0.0, 0.0, 0.0085)],      # biceps
	[Vector3(0.275, 1.415, -0.100), Vector3(0.060, 0.045, 0.040), Vector3(0.0, 0.0, -0.0085)],      # triceps
	[Vector3(0.445, 1.430, -0.040), Vector3(0.060, 0.045, 0.060), Vector3(0.0, 0.004, 0.003)],      # forearm
	[Vector3(0.140, 1.275, -0.045), Vector3(0.050, 0.075, 0.080), Vector3(0.011, 0.0, -0.003)],      # broad back
	[Vector3(0.070, 1.465, -0.070), Vector3(0.050, 0.035, 0.055), Vector3(0.0, 0.006, -0.002)],      # neck to shoulder
	[Vector3(0.118, 1.130, 0.000), Vector3(0.050, 0.050, 0.110), Vector3(-0.005, 0.0, 0.0)],      # waist
	[Vector3(0.000, 1.060, 0.085), Vector3(0.080, 0.070, 0.045), Vector3(0.0, 0.0, -0.009)],      # belly
	[Vector3(0.115, 0.760, 0.025), Vector3(0.060, 0.095, 0.050), Vector3(0.0, 0.0, 0.009)],      # thigh, front
	[Vector3(0.185, 0.760, -0.040), Vector3(0.050, 0.095, 0.070), Vector3(0.007, 0.0, 0.0)],      # thigh, outside
	[Vector3(0.111, 0.425, -0.090), Vector3(0.060, 0.060, 0.050), Vector3(0.0, 0.0, -0.008)],      # calf
	[Vector3(0.070, 0.925, -0.130), Vector3(0.060, 0.055, 0.055), Vector3(0.0, 0.002, -0.009)],      # seat
]
## The same heights and widths on both plain bodies, to find the places above on the male one.
const SAME_Y := [[0.071, 0.086], [0.535, 0.542], [0.944, 0.971], [1.055, 1.072], [1.164, 1.178], [1.291, 1.311], [1.485, 1.520]]
const SAME_X := [[0.0, 0.0], [0.152, 0.212], [0.392, 0.463], [0.641, 0.706]]

static var _made := {}  # mesh -> the fuller one, null where nothing changes


## The mesh for this figure: {chest, seat, hips} in metres. Made once and kept. tail: it only moves back, unbent.
static func of(mesh: Mesh, how: Dictionary, tail := false) -> Mesh:
	var am := mesh as ArrayMesh
	if am == null or how.is_empty() or am.get_blend_shape_count() > 0:
		return mesh
	var key := "%d|%s" % [am.get_rid().get_id(), how]
	if not _made.has(key):
		_made[key] = [am, _push(am, how, tail)]     # the plain one is kept too, or its number could be given to another
	return _made[key][1]


static func _push(am: ArrayMesh, how: Dictionary, tail := false) -> ArrayMesh:
	var box := am.get_aabb()
	if box.position.y > 1.5 or (box.end.y < 0.75 and not how.has("muscle")):
		return am
	var out := ArrayMesh.new()
	var moved := false
	for s in am.get_surface_count():
		var a := am.surface_get_arrays(s)
		var info := RenderingServer.mesh_get_surface(am.get_rid(), s)
		if tail:
			moved = _move_tail(a, how) or moved
		else:
			moved = (how.has("chest") and _push_points(a, how)) or moved
			moved = (how.has("muscle") and _grow_points(a, how)) or moved
		var lods := {}
		for l in info.get("lods", []):
			var raw: PackedByteArray = l["index_data"]
			var ix := PackedInt32Array()
			if (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() <= 65536:
				ix.resize(raw.size() / 2)
				for i in ix.size():
					ix[i] = raw.decode_u16(i * 2)
			else:
				ix = raw.to_int32_array()
			lods[float(l["edge_length"])] = ix
		var keep: int = am.surface_get_format(s) & (Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS | Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		out.add_surface_from_arrays(am.surface_get_primitive_type(s), a, [], lods, keep)
		out.surface_set_material(s, am.surface_get_material(s))
		out.surface_set_name(s, am.surface_get_name(s))
	return out if moved else am


static func _move_tail(a: Array, how: Dictionary) -> bool:
	if not how.has("seat"):
		return false
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var by := Vector3(0, 0, -how["seat"] * _pair(0.0, SEAT["at"].y, SEAT))
	for i in v.size():
		if v[i].y < 1.2:      # the rest are horns
			v[i] += by
	a[Mesh.ARRAY_VERTEX] = v
	return true


static func _push_points(a: Array, how: Dictionary) -> bool:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var has_n: bool = a[Mesh.ARRAY_NORMAL] != null
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if has_n else PackedVector3Array()
	var any := false
	for i in v.size():
		var p := v[i]
		if p.y > 1.5 or absf(p.x) > 0.32 or (p.y < 0.6 and p.z > -HANG.x):
			continue
		var front := p.z > 0.0 and p.y > 1.12
		var q := _at(p, how, front)
		if q.is_equal_approx(p):
			continue
		any = true
		v[i] = q
		if has_n:      # how the surface leans now, from two steps along it
			var side := n[i].cross(Vector3.UP if absf(n[i].y) < 0.9 else Vector3.RIGHT).normalized()
			var up := n[i].cross(side)
			var m := (_at(p + side * 0.003, how, front) - q).cross(_at(p + up * 0.003, how, front) - q)
			n[i] = (m if m.dot(n[i]) > 0.0 else -m).normalized()
	a[Mesh.ARRAY_VERTEX] = v
	if has_n:
		a[Mesh.ARRAY_NORMAL] = n
	return any


static func _at(p: Vector3, how: Dictionary, front: bool) -> Vector3:
	if front:
		return p + Vector3(0, 0, how["chest"] * _pair(p.x, p.y, CHEST) * smoothstep(CHEST["from"], CHEST["to"], p.z))
	var q := p
	var y := p.y
	if y < SEAT["at"].y and p.z < -HANG.x:
		y = lerpf(y, SEAT["at"].y, smoothstep(HANG.x, HANG.y, -p.z))
	q.z -= how["seat"] * _pair(p.x, y, SEAT) * smoothstep(SEAT["from"], SEAT["to"], -p.z)
	var t: float = (p.y - HIPS["y"]) / HIPS["tall"]
	if absf(t) < REACH:
		q.x += signf(p.x) * how["hips"] * exp(-0.5 * t * t) * smoothstep(HIPS["from"], HIPS["to"], absf(p.x))
	return q


## How strongly the field pushes here: one soft hill on each side.
static func _pair(x: float, y: float, o: Dictionary) -> float:
	var at: Vector2 = o["at"]
	var t: float = (y - at.y) / (o["up"] if y > at.y else o["down"])
	if absf(t) > REACH:
		return 0.0
	var l: float = (x - at.x) / o["wide"]
	var r: float = (x + at.x) / o["wide"]
	return exp(-0.5 * t * t) * minf(1.0, exp(-0.5 * l * l) + exp(-0.5 * r * r))


static func _grow_points(a: Array, how: Dictionary) -> bool:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var has_n: bool = a[Mesh.ARRAY_NORMAL] != null
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if has_n else PackedVector3Array()
	var hills := _hills(how["muscle"], how["sex"] == "male")
	var any := false
	for i in v.size():
		var p := v[i]
		var q := _grown(p, hills)
		if p.distance_squared_to(q) < 1e-8:
			continue
		any = true
		v[i] = q
		if has_n:
			var side := n[i].cross(Vector3.UP if absf(n[i].y) < 0.9 else Vector3.RIGHT).normalized()
			var up := n[i].cross(side)
			var m := (_grown(p + side * 0.003, hills) - q).cross(_grown(p + up * 0.003, hills) - q)
			n[i] = (m if m.dot(n[i]) > 0.0 else -m).normalized()
	a[Mesh.ARRAY_VERTEX] = v
	if has_n:
		a[Mesh.ARRAY_NORMAL] = n
	return any


static func _hills(much: float, male: bool) -> Array:
	var out := []
	for h in MUSCLES:
		var at: Vector3 = h[0]
		if male:
			at = Vector3(_across(at.x, SAME_X), _across(at.y, SAME_Y), at.z)
		out.append([at, Vector3.ONE / (h[1] as Vector3), (h[2] as Vector3) * much])
	return out


static func _across(x: float, table: Array) -> float:
	for i in range(1, table.size()):
		if x <= table[i][0] or i == table.size() - 1:
			return remap(x, table[i - 1][0], table[i][0], table[i - 1][1], table[i][1])
	return x


static func _grown(p: Vector3, hills: Array) -> Vector3:
	var x := absf(p.x)
	var side := signf(p.x) * smoothstep(0.0, 0.02, x)      # what pushes sideways fades out at the middle
	var by := Vector3.ZERO
	for h in hills:
		var t: Vector3 = (Vector3(x, p.y, p.z) - h[0]) * h[1]
		var far := t.length_squared()
		if far < 5.0:
			by += h[2] * exp(-far)
	return p + Vector3(by.x * side, by.y, by.z)
