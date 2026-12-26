extends "res://scripts/world/dunmarrow.gd"
## The Harrow Wood, east of Dunmarrow: a wide forest one can cross in any direction, with roads and trails between a meadow,
## a windmill and its field, a hunter's shack, a castle ruin, a bandits' camp and one place no road goes to.
## Everything lies round x = 1000, z = 0, so that its map does not fall on those of the other places. North is -Z.
## Other scripts read `spots`; the building helpers (put, wall, lantern, timber_m) come from dunmarrow.gd.

const MID := Vector2(1000, -10)
const HALF := Vector2(142, 114)               # how far one can walk from the middle
const GRID := Rect2(828, -152, 344, 284)      # the land that is drawn, in metres
const ROADS := [      # points, half width
	[[Vector2(852, 30), Vector2(890, 28), Vector2(915, 25), Vector2(940, 22), Vector2(975, 16), Vector2(1010, 10), Vector2(1040, 7), Vector2(1062, 7), Vector2(1076, 17), Vector2(1092, 26)], 1.7],
	[[Vector2(1010, 10), Vector2(1012, 30), Vector2(1016, 50), Vector2(1023, 63)], 1.5],
	[[Vector2(975, 16), Vector2(985, -8), Vector2(996, -30), Vector2(1008, -50), Vector2(1010, -66)], 1.5],
	[[Vector2(940, 22), Vector2(944, 40), Vector2(941, 56), Vector2(938, 70), Vector2(931, 81)], 0.7],
	[[Vector2(938, 70), Vector2(960, 76), Vector2(985, 71), Vector2(1012, 67)], 0.7],
	[[Vector2(915, 25), Vector2(912, 0), Vector2(906, -25), Vector2(914, -46)], 0.7],
	[[Vector2(914, -46), Vector2(945, -58), Vector2(975, -56), Vector2(1005, -46)], 0.7],
	[[Vector2(996, -30), Vector2(1030, -38), Vector2(1052, -44), Vector2(1066, -54), Vector2(1072, -66)], 0.7]]
const VIEWS := [      # kept open, so that one sees where the road is going: from, to, half width
	[Vector2(1011, 26), Vector2(1019, 70), 5.5], [Vector2(1002, -38), Vector2(1010, -60), 6.0], [Vector2(1064, 8), Vector2(1082, 20), 4.0], [Vector2(907, -28), Vector2(912, -44), 3.5]]
const ENTRY := Vector2(866, 30)
const CROSS := Vector2(940, 22)
const LEA := Vector2(938, 78)                 # the meadow
const LEA_R := 26.0
const POND := Vector2(926, 86)
const POND_R := 6.0
const WINDMILL := Vector2(1020, 74)
const FIELD := Rect2(1029, 68, 40, 32)
const TRAMPLED := Vector2(1052, 86)           # the ring in the wheat
const SHACK := Vector2(912, -52)
const SHACK_YAW := 0.64
const RUIN := Vector2(1010, -78)
const BANDITS := Vector2(1092, 28)                # the bandits' camp
const HIDDEN := Vector2(1102, -92)
const HIDDEN_YAW := -0.94
const TOWER := Vector2(11.5, -8.5)            # inside the ruin's own frame
const OLD_ONES := [Vector3(958, 6, 1.1), Vector3(900, -8, 1.0), Vector3(1034, -30, 1.15), Vector3(980, -40, 0.95), Vector3(1086, -58, 1.2), Vector3(1070, -84, 1.1), Vector3(1090, -104, 1.15), Vector3(965, 52, 0.9), Vector3(1118, -20, 1.05), Vector3(884, 62, 1.0)]
## The ruin's walls in its own frame: from, to, half as thick.
const RUIN_WALLS := [
	[Vector2(-16, 13), Vector2(-1.6, 13), 0.7], [Vector2(1.6, 13), Vector2(16, 13), 0.7],
	[Vector2(16, 13), Vector2(16, -4), 0.7], [Vector2(-16, -13), Vector2(-9, -13), 0.65], [Vector2(5, -13), Vector2(8, -13), 0.65],
	[Vector2(-16, -13), Vector2(-16, 13), 0.65], [Vector2(-9, -13), Vector2(5, -13), 0.6],
	[Vector2(5, -13), Vector2(5, -2.4), 0.55], [Vector2(-9, -13), Vector2(-9, -7.35), 0.55], [Vector2(-9, -5.5), Vector2(-9, -2.4), 0.55],
	[Vector2(7.8, -4.8), Vector2(10.55, -4.8), 0.55], [Vector2(12.45, -4.8), Vector2(15.2, -4.8), 0.55], [Vector2(15.2, -4.8), Vector2(15.2, -12.2), 0.55],
	[Vector2(15.2, -12.2), Vector2(7.8, -12.2), 0.55], [Vector2(7.8, -12.2), Vector2(7.8, -4.8), 0.55],
	[Vector2(-13.05, 6.6), Vector2(-13.05, -8.2), 0.18], [Vector2(-15.4, -8.45), Vector2(-13.0, -8.45), 0.18]]

var grid := PackedFloat32Array()              # the height of the ground, once a metre
var road_g := PackedFloat32Array()            # how far the edge of the nearest road is
var gw := 0
var gh := 0
var decks := []                               # [centre, half size, yaw, height at the far end, height at the near end]: floors above the ground
var sails: Node3D
var wind := 1.0
var ruin_y := 0.0


# ---------------- the lie of the land ----------------
static func brook_x(z: float) -> float:
	return 1050.0 + 27.0 * smoothstep(18.0, 74.0, z) - 10.0 * smoothstep(-60.0, -120.0, z) + 2.6 * sin(z * 0.075)


static func brook_y(z: float) -> float:
	return lerpf(3.1, 0.4, clampf((z + 140.0) / 260.0, 0.0, 1.0))


static func ruin_at(l: Vector2) -> Vector2:
	return RUIN + l


## Outside of where one can walk, negative inside.
static func room(p: Vector2) -> float:
	var k := (p - MID).abs() - HALF + Vector2(24, 24)
	var d := Vector2(maxf(k.x, 0.0), maxf(k.y, 0.0)).length() + minf(maxf(k.x, k.y), 0.0) - 24.0
	d += 2.2 * sin(p.x * 0.09) + 2.0 * sin(p.y * 0.11 + 1.0)
	return minf(d, seg_d(p, Vector2(850, 30), Vector2(870, 30)) - 2.6) if p.x < 880.0 else d


func road_d(p: Vector2) -> float:
	var i := int(p.x - GRID.position.x + 0.5)
	var j := int(p.y - GRID.position.y + 0.5)
	return road_g[clampi(j, 0, gh - 1) * gw + clampi(i, 0, gw - 1)]


