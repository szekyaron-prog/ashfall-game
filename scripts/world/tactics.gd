class_name Tactics
extends RefCounted
## A fight seen from above, as every fight is. Click the ground to walk there: the way, its length and what
## it costs are shown first. Click an enemy to go for it, a friend who shares the turn to act with them.
## The camera itself is top_cam.gd, the same that is used for walking about from above.

const GOLDEN := Color(0.93, 0.76, 0.42)
const PALE := Color(0.88, 0.84, 0.76)
const RED := Color(0.86, 0.2, 0.14)

var f: Fight
var w: WildScreen
var cam: TopCam
var on := false
var hover: Fighter           # the figure under the mouse
var spot := Vector2.INF      # the ground under the mouse
var way := PackedVector2Array()
var _was: Fighter
var _edge := []              # the border of what can be reached: pairs of points
var _edge_key := []
var _way_key := []
var _rising := false


func _init(fight: Fight) -> void:
	f = fight
	w = fight.w
	cam = w.top


## Up, and far enough away to have everyone in sight.
func enter() -> void:
	on = true
	_rising = cam.k <= 0.0
	cam.rise(f.you.at, w.cam_yaw)
	cam.pan = Vector2.ZERO
	var wide := 3.0
	for x: Fighter in f.alive() + f.standing():
		wide = maxf(wide, x.at.distance_to(f.arena))
	cam.dist_t = clampf(9.5 + wide * 1.45, 12.0, 23.0)
	if _rising:
		cam.dist = cam.dist_t
	if not f.alive().is_empty() and not f.standing().is_empty():      # the enemy stands at the top of the picture
		var to := _middle(f.alive()) - _middle(f.standing())
		if to.length() > 1.0:
			cam.yaw_t = cam.yaw + angle_difference(cam.yaw, atan2(to.x, to.y))


## Down again, for good. Whoever walks about from above stays there.
func leave() -> void:
	on = false
	if not w.outlook.above():
		await w.until(func(): return cam.k <= 0.0)


# ---------------- the camera ----------------
func view(dt: float) -> void:
	for a in f.allies:
		if a.doll and not a.you:
			a.doll.visible = true
	if not on:
		return
	if w.dice.is_empty() and w.picks.is_empty():
		cam.steer(dt, true)
	if f.cur and f.cur != _was:
		_was = f.cur
		cam.pan = Vector2.ZERO
	var goal: Vector2 = f.cur.at if f.cur else w.pos
	if f.cur is Foe and not f.standing().is_empty():
		goal = f.cur.at.lerp((f.prey if f.prey and not f.prey.down else Fight.nearest_of(f.standing(), f.cur.at)).at, 0.5)
	else:   # whoever is acting, with as much of the rest as fits
		if not f.alive().is_empty() and not f.standing().is_empty():
			goal = goal.lerp((_middle(f.alive()) + _middle(f.standing())) / 2.0, 0.7)
	cam.goal = goal
	cam.leash = [f.arena, f.radius + 2.0]
	cam.low = 0.01      # as much is covered above as below
	cam.heads = []
	if f.cur:
		cam.heads.append(f.cur.head())
	for x: Fighter in f.allies + f.foes:
		if x != f.cur and not x.down:
			cam.heads.append(x.head())


static func _middle(who: Array) -> Vector2:
	var mid := Vector2.ZERO
	for x: Fighter in who:
		mid += x.at / who.size()
	return mid


# ---------------- the mouse on the ground ----------------
func _find(mouse: Vector2) -> void:
	hover = null
	spot = Vector2.INF
	if f.bar.covers(mouse):
		return
	spot = cam.ground_under(mouse)
	var best := 1e9
	for x: Fighter in f.foes + f.allies:
		if x.down and x is Foe:
			continue
		var a := cam.on_screen(f.ground(x.at, 0.1))
		var b := cam.on_screen(x.head() if not x.down else f.ground(x.at, 0.3))
		var wide := maxf(26.0, (cam.on_screen(f.ground(x.at) + w.camera.global_basis.x * x.size) - cam.on_screen(f.ground(x.at))).length())
		var d := mouse.distance_to(Geometry2D.get_closest_point_to_segment(mouse, a, b))
		if d < wide and d < best:
			best = d
			hover = x


