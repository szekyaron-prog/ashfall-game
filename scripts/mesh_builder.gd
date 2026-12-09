class_name MeshBuilder
## Tiny procedural mesh toolkit: primitives + a transform stack, baked into
## one ArrayMesh. Colors above 1.0 glow (stored as emission in CUSTOM0).

var pos := PackedVector3Array()
var nrm := PackedVector3Array()
var col := PackedColorArray()
var emi := PackedFloat32Array()
var stack: Array[Transform3D] = [Transform3D.IDENTITY]

static var _cache := {}


# ---------- transforms ----------
static func T(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))


static func S(x: float, y: float = NAN, z: float = NAN) -> Transform3D:
	if is_nan(y):
		y = x
	if is_nan(z):
		z = x
	return Transform3D(Basis.from_scale(Vector3(x, y, z)), Vector3.ZERO)


static func RX(a: float) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, a), Vector3.ZERO)


static func RY(a: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, a), Vector3.ZERO)


static func RZ(a: float) -> Transform3D:
	return Transform3D(Basis(Vector3.BACK, a), Vector3.ZERO)


## chain(A, B, C) = A * B * C (C applied first)
static func chain(ms: Array) -> Transform3D:
	var out := Transform3D.IDENTITY
	for m in ms:
		out = out * m
	return out


static func align_y(d: Vector3) -> Transform3D:
	d = d.normalized()
	if d.dot(Vector3.UP) > 0.99999:
		return Transform3D.IDENTITY
	if d.dot(Vector3.UP) < -0.99999:
		return RX(PI)
	return Transform3D(Basis(Quaternion(Vector3.UP, d)), Vector3.ZERO)


static func hexcol(h: String) -> Color:
	return Color.html(h)


func push(m: Transform3D) -> void:
	stack.append(stack[-1] * m)


func pop() -> void:
	stack.pop_back()


func add(prim: Array, c: Color, m: Transform3D = Transform3D.IDENTITY) -> void:
	var M := stack[-1] * m
	var N := M.basis.inverse().transposed()
	var p: PackedVector3Array = prim[0]
	var n: PackedVector3Array = prim[1]
	var base := Color(minf(c.r, 1.0), minf(c.g, 1.0), minf(c.b, 1.0))
	var e := Color(maxf(c.r - 1.0, 0.0), maxf(c.g - 1.0, 0.0), maxf(c.b - 1.0, 0.0))
	var count := p.size()
	var start := pos.size()
	pos.resize(start + count)
	nrm.resize(start + count)
	col.resize(start + count)
	emi.resize((start + count) * 4)
	for i in count:
		pos[start + i] = M * p[i]
		nrm[start + i] = (N * n[i]).normalized()
		col[start + i] = base
		var k := (start + i) * 4
		emi[k] = e.r
		emi[k + 1] = e.g
		emi[k + 2] = e.b
		emi[k + 3] = 1.0


## Capsule from point a to b.
func limb(a: Vector3, b: Vector3, r: float, c: Color, rz: float = 1.0) -> void:
	var m := chain([T((a.x + b.x) / 2, (a.y + b.y) / 2, (a.z + b.z) / 2), align_y(b - a), S(1, 1, rz)])
	add(capsule(r, a.distance_to(b)), c, m)


func to_mesh() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_NORMAL] = nrm
	arrays[Mesh.ARRAY_COLOR] = col
	arrays[Mesh.ARRAY_CUSTOM0] = emi
	var am := ArrayMesh.new()
	var fmt := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, fmt)
	return am


# ---------- primitives: [PackedVector3Array positions, PackedVector3Array normals] ----------
static func _grid(f: Callable, nu: int, nv: int) -> Array:
	var P := []
	for j in nv + 1:
		var row := []
		for i in nu + 1:
			row.append(f.call(float(i) / nu, float(j) / nv))
		P.append(row)
	var p := PackedVector3Array()
	var n := PackedVector3Array()
	for j in nv:
		for i in nu:
			var a: Array = P[j][i]
			var b: Array = P[j][i + 1]
			var c: Array = P[j + 1][i]
			var d: Array = P[j + 1][i + 1]
			for v in [a, c, b, b, c, d]:
				p.append(v[0])
				n.append(v[1])
	return [p, n]