## How far from anything that was built, trodden or cut. Below 0: no tree belongs here.
func wild_d(p: Vector2) -> float:
	var d := road_d(p)
	d = minf(d, p.distance_to(LEA) - LEA_R + 3.0 * sin(atan2(p.y - LEA.y, p.x - LEA.x) * 3.0))
	d = minf(d, p.distance_to(WINDMILL) - 13.0)
	for v in VIEWS:
		d = minf(d, seg_d(p, v[0], v[1]) - v[2])
	var f := (p - FIELD.get_center()).abs() - FIELD.size / 2.0
	d = minf(d, maxf(f.x, f.y) - 2.0)
	d = minf(d, p.distance_to(SHACK + Vector2(1.0, 2.0)) - 8.0)
	var c := (p - RUIN).abs() - Vector2(19.5, 17.0)
	d = minf(d, maxf(c.x, c.y))
	d = minf(d, p.distance_to(BANDITS) - 13.5)
	d = minf(d, p.distance_to(HIDDEN) - 5.6)
	d = minf(d, p.distance_to(CROSS) - 4.5)
	return minf(d, absf(p.x - brook_x(p.y)) - 2.8)


func _raw(x: float, z: float, rd: float) -> float:
	var p := Vector2(x, z)
	var h := 4.6 + n1.get_noise_2d(x * 0.33, z * 0.33) * 7.5 + n1.get_noise_2d(x, z) * 1.5 * smoothstep(0.0, 7.0, rd) + n2.get_noise_2d(x, z) * 0.22
	var o := room(p)
	if o > -2.0:
		h += minf(9.0, 0.05 * pow(o + 2.0, 2.0)) * smoothstep(3.0, 8.0, absf(z - 30.0) + maxf(0.0, x - 872.0))
	# the brook in its bed, and the ways down to it
	var w := absf(x - brook_x(z))
	var by := brook_y(z)
	h = lerpf(minf(h, by + 0.75 + 0.1 * w), h, smoothstep(5.0, 24.0, w))
	# flat places
	h = _flat(h, p.distance_to(LEA), 15.0, 38.0, 2.6 + n1.get_noise_2d(x * 0.8, z * 0.8) * 1.2)
	h = _flat(h, p.distance_to(WINDMILL), 8.0, 20.0, 5.4)
	var f := (p - FIELD.get_center()).abs() - FIELD.size / 2.0
	h = _flat(h, maxf(maxf(f.x, f.y), 0.0), 0.5, 11.0, 4.0 + (WINDMILL.x + 14.0 - x) * 0.055)
	h = _flat(h, p.distance_to(SHACK), 5.5, 15.0, 5.6)
	var c := (p - RUIN).abs() - Vector2(17.0, 14.0)
	h = _flat(h, maxf(maxf(c.x, c.y), 0.0), 1.0, 22.0, 8.6)
	h = _flat(h, p.distance_to(BANDITS), 10.0, 24.0, 3.4 + n1.get_noise_2d(x, z) * 0.35)
	h = _flat(h, p.distance_to(HIDDEN), 5.0, 13.0, 4.8)
	var e := (1.0 - smoothstep(3.0, 11.0, p.distance_to(HIDDEN + Vector2(5.2, -5.4)))) * 4.0      # the hill it goes into
	h += e * smoothstep(3.0, 6.0, p.distance_to(HIDDEN))
	h -= 0.16 * (1.0 - smoothstep(-0.7, 0.9, rd))
	h = lerpf(minf(h, by - 0.38 + n2.get_noise_2d(x * 2.0, z * 2.0) * 0.16), h, smoothstep(1.3, 3.6, w))
	var pd := p.distance_to(POND)
	return lerpf(minf(h, 1.35), h, smoothstep(POND_R - 2.0, POND_R + 1.2, pd + n2.get_noise_2d(x, z) * 1.5))


static func _flat(h: float, d: float, r0: float, r1: float, y: float) -> float:
	return lerpf(y, h, smoothstep(r0, r1, d))


func _survey() -> void:
	gw = int(GRID.size.x) + 1
	gh = int(GRID.size.y) + 1
	road_g.resize(gw * gh)
	road_g.fill(12.0)
	for r in ROADS:
		var pts: Array = r[0]
		for k in pts.size() - 1:
			var a: Vector2 = pts[k]
			var b: Vector2 = pts[k + 1]
			var box := Rect2(a, Vector2.ZERO).expand(b).grow(13.0)
			for j in range(maxi(0, int(box.position.y - GRID.position.y)), mini(gh, int(box.end.y - GRID.position.y) + 1)):
				for i in range(maxi(0, int(box.position.x - GRID.position.x)), mini(gw, int(box.end.x - GRID.position.x) + 1)):
					var d := seg_d(GRID.position + Vector2(i, j), a, b) - float(r[1])
					if d < road_g[j * gw + i]:
						road_g[j * gw + i] = d
	grid.resize(gw * gh)
	for j in gh:
		for i in gw:
			grid[j * gw + i] = _raw(GRID.position.x + i, GRID.position.y + j, road_g[j * gw + i])


func soil(x: float, z: float) -> float:
	var u := clampf(x - GRID.position.x, 0.0, gw - 1.001)
	var v := clampf(z - GRID.position.y, 0.0, gh - 1.001)
	var i := int(u)
	var j := int(v)
	var k := j * gw + i
	u -= i
	v -= j
	if u + v < 1.0:      # the same two triangles that are drawn
		return grid[k] + (grid[k + 1] - grid[k]) * u + (grid[k + gw] - grid[k]) * v
	return grid[k + gw + 1] + (grid[k + gw] - grid[k + gw + 1]) * (1.0 - u) + (grid[k + 1] - grid[k + gw + 1]) * (1.0 - v)


func height(x: float, z: float) -> float:
	var h := soil(x, z)
	for d in decks:
		var l: Vector2 = Vector2(x, z) - d[0]
		if absf(l.x) + absf(l.y) > 14.0:
			continue
		l = l.rotated(d[2])
		if absf(l.x) <= d[1].x and absf(l.y) <= d[1].y:
			h = maxf(h, lerpf(d[3], d[4], (l.y / d[1].y + 1.0) * 0.5))
	return h


func settle(p: Vector2, r: float = 0.32) -> Vector2:
	for n in 3:
		for b in cells.get(Vector2i(floori(p.x / 4.0), floori(p.y / 4.0)), []):
			var d: Vector2 = p - b[0]
			var lim: float = b[1] + r
			if d.length() < lim:
				p = b[0] + (d.normalized() if d.length() > 0.001 else Vector2.RIGHT) * lim
		p = _off_walls(p, r)
		var o := room(p)
		if o > 0.0:
			var e := 0.15
			var g := Vector2(room(p + Vector2(e, 0)) - room(p - Vector2(e, 0)), room(p + Vector2(0, e)) - room(p - Vector2(0, e)))
			if g.length() > 0.0001:
				p -= g.normalized() * o
	return p