func click(p: Vector2, button: int) -> void:
	if button == MOUSE_BUTTON_RIGHT:
		f.armed = ""
		return
	if button != MOUSE_BUTTON_LEFT or not on or not f.choosing:
		return
	_find(p)
	if hover:
		if f.armed != "" or hover is Ally:
			f.pick(hover)
		else:
			f.act("strike", hover)
	elif f.armed != "":
		f.armed = ""
	elif spot != Vector2.INF:
		f.go_there(spot)


# ---------------- drawn on the ground ----------------
func draw() -> void:
	if cam.k < 0.9 or not on:
		return
	for z in f.zones:
		_disc(z["at"], z["r"], Color(RED, 0.2 + 0.07 * sin(w.time * 5.0)), Color(RED, 0.9))
	if f.choosing:
		_find(w.mouse)
		_border()
	for x: Fighter in f.allies + f.foes:
		if x.down:
			continue
		var mine := x == f.cur
		var col := RED if x is Foe else (GOLDEN if x in f.group else PALE)
		var bright := mine or x == f.aim or x == hover
		cam.ring(x.at, x.size + 0.16, Color(col, 0.95 if bright else 0.55), 3.4 if mine else (2.6 if bright else 1.8))
		if mine:
			_spin(x, col)
		elif x == f.aim and f.choosing:
			cam.ring(x.at, x.size + 0.3, Color(RED, 0.5), 1.4)
	if not f.choosing:
		return
	if f.armed != "":
		for x: Fighter in (f.alive() if f.moves().any(func(m): return m["id"] == f.armed and m["on"] == "foe") else f.standing()):
			cam.ring(x.at, x.size + 0.36 + 0.05 * sin(w.time * 6.0), Color(GOLDEN, 0.9), 2.4)
	if hover is Foe:
		_towards(hover)
	elif hover is Ally and hover != f.cur and f.armed == "" and f.can_take(hover):
		cam.label(cam.on_screen(hover.head()) + Vector2(0, -46), "Act with %s" % hover.title, "You can go back and forth", GOLDEN)
	elif hover == null and spot != Vector2.INF and f.armed == "":
		_path()


## Four small points that turn round whoever's turn it is.
func _spin(x: Fighter, col: Color) -> void:
	for i in 4:
		var d := Vector2.from_angle(w.time * 0.8 + TAU * i / 4.0)
		var s := Vector2(-d.y, d.x) * 0.1
		var pts := PackedVector2Array()
		for q in [d * (x.size + 0.44), d * (x.size + 0.24) + s, d * (x.size + 0.24) - s]:
			pts.append(cam.on_screen(f.ground(x.at + q, 0.05)))
		if absf((pts[1] - pts[0]).cross(pts[2] - pts[0])) > 2.0:
			w.draw_colored_polygon(pts, col)


## How far one could still walk: one smooth line round all of it.
func _border() -> void:
	var key := [f.cur, f._stir, snappedf(f.range_left(), 0.1)]
	if key != _edge_key:
		_edge_key = key
		var far := f.reachable(f.range_left(), true)
		for c in f._put:      # an enemy in the middle of it is no hole
			far[c] = 0.0
		_edge = outline(far)
	for s in _edge:
		var a := cam.on_screen(s[0])
		var b := cam.on_screen(s[1])
		w.draw_line(a, b, Color(0, 0, 0, 0.35), 5.0, true)
		w.draw_line(a, b, Color(PALE, 0.75), 2.4, true)