static func _cached(key: String, f: Callable) -> Array:
	if not _cache.has(key):
		_cache[key] = f.call()
	return _cache[key]


static func sphere(r: float = 1.0, nu: int = 18, nv: int = 12, phi_len: float = TAU, theta_len: float = PI) -> Array:
	var f := func(u: float, v: float) -> Array:
		var ph := u * phi_len
		var th := v * theta_len
		var nn := Vector3(-cos(ph) * sin(th), cos(th), sin(ph) * sin(th))
		return [nn * r, nn]
	return _cached("s%s|%d|%d|%s|%s" % [r, nu, nv, phi_len, theta_len], func(): return _grid(f, nu, nv))


static func capsule(r: float, length: float, nu: int = 12, nv: int = 12) -> Array:
	var h := length / 2
	var f := func(u: float, v: float) -> Array:
		var ph := u * TAU
		var th: float
		var cy: float
		if v < 0.4:
			th = PI - (v / 0.4) * (PI / 2)
			cy = -h
		elif v > 0.6:
			th = (1 - (v - 0.6) / 0.4) * (PI / 2)
			cy = h
		else:
			th = PI / 2
			cy = -h + (v - 0.4) / 0.2 * length
		var nn := Vector3(cos(ph) * sin(th), cos(th), -sin(ph) * sin(th))
		return [Vector3(nn.x * r, nn.y * r + cy, nn.z * r), nn]
	return _cached("c%.4f|%.4f" % [r, length], func(): return _grid(f, nu, nv + 2))


static func cylinder(r1: float, r2: float, h: float, n: int = 16, capped: bool = true, arc: float = TAU, arc_start: float = 0.0) -> Array:
	var build := func() -> Array:
		var p := PackedVector3Array()
		var nn := PackedVector3Array()
		var slope := (r2 - r1) / h if h != 0 else 0.0
		var l := sqrt(1 + slope * slope)
		for i in n:
			var a0 := arc_start + arc * i / n
			var a1 := arc_start + arc * (i + 1) / n
			var n0 := Vector3(cos(a0) / l, -slope / l, sin(a0) / l)
			var n1 := Vector3(cos(a1) / l, -slope / l, sin(a1) / l)
			var p00 := Vector3(cos(a0) * r1, -h / 2, sin(a0) * r1)
			var p10 := Vector3(cos(a1) * r1, -h / 2, sin(a1) * r1)
			var p01 := Vector3(cos(a0) * r2, h / 2, sin(a0) * r2)
			var p11 := Vector3(cos(a1) * r2, h / 2, sin(a1) * r2)
			p.append_array([p00, p01, p10, p10, p01, p11])
			nn.append_array([n0, n0, n1, n1, n0, n1])
			if capped:
				if r2 > 0:
					p.append_array([Vector3(0, h / 2, 0), p11, p01])
					nn.append_array([Vector3.UP, Vector3.UP, Vector3.UP])
				if r1 > 0:
					p.append_array([Vector3(0, -h / 2, 0), p00, p10])
					nn.append_array([Vector3.DOWN, Vector3.DOWN, Vector3.DOWN])
		return [p, nn]
	return _cached("cy%s|%s|%s|%d|%s|%s|%s" % [r1, r2, h, n, capped, arc, arc_start], build)


static func cone(r: float, h: float, n: int = 12) -> Array:
	return cylinder(r, 0.0, h, n)


static func box(w: float, h: float, d: float) -> Array:
	var build := func() -> Array:
		var x := w / 2
		var y := h / 2
		var z := d / 2
		var faces := [
			[Vector3(1, 0, 0), [Vector3(x, -y, -z), Vector3(x, y, -z), Vector3(x, y, z), Vector3(x, -y, z)]],
			[Vector3(-1, 0, 0), [Vector3(-x, -y, z), Vector3(-x, y, z), Vector3(-x, y, -z), Vector3(-x, -y, -z)]],
			[Vector3(0, 1, 0), [Vector3(-x, y, -z), Vector3(-x, y, z), Vector3(x, y, z), Vector3(x, y, -z)]],
			[Vector3(0, -1, 0), [Vector3(-x, -y, z), Vector3(-x, -y, -z), Vector3(x, -y, -z), Vector3(x, -y, z)]],
			[Vector3(0, 0, 1), [Vector3(-x, -y, z), Vector3(x, -y, z), Vector3(x, y, z), Vector3(-x, y, z)]],
			[Vector3(0, 0, -1), [Vector3(x, -y, -z), Vector3(-x, -y, -z), Vector3(-x, y, -z), Vector3(x, y, -z)]],
		]
		var p := PackedVector3Array()
		var nn := PackedVector3Array()
		for f in faces:
			var q: Array = f[1]
			for idx in [0, 1, 2, 0, 2, 3]:
				p.append(q[idx])
				nn.append(f[0])
		return [p, nn]
	return _cached("b%s|%s|%s" % [w, h, d], build)


