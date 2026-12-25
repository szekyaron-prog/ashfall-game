class_name Tactics
extends RefCounted
## The view from above in a fight. T goes up and down again. Click the ground to walk there: the way, its
## length and what it costs are shown first. Click an enemy to go for it. Wheel: nearer and further,
## W A S D: along the ground, Q and E or the middle button: round.

const PITCH := deg_to_rad(68.0)
const FOV := 40.0
const GOLDEN := Color(0.93, 0.76, 0.42)
const PALE := Color(0.88, 0.84, 0.76)
const RED := Color(0.86, 0.2, 0.14)

var f: Fight
var w: WildScreen
var on := false
var tried := false           # the player has been up here
var k := 0.0                 # 0 behind the eyes, 1 above
var focus := Vector2.ZERO
var pan := Vector2.ZERO      # how far the player has moved the view from whoever is acting
var yaw := 0.0
var yaw_t := 0.0
var dist := 15.0
var dist_t := 15.0
var hover: Fighter           # the figure under the mouse
var spot := Vector2.INF      # the ground under the mouse
var way := PackedVector2Array()
var _was: Fighter
var _edge := []              # the border of what can be reached: pairs of points
var _edge_key := []
var _way_key := []
var _fov := 70.0
var _near := 0.06


func _init(fight: Fight) -> void:
	f = fight
	w = fight.w
	focus = w.pos
	_fov = w.camera.fov
	_near = w.camera.near


func toggle() -> void:
	on = not on
	tried = true
	Sfx.play("step_leaf2", -10.0, 0.7)
	f.armed = ""
	if on:
		pan = Vector2.ZERO
		yaw = w.cam_yaw
		yaw_t = yaw
		focus = f.cur.at if f.cur else w.pos
		var wide := 4.0
		for x: Fighter in f.alive() + f.standing():
			wide = maxf(wide, x.at.distance_to(focus))
		dist_t = clampf(8.5 + wide * 1.45, 13.0, 24.0)


## Down again, for good.
func leave() -> void:
	on = false
	await w.until(func(): return k <= 0.0)


# ---------------- the camera ----------------
func view(dt: float) -> void:
	k = move_toward(k, 1.0 if on else 0.0, dt / 0.55)
	var up := k > 0.02
	for a in f.allies:
		if a.doll:
			a.doll.visible = up or a != f.eyes
	w.body.visible = not up and f.eyes == f.you and not w.cutscene
	var cam := w.camera
	if not up:
		if cam.environment:
			cam.environment = null
		if cam.fov != _fov:
			cam.fov = _fov
			cam.near = _near
		return
	if on:
		_steer(dt)
	if f.cur and f.cur != _was:
		_was = f.cur
		pan = Vector2.ZERO
	var goal := (f.cur.at if f.cur else w.pos) + pan
	if f.cur is Foe and not f.standing().is_empty():
		goal = f.cur.at.lerp(Fight.nearest_of(f.standing(), f.cur.at).at, 0.5)
	else:   # whoever is acting, with as much of the rest as fits
		var all := f.alive() + f.standing()
		var mid := Vector2.ZERO
		for x: Fighter in all:
			mid += x.at / all.size()
		goal = goal.lerp(mid, 0.6) if pan == Vector2.ZERO else goal
	focus = focus.lerp(goal, 1.0 - exp(-dt * 4.0))
	yaw = lerp_angle(yaw, yaw_t, 1.0 - exp(-dt * 8.0))
	dist = lerpf(dist, dist_t, 1.0 - exp(-dt * 7.0))
	var b := Basis.from_euler(Vector3(-PITCH, yaw + PI, 0), EULER_ORDER_YXZ)
	var low := Vector2(sin(yaw), cos(yaw)) * dist * 0.05    # the bar covers the lower edge
	var above := Transform3D(b, f.ground(focus - low, 0.6) + b.z * dist + w.cam_shake() * 0.6)
	var e := smoothstep(0.0, 1.0, k)
	cam.global_transform = cam.global_transform.interpolate_with(above, e) if e < 1.0 else above
	cam.fov = lerpf(_fov, FOV, e)
	_clear_air(e)
	# whatever hangs over the ground, a roof or a crown, is cut away
	cam.near = lerpf(_near, maxf(0.5, dist * 0.88 - 2.3), pow(e, 3.0))


