class_name Ship
extends Node3D
## The Contrition: a two-castled medieval ship. Bow points to +Z, the main deck is y = 0.
## Built in a fore and an aft half so it can break its back, and be found again on the beach.

const BREAK_Z := 2.0
const MAIN_Z := 0.95  # the main mast stands behind the kneeling prisoner
var fore: Node3D
var aft: Node3D
var mast_main: Node3D
var mast_fore: Node3D
var lanterns := []
var wrecked := false
var hull_m: ShaderMaterial
var deck_m: ShaderMaterial
var trim_m: ShaderMaterial
var mast_m: ShaderMaterial
var rope_m: StandardMaterial3D
var iron_m: StandardMaterial3D
var props = preload("res://scripts/world/ship_props.gd").new()


static func make(wreck: bool = false) -> Ship:
	var s := Ship.new()
	s.wrecked = wreck
	return s


func _init() -> void:
	name = "Ship"


func _ready() -> void:
	hull_m = Kit.planks(2, Color(0.21, 0.105, 0.055), Color(0.06, 0.034, 0.022), 0.26, 0.55, 0.35 if wrecked else 0.0)
	deck_m = Kit.planks(2, Color(0.27, 0.19, 0.125), Color(0.12, 0.08, 0.055), 0.2, 0.75, 0.0)
	trim_m = Kit.planks(2, Color(0.12, 0.066, 0.04), Color(0.045, 0.026, 0.018), 0.5, 0.45, 0.2 if wrecked else 0.0)
	mast_m = Kit.planks(1, Color(0.24, 0.15, 0.09), Color(0.1, 0.06, 0.04), 0.4, 0.4)
	rope_m = Kit.mat(Color(0.2, 0.155, 0.1), 0.95)
	iron_m = Kit.mat(Color(0.09, 0.085, 0.08), 0.42, 0.85)
	aft = Node3D.new()
	fore = Node3D.new()
	add_child(aft)
	add_child(fore)
	_hull(aft, -12.5, BREAK_Z)
	_hull(fore, BREAK_Z, 13.4)
	_decks()
	_castles()
	_rigging()
	_details()


# ---------------- hull ----------------
static func half_width(z: float) -> float:
	var bow := clampf((z - 3.5) / 9.9, 0.0, 1.0)
	var stern := clampf((-z - 5.0) / 7.5, 0.0, 1.0)
	return 3.6 * sqrt(maxf(0.0, 1.0 - pow(bow, 2.3))) * (1.0 - 0.26 * stern * stern) + 0.05


static func rail_y(z: float) -> float:
	if z < -5.8:
		return 3.25 + (-z - 5.8) * 0.09
	if z > 7.4:
		return 2.85 + (z - 7.4) * 0.1
	return 1.05 + z * z * 0.004


static func keel_y(z: float) -> float:
	return -3.7 + pow(clampf((z - 4.0) / 9.4, 0.0, 1.0), 2.6) * 4.6 + pow(clampf((-z - 7.0) / 5.5, 0.0, 1.0), 2.0) * 1.2


## Point on the hull: u 0 at the rail, 1 at the keel.
static func hull_point(z: float, u: float, side: float) -> Vector3:
	var top := rail_y(z)
	var bot := minf(keel_y(z), top - 0.4)
	var y := lerpf(top, bot, u)
	var belly := clampf((u - 0.5) / 0.5, 0.0, 1.0)
	var x := half_width(z) * sqrt(maxf(0.0, 1.0 - belly * belly * 0.985)) * (0.93 + 0.07 * sin(minf(u * 2.0, 1.0) * PI * 0.5))
	return Vector3(side * x, y, z)