## Torus in the XY plane.
static func torus(R: float, r: float, nu: int = 24, nv: int = 8, arc: float = TAU) -> Array:
	var f := func(u: float, v: float) -> Array:
		var a := u * arc
		var b := v * TAU
		var nn := Vector3(cos(a) * cos(b), sin(a) * cos(b), sin(b))
		return [Vector3(cos(a) * R, sin(a) * R, 0) + nn * r, nn]
	return _cached("t%s|%s|%d|%d|%s" % [R, r, nu, nv, arc], func(): return _grid(f, nu, nv))


## Flat disc/ring in the XZ plane, double sided.
static func disc(r: float, n: int = 32, r_inner: float = 0.0) -> Array:
	var build := func() -> Array:
		var p := PackedVector3Array()
		var nn := PackedVector3Array()
		for i in n:
			var a0 := TAU * i / n
			var a1 := TAU * (i + 1) / n
			var o0 := Vector3(cos(a0) * r, 0, sin(a0) * r)
			var o1 := Vector3(cos(a1) * r, 0, sin(a1) * r)
			if r_inner > 0:
				var i0 := Vector3(cos(a0) * r_inner, 0, sin(a0) * r_inner)
				var i1 := Vector3(cos(a1) * r_inner, 0, sin(a1) * r_inner)
				p.append_array([i0, o1, o0, i0, i1, o1])
			else:
				p.append_array([Vector3.ZERO, o1, o0])
		var cnt := p.size()
		for i in cnt:
			nn.append(Vector3.UP)
		for i in range(cnt - 1, -1, -1):
			p.append(p[i])
			nn.append(Vector3.DOWN)
		return [p, nn]
	return _cached("d%s|%d|%s" % [r, n, r_inner], build)


## Tube along a polyline, optional taper toward the end.
static func tube(points: Array, r: float, n: int = 8, taper: float = 0.0) -> Array:
	var rings := []
	var m := points.size()
	for i in m:
		var a: Vector3 = points[maxi(i - 1, 0)]
		var b: Vector3 = points[mini(i + 1, m - 1)]
		var R := align_y(b - a).basis
		var rr := r * (1 - taper * i / (m - 1))
		var ring := []
		for k in n:
			var ang := TAU * k / n
			var nn := R * Vector3(cos(ang), 0, sin(ang))
			ring.append([points[i] + nn * rr, nn])
		rings.append(ring)
	var p := PackedVector3Array()
	var nm := PackedVector3Array()
	for i in m - 1:
		for k in n:
			var A: Array = rings[i][k]
			var B: Array = rings[i][(k + 1) % n]
			var C: Array = rings[i + 1][k]
			var D: Array = rings[i + 1][(k + 1) % n]
			for v in [A, B, C, B, D, C]:
				p.append(v[0])
				nm.append(v[1])
	return [p, nm]


## Double-sided flat ellipse in the XY plane.
static func ellipse_plane(rx: float, ry: float, n: int = 24) -> Array:
	var build := func() -> Array:
		var p := PackedVector3Array()
		var nn := PackedVector3Array()
		for i in n:
			var a0 := TAU * i / n
			var a1 := TAU * (i + 1) / n
			var p0 := Vector3(cos(a0) * rx, sin(a0) * ry, 0)
			var p1 := Vector3(cos(a1) * rx, sin(a1) * ry, 0)
			p.append_array([Vector3.ZERO, p0, p1, Vector3.ZERO, p1, p0])
			nn.append_array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD])
		return [p, nn]
	return _cached("e%s|%s|%d" % [rx, ry, n], build)
