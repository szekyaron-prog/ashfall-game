class_name DieShape
## A twelve-sided or six-sided die: its mesh with rounded edges, and what the throw needs to
## know about it. Opposite faces add up to 13 (or 7).

const CELLS := Vector2(5, 4)   # the atlas of tools/dice/bake_dice.py
const FIT := 0.95
const STEPS := 4               # rings in the rounded edges

static var _made := {}

var sides := 12
var size := 1.0                # middle to corner, before rounding
var bevel := 0.075
var inner := 0.0               # middle to the flat of a face
var corners := PackedVector3Array()  # of the core; the skin is `bevel` further out
var frames: Array[Basis] = []  # per face: x right, y up (toward a corner), z out
var mesh: ArrayMesh


static func of(n: int) -> DieShape:
	if not _made.has(n):
		var s := DieShape.new()
		s.sides = n
		s.size = 1.0 if n == 12 else 0.92
		s._build()
		_made[n] = s
	return _made[n]


## Corners each face has.
func gon() -> int:
	return 5 if sides == 12 else 4


func _directions() -> Array:
	var pts := []
	var nor := []
	if sides == 12:
		var g := (1.0 + sqrt(5.0)) / 2.0
		for a in [-1.0, 1.0]:
			for b in [-1.0, 1.0]:
				for c in [-1.0, 1.0]:
					pts.append(Vector3(a, b, c))
				pts.append(Vector3(0, a / g, b * g))
				pts.append(Vector3(a / g, b * g, 0))
				pts.append(Vector3(a * g, 0, b / g))
		for b in [Vector3(1, 0, g), Vector3(0, g, 1), Vector3(g, 1, 0), Vector3(-1, 0, g), Vector3(0, g, -1), Vector3(g, -1, 0)]:
			nor.append(b.normalized())
	else:
		for a in [-1.0, 1.0]:
			for b in [-1.0, 1.0]:
				for c in [-1.0, 1.0]:
					pts.append(Vector3(a, b, c))
		nor = [Vector3.UP, Vector3.RIGHT, Vector3.BACK]
	var all := []
	all.resize(sides)
	for i in nor.size():     # odd and even numbers mix over the die
		var n := i + 1
		var flip := i % 2 == 1
		all[n - 1] = -nor[i] if flip else nor[i]
		all[sides - n] = nor[i] if flip else -nor[i]
	return [pts, all]


func _build() -> void:
	var d := _directions()
	var pts: Array = d[0]
	var nor: Array = d[1]
	var flat: float = _reach(pts, nor[0]) / (pts[0] as Vector3).length()   # face distance when corners are at 1
	inner = size * flat
	var core := (inner - bevel) / flat
	for p in pts:
		corners.append((p as Vector3).normalized() * core)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := []           # per face, its corner indices counterclockwise seen from outside
	for f in sides:
		var n: Vector3 = nor[f]
		var on := []
		for i in corners.size():
			if corners[i].dot(n) > inner - bevel - 0.001:
				on.append(i)
		var y := (corners[on[0]] - n * corners[on[0]].dot(n)).normalized()
		var fr := Basis(y.cross(n), y, n)
		frames.append(fr)
		on.sort_custom(func(a, b): return _turn(fr, a) < _turn(fr, b))
		rings.append(on)
		var cell := f if sides == 12 else 12 + f
		for i in range(1, on.size() - 1):
			for q in [on[0], on[i + 1], on[i]]:
				_face_vertex(st, fr, corners[q], cell)
	var at := {}              # corner -> faces that meet there
	var edges := {}
	for f in sides:
		var on: Array = rings[f]
		for i in on.size():
			at.get_or_add(on[i], []).append(f)
			var a: int = on[i]
			var b: int = on[(i + 1) % on.size()]
			edges.get_or_add(Vector2i(mini(a, b), maxi(a, b)), []).append(f)
	for e in edges:
		_edge(st, corners[e.x], corners[e.y], nor[edges[e][0]], nor[edges[e][1]])
	for c in at:
		_corner(st, corners[c], nor[at[c][0]], nor[at[c][1]], nor[at[c][2]])
	mesh = st.commit()


