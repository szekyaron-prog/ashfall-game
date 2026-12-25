extends Wilds
## The cave of the Table, under a hill in the wood: a way in, one long table, cells on the left of it,
## a larder on the right, the stone at the end, and an older room behind that. Carved by
## tools/make_cave.py, plan "cult". In is -Z. Everything lies around x = 600, so that its map and
## its quest marks do not fall on those of the other places. Points below are the cave's own;
## put() turns them into the world's.

const X := 600.0
const WAY := [Vector2(0, 1.5), Vector2(0, 0), Vector2(-2, -7), Vector2(1, -14), Vector2(0, -22)]
const PATHS := [[Vector2(-7, -29), Vector2(-13, -31), Vector2(-20, -31), Vector2(-36, -31)], [Vector2(7, -29), Vector2(13, -27), Vector2(19, -26)],
	[Vector2(0, -36), Vector2(-2, -42), Vector2(1, -48), Vector2(0, -55)], [Vector2(8, -67), Vector2(15, -69), Vector2(19, -68)]]
const HALLS := [[Vector2(0, -29), 7.7], [Vector2(22, -26), 3.6], [Vector2(0, -64), 9.1], [Vector2(22, -68), 3.2]]
const CELLS := {"jory": -20.0, "aldith": -27.0, "osbert": -34.0}      # their x; the doors are at z = DOOR
const DOOR := -33.2
const CELL := -36.5
const TABLE := Vector2(-1.2, -29.5)
const HEARTH := Vector2(4.4, -26.2)
const STONE := Vector2(0, -64)
const IDOL := Vector2(0, -72.4)
const TOMB := Vector2(23.4, -70.0)
const RACK := Vector2(24.6, -66.6)
const GATE := Vector2(12.2, -68.2)          # the slab that shuts the old room

var shut := {"jory": true, "aldith": true, "osbert": false}
var slab_shut := true
var doors := {}                             # who -> the hinge
var slab: Node3D
var pot: Node3D
var candles := []                           # lamps and flames in the room with the stone, front to back
var robes: Node3D
var ash: Node3D
var bone_m: StandardMaterial3D
var linen: StandardMaterial3D
var iron: StandardMaterial3D
var wood: Material
var wax: StandardMaterial3D
var clay: StandardMaterial3D
static var _line := PackedVector2Array()


static func put(p: Vector2) -> Vector2:
	return p + Vector2(X, 0)


## The middle of the way in, as its walls and the one who walks in it both follow it.
static func line() -> PackedVector2Array:
	if _line.is_empty():
		for i in WAY.size() - 1:
			var n := maxi(2, int((WAY[i] as Vector2).distance_to(WAY[i + 1]) / 0.42))
			for k in n:
				_line.append((WAY[i] as Vector2).cubic_interpolate(WAY[i + 1], WAY[maxi(i - 1, 0)], WAY[mini(i + 2, WAY.size() - 1)], float(k) / n))
		_line.append(WAY[-1])
	return _line


## How far outside the ground one can walk on, negative inside it. In the cave's own metres, doors aside.
static func open_at(q: Vector2) -> float:
	var e := 1e9
	for h in HALLS:
		e = minf(e, q.distance_to(h[0]) - h[1])
	if q.y > -23.0:
		var l := line()
		for i in l.size() - 1:
			e = minf(e, seg_d(q, l[i], l[i + 1]) - 0.8)
	for t in PATHS:
		for i in t.size() - 1:
			e = minf(e, seg_d(q, t[i], t[i + 1]) - 0.8)
	for c in CELLS.values():
		e = minf(e, minf(seg_d(q, Vector2(c, -31), Vector2(c, -36)) - 0.55, q.distance_to(Vector2(c, CELL)) - 1.6))
	return e


func room(p: Vector2) -> float:
	var q := p - Vector2(X, 0)
	var e := open_at(q)
	for id in CELLS:
		if shut[id] and absf(q.x - CELLS[id]) < 3.0:      # nobody walks through a shut door, from either side
			e = maxf(e, (DOOR + 0.35 - q.y) if q.y > DOOR else (q.y - DOOR + 0.35))
	if slab_shut and q.y < -64.0 and q.x > 9.4:
		e = maxf(e, (q.x - GATE.x + 0.7) if q.x < GATE.x else (GATE.x + 0.7 - q.x))
	return e


func height(x: float, z: float) -> float:
	return 0.02 + n2.get_noise_2d(x * 2.0, z * 2.0) * 0.04


func settle(p: Vector2, r: float = 0.32) -> Vector2:
	for n in 3:
		for b in cells.get(Vector2i(floori(p.x / 4.0), floori(p.y / 4.0)), []):
			var d: Vector2 = p - b[0]
			var lim: float = b[1] + r
			if d.length() < lim:
				p = b[0] + (d.normalized() if d.length() > 0.001 else Vector2.RIGHT) * lim
		var o := room(p)
		if o > 0.0:
			var e := 0.12
			var g := Vector2(room(p + Vector2(e, 0)) - room(p - Vector2(e, 0)), room(p + Vector2(0, e)) - room(p - Vector2(0, e)))
			if g.length() > 0.0001:
				p -= g.normalized() * o
	return p


func surface_at(_p: Vector2) -> String:
	return "stone"


func at3(p: Vector2, up: float = 0.0) -> Vector3:
	return Vector3(p.x, height(p.x, p.y) + up, p.y)