## From up here the fog of the place would hide everything, and there is no eye to get used to the dark.
func _clear_air(e: float) -> void:
	var here: Environment = w.mood["env"]
	if w.camera.environment == null:
		w.camera.environment = here.duplicate()
	var air := w.camera.environment
	var cave: bool = (w.mood["sun"] as DirectionalLight3D).light_energy < 0.05    # under the sky it is bright enough without the fog
	air.fog_density = here.fog_density * lerpf(1.0, 0.12, e)
	air.volumetric_fog_density = here.volumetric_fog_density * (1.0 - e)
	air.ambient_light_energy = here.ambient_light_energy * lerpf(1.0, 1.9 if cave else 0.7, e)
	air.tonemap_exposure = here.tonemap_exposure * lerpf(1.0, 1.5 if cave else 0.62, e)


func _steer(dt: float) -> void:
	var m := Vector2.ZERO
	for q in [[KEY_W, Vector2(0, 1)], [KEY_S, Vector2(0, -1)], [KEY_D, Vector2(1, 0)], [KEY_A, Vector2(-1, 0)], [KEY_UP, Vector2(0, 1)], [KEY_DOWN, Vector2(0, -1)], [KEY_RIGHT, Vector2(1, 0)], [KEY_LEFT, Vector2(-1, 0)]]:
		if Input.is_physical_key_pressed(q[0]):
			m += q[1]
	if m != Vector2.ZERO:
		var fwd := Vector2(sin(yaw), cos(yaw))
		pan += (fwd * m.y + Vector2(-fwd.y, fwd.x) * m.x).normalized() * dt * dist * 0.7
		pan = ((f.cur.at if f.cur else w.pos) + pan - f.arena).limit_length(f.radius) + f.arena - (f.cur.at if f.cur else w.pos)
	yaw_t += dt * 1.8 * (float(Input.is_physical_key_pressed(KEY_E)) - float(Input.is_physical_key_pressed(KEY_Q)))


func wheel(dy: float) -> void:
	if on:
		dist_t = clampf(dist_t - dy * 1.3, 9.0, 25.0)


func drag(rel: Vector2) -> void:
	if on and Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE):
		yaw_t -= rel.x * 0.005


# ---------------- the mouse on the ground ----------------
func ground_under(p: Vector2) -> Vector2:
	var from := w.camera.project_ray_origin(p)
	var dir := w.camera.project_ray_normal(p)
	if dir.y > -0.05:
		return Vector2.INF
	var y: float = f.ground(focus).y
	var q := Vector2.INF
	for i in 4:
		var h := from + dir * ((y - from.y) / dir.y)
		q = Vector2(h.x, h.z)
		y = w.land.height(q.x, q.y)
	return q


func _find(mouse: Vector2) -> void:
	hover = null
	spot = Vector2.INF
	if f.bar.covers(mouse):
		return
	spot = ground_under(mouse)
	var best := 1e9
	for x: Fighter in f.foes + f.allies:
		if x.down and x is Foe:
			continue
		var a := w.camera.unproject_position(f.ground(x.at, 0.1))
		var b := w.camera.unproject_position(x.head() if not x.down else f.ground(x.at, 0.3))
		var wide := maxf(26.0, (w.camera.unproject_position(f.ground(x.at) + w.camera.global_basis.x * x.size) - w.camera.unproject_position(f.ground(x.at))).length())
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
	if k < 0.9:
		return
	for z in f.zones:
		_disc(z["at"], z["r"], Color(RED, 0.2 + 0.07 * sin(w.time * 5.0)), Color(RED, 0.9))
	for x: Fighter in f.allies + f.foes:
		if x.down:
			continue
		var mine := x == f.cur
		var col := RED if x is Foe else (GOLDEN if mine else PALE)
		_ring(x.at, x.size + 0.18, Color(col, 0.95 if mine or x == f.aim or x == hover else 0.45), 3.0 if mine or x == f.aim else 1.8)
		if x == f.aim and not mine:
			_ring(x.at, x.size + 0.3, Color(RED, 0.5), 1.4)
	if not f.choosing:
		return
	_find(w.mouse)
	_border()
	if f.armed != "":
		for x: Fighter in (f.alive() if f.moves().any(func(m): return m["id"] == f.armed and m["on"] == "foe") else f.standing()):
			_ring(x.at, x.size + 0.36 + 0.05 * sin(w.time * 6.0), Color(GOLDEN, 0.9), 2.4)
	if hover is Foe:
		_towards(hover)
	elif hover == null and spot != Vector2.INF and f.armed == "":
		_path()


## How far one could still walk.
func _border() -> void:
	var key := [f.cur, f._stir, snappedf(f.range_left(), 0.1)]
	if key != _edge_key:
		_edge_key = key
		_edge.clear()
		var far := f.reachable(f.range_left())
		var h := Fight.CELL / 2.0
		for c: Vector2i in far:
			for d in [[Vector2i(1, 0), Vector2(h, -h), Vector2(h, h)], [Vector2i(-1, 0), Vector2(-h, -h), Vector2(-h, h)], [Vector2i(0, 1), Vector2(-h, h), Vector2(h, h)], [Vector2i(0, -1), Vector2(-h, -h), Vector2(h, -h)]]:
				if not far.has(c + d[0]):
					var p := f.spot(c)
					_edge.append([f.ground(_soft(far, p + d[1]), 0.04), f.ground(_soft(far, p + d[2]), 0.04)])
	for s in _edge:
		w.draw_line(w.camera.unproject_position(s[0]), w.camera.unproject_position(s[1]), Color(PALE, 0.5), 2.2, true)