func _off_walls(p: Vector2, r: float) -> Vector2:
	for q in rects:
		var to: Vector2 = p - q[0]
		if absf(to.x) + absf(to.y) > (q[1].x + q[1].y + r) * 1.5:
			continue
		var l := to.rotated(q[2])
		var over := Vector2(q[1].x + r - absf(l.x), q[1].y + r - absf(l.y))
		if over.x > 0.0 and over.y > 0.0:
			if over.x < over.y:
				l.x += over.x * (1.0 if l.x >= 0.0 else -1.0)
			else:
				l.y += over.y * (1.0 if l.y >= 0.0 else -1.0)
			p = q[0] + l.rotated(-q[2])
	return p


func lens_fits(p: Vector2) -> bool:
	return _off_walls(p, 0.12).distance_to(p) < 0.01 and room(p) < 0.4


## What a night's camp looks like if it is made here (camp_ground.gd).
func camp_theme(p: Vector2) -> String:
	for c in [["shack", SHACK, 20.0], ["ruin", RUIN, 30.0], ["bandit", BANDITS, 26.0], ["meadow", LEA, LEA_R + 6.0], ["mill", WINDMILL, 22.0], ["mill", FIELD.get_center(), 28.0]]:
		if p.distance_to(c[1]) < c[2]:
			return c[0]
	return "hollow" if p.distance_to(HIDDEN) < 45.0 else "wood"


func surface_at(p: Vector2) -> String:
	for d in decks:
		var l: Vector2 = (p - d[0]).rotated(d[2])
		if absf(l.x) <= d[1].x and absf(l.y) <= d[1].y:
			return d[5]
	if soil(p.x, p.y) < brook_y(p.y) - 0.06 and absf(p.x - brook_x(p.y)) < 4.0 or p.distance_to(POND) < POND_R and soil(p.x, p.y) < 1.8:
		return "splash"
	var c := p - RUIN
	if absf(c.x) < 16.0 and absf(c.y) < 13.0 and c.y < -1.0:
		return "stone"
	return "sand" if road_d(p) < 0.0 else "leaf"


func deck(at: Vector2, half: Vector2, yaw: float, far: float, near: float, feel: String) -> void:
	decks.append([at, half, yaw, far, near, feel])


# ---------------- building ----------------
func timber_m(id: String) -> Material:
	if id == "ivy":
		return fol_m["ivy"]
	if id == "canvas":
		return cloth
	return super(id)


func build(_with_out: bool) -> void:
	_stuffs()
	_more_leaves()
	# nothing low down is bright here: withered and dull, like the rest of the wood
	for spec in [["hazel", Color(0.33, 0.31, 0.22), Color(0.36, 0.23, 0.13)], ["bramble", Color(0.3, 0.3, 0.24), Color(0.33, 0.2, 0.14)], ["dock", Color(0.3, 0.32, 0.22), Color(0.3, 0.2, 0.12)], ["nettle", Color(0.32, 0.36, 0.26), Color(0.27, 0.24, 0.16)], ["tallgrass", Color(0.3, 0.28, 0.21), Color(0.3, 0.24, 0.15)]]:
		fol_m[spec[0]].set_shader_parameter("tint", spec[1])
		fol_m[spec[0]].set_shader_parameter("dry", spec[2])
		fol_m[spec[0]].set_shader_parameter("glow", 0.14)
	road("harrow_road", Rect2(850, -126, 290, 232))
	ground_m.set_shader_parameter("floor_a", load("res://assets/nature/wood_floor.png"))
	ground_m.set_shader_parameter("floor_n", load("res://assets/nature/wood_floor_n.png"))
	ground_m.set_shader_parameter("wild", 0.8)
	_survey()
	ruin_y = soil(RUIN.x, RUIN.y)
	_land()
	_water()
	_castle()
	_windmill()
	_shack()
	_camp_den()
	_lea()
	_by_the_way()
	_trees()
	spots["bandit_post"] = Vector2(1098, 20.36)      # her back against it
	spots["ruin_hall"] = Vector2(1010, -80)
	spots["shack_door"] = out_of(SHACK, SHACK_YAW, Vector2(0, 3.9))
	spots["cult_mouth"] = HIDDEN
	spots["cult_yaw"] = HIDDEN_YAW
	spots["wander"] = [Vector2(960, 30), Vector2(944, 60), Vector2(1008, 52), Vector2(1030, 4), Vector2(990, -30), Vector2(938, -38), Vector2(1052, -34)]
	for r in [[Rect2(1030, -140, 100, 100), 0.075], [Rect2(1036, -40, 80, 130), 0.045], [Rect2(890, 50, 90, 60), 0.035], [Rect2(960, -120, 90, 80), 0.04], [Rect2(860, -100, 90, 90), 0.055]]:
		Nature.mist(out, r[0], soil, r[1], 1.5, Color(0.56, 0.64, 0.66))
	built = true


func _land() -> void:
	var tile := 43
	for tj in range(0, gh - 1, tile):
		for ti in range(0, gw - 1, tile):
			var w := mini(tile, gw - 1 - ti)
			var d := mini(tile, gh - 1 - tj)
			var vs := PackedVector3Array()
			var ns := PackedVector3Array()
			var cs := PackedColorArray()
			var ix := PackedInt32Array()
			for j in range(tj, tj + d + 1):
				for i in range(ti, ti + w + 1):
					var x := GRID.position.x + i
					var z := GRID.position.y + j
					var k := j * gw + i
					vs.append(Vector3(x, grid[k], z))
					ns.append(Vector3(grid[k - (1 if i > 0 else 0)] - grid[k + (1 if i < gw - 1 else 0)], 2.0, grid[k - (gw if j > 0 else 0)] - grid[k + (gw if j < gh - 1 else 0)]).normalized())
					var p := Vector2(x, z)
					var mud := 1.0 - smoothstep(-0.2, 2.2, road_g[k] + n2.get_noise_2d(x, z) * 1.4)
					mud = maxf(mud, 0.9 * (1.0 - smoothstep(7.0, 12.0, p.distance_to(BANDITS))))
					mud = maxf(mud, 1.0 - smoothstep(1.6, 4.0, absf(x - brook_x(z))))
					mud = maxf(mud, 1.0 - smoothstep(POND_R - 1.0, POND_R + 1.6, p.distance_to(POND)))
					mud = maxf(mud, 0.8 * (1.0 - smoothstep(4.0, 7.5, p.distance_to(SHACK))))
					var f := (p - FIELD.get_center()).abs() - FIELD.size / 2.0
					mud = maxf(mud, 0.75 * (1.0 - smoothstep(0.0, 1.5, maxf(f.x, f.y))))
					var green := clampf(0.5 + n1.get_noise_2d(x * 2.4 + 50.0, z * 2.4) * 1.5, 0.0, 1.0)
					green = maxf(green, 1.0 - smoothstep(LEA_R - 2.0, LEA_R + 5.0, p.distance_to(LEA)))
					var c := (p - RUIN).abs() - Vector2(18.0, 16.0)
					green = maxf(green, 0.9 * (1.0 - smoothstep(0.0, 9.0, maxf(c.x, c.y))))
					cs.append(Color(0.0, mud, green * (1.0 - mud * 0.6)))
			for j in d:
				for i in w:
					var a := j * (w + 1) + i
					ix.append_array([a, a + 1, a + w + 1, a + 1, a + w + 2, a + w + 1])
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = vs
			arr[Mesh.ARRAY_NORMAL] = ns
			arr[Mesh.ARRAY_COLOR] = cs
			arr[Mesh.ARRAY_INDEX] = ix
			var am := ArrayMesh.new()
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			Kit.shape(out, am, Vector3.ZERO, ground_m)