# ---------------- building ----------------
func build(_outside: bool) -> void:
	_materials()
	bone_m = Kit.mat(Color(0.46, 0.41, 0.32), 0.78, 0.0, "grain_n", 4.0)
	linen = Kit.mat(Color(0.42, 0.37, 0.29), 0.95, 0.0, "grain_n", 1.3)
	linen.albedo_texture = load("res://assets/characters/tex/M_Wool.webp")
	iron = Kit.mat(Color(0.05, 0.042, 0.036), 0.6, 0.6, "grain_n", 2.0)
	wood = Kit.planks(0, Color(0.13, 0.085, 0.05), Color(0.05, 0.034, 0.024), 0.24, 0.25)
	wax = Kit.mat(Color(0.36, 0.27, 0.16), 0.5)
	wax.emission_enabled = true
	wax.emission = Color(0.5, 0.22, 0.06)
	wax.emission_energy_multiplier = 0.35
	clay = Kit.mat(Color(0.16, 0.1, 0.07), 0.8, 0.0, "grain_n", 2.0)
	den = Node3D.new()
	den.position = Vector3(X, 0, 0)
	add_child(den)
	var rock := Cave.shell(den, "cult")
	var bare := [[STONE, 8.0], [HALLS[0][0], 6.6], [GATE, 1.8], [TOMB, 1.4], [RACK, 1.2], [Vector2(22, -71.6), 2.2], [HALLS[1][0], 3.4], [Vector2(0.9, -1.5), 1.2]]
	for c in CELLS.values():
		bare.append([Vector2(c, -34.8), 2.7])
	var tips := Cave.fill(den, rock, func(p: Vector2) -> float: return open_at(p), {"hang": 260, "grow": 70, "blocks": 80, "long": 2.2, "seed": 14, "pale": 0.45, "keep": bare})
	Cave.drips(den, tips, 6)
	_way_in(rock)
	_refectory(rock)
	_cells()
	_larder(rock)
	_sanctum(rock)
	_old_room()


## A few candles that have been standing in their own wax for years.
func _candles(at: Vector3, n: int, wide: float, tall: float = 0.2, lamp: float = 0.0, reach: float = 5.0) -> OmniLight3D:
	var g := Node3D.new()
	den.add_child(g)
	g.position = at
	for i in n:
		var a := i * 2.4
		var r := wide * sqrt((i + 0.3) / n)
		var h := tall * rng.randf_range(0.4, 1.0)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		Kit.cyl(g, 0.018, 0.028, h, p + Vector3(0, h / 2.0, 0), wax, Vector3.ZERO, 8)
		Kit.cyl(g, 0.03, 0.07, 0.03, p + Vector3(0, 0.012, 0), wax, Vector3.ZERO, 10)
		Kit.ball(g, 0.015, p + Vector3(0, h + 0.034, 0), _flame(), Vector3(1, 2.6, 1))
	Kit.bake(g)
	if lamp <= 0.0:
		return null
	var l := Kit.lamp(g, Vector3(0, tall + 0.35, 0), Color(1.0, 0.56, 0.24), lamp, reach)
	l.set_script(preload("res://scripts/world/flicker.gd"))
	l.set("base", lamp)
	return l


func _flame() -> StandardMaterial3D:
	return Kit.glow(Color(1.0, 0.55, 0.18), 5.0)


func _bake(build_it: Callable, at := Vector3.ZERO, yaw: float = 0.0) -> Node3D:
	var g := Node3D.new()
	den.add_child(g)
	g.position = at
	g.rotation.y = yaw
	build_it.call(g)
	Kit.bake(g)
	return g


func _way_in(rock: Mesh) -> void:
	var faint := StandardMaterial3D.new()
	faint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	faint.albedo_color = Color(0.02, 0.028, 0.032)
	faint.disable_fog = true
	Kit.box(den, Vector3(6, 6, 0.1), Vector3(0, 1.5, 1.9), faint)
	Kit.lamp(den, Vector3(0, 1.6, 0.6), Color(0.42, 0.55, 0.66), 2.2, 7.0)
	_bake(func(g: Node3D):              # the stool, and the loaf that is always there
		for a in 3:
			Kit.beam(g, Vector3(cos(a * TAU / 3) * 0.17, 0, sin(a * TAU / 3) * 0.17), Vector3(cos(a * TAU / 3) * 0.1, 0.42, sin(a * TAU / 3) * 0.1), 0.02, bark_m["dead"])
		Kit.cyl(g, 0.2, 0.19, 0.05, Vector3(0, 0.44, 0), bark_m["dead"], Vector3.ZERO, 14), Vector3(1.0, 0, -1.9))
	_candles(Vector3(1.05, 0.0, -1.3), 4, 0.12, 0.22, 1.3, 5.0)
	var heads := [[Vector2(-0.3, -4.2), 0.7], [Vector2(-1.6, -8.6), 0.9], [Vector2(0.9, -12.0), 0.6], [Vector2(0.1, -17.0), 0.8], [Vector2(1.0, -19.4), 0.7]]
	for i in heads.size():
		var q: Vector2 = heads[i][0]
		var top := Cave.roof(rock, q, 0.2) + 0.05
		var side := 0.75 if i % 2 else -0.75
		GoatHead.hang(den, Vector3(q.x + side, top, q.y), maxf(0.2, top - 2.05), 0.0, 1.0, i, 0.2)
	for q in [Vector2(-2.7, -7.2), Vector2(1.9, -13.6), Vector2(-0.95, -18.6)]:
		_candles(Vector3(q.x, 0.02, q.y), 5, 0.16, 0.2, 1.5, 6.0)


