class_name DiceThrow
## Works out a whole throw before it is shown: solid dice falling on the table, knocking
## into each other and coming to rest. Played back by DiceStage.

const RATE := 240.0
const KEEP := 4            # one kept frame per four steps: 60 a second
const G := 30.0
const WALL := Vector2(2.75, 1.75)

var shapes: Array = []     # DieShape
var frames: Array = []     # per die: Array of Transform3D
var hits: Array = []       # [seconds, strength]
var length := 0.0


## Throws until the dice land flat, apart and in good time.
static func make(dice: Array, start: Array) -> DiceThrow:
	var last: DiceThrow
	for i in 14:
		last = DiceThrow.new()
		last.shapes = dice
		if last._run(start):
			break
	last._settle()
	return last


func _run(start: Array) -> bool:
	var n := shapes.size()
	var p: Array[Vector3] = []
	var q: Array[Basis] = []
	var v: Array[Vector3] = []
	var w: Array[Vector3] = []
	for i in n:
		p.append(start[i])
		q.append(Basis.from_euler(Vector3(randf_range(-PI, PI), randf_range(-PI, PI), randf_range(-PI, PI))))
		v.append(Vector3(-start[i].x * randf_range(0.1, 0.7) + randf_range(-1.2, 1.2), randf_range(-2.0, 1.0), randf_range(-8.5, -6.0)))
		w.append(Vector3(randf_range(-17, -9), randf_range(-7, 7), randf_range(-9, 9)))
		frames.append([])
	var dt := 1.0 / RATE
	var still := 0
	for step in int(RATE * 2.6):
		var calm := true
		for i in n:
			var s: DieShape = shapes[i]
			v[i].y -= G * dt
			p[i] += v[i] * dt
			var spin := w[i].length()
			if spin > 0.0001:
				q[i] = Basis(w[i] / spin, spin * dt) * q[i]
			if p[i].y < s.size + 0.05:
				_table(i, p, q, v, w, step)
			# the rim of the tray keeps them in
			var room := WALL
			if absf(p[i].x) > room.x and p[i].x * v[i].x > 0.0:
				_hit(step, absf(v[i].x))
				v[i].x *= -0.45
			if p[i].z < -room.y and v[i].z < 0.0 or p[i].z > room.y and v[i].z > 0.0:
				_hit(step, absf(v[i].z))
				v[i].z *= -0.4
			if v[i].length() > 0.16 or w[i].length() > 0.22:
				calm = false
		for i in n:
			for j in range(i + 1, n):
				var d := p[j] - p[i]
				var gap: float = (shapes[i].size + shapes[j].size) * 0.93
				if d.length() < gap:
					var m := d.normalized()
					var close := (v[i] - v[j]).dot(m)
					var push := m * (gap - d.length()) * 0.5
					p[i] -= push
					p[j] += push
					if close > 0.0:
						_hit(step, close)
						v[i] -= m * close * 0.72
						v[j] += m * close * 0.72
						var rub := m.cross(v[i] - v[j]) * 0.5
						w[i] += rub
						w[j] += rub
		if step % KEEP == 0:
			for i in n:
				q[i] = q[i].orthonormalized()
				frames[i].append(Transform3D(q[i], p[i]))
		still = still + 1 if calm else 0
		if still > 16:
			break
	length = (frames[0].size() - 1) * KEEP / RATE
	if still <= 16 or length < 0.9:
		return false
	for i in n:
		var s: DieShape = shapes[i]
		var up := (q[i] * s.frames[s.facing(q[i], Vector3.UP)].z).y
		if up < 0.99 or absf(p[i].x) > WALL.x + 0.1 or absf(p[i].z) > WALL.y + 0.1:
			return false
	return true


func _table(i: int, p: Array[Vector3], q: Array[Basis], v: Array[Vector3], w: Array[Vector3], step: int) -> void:
	var s: DieShape = shapes[i]
	var spin_ease := 2.6 / (s.size * s.size)     # 1 / inertia for a unit of mass
	var deep := 0.0
	for c in s.corners:
		var r := q[i] * c + Vector3(0, -s.bevel, 0)
		var y := p[i].y + r.y
		if y >= 0.0:
			continue
		deep = maxf(deep, -y)
		var vel := v[i] + w[i].cross(r)
		if vel.y >= 0.0:
			continue
		var bounce := 0.34 if vel.y < -1.1 else 0.0
		if vel.y < -1.1:
			_hit(step, -vel.y)
		var arm := r.cross(Vector3.UP)
		var j := -(1.0 + bounce) * vel.y / (1.0 + arm.length_squared() * spin_ease)
		var slide := Vector3(vel.x, 0, vel.z)
		var sp := slide.length()
		var kick := Vector3.UP * j
		if sp > 0.0001:
			var t := slide / sp
			var arm_t := r.cross(t)
			kick -= t * minf(0.42 * j, sp / (1.0 + arm_t.length_squared() * spin_ease))
		v[i] += kick
		w[i] += r.cross(kick) * spin_ease
	if deep > 0.0:
		p[i].y += deep * 0.35
		w[i] *= 0.994
		v[i].x *= 0.998
		v[i].z *= 0.998


func _hit(step: int, force: float) -> void:
	var t := step / RATE
	if force > 0.8 and (hits.is_empty() or t - hits[-1][0] > 0.035):
		hits.append([t, force])


## Eases the last moments so each die lies exactly flat.
func _settle() -> void:
	for i in shapes.size():
		var s: DieShape = shapes[i]
		var fr: Array = frames[i]
		var end: Transform3D = fr[-1]
		var n := end.basis * s.frames[s.facing(end.basis, Vector3.UP)].z
		var fix := Quaternion(n, Vector3.UP)
		var flat := s.inner - end.origin.y
		var k := mini(12, fr.size())
		for j in k:
			var f := smoothstep(0.0, 1.0, (j + 1.0) / k)
			var x: Transform3D = fr[fr.size() - k + j]
			fr[fr.size() - k + j] = Transform3D(Basis(Quaternion.IDENTITY.slerp(fix, f)) * x.basis, x.origin + Vector3(0, flat * f, 0))


func pose(i: int, t: float) -> Transform3D:
	var fr: Array = frames[i]
	var x := clampf(t * RATE / KEEP, 0.0, fr.size() - 1.0)
	var a := int(x)
	var b := mini(a + 1, fr.size() - 1)
	return (fr[a] as Transform3D).interpolate_with(fr[b], x - a)


func _to_string() -> String:
	return "throw %.2fs, %d knocks" % [length, hits.size()]