func _pool(w: MeshInstance3D) -> void:
	var m := w.material_override as ShaderMaterial
	m.set_shader_parameter("swell", 0.0)
	m.set_shader_parameter("foam_amount", 0.0)
	m.set_shader_parameter("pool", 1.0)


func _water() -> void:
	for part in 5:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n := 42
		for i in n + 1:
			var z := -140.0 + (part * n + i) * 1.25
			for s in [-1.0, 1.0]:
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(s, z))
				st.add_vertex(Vector3(brook_x(z) + s * 3.2, brook_y(z), z))
		for i in n:
			for k in [0, 1, 2, 1, 3, 2]:
				st.add_index(i * 2 + k)
		var w := Kit.sea(out, Vector2(2, 2), Vector3.ZERO)
		w.mesh = st.commit()
		_pool(w)
	_pool(Kit.sea(out, Vector2(16, 16), Vector3(POND.x, 1.82, POND.y)))
	# the bridge: split logs on two trunks
	var bz := 7.0
	var bx := brook_x(bz)
	var y := maxf(soil(bx - 4.4, bz), soil(bx + 4.4, bz)) + 0.12
	var b := Node3D.new()
	out.add_child(b)
	for s in [-1.05, 1.05]:
		Kit.beam(b, Vector3(bx - 4.8, y - 0.2, bz + s), Vector3(bx + 4.8, y - 0.2, bz + s), 0.17, dark, 8)
		for x in [-3.6, 0.0, 3.6]:
			Kit.beam(b, Vector3(bx + x, y - 0.1, bz + s * 1.3), Vector3(bx + x, y + 0.95, bz + s * 1.3), 0.06, dark, 7)
		Kit.beam(b, Vector3(bx - 3.9, y + 0.88, bz + s * 1.3), Vector3(bx + 3.9, y + 0.86, bz + s * 1.3), 0.05, dark, 7)
		wall(Vector2(bx, bz + s * 1.36), Vector2(3.8, 0.06), 0.0)
	for i in 32:
		Kit.box(b, Vector3(0.28, 0.07, 2.7 + rng.randf() * 0.25), Vector3(bx - 4.6 + i * 0.297, y - 0.03 + rng.randf() * 0.015, bz), wood, Vector3(0, rng.randf_range(-3, 3), rng.randf_range(-1, 1)))
	Kit.bake(b)
	deck(Vector2(bx, bz), Vector2(4.75, 1.4), 0.0, y, y, "wood")
	spots["bridge"] = Vector2(bx, bz)
	for i in 9:          # stones to cross on, where the last trail comes to the water
		var z := -43.6 + 0.3 * sin(i * 2.0)
		_rock(out, Vector3(brook_x(z) - 3.0 + i * 0.75, brook_y(z) - 0.12, z), 0.42, false)
	for i in 60:
		var z := rng.randf_range(-118, 100)
		var s := 1.0 if rng.randf() < 0.5 else -1.0
		var p := Vector2(brook_x(z) + s * rng.randf_range(2.2, 3.8), z)
		if road_d(p) > 0.8 and p.distance_to(Vector2(bx, bz)) > 5.5:
			_rock(out, at3(p, -0.08), rng.randf_range(0.25, 0.8), false)
	for i in 20:
		var a := TAU * i / 20.0
		var p := POND + Vector2(cos(a), sin(a)) * rng.randf_range(POND_R - 0.4, POND_R + 0.7)
		if p.distance_to(Vector2(931, 81)) > 2.0:
			_rock(out, at3(p, -0.1), rng.randf_range(0.3, 0.75), false)


func _castle() -> void:
	for id in ["r_gate", "r_east", "r_stairs", "r_hall", "r_tower"]:
		put(out, id, Vector3(RUIN.x, ruin_y, RUIN.y), 0.0)
	for w in RUIN_WALLS:
		var a: Vector2 = w[0]
		var b: Vector2 = w[1]
		wall(RUIN + (a + b) / 2.0, Vector2(a.distance_to(b) / 2.0, w[2]) if absf(a.y - b.y) < 0.1 else Vector2(w[2], a.distance_to(b) / 2.0), 0.0)
	# the stair in the west, and the walk it leads to
	deck(RUIN + Vector2(-14.35, 3.75), Vector2(1.05, 3.85), 0.0, ruin_y + 3.3, ruin_y + 0.05, "stone")
	deck(RUIN + Vector2(-14.35, -4.2), Vector2(1.3, 4.2), 0.0, ruin_y + 3.28, ruin_y + 3.28, "stone")
	for q in [Vector2(-5.4, -5.2), Vector2(1.4, -5.2), Vector2(-5.4, -8.8), Vector2(1.4, -8.8)]:
		block(RUIN + q, 0.5)
	wall(RUIN + Vector2(-2, -11.8), Vector2(0.55, 0.55), 0.0)
	block(RUIN + Vector2(-2.7, 13.7), 0.55)
	block(RUIN + Vector2(2.7, 13.7), 0.55)
	block(RUIN + TOWER + Vector2(1.5, -1.7), 1.1)
	for q in [Vector3(-9.5, 12.4, 1.3), Vector3(-12.0, 14.8, 1.0), Vector3(-8.4, 0.8, 1.1), Vector3(6.6, 0.6, 1.0), Vector3(14.4, 5.8, 1.2), Vector3(18.0, 4.8, 0.9), Vector3(9.0, 14.9, 1.2), Vector3(-17.8, -9.0, 1.1), Vector3(-12.0, -11.0, 1.2), Vector3(3.2, -3.0, 0.8)]:
		var p := RUIN + Vector2(q.x, q.y)
		put(out, "r_rubble", at3(p, -0.08), q.x * 7.0).scale = Vector3.ONE * q.z
		block(p, 0.8 * q.z)
	spots["ruin_gate"] = RUIN + Vector2(0, 15)
	spots["ruin_seat"] = RUIN + Vector2(-2, -10.4)
	spots["ruin_walk"] = RUIN + Vector2(-14.3, -6.6)
	spots["ruin_tower"] = RUIN + TOWER + Vector2(-1.2, -0.6)