## One long table, laid for nineteen.
func _refectory(_rock: Mesh) -> void:
	_bake(func(g: Node3D):
		Kit.box(g, Vector3(1.05, 0.07, 7.6), Vector3(0, 0.76, 0), wood)
		for z in [-3.2, -1.1, 1.1, 3.2]:
			Kit.box(g, Vector3(0.75, 0.72, 0.09), Vector3(0, 0.37, z), wood)
		for sx in [-0.95, 0.95]:
			Kit.box(g, Vector3(0.3, 0.05, 6.8), Vector3(sx, 0.44, 0), wood)
			for z in [-2.9, 0.0, 2.9]:
				Kit.box(g, Vector3(0.24, 0.42, 0.06), Vector3(sx, 0.21, z), wood)
		for i in 19:
			var end := i == 18
			var p := Vector3(0.0 if end else (-0.33 if i % 2 else 0.33), 0.8, 3.6 if end else -3.4 + (i / 2) * 0.82)
			Kit.cyl(g, 0.085, 0.045, 0.055, p + Vector3(0, 0.025, 0), clay, Vector3.ZERO, 14)
			if i % 3:
				Kit.cyl(g, 0.074, 0.074, 0.004, p + Vector3(0, 0.047, 0), Kit.mat(Color(0.12, 0.07, 0.035), 0.25), Vector3.ZERO, 12)
			Kit.beam(g, p + Vector3(0.1, 0.0, -0.06), p + Vector3(0.12, 0.0, 0.09), 0.006, bone_m)
			Kit.ball(g, 0.02, p + Vector3(0.12, 0.002, 0.1), bone_m, Vector3(1, 0.4, 1.4))
		for z in [-1.9, 0.6]:       # loaves nobody touches
			Kit.ball(g, 0.13, Vector3(0.02, 0.85, z), Kit.mat(Color(0.3, 0.17, 0.08), 0.9, 0.0, "grain_n", 3.0), Vector3(1.2, 0.6, 0.9)), Vector3(TABLE.x, 0, TABLE.y))
	for z in range(-3, 4):
		block(put(TABLE + Vector2(0, z * 1.15)), 0.95)
	_candles(Vector3(TABLE.x, 0.79, TABLE.y - 2.6), 4, 0.1, 0.24, 1.7, 6.5)
	_candles(Vector3(TABLE.x, 0.79, TABLE.y + 1.7), 4, 0.1, 0.24, 1.7, 6.5)
	# the pot
	var h := Vector3(HEARTH.x, 0, HEARTH.y)
	_bake(func(g: Node3D):
		for i in 13:
			var a := TAU * i / 13.0
			var s := Kit.shape(g, Kit.rock_mesh(i % 5, 0.4, 10), Vector3(cos(a) * 0.8, 0.08, sin(a) * 0.8), rock_m)
			s.scale = Vector3.ONE * 0.19
		for i in 7:
			Kit.beam(g, Vector3(cos(i * 0.9) * 0.6, 0.06, sin(i * 0.9) * 0.6), Vector3(-cos(i * 0.9) * 0.2, 0.2, -sin(i * 0.9) * 0.2), 0.05, bark_m["dead"])
		for a in [0.4, 2.5, 4.6]:
			Kit.beam(g, Vector3(cos(a) * 1.05, 0, sin(a) * 1.05), Vector3(0, 2.3, 0), 0.035, iron)
		Kit.beam(g, Vector3(0, 2.3, 0), Vector3(0, 1.35, 0), 0.012, iron), h)
	pot = Node3D.new()
	den.add_child(pot)
	pot.position = h + Vector3(0, 0.98, 0)
	Kit.ball(pot, 0.52, Vector3.ZERO, iron, Vector3(1, 0.8, 1))
	Kit.cyl(pot, 0.44, 0.47, 0.1, Vector3(0, 0.36, 0), iron, Vector3.ZERO, 24)
	Kit.cyl(pot, 0.42, 0.42, 0.02, Vector3(0, 0.405, 0), Kit.mat(Color(0.13, 0.07, 0.035), 0.2), Vector3.ZERO, 24)
	Kit.beam(pot, Vector3(0.1, 0.3, 0.05), Vector3(0.52, 0.95, 0.2), 0.018, bark_m["old"])
	Mood.fire(den, h + Vector3(0, 0.22, 0), 1.25, 3.4, 11.0)
	block(put(HEARTH), 1.05)
	if not Mood.plain():
		Mood.smoke(den, h + Vector3(0, 1.7, 0), 10, 0.7, Vector3(0.25, 0.1, 0.25), Color(0.5, 0.46, 0.42, 0.1), 0.5, 5.0).preprocess = 5.0
	_sign(Vector3(-7.35, 2.0, -26.3), 1.5, Vector3(0, 74, 0))
	_sign(Vector3(-1.0, 3.3, -37.2), 1.7, Vector3(8, 0, 0))