## A corner of the border, drawn in towards what can be reached, so that the line is not a staircase.
func _soft(far: Dictionary, p: Vector2) -> Vector2:
	var sum := Vector2.ZERO
	var n := 0
	var m := f.cell(p)
	for i in range(-2, 3):
		for j in range(-2, 3):
			var c := m + Vector2i(i, j)
			if far.has(c) and f.spot(c).distance_to(p) < Fight.CELL * 1.8:
				sum += f.spot(c)
				n += 1
	return p if n == 0 else p.lerp(sum / n, 0.5)


func _path() -> void:
	var u := f.cur as Ally
	var key := [f.cell(spot), f._stir]
	if key != _way_key:
		_way_key = key
		way = f.way_from(u, spot)
	if way.is_empty() or u.has("restrained"):
		if u.has("restrained"):
			_label(w.mouse + Vector2(0, -34), "Held fast", "You cannot walk this turn", RED)
		return
	var total := Fight.length(u.at, way)
	var can := f.reach(u, way, f.range_left())
	_dots(u.at, way, f.range_left())
	if not can.is_empty():
		_ring(can[can.size() - 1], u.size, Color(GOLDEN, 0.95), 2.6)
	var go := minf(total, f.range_left())
	f.bar.wish = f.walk_time(go)
	_label(w.mouse + Vector2(0, -34), "%.1f m" % go, "%.1f s of your turn, %.1f s left" % [f.walk_time(go), maxf(0.0, f.left - f.walk_time(go))], GOLDEN if total <= f.range_left() + 0.05 else RED)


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
		w.draw_dashed_line(w.camera.unproject_position(f.ground(u.at, 1.0)), w.camera.unproject_position(n.chest()), Color(GOLDEN, 0.6), 2.0, 10.0)
	if no == "" and cost > f.left + 0.01:
		no = "Not enough time left"
	f.bar.wish = cost if no == "" else 0.0
	_label(w.camera.unproject_position(n.head()) + Vector2(0, -46), "%s, %.1f s" % [m["name"], cost] if no == "" else m["name"], "Difficulty %d" % n.difficulty() if no == "" else no, GOLDEN if no == "" else RED)


func _dots(from: Vector2, points: PackedVector2Array, metres: float) -> void:
	var gone := 0.0
	var a := from
	for p in points:
		var d := a.distance_to(p)
		var t := fmod(0.28 - fmod(gone, 0.28), 0.28)
		while t < d:
			var good := gone + t <= metres
			w.draw_circle(w.camera.unproject_position(f.ground(a.lerp(p, t / d), 0.05)), 4.2 if good else 3.0, Color(GOLDEN, 0.95) if good else Color(RED, 0.7))
			t += 0.28
		gone += d
		a = p


func _label(p: Vector2, big: String, small: String, col: Color) -> void:
	var wide := maxf(UI.text_width(big, "serif_b", 27), UI.text_width(small, "fell_i", 20)) + 30
	p.x = clampf(p.x, wide / 2 + 10, 1910 - wide / 2)
	p.y = maxf(p.y, 70)
	w.draw_rect(Rect2(p.x - wide / 2, p.y - 36, wide, 62), Color(0, 0, 0, 0.6))
	UI.text(w, big, "serif_b", 27, col.lightened(0.15), p + Vector2(0, -20), "c")
	UI.text(w, small, "fell_i", 20, UI.BONE, p + Vector2(0, 9), "c")


func _circle(at: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 33:
		var q := at + Vector2.from_angle(TAU * i / 32.0) * r
		pts.append(w.camera.unproject_position(f.ground(q, 0.05)))
	return pts


func _ring(at: Vector2, r: float, col: Color, wide: float) -> void:
	w.draw_polyline(_circle(at, r), Color(0, 0, 0, col.a * 0.5), wide + 2.0, true)
	w.draw_polyline(_circle(at, r), col, wide, true)


func _disc(at: Vector2, r: float, fill: Color, edge: Color) -> void:
	var pts := _circle(at, r)
	w.draw_polyline(pts, edge, 2.6, true)
	pts.remove_at(32)
	if Geometry2D.triangulate_polygon(pts).size() > 0:
		w.draw_colored_polygon(pts, fill)