static func _reach(pts: Array, n: Vector3) -> float:
	var m := 0.0
	for p in pts:
		m = maxf(m, (p as Vector3).dot(n))
	return m


func _turn(fr: Basis, i: int) -> float:
	var q := corners[i] * fr      # into the face's own axes
	return fposmod(atan2(-q.x, q.y) + 0.001, TAU)


func _face_vertex(st: SurfaceTool, fr: Basis, p: Vector3, cell: int) -> void:
	var q := p * fr
	var r := corners[0].length()
	r = sqrt(r * r - (inner - bevel) * (inner - bevel))   # middle of the face to its corner
	var u := Vector2(q.x, q.y) / r
	st.set_normal(fr.z)
	st.set_tangent(Plane(fr.x, 1.0))
	st.set_color(Color(1.0, cell / 20.0, 0))
	st.set_uv((Vector2(cell % 5, cell / 5) + Vector2(0.5 + u.x * FIT * 0.5, 0.5 - u.y * FIT * 0.5)) / CELLS)
	st.set_uv2(u)
	st.add_vertex(p + fr.z * bevel)


func _round_vertex(st: SurfaceTool, c: Vector3, n: Vector3) -> void:
	st.set_normal(n)
	st.set_tangent(Plane(n.cross(Vector3(0.31, 0.87, 0.38)).normalized(), 1.0))
	st.set_color(Color(0, 1, 0))
	st.set_uv(Vector2(0.9, 0.95))  # an empty cell
	st.set_uv2(Vector2(2, 2))
	st.add_vertex(c + n * bevel)


## [corner, normal] triples, wound to face outward.
func _tri(st: SurfaceTool, a: Array, b: Array, c: Array) -> void:
	var pa: Vector3 = a[0] + a[1] * bevel
	var pb: Vector3 = b[0] + b[1] * bevel
	var pc: Vector3 = c[0] + c[1] * bevel
	var out := (pb - pa).cross(pc - pa)
	for v in ([a, c, b] if out.dot(a[1]) > 0.0 else [a, b, c]):
		_round_vertex(st, v[0], v[1])


func _edge(st: SurfaceTool, a: Vector3, b: Vector3, n0: Vector3, n1: Vector3) -> void:
	for i in STEPS:
		var p := n0.lerp(n1, float(i) / STEPS).normalized()
		var q := n0.lerp(n1, float(i + 1) / STEPS).normalized()
		_tri(st, [a, p], [b, p], [b, q])
		_tri(st, [a, p], [b, q], [a, q])


func _corner(st: SurfaceTool, c: Vector3, n0: Vector3, n1: Vector3, n2: Vector3) -> void:
	var at := func(i: int, j: int) -> Array:
		var u := float(i) / STEPS
		var v := float(j) / STEPS
		return [c, (n0 * (1.0 - u - v) + n1 * u + n2 * v).normalized()]
	for i in STEPS:
		for j in STEPS - i:
			_tri(st, at.call(i, j), at.call(i + 1, j), at.call(i, j + 1))
			if i + j < STEPS - 1:
				_tri(st, at.call(i + 1, j), at.call(i + 1, j + 1), at.call(i, j + 1))


## Which face looks along `dir` when the die is turned by `b`.
func facing(b: Basis, dir: Vector3) -> int:
	var best := 0
	for f in sides:
		if (b * frames[f].z).dot(dir) > (b * frames[best].z).dot(dir):
			best = f
	return best


## A turn of the die onto itself that puts face `want` where face `now` is. Every die is
## fair about it, so a throw can be worked out first and numbered afterwards.
func renumber(want: int, now: int, turns: int) -> Basis:
	return frames[now] * Basis(Vector3.BACK, TAU * turns / gon()) * frames[want].transposed()