func _hull(parent: Node3D, z0: float, z1: float) -> void:
	for side in [-1.0, 1.0]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var nz := int((z1 - z0) / 0.3)
		var nu := 16
		for i in nz + 1:
			var z := lerpf(z0, z1, float(i) / nz)
			for j in nu + 1:
				var p := hull_point(z, float(j) / nu, side)
				if (wrecked or true) and absf(z - BREAK_Z) < 0.31:
					# splintered edge at the break, hidden while the halves are together
					p.z += (hash(Vector2(j, side)) % 100) / 100.0 * 0.5 - 0.25 if wrecked else 0.0
				st.add_vertex(p)
		for i in nz:
			for j in nu:
				var a := i * (nu + 1) + j
				var q := [a, a + 1, a + nu + 1, a + 1, a + nu + 2, a + nu + 1]
				if side > 0:
					q = [a, a + nu + 1, a + 1, a + 1, a + nu + 1, a + nu + 2]
				for v in q:
					st.add_index(v)
		st.generate_normals()
		Kit.shape(parent, st.commit(), Vector3.ZERO, hull_m)
		# wales: thick rubbing strakes that give the hull its lines
		for u in [0.0, 0.3, 0.46, 0.6]:
			var n := int((z1 - z0) / 0.7)
			for i in n:
				var a := hull_point(lerpf(z0, z1, float(i) / n), u, side)
				var c := hull_point(lerpf(z0, z1, float(i + 1) / n), u, side)
				if a.x * side < 0.15 or c.x * side < 0.15:
					continue
				Kit.beam(parent, a, c, 0.085 if u > 0.0 else 0.1, trim_m, 6)
		# ribs outside, like a cog's frames
		var z := z0 + 0.6
		while z < z1 - 0.8:
			for j in 5:
				Kit.beam(parent, hull_point(z, j * 0.09, side), hull_point(z, (j + 1) * 0.09, side), 0.06, trim_m, 5)
			z += 1.5


func _decks() -> void:
	# main deck, with the open hatch the prisoner comes up through (x +-0.85, z 1.9..5.1)
	_deck_strip(aft, -6.0, 1.9, 0.0, false)
	_deck_strip(fore, 1.9, 5.1, 0.0, true)
	_deck_strip(fore, 5.1, 7.5, 0.0, false)
	for s in [-1, 1]:
		Kit.box(fore, Vector3(0.14, 0.24, 3.5), Vector3(s * 0.92, 0.06, 3.5), trim_m)
	Kit.box(fore, Vector3(2.0, 0.24, 0.14), Vector3(0, 0.06, 1.88), trim_m)
	_deck_strip(aft, -12.4, -5.8, 2.3, false)
	_deck_strip(fore, 7.3, 12.6, 1.95, false)


func _deck_strip(parent: Node3D, z0: float, z1: float, y: float, hole: bool) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := maxi(2, int((z1 - z0) / 0.4))
	var spans := [[-1.0, 0.0, 0.0, 1.0]] if not hole else [[-1.0, 0.0, -0.85, 0.0], [0.0, 0.85, 1.0, 0.0]]
	if not hole:
		for i in n:
			var za := lerpf(z0, z1, float(i) / n)
			var zb := lerpf(z0, z1, float(i + 1) / n)
			var wa := half_width(za) * 0.985
			var wb := half_width(zb) * 0.985
			_quad(st, Vector3(-wa, y, za), Vector3(wa, y, za), Vector3(wb, y, zb), Vector3(-wb, y, zb))
	else:
		for i in n:
			var za := lerpf(z0, z1, float(i) / n)
			var zb := lerpf(z0, z1, float(i + 1) / n)
			var wa := half_width(za) * 0.985
			var wb := half_width(zb) * 0.985
			_quad(st, Vector3(-wa, y, za), Vector3(-0.85, y, za), Vector3(-0.85, y, zb), Vector3(-wb, y, zb))
			_quad(st, Vector3(0.85, y, za), Vector3(wa, y, za), Vector3(wb, y, zb), Vector3(0.85, y, zb))
	st.generate_normals()
	Kit.shape(parent, st.commit(), Vector3.ZERO, deck_m)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for v in [a, b, c, a, c, d]:
		st.add_vertex(v)