func _windmill() -> void:
	var at := WINDMILL
	var yaw := 0.55
	var h := put(out, "h_windmill", at3(at), yaw)
	block(at, 2.95)
	sails = Node3D.new()
	h.add_child(sails)
	sails.position = Vector3(0, 7.62, 3.0)
	put(sails, "h_sails", Vector3.ZERO, 0.0)
	spots["windmill_door"] = out_of(at, yaw, Vector2(0, 3.3))
	put(out, "p_cart", at3(out_of(at, yaw, Vector2(5.4, 1.5))), 0.9)
	wall(out_of(at, yaw, Vector2(5.4, 1.5)), Vector2(1.4, 0.85), 0.9)
	block(out_of(at, yaw, Vector2(1.6, 3.0)), 0.6)
	block(out_of(at, yaw, Vector2(-1.75, 2.75)), 0.6)
	# the field, a fence that has mostly given up, and what stands in the wheat
	var c := FIELD
	var i := 0
	for side in [[c.position, Vector2(c.end.x, c.position.y)], [Vector2(c.end.x, c.position.y), c.end], [Vector2(c.position.x, c.end.y), c.end], [c.position, Vector2(c.position.x, c.end.y)]]:
		var a: Vector2 = side[0]
		var b: Vector2 = side[1]
		var n := int(a.distance_to(b) / 2.6)
		for k in n:
			i += 1
			var p := a.lerp(b, (k + 0.5) / n)
			if i % 5 == 0 or i % 7 == 3 or p.distance_to(WINDMILL) < 7.0 or p.distance_to(Vector2(1030, 76)) < 3.0:
				continue
			var dir := (b - a).normalized()
			put(out, "p_rail", at3(p), atan2(-dir.y, dir.x))
			wall(p, Vector2(1.3, 0.1), atan2(-dir.y, dir.x))
	spots["scarecrow"] = Vector2(1040, 78)
	put(out, "p_crow", at3(spots["scarecrow"]), -1.2)
	block(spots["scarecrow"], 0.25)
	spots["trampled"] = TRAMPLED
	for q in [Vector2(1033, 71), Vector2(1036, 70)]:
		put(out, "p_hay", at3(q), q.x)
		block(q, 1.2)


func _shack() -> void:
	var h := put(out, "h_shack", at3(SHACK), SHACK_YAW)
	var w := 5.6
	var d := 4.4
	for s in [[Vector2(0, -d / 2), Vector2(w / 2 + 0.15, 0.17)], [Vector2(-w / 2, 0), Vector2(0.17, d / 2)], [Vector2(w / 2, 0), Vector2(0.17, d / 2)], [Vector2(-1.7, d / 2), Vector2(1.18, 0.17)], [Vector2(1.7, d / 2), Vector2(1.18, 0.17)],
			[Vector2(-w / 2 + 0.45, 0), Vector2(0.45, 0.85)], [Vector2(1.65, -d / 2 + 0.6), Vector2(1.0, 0.45)], [Vector2(-0.6, -d / 2 + 0.55), Vector2(0.85, 0.34)], [Vector2(w / 2 + 0.42, -0.9), Vector2(0.28, 1.05)]]:
		wall(out_of(SHACK, SHACK_YAW, s[0]), s[1], SHACK_YAW)
	block(out_of(SHACK, SHACK_YAW, Vector2(0.98, d / 2 + 0.55)), 0.2)      # the open door
	block(out_of(SHACK, SHACK_YAW, Vector2(0.75, d / 2 + 0.3)), 0.12)
	deck(SHACK, Vector2(w / 2, d / 2 + 0.1), SHACK_YAW, h.position.y + 0.165, h.position.y + 0.165, "wood")
	Kit.ball(h, 0.16, Vector3(-w / 2 + 0.45, 0.27, 0), Kit.glow(Color(1.0, 0.22, 0.04), 0.9), Vector3(1.3, 0.25, 1.6))
	var l := Kit.lamp(h, Vector3(-w / 2 + 1.0, 0.6, 0), Color(1.0, 0.45, 0.18), 1.1, 5.5)
	l.shadow_enabled = false
	var c := Kit.lamp(h, Vector3(0.0, 1.35, -1.5), Color(1.0, 0.62, 0.3), 0.7, 3.5)
	c.shadow_enabled = false
	Kit.box(h, Vector3(0.02, 0.05, 0.02), Vector3(0.0, 1.07, -1.75), Kit.glow(Color(1.0, 0.6, 0.25), 6.0))
	spots["shack_in"] = out_of(SHACK, SHACK_YAW, Vector2(-w / 2 + 0.75, 1.3))     # between the stove and the wall
	spots["shack_table"] = out_of(SHACK, SHACK_YAW, Vector2(-0.6, -1.65))
	spots["shack_bed"] = out_of(SHACK, SHACK_YAW, Vector2(1.5, -1.6))
	spots["shack_marks"] = out_of(SHACK, SHACK_YAW, Vector2(-1.7, 2.35))
	stand("p_rack", out_of(SHACK, SHACK_YAW, Vector2(-4.4, 1.6)), SHACK_YAW + 0.5, 0.6)
	stand("p_chop", out_of(SHACK, SHACK_YAW, Vector2(3.4, 4.2)), 1.0, 0.7)
	stand("p_rack", out_of(SHACK, SHACK_YAW, Vector2(-5.0, 4.2)), SHACK_YAW - 0.3, 0.6)
	lantern(out_of(SHACK, SHACK_YAW, Vector2(-0.95, 2.55)), 1.75)