## The line round a set of cells {cell: metres}, rounded off: values at the cells, smoothed, and the line where they pass a half.
func outline(far: Dictionary) -> Array:
	var out := []
	if far.is_empty():
		return out
	var lo := Vector2i(9999, 9999)
	var hi := -lo
	for c: Vector2i in far:
		lo = lo.min(c)
		hi = hi.max(c)
	lo -= Vector2i(3, 3)
	var size := hi + Vector2i(3, 3) - lo + Vector2i.ONE
	var v := PackedFloat32Array()
	v.resize(size.x * size.y)
	for c: Vector2i in far:
		v[(c.y - lo.y) * size.x + c.x - lo.x] = 1.0
	for pass_n in 3:
		for step in [1, size.x]:
			var was := v.duplicate()
			for i in range(step, v.size() - step):
				v[i] = was[i] * 0.5 + (was[i - step] + was[i + step]) * 0.25
	for y in size.y - 1:
		for x in size.x - 1:
			var i := y * size.x + x
			var q := [v[i], v[i + 1], v[i + size.x + 1], v[i + size.x]]
			var at := [Vector2(x, y), Vector2(x + 1, y), Vector2(x + 1, y + 1), Vector2(x, y + 1)]
			var pts := []
			for e in 4:
				var a: float = q[e]
				var b: float = q[(e + 1) % 4]
				if (a >= 0.5) != (b >= 0.5):
					var p: Vector2 = (at[e] as Vector2).lerp(at[(e + 1) % 4], (0.5 - a) / (b - a))
					pts.append(f.ground(f.arena + (p + Vector2(lo)) * Fight.CELL, 0.05))
			for j in range(0, pts.size() - 1, 2):
				out.append([pts[j], pts[j + 1]])
	return out


func _path() -> void:
	var u := f.cur as Ally
	var key := [f.cell(spot), f._stir, f.cur]
	if key != _way_key:
		_way_key = key
		way = f.way_from(u, spot)
	if way.is_empty() or u.has("restrained"):
		if u.has("restrained"):
			cam.label(w.mouse + Vector2(0, -54), "Held fast", "You cannot walk this turn", RED)
		return
	var total := Fight.length(u.at, way)
	var can := f.reach(u, way, f.range_left())
	_dots(u.at, way, f.range_left())
	if not can.is_empty():
		cam.ring(can[can.size() - 1], u.size, Color(GOLDEN, 0.95), 2.6)
	var go := minf(total, f.range_left())
	f.bar.wish = f.walk_time(go)
	cam.label(w.mouse + Vector2(0, -58), "%.1f m" % go, "%.1f s of your turn, %.1f s left" % [f.walk_time(go), maxf(0.0, f.left - f.walk_time(go))], GOLDEN if total <= f.range_left() + 0.05 else RED)


func _towards(n: Foe) -> void:
	var u := f.cur as Ally
	var id := f.armed if f.armed != "" else "strike"
	var m := {}
	for x in f.moves():
		if x["id"] == id:
			m = x
	if m.is_empty():
		return
	var go := PackedVector2Array() if f.in_range(u, n, m) else f.way_to(n, m)
	var no := f.why_not(m, n)
	var cost := float(m["time"]) + f.walk_time(Fight.length(u.at, go))
	if not go.is_empty():
		_dots(u.at, go, f.range_left())
	elif m.get("range", "melee") != "melee":
		w.draw_dashed_line(cam.on_screen(f.ground(u.at, 1.0)), cam.on_screen(n.chest()), Color(GOLDEN, 0.6), 2.0, 10.0)
	if no == "" and cost > f.left + 0.01:
		no = "Not enough time left"
	f.bar.wish = cost if no == "" else 0.0
	cam.label(cam.on_screen(n.head()) + Vector2(0, -66), "%s, %.1f s" % [m["name"], cost] if no == "" else m["name"], "Difficulty %d" % n.difficulty() if no == "" else no, GOLDEN if no == "" else RED)


func _dots(from: Vector2, points: PackedVector2Array, metres: float) -> void:
	cam.dots(from, points, metres, Color(GOLDEN, 0.95), Color(RED, 0.75))


func _disc(at: Vector2, r: float, fill: Color, edge: Color) -> void:
	var pts := cam.circle(at, r)
	w.draw_polyline(pts, edge, 2.6, true)
	pts.remove_at(pts.size() - 1)
	if Geometry2D.triangulate_polygon(pts).size() > 0:
		w.draw_colored_polygon(pts, fill)