func _castles() -> void:
	# aft castle: bulkhead with a door, stairs both sides, balustrade
	var bulk := Kit.planks(1, Color(0.2, 0.11, 0.065), Color(0.07, 0.042, 0.028), 0.3, 0.3)
	Kit.box(aft, Vector3(6.5, 2.3, 0.14), Vector3(0, 1.15, -5.85), bulk)
	Kit.box(aft, Vector3(1.1, 1.9, 0.1), Vector3(0, 0.95, -5.75), trim_m)
	for y in [0.4, 1.5]:
		Kit.box(aft, Vector3(1.0, 0.07, 0.04), Vector3(0, y, -5.69), iron_m)
	for s in [-1, 1]:
		for i in 8:
			Kit.box(aft, Vector3(0.95, 0.07, 0.3), Vector3(s * 2.55, 0.28 * (i + 1), -3.75 - i * 0.27), deck_m)
		for sx in [-0.5, 0.5]:
			Kit.beam(aft, Vector3(s * 2.55 + sx, 0.0, -3.5), Vector3(s * 2.55 + sx, 2.3, -5.8), 0.06, trim_m)
			Kit.beam(aft, Vector3(s * 2.55 + sx, 0.95, -3.5), Vector3(s * 2.55 + sx, 3.2, -5.8), 0.04, trim_m)
	_balustrade(aft, Vector3(-1.95, 2.3, -5.8), Vector3(1.95, 2.3, -5.8))
	# stern: transom with windows
	var tw := half_width(-12.4)
	Kit.box(aft, Vector3(tw * 2, 4.8, 0.16), Vector3(0, 1.4, -12.45), hull_m)
	var win := Kit.glow(Color(1.0, 0.55, 0.2), 1.6 if not wrecked else 0.0)
	for x in [-1.6, 0.0, 1.6]:
		Kit.box(aft, Vector3(0.8, 0.75, 0.08), Vector3(x, 1.35, -12.55), win)
		Kit.box(aft, Vector3(0.05, 0.75, 0.12), Vector3(x, 1.35, -12.56), trim_m)
		Kit.box(aft, Vector3(0.9, 0.05, 0.12), Vector3(x, 1.35, -12.56), trim_m)
	# fore castle
	Kit.box(fore, Vector3(half_width(7.4) * 1.9, 1.95, 0.14), Vector3(0, 0.98, 7.4), bulk)
	_balustrade(fore, Vector3(-2.2, 1.95, 7.35), Vector3(2.2, 1.95, 7.35))
	for i in 6:
		Kit.box(fore, Vector3(0.6, 0.05, 0.12), Vector3(-2.6, 0.3 + i * 0.3, 7.25), trim_m)
	# bowsprit
	Kit.beam(fore, Vector3(0, 2.4, 11.0), Vector3(0, 5.6, 18.2), 0.16, mast_m, 10)


func _balustrade(parent: Node3D, a: Vector3, b: Vector3) -> void:
	var up := Vector3(0, 0.92, 0)
	Kit.beam(parent, a + up, b + up, 0.06, trim_m)
	var n := int(a.distance_to(b) / 0.32)
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		Kit.cyl(parent, 0.028, 0.04, 0.9, p + Vector3(0, 0.45, 0), trim_m, Vector3.ZERO, 6)