func _camp_den() -> void:
	var c := BANDITS
	for t in [["h_tent", Vector2(-6.5, 4.5), 2.2, 1.3], ["h_tent", Vector2(-1.5, 8.2), 3.0, 1.3], ["h_leanto", Vector2(5.5, 6.5), 3.9, 1.4], ["h_tent", Vector2(8.6, -0.5), 4.9, 1.3]]:
		var p: Vector2 = c + t[1]
		put(out, t[0], at3(p, -0.03), t[2])
		wall(p, Vector2(t[3], 1.4), t[2])
	put(out, "h_lookout", at3(c + Vector2(-4.5, -10.8)), 0.6)
	for q in [Vector2(-1.1, -1.1), Vector2(1.1, -1.1), Vector2(1.1, 1.1), Vector2(-1.1, 1.1)]:
		block(c + Vector2(-4.5, -10.8) + q.rotated(-0.6), 0.16)
	for a in [0.5, 0.95, 1.4, 1.85, 2.3, 4.45, 4.9, 5.35, 5.8, 6.25]:
		var p := c + Vector2(cos(a), sin(a)) * 12.6
		put(out, "h_spikes", at3(p, -0.04), PI / 2.0 - a)
		wall(p, Vector2(1.5, 0.5), PI / 2.0 - a)
	# the fire, logs to sit on, a spit
	var f := at3(c)
	var g := Node3D.new()
	out.add_child(g)
	for i in 11:
		var a := TAU * i / 11.0
		Kit.shape(g, Kit.rock_mesh(i % 5 + 20, 0.4, 12), f + Vector3(cos(a) * 0.62, 0.04, sin(a) * 0.62), stone).scale = Vector3.ONE * 0.16
	for i in 6:
		Kit.beam(g, f + Vector3(cos(i * 1.05) * 0.42, 0.04, sin(i * 1.05) * 0.42), f + Vector3(0, 0.3, 0), 0.05, dark)
	for s in [-1.0, 1.0]:
		Kit.beam(g, f + Vector3(s * 0.95, -0.1, 0.1), f + Vector3(s * 0.95, 1.05, 0), 0.035, dark)
	Kit.beam(g, f + Vector3(-1.1, 1.0, 0), f + Vector3(1.1, 1.0, 0), 0.02, iron)
	Kit.ball(g, 0.16, f + Vector3(0.1, 0.99, 0), Kit.mat(Color(0.13, 0.05, 0.025), 0.45, 0.0, "grain_n", 5.0), Vector3(1.9, 0.8, 0.8))
	for q in [[2.1, 0.4], [2.2, 2.3], [2.0, 4.2]]:
		var p := c + Vector2(cos(q[1]), sin(q[1])) * float(q[0])
		var d := Vector3(-sin(q[1]), 0, cos(q[1])) * 0.85
		Kit.beam(g, at3(p, 0.17) - d, at3(p, 0.17) + d, 0.19, bark_m["dead"], 10)
		wall(p, Vector2(0.85, 0.2), PI / 2.0 - q[1])
	Kit.bake(g)
	Mood.fire(out, f + Vector3(0, 0.15, 0), 1.1, 3.2, 11.0)
	block(c, 0.75)
	# what they took from other people
	stand("p_goods", c + Vector2(3.4, 9.6), 2.9, 0.9)
	stand("p_goods_b", c + Vector2(-9.2, 0.6), 1.4, 0.7)
	put(out, "p_cart_b", at3(c + Vector2(1.5, -9.0)), 0.4)
	wall(c + Vector2(1.5, -9.0), Vector2(1.4, 0.85), 0.4)
	Ship.crate(self, at3(c + Vector2(6.2, 3.2)), 0.62, 0.7)
	block(c + Vector2(6.2, 3.2), 0.5)
	spots["bandit_chest"] = c + Vector2(6.2, 3.2)
	spots["bandit_fire"] = c
	spots["bandit_gate"] = c + Vector2(-11.0, -6.5)
	# the post, with room round it
	var post := Vector2(1098, 20)
	Kit.cyl(out, 0.13, 0.16, 3.0, at3(post, 1.2), timber_m("pole"), Vector3(1.5, 0, 1), 9)
	Kit.cyl(out, 0.175, 0.175, 0.16, at3(post, 1.25), timber_m("rope"), Vector3.ZERO, 9)
	block(post, 0.16)
	for q in [Vector2(-3.4, -4.6), Vector2(5.0, 2.0)]:
		put(out, "p_post", at3(c + q), 0.0)
		lantern(c + q + Vector2(0.43, 0), 2.09)
		block(c + q, 0.1)
	put(out, "h_cage", at3(Vector2(1070, 4.0)), 2.2)      # what they think of people who don't pay
	block(Vector2(1070, 4.0), 0.14)
	spots["cage"] = Vector2(1070.6, 5.0)


func _lea() -> void:
	# somebody's grave, somebody's stool by the water, and a gate with no fence
	var p := LEA + Vector2(9.0, 5.0)
	for i in 14:
		var a := TAU * i / 14.0
		_rock(out, at3(p + Vector2(cos(a) * 1.05, sin(a) * 0.55), -0.02), 0.16, false)
	var s := _rock(out, at3(p + Vector2(-1.35, 0), 0.25), 0.55, false)
	s.scale = Vector3(0.22, 0.85, 0.5)
	s.rotation = Vector3(0, 0.1, 0.08)
	block(p + Vector2(-1.35, 0), 0.25)
	spots["lea_grave"] = p
	put(out, "p_bench", at3(POND + Vector2(5.6, -3.4)), 2.2)
	block(POND + Vector2(5.6, -3.4), 0.45)
	spots["pond"] = POND + Vector2(4.8, -4.6)
	for x in [-1.1, 1.1]:
		Kit.beam(out, at3(LEA + Vector2(3.0 + x, -21.0), -0.2), at3(LEA + Vector2(3.0 + x, -21.0), 1.25), 0.08, timber_m("pole"), 8)
		block(LEA + Vector2(3.0 + x, -21.0), 0.1)
	put(out, "p_rail", at3(LEA + Vector2(5.3, -21.1)), 0.1)
	wall(LEA + Vector2(5.3, -21.1), Vector2(1.3, 0.1), 0.1)


## Half dug, with square corners. Ilka stands in it.
func _open_grave(p: Vector2) -> void:
	spots["ilka_grave"] = p
	var dark := Kit.mat(Color(0.012, 0.009, 0.007), 1.0)
	var earth := Kit.mat(Color(0.075, 0.052, 0.036), 1.0, 0.0, "grain_n", 1.2)
	Kit.box(out, Vector3(0.95, 0.05, 2.0), at3(p, 0.03), dark)
	for s in [[Vector2(-0.6, 0), Vector3(0.24, 0.16, 2.3)], [Vector2(0.6, 0), Vector3(0.24, 0.13, 2.3)], [Vector2(0, -1.12), Vector3(1.4, 0.15, 0.24)], [Vector2(0, 1.12), Vector3(1.4, 0.12, 0.24)]]:
		Kit.box(out, s[1], at3(p + s[0], 0.03), earth)
	for i in 34:        # what came out of it
		var q := Vector2(-1.55 + rng.randfn(0, 0.26), rng.randfn(0, 0.6))
		var up := 0.42 * exp(-pow((q.x + 1.55) * 2.4, 2.0) - q.y * q.y * 0.9)
		Kit.ball(out, rng.randf_range(0.12, 0.24), at3(p + q, up * 0.7), earth, Vector3(1.0, 0.7, 1.0))
	Kit.beam(out, at3(p + Vector2(-1.35, 0.9), 0.1), at3(p + Vector2(-1.7, 1.0), 1.25), 0.018, timber_m("pole"), 7)
	Kit.box(out, Vector3(0.2, 0.28, 0.02), at3(p + Vector2(-1.31, 0.89), 0.06), iron, Vector3(0, 10, 16))
	block(p + Vector2(-1.55, 0), 0.6)