## The mark of the Table: a plate, and a two-horned fork standing in it. Painted with a hand.
static func mark_tex() -> ImageTexture:
	if Kit._tex.has("table_mark"):
		return Kit._tex["table_mark"]
	var s := 256
	var img := Image.create(s, s, true, Image.FORMAT_RGBA8)
	var n := FastNoiseLite.new()
	n.frequency = 0.035
	n.fractal_octaves = 4
	for y in s:
		for x in s:
			var p := Vector2(x - s / 2.0, y - s / 2.0) / (s / 2.0)
			var w := n.get_noise_2d(x, y)
			var d := absf(p.length() - 0.74 - w * 0.06) - 0.045
			d = minf(d, absf(p.length() - 0.58 - w * 0.05) - 0.012)
			d = minf(d, Wilds.seg_d(p, Vector2(0.02, 0.88), Vector2(-0.01, -0.02)) - 0.04)
			d = minf(d, absf(p.distance_to(Vector2(0, -0.22)) - 0.2) - 0.035 if p.y > -0.24 else 9.0)
			for q in [-1.0, 1.0]:
				d = minf(d, Wilds.seg_d(p, Vector2(0.2 * q, -0.24), Vector2(0.27 * q, -0.62)) - 0.034)
				d = minf(d, Wilds.seg_d(p, Vector2(0.27 * q, -0.62), Vector2(0.44 * q, -0.7)) - 0.024)
				d = minf(d, p.distance_to(Vector2(0.33 * q, 0.2)) - 0.045)
			var run := 0.0        # it ran before it dried
			for q in [[-0.52, 0.4], [-0.1, 0.72], [0.3, 0.66], [0.66, 0.3]]:
				run = maxf(run, 1.0 - smoothstep(0.008, 0.02, Wilds.seg_d(p, Vector2(q[0], q[1]), Vector2(q[0] + 0.01, 0.98))))
			var a := clampf((1.0 - smoothstep(-0.012, 0.02, d)) + run * 0.8, 0.0, 1.0) * clampf(0.75 + w * 1.6, 0.15, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	img.generate_mipmaps()
	Kit._tex["table_mark"] = ImageTexture.create_from_image(img)
	return Kit._tex["table_mark"]


## at: a little in front of the wall; rot turns its face away from the wall. Works without decals too.
func _sign(at: Vector3, size: float, rot: Vector3, tex: Texture2D = null, col := Color(0.26, 0.022, 0.014)) -> void:
	if Mood.plain():
		var m := StandardMaterial3D.new()
		m.albedo_texture = tex if tex else mark_tex()
		m.albedo_color = col
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.5
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		var q := QuadMesh.new()
		q.size = Vector2(size, size)
		Kit.shape(den, q, at, m, rot).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return
	var d := Decal.new()
	d.texture_albedo = tex if tex else mark_tex()
	d.modulate = col
	d.albedo_mix = 0.92
	d.size = Vector3(size, 2.6, size)
	d.upper_fade = 0.05
	d.lower_fade = 0.05
	den.add_child(d)
	d.position = at
	d.basis = Basis.from_euler(rot * PI / 180.0) * Basis(Vector3.RIGHT, PI / 2.0)


# ---------------- the cells ----------------
func _cells() -> void:
	for id in CELLS:
		var x: float = CELLS[id]
		_bake(func(g: Node3D):                         # the frame, walled up on both sides
			for sx in [-1.0, 1.0]:
				Kit.box(g, Vector3(0.18, 2.5, 0.18), Vector3(sx * 0.66, 1.2, 0), bark_m["dead"])
				for i in 9:
					var s := Kit.shape(g, Kit.rock_mesh(i % 6, 0.3, 22), Vector3(sx * (1.0 + 0.32 * (i % 3)), 0.25 + 0.42 * (i / 2), rng.randf_range(-0.12, 0.12)), rock_m)
					s.scale = Vector3(0.36, 0.3, 0.3) * rng.randf_range(0.85, 1.2)
			Kit.box(g, Vector3(1.6, 0.2, 0.22), Vector3(0, 2.38, 0), bark_m["dead"])
			for i in 6:
				var s := Kit.shape(g, Kit.rock_mesh(i, 0.3, 22), Vector3(-1.1 + 0.45 * i, 2.72, 0), rock_m)
				s.scale = Vector3(0.34, 0.32, 0.32), Vector3(x, 0, DOOR))
		var hinge := Node3D.new()
		den.add_child(hinge)
		hinge.position = Vector3(x - 0.56, 0, DOOR)
		doors[id] = hinge
		for i in 7:
			Kit.cyl(hinge, 0.017, 0.017, 2.2, Vector3(0.05 + 0.17 * i, 1.16, 0), iron, Vector3.ZERO, 8)
		for y in [0.12, 1.15, 2.2]:
			Kit.box(hinge, Vector3(1.12, 0.055, 0.035), Vector3(0.56, y, 0), iron)
		Kit.box(hinge, Vector3(0.16, 0.2, 0.07), Vector3(1.03, 1.12, 0.03), iron)
		Kit.bake(hinge)
		_bake(func(g: Node3D):                         # straw, a blanket, a bucket, and days on the wall
			for i in 46:
				var a := rng.randf() * TAU
				var p := Vector3(rng.randfn(-0.5, 0.42), 0.03, rng.randfn(-0.55, 0.4))
				Kit.beam(g, p, p + Vector3(cos(a) * 0.3, 0.02, sin(a) * 0.3), 0.006, linen, 4)
			Kit.box(g, Vector3(0.62, 0.05, 0.42), Vector3(-0.75, 0.07, -0.85), cloth_dark(), Vector3(0, 20, 0))
			Kit.cyl(g, 0.15, 0.12, 0.3, Vector3(1.05, 0.15, -0.55), wood, Vector3.ZERO, 14), Vector3(x, 0, CELL))
		Kit.lamp(den, Vector3(x + 0.3, 2.1, CELL + 1.2), Color(0.75, 0.62, 0.5), 0.55, 3.2)
	for p in [Vector2(-15.4, -29.75), Vector2(-23.4, -29.7), Vector2(-31.0, -29.7)]:
		_candles(Vector3(p.x, 0.03, p.y), 4, 0.13, 0.2, 1.9, 7.0)
	_sign(Vector3(-23.6, 1.7, -32.35), 1.1, Vector3.ZERO)


func cloth_dark() -> StandardMaterial3D:
	return Kit.mat(Color(0.1, 0.085, 0.07), 1.0, 0.0, "grain_n", 1.5)


func open_cell(id: String, at_once: bool = false) -> void:
	shut[id] = false
	var h: Node3D = doors[id]
	if at_once:
		h.rotation.y = 1.9
		return
	var tw := create_tween()
	tw.tween_property(h, "rotation:y", 1.9, 1.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


# ---------------- the larder ----------------
func _larder(rock: Mesh) -> void:
	var gore := int(Game.settings["goreLevel"])
	var c: Vector2 = HALLS[1][0]
	for i in 6:                 # wrapped, tied, and labelled
		var a := -1.15 + 0.52 * i
		var q := c + Vector2(cos(a), sin(a)) * 3.35
		var top := Cave.roof(rock, q, 0.25)
		_bake(func(g: Node3D):
			var L := rng.randf_range(1.45, 1.75)
			var y := maxf(0.35, 2.35 - L)
			Kit.beam(g, Vector3(0, top, 0), Vector3(0, y + L, 0), 0.012, iron)
			Kit.shape(g, _shroud(L, i), Vector3(0, y, 0), linen)
			for k in 4:
				var e: float = [0.1, 0.38, 0.62, 0.86][k]
				var n := 14
				for j in n:
					var u := TAU * j / n
					var v := TAU * (j + 1) / n
					Kit.beam(g, Vector3(cos(u), 0, sin(u) * 0.74) * _girth(e) * 1.02 + Vector3(0, y + L * e + 0.02 * sin(u), 0),
						Vector3(cos(v), 0, sin(v) * 0.74) * _girth(e) * 1.02 + Vector3(0, y + L * e + 0.02 * sin(v), 0), 0.011, bark_m["dead"], 5)
			Kit.box(g, Vector3(0.09, 0.055, 0.006), Vector3(0.02, y + L * 0.38, 0.15), Kit.mat(Color(0.5, 0.44, 0.32), 0.9)), Vector3(q.x, 0, q.y), atan2(c.x - q.x, c.y - q.y))
		block(put(q), 0.3)
		if gore > 0 and i % 2 == 0:
			_stain(q, 0.7)
	var b := Vector2(21.4, -24.2)
	_bake(func(g: Node3D):          # the block, the knives, and the flowers
		Kit.cyl(g, 0.42, 0.46, 0.78, Vector3(0, 0.39, 0), bark_m["dead"], Vector3.ZERO, 20)
		Kit.cyl(g, 0.3, 0.3, 0.012, Vector3(0, 0.782, 0), Kit.mat(Color(0.1, 0.02, 0.014) if gore > 0 else Color(0.1, 0.07, 0.05), 0.35), Vector3.ZERO, 20)
		for i in 3:
			Kit.box(g, Vector3(0.035, 0.004, 0.2 + 0.05 * i), Vector3(-0.24 + 0.08 * i, 0.795, -0.12), Kit.mat(Color(0.4, 0.39, 0.37), 0.25, 0.9), Vector3(0, 8 * i, 0))
			Kit.box(g, Vector3(0.026, 0.02, 0.1), Vector3(-0.24 + 0.08 * i, 0.8, 0.05), bone_m, Vector3(0, 8 * i, 0))
		Kit.cyl(g, 0.045, 0.035, 0.09, Vector3(0.27, 0.83, 0.12), clay, Vector3.ZERO, 12)
		for i in 5:
			var p := Vector3(0.27 + 0.05 * cos(i * 1.3), 1.0 + 0.02 * (i % 3), 0.12 + 0.05 * sin(i * 1.3))
			Kit.beam(g, Vector3(0.27, 0.86, 0.12), p, 0.003, Kit.mat(Color(0.1, 0.14, 0.05), 0.9), 4)
			Kit.ball(g, 0.017, p, Kit.mat(Color(0.5, 0.42, 0.5), 0.9)), Vector3(b.x, 0, b.y))
	block(put(b), 0.5)
	_bake(func(g: Node3D):          # the shelf
		for y in [0.6, 1.15]:
			Kit.box(g, Vector3(1.5, 0.04, 0.32), Vector3(0, y, 0), wood)
		for sx in [-0.72, 0.72]:
			Kit.box(g, Vector3(0.05, 1.3, 0.32), Vector3(sx, 0.65, 0), bark_m["dead"])
		for i in 6:
			Kit.cyl(g, 0.1, 0.06, 0.05, Vector3(-0.55 + 0.22 * i, 1.2, 0), clay, Vector3.ZERO, 14)
			if i % 2:
				Kit.ball(g, 0.12, Vector3(-0.5 + 0.2 * i, 0.7, 0), Kit.mat(Color(0.3, 0.17, 0.08), 0.9, 0.0, "grain_n", 3.0), Vector3(1.1, 0.65, 0.9)), Vector3(20.6, 0, -29.3), 0.35)
	block(put(Vector2(20.6, -29.3)), 0.6)
	var hide := Kit.mat(Color(0.12, 0.075, 0.045), 0.4, 0.0, "grain_n", 2.0)
	for i in 9:
		for s in [-0.075, 0.075]:
			preload("res://scripts/world/hollow.gd").boot(den, Vector3(17.6 + 0.02 * i + s, 0.02, -23.5 + 0.0 * i) + Vector3(-0.31 * i, 0, -0.3 - 0.04 * i), 0.1, hide)
	_candles(Vector3(b.x + 0.75, 0.03, b.y - 0.5), 5, 0.16, 0.24, 1.8, 6.5)
	_candles(Vector3(24.2, 0.03, -28.0), 5, 0.16, 0.2, 1.4, 6.0)
	Kit.lamp(den, Vector3(c.x, 2.6, c.y), Color(0.8, 0.5, 0.32), 0.9, 6.0)


## Somebody in a sheet, hung by the feet: how wide at e, from the head (0) to the ankles (1).
static func _girth(e: float) -> float:
	var at := [[0.0, 0.03], [0.05, 0.1], [0.1, 0.105], [0.15, 0.09], [0.22, 0.2], [0.32, 0.215], [0.46, 0.165], [0.55, 0.185], [0.72, 0.13], [0.86, 0.1], [0.94, 0.05], [1.0, 0.075]]
	for i in at.size() - 1:
		if e <= at[i + 1][0]:
			return lerpf(at[i][1], at[i + 1][1], smoothstep(at[i][0], at[i + 1][0], e))
	return at[-1][1]


## The sheet itself, with folds that pull towards the ropes.
static func _shroud(long: float, n: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 44
	var cols := 40
	for i in rows + 1:
		var e := float(i) / rows
		for j in cols + 1:
			var u := TAU * j / cols
			var fold := sin(u * 7.0 + e * 5.0 + n) * 0.5 + sin(u * 12.0 - e * 9.0 + n * 2.0) * 0.35
			var w := _girth(e) * (1.0 + 0.055 * fold)
			st.set_uv(Vector2(u / TAU * 2.0, e * 3.0))
			st.add_vertex(Vector3(cos(u) * w, e * long, sin(u) * w * 0.74 + 0.03 * sin(e * PI)))
	for i in rows:
		for j in cols:
			var k := i * (cols + 1) + j
			for t in [k, k + 1, k + cols + 1, k + 1, k + cols + 2, k + cols + 1]:
				st.add_index(t)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


func _stain(q: Vector2, r: float) -> void:
	if Mood.plain():
		return
	var d := Decal.new()
	d.texture_albedo = Mood.puff()
	d.modulate = Color(0.12, 0.006, 0.005)
	d.albedo_mix = 0.9
	d.size = Vector3(r * 2.0, 0.6, r * 2.0)
	den.add_child(d)
	d.position = Vector3(q.x, 0.03, q.y)


# ---------------- the stone ----------------
func _sanctum(rock: Mesh) -> void:
	var slab_m := Kit.surface("rock", 0.5, Color(0.42, 0.4, 0.37), 0.3)
	_bake(func(g: Node3D):
		Kit.shape(g, Kit.rock_mesh(3, 0.12, 30), Vector3(0, 0.44, 0), slab_m).scale = Vector3(0.72, 0.42, 1.35)
		Kit.box(g, Vector3(1.05, 0.2, 2.2), Vector3(0, 0.8, 0), slab_m, Vector3(0, 0, 0.6)), Vector3(STONE.x, 0, STONE.y))
	for z in [-0.8, 0.0, 0.8]:
		block(put(STONE + Vector2(0, z)), 0.72)
	var gore := int(Game.settings["goreLevel"])
	if gore > 0:
		_stain(STONE + Vector2(0.7, 0.4), 0.9)
		_stain(STONE + Vector2(-0.5, -0.9), 0.8)
	_sign(Vector3(0, 0.05, -64), 5.6, Vector3(-90, 0, 0), null, Color(0.14, 0.012, 0.009))
	# moonlight on it, through the only hole there is
	var sp := SpotLight3D.new()
	den.add_child(sp)
	sp.position = Vector3(-1.5, 8.6, -66.0)
	sp.look_at_from_position(sp.position + den.position, Vector3(X, 0.6, -64.2))
	sp.light_color = Color(0.6, 0.74, 0.86)
	sp.light_energy = 12.0
	sp.spot_range = 13.0
	sp.spot_angle = 17.0
	sp.spot_attenuation = 0.6
	sp.light_volumetric_fog_energy = 4.0
	sp.shadow_enabled = true
	# candles in a ring with a way in, so that they can go out one after the other
	for i in 14:
		var a := PI / 2.0 + 0.42 + (TAU - 0.84) * i / 13.0
		var q := STONE + Vector2(cos(a) * 7.9, sin(a) * 7.4)
		var lit := i % 3 == 1
		var l := _candles(Vector3(q.x, 0.05, q.y), 6, 0.22, 0.34, 2.1 if lit else 0.0, 7.5)
		var g: Node3D = den.get_child(den.get_child_count() - 1)
		candles.append({"z": q.y, "node": g, "lamp": l})
	candles.sort_custom(func(p, q): return p["z"] < q["z"])
	_candles(Vector3(STONE.x - 0.4, 0.9, STONE.y - 0.98), 3, 0.06, 0.16)
	_idol()
	for i in 10:
		var a := -2.7 + 0.6 * i * 0.9
		if i == 5:              # not in front of its face
			continue
		var q := Vector2(sin(a) * 6.0, -64.0 - cos(a) * 5.7)
		var top := Cave.roof(rock, q, 0.2) + 0.05
		GoatHead.hang(den, Vector3(q.x, top, q.y), maxf(0.3, top - rng.randf_range(2.5, 3.4)), atan2(STONE.x - q.x, STONE.y - q.y), rng.randf_range(1.0, 1.35), i, 0.25)
	# the slab in front of the old room
	slab = Node3D.new()
	den.add_child(slab)
	slab.position = Vector3(GATE.x, 0, GATE.y)
	slab.rotation.y = 0.2
	var s := Kit.shape(slab, Kit.rock_mesh(5, 0.16, 30), Vector3(0, 1.1, 0), slab_m)
	s.scale = Vector3(0.36, 1.42, 1.62)
	_sign(Vector3(GATE.x - 0.5, 1.5, GATE.y + 0.1), 1.0, Vector3(0, -80, 0))


## Horns, rope and other people's spoons, and a clean plate in front of it.
func _idol() -> void:
	var g := Node3D.new()
	den.add_child(g)
	g.position = Vector3(IDOL.x, 0, IDOL.y)
	g.scale = Vector3.ONE * 1.35
	for i in 9:                 # a body of roots, sitting
		var a := TAU * i / 9.0
		Kit.beam(g, Vector3(cos(a) * 0.95, -0.1, sin(a) * 0.6), Vector3(cos(a + 0.7) * 0.42, 1.5, sin(a + 0.7) * 0.3), 0.1, bark_m["dead"], 7)
		Kit.beam(g, Vector3(cos(a + 0.7) * 0.42, 1.5, sin(a + 0.7) * 0.3), Vector3(cos(a + 1.4) * 0.3, 2.7, sin(a + 1.4) * 0.22 + 0.1), 0.085, bark_m["dead"], 7)
	for sx in [-1.0, 1.0]:      # arms, held out like somebody carrying a thing
		Kit.beam(g, Vector3(sx * 0.35, 2.4, 0.1), Vector3(sx * 1.05, 1.75, 0.5), 0.085, bark_m["dead"], 7)
		Kit.beam(g, Vector3(sx * 1.05, 1.75, 0.5), Vector3(sx * 0.62, 1.55, 1.25), 0.065, bark_m["dead"], 7)
		for k in 4:
			Kit.beam(g, Vector3(sx * 0.62, 1.55, 1.25), Vector3(sx * (0.75 - 0.13 * k), 1.6, 1.52), 0.018, bone_m, 5)
	for i in 15:                # spoons
		var a := i * 1.1
		var p := Vector3(cos(a) * 0.42, 1.1 + 0.1 * i, 0.32 + 0.1 * sin(a))
		Kit.beam(g, p, p + Vector3(0.01, -0.13, 0.02), 0.006, bone_m, 4)
		Kit.ball(g, 0.022, p + Vector3(0.01, -0.15, 0.02), bone_m, Vector3(1, 1.4, 0.4))
	Kit.box(g, Vector3(0.9, 0.5, 0.6), Vector3(0, 0.2, 1.55), rock_m)
	Kit.cyl(g, 0.17, 0.12, 0.03, Vector3(0, 0.47, 1.55), bone_m, Vector3.ZERO, 24)
	Kit.bake(g)
	# its head is the biggest skull they ever had
	var skull := HeroModel.garment([["Cult/GoatSkull", 1, "#ffffff"]])
	g.add_child(skull)
	skull.scale = Vector3.ONE * 2.5
	skull.position = Vector3(0, 3.05 - 1.6 * 2.5, 0.1)
	block(put(IDOL + Vector2(0, 0.5)), 1.7)
	Kit.lamp(den, Vector3(IDOL.x, 0.9, IDOL.y + 2.2), Color(1.0, 0.45, 0.18), 1.7, 6.0)


## One after the other, from the back to the front.
func snuff(at_once: bool = false) -> void:
	for c in candles:
		for m in (c["node"] as Node3D).get_children():
			if m is MeshInstance3D and (m as MeshInstance3D).mesh is ArrayMesh:
				for i in m.mesh.get_surface_count():
					if m.mesh.surface_get_material(i) == _flame():
						m.set_surface_override_material(i, wax)
		if c["lamp"]:
			c["lamp"].visible = false
		if not at_once:
			await get_tree().create_timer(0.16).timeout


func roll_slab(at_once: bool = false) -> void:
	slab_shut = false
	if at_once:
		slab.position.z = GATE.y - 2.3
		return
	Sfx.play_at("stone_grind", slab, 2.0)
	var tw := create_tween()
	tw.tween_property(slab, "position:z", GATE.y - 2.3, 2.4).set_trans(Tween.TRANS_SINE)


# ---------------- the old room ----------------
func _old_room() -> void:
	_bake(func(g: Node3D):
		var m := Kit.surface("rock", 0.6, Color(0.5, 0.49, 0.46), 0.1)
		Kit.box(g, Vector3(0.95, 0.62, 2.15), Vector3(0, 0.31, 0), m)
		Kit.box(g, Vector3(1.08, 0.13, 2.3), Vector3(0, 0.69, 0), m)
		Kit.box(g, Vector3(0.12, 0.03, 1.5), Vector3(0, 0.77, 0.1), m)       # a sword, cut into the lid
		Kit.box(g, Vector3(0.52, 0.03, 0.1), Vector3(0, 0.77, -0.5), m)
		for z in [-0.35, 0.45]:
			for i in 9:
				Kit.ball(g, 0.035, Vector3(-0.56 + 0.14 * i, 0.775, z + 0.02 * (i % 2)), iron, Vector3(1.3, 0.5, 0.8)), Vector3(TOMB.x, 0, TOMB.y), 0.5)
	block(put(TOMB + Vector2(0.25, 0.4)), 0.75)
	block(put(TOMB - Vector2(0.25, 0.4)), 0.75)
	robes = Node3D.new()
	den.add_child(robes)
	robes.position = Vector3(RACK.x, 0, RACK.y)
	robes.rotation.y = -1.9
	_bake_rack(robes)
	var worn := []
	for id in ["grave_plate", "grave_pauldrons", "grave_helm"]:
		worn += Items.info(id)["wear"]
	robes.add_child(HeroModel.garment(worn))
	block(put(RACK), 0.4)
	ash = _bake(func(g: Node3D):
		var black := Kit.mat(Color(0.03, 0.028, 0.027), 1.0)
		for i in 14:
			Kit.ball(g, 0.12, Vector3(rng.randfn(0, 0.22), 0.02, rng.randfn(0, 0.22)), black, Vector3(1.4, 0.35, 1.2)), Vector3(RACK.x, 0, RACK.y))
	ash.visible = false
	_painting()
	_candles(Vector3(20.6, 0.03, -70.4), 3, 0.12, 0.16, 1.3, 6.5)
	Kit.lamp(den, Vector3(22.0, 2.3, -68.6), Color(0.62, 0.6, 0.55), 1.1, 6.5)


func _bake_rack(n: Node3D) -> void:
	var g := Node3D.new()
	n.add_child(g)
	Kit.beam(g, Vector3(0, 0, -0.02), Vector3(0, 1.62, -0.02), 0.03, bark_m["old"])
	Kit.beam(g, Vector3(-0.32, 1.4, -0.02), Vector3(0.32, 1.4, -0.02), 0.022, bark_m["old"])
	Kit.beam(g, Vector3(-0.3, 0.02, -0.02), Vector3(0.3, 0.02, -0.02), 0.03, bark_m["old"])
	Kit.bake(g)


## Older than the Table: people at a table, and an empty place that they all look at.
func _painting() -> void:
	var s := 512
	var img := Image.create(s, s, true, Image.FORMAT_RGBA8)
	var n := FastNoiseLite.new()
	n.frequency = 0.03
	n.fractal_octaves = 4
	var draw := func(a: Vector2, b: Vector2, r: float) -> void:
		var lo := a.min(b) - Vector2.ONE * (r + 3.0)
		var hi := a.max(b) + Vector2.ONE * (r + 3.0)
		for y in range(maxi(0, int(lo.y)), mini(s, int(hi.y) + 1)):
			for x in range(maxi(0, int(lo.x)), mini(s, int(hi.x) + 1)):
				var w := n.get_noise_2d(x, y)
				var k := (1.0 - smoothstep(r - 1.5, r + 1.0, Wilds.seg_d(Vector2(x, y), a, b) + w * 3.0)) * clampf(0.8 + w * 1.5, 0.1, 1.0)
				if k > img.get_pixel(x, y).a:
					img.set_pixel(x, y, Color(1, 1, 1, k))
	draw.call(Vector2(60, 330), Vector2(400, 322), 7.0)
	for i in 7:
		var x := 78.0 + i * 41.0
		var h := 46.0 + 9.0 * sin(i * 2.1)
		draw.call(Vector2(x, 312), Vector2(x + 5, 312 - h), 9.0)
		draw.call(Vector2(x + 9, 300 - h), Vector2(x + 11, 299 - h), 10.0)
		draw.call(Vector2(x + 4, 300 - h * 0.4), Vector2(x + 24, 316), 3.0)
	draw.call(Vector2(448, 380), Vector2(446, 190), 11.0)                 # the tall one at the end
	draw.call(Vector2(446, 170), Vector2(446, 160), 12.0)
	for q in [-1.0, 1.0]:
		draw.call(Vector2(446 + 8 * q, 152), Vector2(446 + 34 * q, 122), 5.0)
		draw.call(Vector2(446 + 34 * q, 122), Vector2(446 + 30 * q, 96), 3.0)
	draw.call(Vector2(444, 236), Vector2(404, 268), 5.0)
	draw.call(Vector2(444, 248), Vector2(400, 282), 5.0)
	for m in [[[0, 0, 14, 30], [14, 30, 28, 0]], [[0, 15, 28, 15], [14, 0, 14, 30]], [[0, 30, 0, 12], [28, 30, 28, 12], [0, 12, 14, 0], [14, 0, 28, 12]]]:
		var i: int = [[[0, 0, 14, 30], [14, 30, 28, 0]], [[0, 15, 28, 15], [14, 0, 14, 30]]].find(m)
		var ox := 392.0 + (2 if i < 0 else i) * 40.0
		for l in m:
			draw.call(Vector2(ox + l[0], 412 + l[1]), Vector2(ox + l[2], 412 + l[3]), 3.0)
	img.generate_mipmaps()
	_sign(Vector3(21.6, 1.55, -70.9), 2.9, Vector3(0, 0, 0), ImageTexture.create_from_image(img), Color(0.2, 0.06, 0.028))