# ---------------- masts, sails, ropes ----------------
static func eagle(shield_only: bool = false) -> Texture2D:
	var wing := ""
	if not shield_only:
		for s in [-1, 1]:
			for i in 7:
				var a := deg_to_rad(-62.0 + i * 19.0)
				var x: float = 256 + s * (52 + cos(a) * 185)
				var y: float = 232 + sin(a) * 175
				wing += "<path d='M%d 200 Q%d %d %d %d Q%d %d %d 262 Z' fill='#14100f'/>" % [256 + s * 34, 256 + s * 120, 232 + sin(a) * 120 - 24, x, y, 256 + s * 110, 232 + sin(a) * 115 + 26, 256 + s * 34]
			wing += "<path d='M%d 190 Q%d 120 %d 112 Q%d 92 %d 108 L%d 118 L%d 128 Q%d 150 %d 210 Z' fill='#14100f'/>" % [256 + s * 6, 256 + s * 10, 256 + s * 46, 256 + s * 66, 256 + s * 78, 256 + s * 106, 256 + s * 78, 256 + s * 52, 256 + s * 44]
			wing += "<path d='M%d 330 L%d 400 L%d 388 M%d 400 L%d 420 M%d 400 L%d 412' stroke='#7a1612' stroke-width='11' fill='none'/>" % [256 + s * 30, 256 + s * 82, 256 + s * 112, 256 + s * 82, 256 + s * 88, 256 + s * 82, 256 + s * 56]
		wing += "<path d='M222 300 L256 452 L290 300 Z' fill='#14100f'/><ellipse cx='256' cy='255' rx='58' ry='92' fill='#14100f'/>"
	var body := "<path d='M208 212 H304 V276 Q304 322 256 344 Q208 322 208 276 Z' fill='#8d1a16' stroke='#14100f' stroke-width='7'/><path d='M212 216 H300 V262 H212 Z' fill='#cfc3ab'/>"
	var svg := "<svg xmlns='http://www.w3.org/2000/svg' width='512' height='512' viewBox='0 0 512 512'>%s%s</svg>" % [wing, body]
	var img := Image.new()
	img.load_svg_from_string(svg, 1.5)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _sail(parent: Node3D, w_top: float, w_bot: float, h: float, pos: Vector3, tex: Texture2D, torn: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 18
	for j in n + 1:
		for i in n + 1:
			var u := float(i) / n
			var v := float(j) / n
			var w := lerpf(w_top, w_bot, v)
			var bulge := sin(u * PI) * sin(clampf(v * 1.05, 0, 1) * PI * 0.88) * h * 0.24
			st.set_uv(Vector2(u, v))
			st.add_vertex(Vector3((0.5 - u) * w, -v * h + sin(u * PI) * v * 0.35, bulge))
	for j in n:
		for i in n:
			var a := j * (n + 1) + i
			for q in [a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1]:
				st.add_index(q)
	st.generate_normals()
	st.generate_tangents()
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/sail.gdshader")
	m.set_shader_parameter("noise", Kit.noise())
	m.set_shader_parameter("emblem", tex)
	m.set_shader_parameter("torn", torn)
	return Kit.shape(parent, st.commit(), pos, m)


func _mast(parent: Node3D, z: float, h: float, sail_w: float, sail_h: float, tex: Texture2D) -> Node3D:
	var m := Node3D.new()
	m.position = Vector3(0, 0, z)
	parent.add_child(m)
	Kit.cyl(m, 0.17, 0.27, h, Vector3(0, h / 2.0, 0), mast_m, Vector3.ZERO, 14)
	for y in range(1, int(h), 2):
		Kit.cyl(m, 0.275, 0.275, 0.1, Vector3(0, y, 0), iron_m, Vector3.ZERO, 14)
	var yard := h - 2.2
	Kit.beam(m, Vector3(-sail_w * 0.56, yard, 0.3), Vector3(sail_w * 0.56, yard, 0.3), 0.12, mast_m, 8)
	_sail(m, sail_w, sail_w * 1.06, sail_h, Vector3(0, yard - 0.1, 0.38), tex, 0.55 if wrecked else 0.3)
	# crow's nest
	Kit.cyl(m, 0.85, 0.55, 0.95, Vector3(0, h - 0.6, 0), hull_m, Vector3.ZERO, 14)
	Kit.cyl(m, 0.06, 0.1, 2.4, Vector3(0, h + 0.9, 0), mast_m, Vector3.ZERO, 8)
	var flag := _sail(m, 1.6, 1.5, 0.8, Vector3(0.0, h + 2.0, -0.75), eagle(true), 0.2)
	flag.rotation_degrees.y = 90
	return m


func _rigging() -> void:
	mast_main = _mast(aft, MAIN_Z, 13.5, 9.0, 7.6, eagle())
	mast_fore = _mast(fore, 8.6, 11.5, 6.4, 5.4, eagle(true))
	# shrouds with ratlines, and stays
	for spec in [[mast_main, MAIN_Z, 11.5, aft], [mast_fore, 8.6, 9.6, fore]]:
		var mz: float = spec[1]
		var top: float = spec[2]
		var parent: Node3D = spec[0]
		for s in [-1, 1]:
			var feet := []
			for k in 4:
				var z := mz - 1.3 + k * 0.6
				var foot := Vector3(s * (half_width(z) + 0.05), rail_y(z), z - mz)
				feet.append(foot)
				Kit.beam(parent, foot, Vector3(s * 0.2, top, 0), 0.018, rope_m, 4)
			for r in 11:
				var t := 0.06 + r * 0.075
				Kit.beam(parent, (feet[0] as Vector3).lerp(Vector3(s * 0.2, top, 0), t), (feet[3] as Vector3).lerp(Vector3(s * 0.2, top, 0), t), 0.011, rope_m, 4)
	if not wrecked:
		Kit.beam(fore, Vector3(0, 11.0, 8.6), Vector3(0, 5.5, 18.0), 0.02, rope_m, 4)
		Kit.beam(self, Vector3(0, 13.0, MAIN_Z), Vector3(0, 10.8, 8.6), 0.02, rope_m, 4)
		Kit.beam(aft, Vector3(0, 13.0, MAIN_Z), Vector3(0, 3.4, -12.0), 0.02, rope_m, 4)


func _details() -> void:
	for spec in [[aft, Vector3(-2.0, 2.0, -5.6)], [aft, Vector3(2.0, 2.0, -5.6)], [fore, Vector3(0, 1.75, 7.15)], [aft, Vector3(-0.42, 2.35, 0.75)]]:
		_lantern(spec[0], spec[1], not wrecked)
	if wrecked:
		return
	props.deck(self, aft, fore)
	lanterns.append({"l": props.ship_lamp, "e": 1.9, "p": 2.0})


func _lantern(parent: Node3D, pos: Vector3, lit: bool) -> void:
	Kit.cyl(parent, 0.1, 0.12, 0.05, pos + Vector3(0, -0.17, 0), iron_m, Vector3.ZERO, 6)
	Kit.cyl(parent, 0.02, 0.13, 0.1, pos + Vector3(0, 0.18, 0), iron_m, Vector3.ZERO, 6)
	for i in 6:
		var a := TAU * i / 6.0
		Kit.box(parent, Vector3(0.012, 0.3, 0.012), pos + Vector3(cos(a) * 0.1, 0, sin(a) * 0.1), iron_m)
	if lit:
		Kit.ball(parent, 0.045, pos, Kit.glow(Color(1.0, 0.55, 0.2), 7.0), Vector3(1, 1.7, 1))
		var l := Kit.lamp(parent, pos + Vector3(0, 0, 0.1), Color(1.0, 0.55, 0.24), 2.6, 9.0)
		lanterns.append({"l": l, "e": 2.6, "p": randf() * 9.0})


static func barrel(parent: Node3D, pos: Vector3, yaw: float = 0.0, lying: bool = false) -> Node3D:
	var real := Kit.prop(parent, "barrel", pos, 0.95, yaw)
	if real:
		return real
	var h := Node3D.new()
	h.position = pos
	h.rotation.y = yaw
	parent.add_child(h)
	var w := Kit.planks(1, Color(0.23, 0.14, 0.08), Color(0.09, 0.055, 0.035), 0.13, 0.3)
	var iron := Kit.mat(Color(0.1, 0.09, 0.085), 0.5, 0.8)
	Kit.cyl(h, 0.36, 0.3, 0.45, Vector3(0, 0.225, 0), w, Vector3.ZERO, 18)
	Kit.cyl(h, 0.3, 0.36, 0.45, Vector3(0, 0.675, 0), w, Vector3.ZERO, 18)
	for y in [0.1, 0.32, 0.58, 0.8]:
		var rr := 0.3 + 0.06 * (1.0 - absf(y - 0.45) / 0.45)
		Kit.cyl(h, rr + 0.012, rr + 0.012, 0.05, Vector3(0, y, 0), iron, Vector3.ZERO, 18)
	if lying:
		h.rotation = Vector3(PI / 2, yaw, 0)
		h.position.y += 0.34
	return h


static func crate(parent: Node3D, pos: Vector3, s: float, yaw: float = 0.0) -> Node3D:
	var real := Kit.prop(parent, "crate", pos, s, yaw)
	if real:
		return real
	var h := Node3D.new()
	h.position = pos
	h.rotation.y = yaw
	parent.add_child(h)
	Kit.box(h, Vector3(s, s, s) * 0.94, Vector3(0, s / 2, 0), Kit.planks(0, Color(0.25, 0.16, 0.1), Color(0.1, 0.065, 0.04), s / 5.0, 0.3))
	var t := Kit.planks(1, Color(0.17, 0.105, 0.065), Color(0.07, 0.045, 0.03), 0.2, 0.3)
	for x in [-1, 1]:
		for z in [-1, 1]:
			Kit.box(h, Vector3(0.09, s, 0.09), Vector3(x * s * 0.46, s / 2, z * s * 0.46), t)
			for y in [0.045, s - 0.045]:
				Kit.box(h, Vector3(s, 0.09, 0.09), Vector3(0, y, z * s * 0.46), t)
				Kit.box(h, Vector3(0.09, 0.09, s), Vector3(x * s * 0.46, y, 0), t)
	return h


func _process(_dt: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for l in lanterns:
		(l["l"] as OmniLight3D).light_energy = l["e"] * (0.85 + 0.12 * sin(t * 9.0 + l["p"]) + 0.08 * sin(t * 23.0 + l["p"] * 3.0))


# ---------------- below deck ----------------
## The hold with the cell: a separate set under the deck, shown only while the prisoner is below.
func hold() -> Node3D:
	var h := Node3D.new()
	h.name = "Hold"
	add_child(h)
	var wall := Kit.planks(2, Color(0.15, 0.085, 0.052), Color(0.045, 0.028, 0.02), 0.28, 0.7, 0.15)
	Kit.box(h, Vector3(6.2, 0.12, 12.0), Vector3(0, -2.66, 0), wall)
	for s in [-1, 1]:
		Kit.box(h, Vector3(0.14, 2.7, 12.0), Vector3(s * 2.75, -1.35, 0), wall, Vector3(0, 0, s * -7.0))
		var z := -5.0
		while z < 6.0:
			Kit.beam(h, Vector3(s * 2.52, -2.6, z), Vector3(s * 2.78, -0.1, z), 0.1, trim_m)
			z += 1.3
	for z in range(-5, 7):
		if z < 2 or z > 5:
			Kit.box(h, Vector3(5.5, 0.18, 0.16), Vector3(0, -0.2, z), trim_m)
	var ends := Kit.planks(0, Color(0.15, 0.085, 0.052), Color(0.045, 0.028, 0.02), 0.28, 0.6)
	Kit.box(h, Vector3(5.8, 2.7, 0.14), Vector3(0, -1.35, -5.4), ends)
	Kit.box(h, Vector3(5.8, 2.7, 0.14), Vector3(0, -1.35, 5.9), ends)
	# bars of the cell, with a gate that swings
	for i in 17:
		var x := -2.6 + i * 0.325
		if absf(x) < 0.5:
			continue
		Kit.cyl(h, 0.022, 0.022, 2.5, Vector3(x, -1.4, -2.4), iron_m, Vector3.ZERO, 8)
	for y in [-2.45, -1.4, -0.35]:
		for s in [-1, 1]:
			Kit.box(h, Vector3(2.1, 0.06, 0.05), Vector3(s * 1.57, y, -2.4), iron_m)
	var gate := Node3D.new()
	gate.name = "Gate"
	gate.position = Vector3(-0.5, 0, -2.4)
	h.add_child(gate)
	for i in 5:
		Kit.cyl(gate, 0.022, 0.022, 2.3, Vector3(0.08 + i * 0.21, -1.45, 0), iron_m, Vector3.ZERO, 8)
	for y in [-2.5, -1.4, -0.4]:
		Kit.box(gate, Vector3(1.0, 0.07, 0.05), Vector3(0.5, y, 0), iron_m)
	Kit.box(gate, Vector3(0.16, 0.2, 0.09), Vector3(0.9, -1.35, 0), iron_m)
	# steps up to the hatch
	for i in 10:
		Kit.box(h, Vector3(1.4, 0.07, 0.36), Vector3(0, -2.5 + i * 0.27, 1.9 + i * 0.33), deck_m)
	for s in [-1, 1]:
		Kit.beam(h, Vector3(s * 0.72, -2.6, 1.7), Vector3(s * 0.72, 0.05, 5.0), 0.06, trim_m)
	# straw, barrels, chains
	var straw := Kit.mat(Color(0.23, 0.18, 0.09), 1.0)
	var r := RandomNumberGenerator.new()
	r.seed = 12
	for i in 130:
		Kit.box(h, Vector3(0.008, 0.006, r.randf_range(0.15, 0.4)), Vector3(r.randf_range(-2.3, 2.3), -2.585 + r.randf() * 0.03, r.randf_range(-5.2, -2.6)), straw, Vector3(r.randf_range(-6, 6), r.randf() * 360, 0))
	crate(h, Vector3(1.9, -2.6, -1.9), 0.7, 0.3)
	props.hold(h)
	# eleven bunks along both sides, every one of them taken
	var wool := Kit.mat(Color(0.17, 0.155, 0.13), 1.0, 0.0, "rock_n", 3.0)
	for i in 11:
		var s := -1.0 if i < 6 else 1.0
		var k := i if i < 6 else i - 6
		var p := Vector3(s * 2.02, -2.12 + (k % 2) * 0.95, 0.4 + (k / 2) * 2.0 - (1.4 if s > 0.0 else 0.0) + (0.9 if s > 0.0 else 0.0))
		Kit.box(h, Vector3(0.86, 0.07, 1.9), p, trim_m)
		Kit.box(h, Vector3(0.05, 0.16, 1.9), p + Vector3(-s * 0.42, 0.06, 0), trim_m)
		if k % 2 == 0:
			for e in [-0.93, 0.93]:
				Kit.box(h, Vector3(0.08, 2.0, 0.08), Vector3(p.x - s * 0.42, -1.6, p.z + e), trim_m)
		# someone long and still, blanket over the face
		for b in [[-0.72, 0.13, 0.95, 1.25], [-0.32, 0.2, 0.75, 2.0], [0.1, 0.185, 0.7, 2.2], [0.5, 0.14, 0.75, 2.2], [0.8, 0.12, 1.1, 0.9]]:
			Kit.ball(h, b[1], p + Vector3(0, 0.1, b[0]), wool, Vector3(1.25, b[2], b[3]))
		Kit.box(h, Vector3(0.74, 0.03, 1.8), p + Vector3(0, 0.055, 0), wool)
	for x in [-1.7, 1.7]:
		for i in 9:
			var tm := TorusMesh.new()
			tm.inner_radius = 0.016
			tm.outer_radius = 0.032
			tm.rings = 10
			tm.ring_segments = 5
			Kit.shape(h, tm, Vector3(x, -0.4 - i * 0.055, -5.25), iron_m, Vector3(90 if i % 2 else 0, 0, 90))
	var pivot := Node3D.new()
	pivot.name = "Swing"
	pivot.position = Vector3(0.5, -0.25, -1.2)
	h.add_child(pivot)
	Kit.beam(pivot, Vector3.ZERO, Vector3(0, -0.4, 0), 0.008, iron_m)
	_lantern(pivot, Vector3(0, -0.6, 0), true)
	(lanterns[-1]["l"] as OmniLight3D).shadow_enabled = true
	lanterns[-1]["e"] = 3.4
	Kit.lamp(h, Vector3(0, 0.8, 4.0), Color(0.45, 0.6, 0.85), 2.2, 6.0)
	return h