func _by_the_way() -> void:
	stand("h_sign", CROSS + Vector2(1.5, -3.6), 0.35, 0.14)
	spots["sign"] = CROSS + Vector2(1.5, -3.0)
	stand("p_shrine", Vector2(964.5, 21.5), 3.0, 0.4)
	spots["wayside"] = Vector2(964.5, 20.8)
	# a cart that did not get to the castle road's end
	put(out, "p_cart_b", at3(Vector2(983.2, -14.0), 0.02), 1.3).rotation.z = 0.14
	wall(Vector2(983.2, -14.0), Vector2(1.4, 0.85), 1.3)
	put(out, "p_wheel", at3(Vector2(986.6, -16.8), -0.42), 0.4).rotation.x = 1.4
	spots["cart"] = Vector2(984.6, -13.4)
	# little shoes in the hollow of an old tree
	spots["shoes"] = Vector2(958, 6) + Vector2(1.55, 1.3)
	var leather := Kit.mat(Color(0.12, 0.07, 0.045), 0.85, 0.0, "grain_n", 5.0)
	for i in 7:
		var q: Vector2 = spots["shoes"] + Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.3, 0.3))
		var b := Kit.ball(out, 0.055, at3(q, 0.035), leather, Vector3(0.8, 0.75, 1.7))
		b.rotation.y = rng.randf() * TAU
		Kit.cyl(out, 0.04, 0.045, 0.07, at3(q, 0.09) - b.basis.z.normalized() * 0.04, leather, Vector3.ZERO, 9)
	_open_grave(Vector2(1041, -36))
	spots["sabeth_pond"] = POND + Vector2(4.9, 1.7)
	# a ring of toadstools, and a snare line
	spots["ring"] = Vector2(1006, -22)
	spots["snare"] = Vector2(935, -30)
	# a dead man against a tree on the last trail, who came the other way
	spots["runner"] = Vector2(1061.5, -48.0)
	for i in 5:          # and the only hint: heads in the boughs beyond the trail's end
		var q: Vector2 = [Vector2(1076, -70), Vector2(1083, -73), Vector2(1088, -80), Vector2(1094, -83), Vector2(1096, -90)][i]
		_gallows(q, i)


## A bent dead sapling with a goat's head on a rope.
func _gallows(p: Vector2, i: int) -> void:
	var a := at3(p, -0.3)
	var d := Vector3(cos(i * 2.2), 0, sin(i * 2.2))
	var line := [a, a + Vector3(0, 1.7, 0) - d * 0.12, a + Vector3(0, 2.9, 0) + d * 0.3, a + Vector3(0, 3.35, 0) + d * 1.0, a + Vector3(0, 3.2, 0) + d * 1.6]
	for k in 4:
		Kit.beam(out, line[k], line[k + 1], 0.085 - k * 0.018, bark_m["dead"], 8)
		Kit.ball(out, 0.083 - k * 0.018, line[k + 1], bark_m["dead"])
	var tip: Vector3 = line[3] + d * 0.35
	GoatHead.hang(out, tip, tip.y - height(tip.x, tip.z) - 2.0, rng.randf() * TAU, 1.2, i)
	block(p, 0.1)


func _clump(sets: Dictionary, id: String, p: Vector2, size: float, lean: float = 0.08) -> void:
	var k := "%s|%d|%d" % [id, floori(p.x / 24.0), floori(p.y / 24.0)]
	if not sets.has(k):
		sets[k] = []
	sets[k].append(Transform3D(Basis.from_euler(Vector3(rng.randfn(0, lean), rng.randf() * TAU, rng.randfn(0, lean))).scaled(Vector3(size, size * rng.randf_range(0.9, 1.12), size)), Vector3(p.x, soil(p.x, p.y) - 0.03, p.y)))


## Which kind of wood it is here: 0 fir, 1 golden maple, 2 dead and dying.
func _kind(p: Vector2) -> int:
	var n := n1.get_noise_2d(p.x * 0.5 + 300.0, p.y * 0.5)
	var rot := n + 0.9 * (1.0 - smoothstep(18.0, 62.0, p.distance_to(HIDDEN + Vector2(-8, 6)))) + 0.35 * (1.0 - smoothstep(10.0, 34.0, p.distance_to(BANDITS)))
	if rot > 0.36:
		return 2
	var gold := -n + 0.5 * (1.0 - smoothstep(25.0, 55.0, p.distance_to(LEA))) + 0.45 * (1.0 - smoothstep(18.0, 42.0, p.distance_to(RUIN)))
	return 1 if gold > 0.3 else 0


func _trees() -> void:
	var woods := {}
	var low := {}
	var grow := func(id: String, p: Vector2, size: float, sink: float, lean: float) -> void:
		if not woods.has(id):
			woods[id] = []
		woods[id].append(Transform3D(Basis.from_euler(Vector3(rng.randfn(0, lean), rng.randf() * TAU, rng.randfn(0, lean))).scaled(Vector3(size, size * rng.randf_range(0.92, 1.12), size)), Vector3(p.x, soil(p.x, p.y) - sink, p.y)))
	for w in OLD_ONES:
		grow.call("witchtree", Vector2(w.x, w.y), w.z, 0.3, 0.05)
		block(Vector2(w.x, w.y), Nature.trunk("witchtree", w.z))
	var kinds := [["fir1", "fir2", "fir3", "fir6"], ["maple1", "maple2", "maple1", "maple2"], ["wither1", "wither2", "wither3", "wither4"]]
	var x := GRID.position.x + 3.0
	while x < GRID.end.x - 3.0:
		var z := GRID.position.y + 3.0
		while z < GRID.end.y - 3.0:
			var p := Vector2(x + rng.randf_range(-1.7, 1.7), z + rng.randf_range(-1.7, 1.7))
			z += 4.1
			var o := room(p)
			var d := wild_d(p)
			if d < 0.9 or o > 19.0 or o > 9.0 and rng.randf() < 0.4 or rng.randf() < 0.12 and o < 0.0 or _by_old(p):
				continue
			var k := _kind(p)
			var cell := absi(hash(Vector2i(floori(p.x / 14.0), floori(p.y / 14.0))))      # two kinds to a corner of the wood: fewer things to draw
			var id: String = kinds[k][(cell + (rng.randi() % 2)) % 4]
			if k == 2 and rng.randf() < 0.3 or k == 1 and rng.randf() < 0.18:
				id = "fir2"
			elif k == 0 and rng.randf() < 0.1:
				id = "wither3"
			if id.begins_with("fir") and d < 2.4:      # its lowest branches would hang across the road
				continue
			var s := rng.randf_range(1.4, 2.25) if id.begins_with("fir") else (rng.randf_range(1.25, 1.9) if id.begins_with("maple") else rng.randf_range(0.65, 1.1))
			grow.call(id, p, s, 0.18, 0.04)
			if o < 1.0:
				block(p, Nature.trunk(id, s))
		x += 4.1
	for i in 6200:                 # what closes the gaps between them
		var p := Vector2(rng.randf_range(846, 1154), rng.randf_range(-136, 116))
		var d := wild_d(p)
		var o := room(p)
		if d < 1.5 or o > 8.0:
			continue
		var k := _kind(p)
		var q := n1.get_noise_2d(p.x * 1.6 + 90.0, p.y * 1.6)
		if q < -0.05 and o < -3.0 or _by_old(p):
			continue
		if k == 0 or k == 2 and rng.randf() < 0.45:
			grow.call(["fir7", "fir8", "fir9"][absi(hash(Vector2i(floori(p.x / 14.0), floori(p.y / 14.0)))) % 3], p, rng.randf_range(0.7, 1.7), 0.05, 0.08)
		elif rng.randf() < 0.6:
			grow.call(["sapling1", "sapling2", "sapling3"][rng.randi() % 3] if k == 1 else "wither7", p, rng.randf_range(0.5, 1.15), 0.03, 0.12)
	for i in 30:
		var p := Vector2(rng.randf_range(864, 1136), rng.randf_range(-118, 98))
		if wild_d(p) > 1.5 and wild_d(p) < 9.0:
			var s := rng.randf_range(0.6, 1.1)
			grow.call("witchstump", p, s, 0.08, 0.08)
			block(p, Nature.trunk("witchstump", s) * 0.8)
	for i in 17500:
		var p := Vector2(rng.randf_range(852, 1148), rng.randf_range(-130, 110))
		var d := wild_d(p)
		if d < 0.15 or room(p) > 5.0:
			continue
		var patch := n1.get_noise_2d(p.x * 2.3 + 200.0, p.y * 2.3)
		var k := rng.randf()
		var kind := _kind(p)
		if kind == 1 and patch > -0.1 and k < 0.62:
			_clump(low, "bluebell", p, rng.randf_range(0.8, 1.25))
		elif patch > -0.02 and k < 0.6:
			_clump(low, "bracken", p, rng.randf_range(0.6, 1.25) * (1.0 if d > 1.2 else 0.6))
		elif k < 0.74:
			_clump(low, "tallgrass", p, rng.randf_range(0.45, 0.95))
		elif k < 0.86:
			_clump(low, "fern", p, rng.randf_range(0.6, 1.25), 0.12)
		elif k < 0.93 and d > 0.7:
			_clump(low, "bramble" if kind != 1 else "hazel", p, rng.randf_range(0.7, 1.2), 0.05)
		elif k < 0.98:
			_clump(low, "branch", p, rng.randf_range(0.5, 1.3), 0.05)
		else:
			_clump(low, "toadstool", p, rng.randf_range(0.8, 1.8), 0.05)
	_flowers(low)
	for key in low:
		var id: String = key.get_slice("|", 0)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = prop_mesh(id, "old" if id == "branch" else "bark")
		mm.instance_count = low[key].size()
		var mid := Vector3.ZERO
		for t: Transform3D in low[key]:
			mid += t.origin / low[key].size()
		for i in low[key].size():
			mm.set_instance_transform(i, Transform3D(low[key][i].basis, low[key][i].origin - mid))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.position = mid
		mi.visibility_range_end = FAR.get(id, SMALL.get(id, 34.0)) * (0.75 if Mood.plain() else 1.0) + 9.0
		mi.visibility_range_end_margin = 5.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		out.add_child(mi)
	Nature.scatter(out, woods)



static func _by_old(p: Vector2) -> bool:
	for w in OLD_ONES:
		if p.distance_to(Vector2(w.x, w.y)) < 3.4 * w.z:
			return true
	return false


func _flowers(low: Dictionary) -> void:
	for i in 5200:                 # the meadow: every kind keeps to its own patches
		var a := rng.randf() * TAU
		var p := LEA + Vector2(cos(a), sin(a)) * sqrt(rng.randf()) * (LEA_R + 3.0)
		if road_d(p) < 0.1 or p.distance_to(POND) < POND_R + 0.3 or p.distance_to(spots["lea_grave"]) < 1.2:
			continue
		var q := n1.get_noise_2d(p.x * 2.0 + 500.0, p.y * 2.0)
		var q2 := n1.get_noise_2d(p.x * 2.6 - 500.0, p.y * 2.6)
		var k := rng.randf()
		var id := "tallgrass"
		if q > 0.12 and k < 0.75:
			id = "lupin"
		elif q < -0.1 and k < 0.72:
			id = "oxeye"
		elif q2 > 0.12 and k < 0.6:
			id = "poppy"
		_clump(low, id, p, rng.randf_range(0.75, 1.2) * (0.62 if id == "tallgrass" else 1.0))
	for i in 120:
		var a := rng.randf() * TAU
		var p := POND + Vector2(cos(a), sin(a)) * rng.randf_range(POND_R - 1.6, POND_R + 0.8)
		if p.distance_to(spots["pond"]) > 2.2:
			_clump(low, "reed", p, rng.randf_range(0.7, 1.1))
	for i in 420:
		var z := rng.randf_range(-125, 105)
		var p := Vector2(brook_x(z) + (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(1.9, 3.4), z)
		if road_d(p) > 1.0:
			_clump(low, ["reed", "fern", "tallgrass"][rng.randi() % 3], p, rng.randf_range(0.5, 0.9))
	var x := FIELD.position.x + 0.8
	while x < FIELD.end.x - 0.5:   # wheat in rows, a way in, and a ring where it lies flat
		var z := FIELD.position.y + 0.8
		while z < FIELD.end.y - 0.5:
			var p := Vector2(x + rng.randf_range(-0.16, 0.16), z + rng.randf_range(-0.2, 0.2))
			z += 0.72
			if p.distance_to(TRAMPLED) < 3.4 or seg_d(p, Vector2(1028, 76), Vector2(1046, 80)) < 0.8 or seg_d(p, Vector2(1046, 80), TRAMPLED) < 0.55 or p.distance_to(WINDMILL) < 9.5 or p.distance_to(Vector2(1034.5, 70.5)) < 3.4 or road_d(p) < 0.4:
				continue
			_clump(low, "wheat", p, rng.randf_range(0.85, 1.1), 0.05)
		x += 0.95
	for i in 150:
		var a := rng.randf() * TAU
		var p := TRAMPLED + Vector2(cos(a), sin(a)) * sqrt(rng.randf()) * 3.3
		_clump(low, "wheat", p, rng.randf_range(0.8, 1.0))
		var ts: Array = low["wheat|%d|%d" % [floori(p.x / 24.0), floori(p.y / 24.0)]]
		var t: Transform3D = ts[-1]
		ts[-1] = Transform3D(Basis(Vector3(cos(a), 0, sin(a)), 1.42) * t.basis, t.origin + Vector3(0, 0.05, 0))      # laid round, all one way
	for i in 2400:                 # bluebells right up to the castle, and in its yard
		var p := RUIN + Vector2(rng.randf_range(-24, 24), rng.randf_range(-20, 22))
		if road_d(p) < 0.3 or n1.get_noise_2d(p.x * 2.2, p.y * 2.2 + 70.0) < -0.06 or _off_walls(p, 0.25) != p:
			continue
		var l := p - RUIN
		if l.x > -9.0 and l.x < 5.0 and l.y < -1.0 and l.y > -13.0 or absf(l.x - TOWER.x) < 3.7 and absf(l.y - TOWER.y) < 3.7 or height(p.x, p.y) > soil(p.x, p.y) + 0.1:
			continue
		_clump(low, "bluebell" if rng.randf() < 0.72 else "tallgrass", p, rng.randf_range(0.7, 1.15) * 0.9)
	for i in 26:
		var a := TAU * i / 26.0
		_clump(low, "toadstool", spots["ring"] + Vector2(cos(a), sin(a)) * (2.1 + rng.randf_range(-0.1, 0.1)), rng.randf_range(1.3, 2.4))


func _process(dt: float) -> void:
	if sails:
		sails.rotation.z -= 0.32 * wind * dt
