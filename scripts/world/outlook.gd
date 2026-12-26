class_name Outlook
extends RefCounted
## How the player sees the world while walking about: out of their own eyes, over their shoulder, or from
## above, where a click on the ground walks there and a click on somebody or something goes and uses it.
## Chosen before the story begins (screens/view.gd), changed in Options, in the pause menu or with V.
## Fights always take the view from above (tactics.gd), scenes and conversations have cameras of their own.

enum {EYES, SHOULDER, ABOVE}
const NAMES := ["First person", "Third person", "From above"]
const SIDE := 0.46           # how far to the right of the head the lens hangs
const NEAREST := 1.5
const FURTHEST := 5.0
const HURRY := 4.5           # metres: a longer way is run

static var back_t := 2.7     # how far behind, set with the wheel

var w: WildScreen
var mode := EYES
var doll: Actor              # the player as others see them
var rear := 0.0              # 0 behind the eyes, 1 behind the back
var hover = null             # the thing under the mouse
var errand = null            # the thing being walked to
var way := PackedVector2Array()
var paths := Paths.new()
var _land: Node3D
var _back := 2.7
var _held := ""              # what the doll has in its hand
var _wore: Node3D
var _marked := Vector2.INF   # where the last click was
var _mark_t := 9.0
var _hold := -1.0            # seconds the button has been down
var _stuck := 0.0
var _ear: AudioListener3D
var _spots := {}             # thing -> where its label is drawn


func _init(screen: WildScreen) -> void:
	w = screen
	mode = clampi(int(Game.settings.get("view", 0)), 0, 2)


func fighting() -> bool:
	return w.fight != null and w.fight.on


## The view from above is on while walking about.
func above() -> bool:
	return mode == ABOVE


## The arms before the eyes are not what the player sees now.
func outside() -> bool:
	return mode != EYES or w.fight != null and w.fight.from_above()


## The mouse is free to point at things.
func free_mouse() -> bool:
	return mode == ABOVE and not w.cutscene and not w.talking


func change(to: int) -> void:
	if to == mode:
		return
	mode = to
	Game.settings["view"] = to
	Game.write_store()
	stop()
	hover = null
	w.near_thing = null
	w.pitch_t = clampf(w.pitch_t, -0.5, 0.4)
	if to != EYES:
		figure().facing = w.cam_yaw
		doll.rotation.y = w.cam_yaw
	w.note(NAMES[to])


# ---------------- the player's figure ----------------
func figure() -> Actor:
	if is_instance_valid(doll):
		return doll
	_held = _weapon()
	doll = Actor.create(w.hero_c.merged({"cls": "ragged"}, true), [_held] if _held != "" else [])
	doll._at_ease = true
	w.viewport.add_child(doll)
	doll.hero.set_outfit(Items.outfit(w.state))
	WildScreen._grime(doll.hero)
	WildScreen._unwashed(doll.hero)
	for m in doll.hero.skin_mats:      # as light as those who walk along
		m.albedo_color = m.albedo_color * Color(1.57, 1.54, 1.53)
	doll.behave("breathe")
	_wore = doll.hero.outfit_node
	_layers()
	doll.position = Vector3(w.pos.x, w.land.height(w.pos.x, w.pos.y), w.pos.y)
	doll.facing = w.cam_yaw
	doll.rotation.y = w.cam_yaw
	return doll


func _layers() -> void:
	for mi in HeroModel._all(doll.hero, "MeshInstance3D"):
		(mi as MeshInstance3D).layers = WildScreen.LIT_IN_TALKS


func _weapon() -> String:
	return "" if w._put_away() and not fighting() else String(w.state["weapon"])


## After something has been put on or taken off.
func redress() -> void:
	if not is_instance_valid(doll) or fighting():
		return
	doll.hero.set_outfit(Items.outfit(w.state))
	if doll.hero.outfit_node != _wore:
		_wore = doll.hero.outfit_node
		WildScreen._grime_clothes(doll.hero)
		_layers()


func _arm() -> void:
	if _weapon() != _held:
		_held = _weapon()
		doll.set_weapons([_held] if _held != "" else [])
		_layers()


## The figure does something with its hands.
func gesture(what: String) -> void:
	if is_instance_valid(doll):
		doll.hero.play(what)


func face(p: Vector3) -> void:
	if is_instance_valid(doll):
		doll.look(p)
	if mode == ABOVE:
		w.yaw_t = atan2(p.x - w.pos.x, p.z - w.pos.y)


func _step_doll(dt: float) -> void:
	_arm()
	var speed := w.vel.length()
	doll.position = Vector3(w.pos.x, w.ground_y - w.crouch * 0.1, w.pos.y)
	if speed > 0.5:
		doll.facing = lerp_angle(doll.facing, atan2(w.vel.x, w.vel.y), 1.0 - exp(-dt * 14.0))
		doll.anim("Run" if speed > 2.9 else "Walk")
		if mode == ABOVE:
			w.yaw_t = doll.facing
	elif doll.hero.current_anim in ["Walk", "Run"]:
		doll.anim("Idle")
	elif mode == EYES:
		doll.facing = w.cam_yaw


# ---------------- every frame ----------------
## After the screen has put the camera behind the player's eyes.
func view(dt: float) -> void:
	w.solids.update(dt)
	if _land != w.land:
		_arrive()
	var fight_up: bool = w.fight != null and w.fight.from_above()
	var free: bool = not w.cutscene and not w.talking
	w.top.on = free and (fight_up or mode == ABOVE)
	rear = move_toward(rear, 1.0 if mode == SHOULDER and free else 0.0, dt / 0.7)
	if w.fade_a > 0.97:      # nobody saw it
		rear = 1.0 if mode == SHOULDER and free else 0.0
		w.top.k = 1.0 if w.top.on else 0.0
	if w.talking:
		w.top.lend()
		if is_instance_valid(doll):
			doll.visible = false
		_hear(false)
		return
	var out := rear > 0.0 or w.top.on or w.top.k > 0.0
	if out and not is_instance_valid(doll):
		figure()
	if is_instance_valid(doll):
		if not (fighting() and w.fight.staged):
			_step_doll(dt)
		doll.visible = rear > 0.35 or w.top.k > 0.2
	if out:
		w.body.visible = w.body.visible and rear <= 0.35 and w.top.k <= 0.2
		w.hands.visible = w.hands.visible and not w.cutscene and rear <= 0.0 and w.top.k <= 0.0
		w.hands.process_mode = Node.PROCESS_MODE_DISABLED
	if rear > 0.0:
		_behind(dt)
	elif w.top.k <= 0.0 and not w.top.on:
		w.camera.fov = w.base_fov()
	if w.top.on and not fight_up:
		if w.top.k <= 0.0:
			w.top.rise(w.pos, TopCam.last_yaw if TopCam.last_yaw != INF else w.cam_yaw)
		w.top.goal = w.pos
		w.top.leash = [w.pos, 24.0]
		w.top.low = 0.04
		w.top.heads = [w.eyes()]
		if not w.modal() and w.picks.is_empty() and w.dice.is_empty():
			w.top.steer(dt, true)
			if w.vel.length() > 1.0 and w.top.idle > 1.2:
				w.top.pan = w.top.pan.lerp(Vector2.ZERO, 1.0 - exp(-dt * 1.6))
	if rear > 0.0 and w.top.k <= 0.0:
		var e := smoothstep(0.3, 1.0, rear)
		var h := doll.head()
		TopCam.cut(e, Vector4.ZERO, Vector4(h.x, h.y, h.z, 0.55), w.camera.global_position)
	elif w.top.k <= 0.0 and _was_cut:
		TopCam.cut(0.0, Vector4.ZERO, Vector4.ZERO, Vector3.ZERO)
	_was_cut = rear > 0.0
	if is_instance_valid(doll):
		_see_past(dt)
	w.top.view(dt)
	_hear(out)
	_mark_t += dt


var _was_cut := false
var _thin := {}              # someone in front of the lens -> how much of them is gone


## Whoever of the company stands between the lens and the player is seen through.
func _see_past(dt: float) -> void:
	var on := rear > 0.6 and w.top.k <= 0.0
	if not on and _thin.is_empty():
		return
	var a := w.camera.global_position
	for m: Actor in w.mates.values():
		if is_instance_valid(m) and not _thin.has(m) and on and _in_front(m, a):
			_thin[m] = 0.0
	for m in _thin.keys():
		if not is_instance_valid(m):
			_thin.erase(m)
			continue
		var t := move_toward(float(_thin[m]), 0.82 if on and _in_front(m, a) else 0.0, dt * 4.0)
		if t != _thin[m]:
			for g in HeroModel._all(m, "GeometryInstance3D"):
				(g as GeometryInstance3D).transparency = t
		_thin[m] = t
		if t <= 0.0:
			_thin.erase(m)


func _in_front(m: Actor, lens: Vector3) -> bool:
	var h := doll.head()
	var p := m.global_position + Vector3(0, 1.3, 0)
	var q := Geometry3D.get_closest_point_to_segment(p, lens - (h - lens).normalized() * 0.4, h)
	return Vector2(q.x - p.x, q.z - p.z).length() < (0.62 if q.distance_to(h) > 0.5 else 0.3)


func _arrive() -> void:
	_land = w.land
	stop()
	hover = null
	w.top.pan = Vector2.ZERO
	if is_instance_valid(doll):
		doll.position = Vector3(w.pos.x, w.land.height(w.pos.x, w.pos.y), w.pos.y)
		doll.facing = w.cam_yaw
		doll.rotation.y = w.cam_yaw
		doll.anim("Idle")


## Sounds are heard where the player stands, not where the camera hangs.
func _hear(out: bool) -> void:
	if out and _ear == null:
		_ear = AudioListener3D.new()
		w.viewport.add_child(_ear)
	if _ear == null:
		return
	_ear.global_transform = Transform3D(w.camera.global_basis, w.eyes())
	if out and not _ear.is_current():
		_ear.make_current()
	elif not out and _ear.is_current():
		_ear.clear_current()


## The third person: behind the right shoulder, drawn in where a wall or a slope is in the way.
func _behind(dt: float) -> void:
	var b := Basis.from_euler(Vector3(clampf(w.cam_pitch, -1.0, 0.75) - 0.06, w.cam_yaw + PI, 0), EULER_ORDER_YXZ)
	var neck := Vector3(w.pos.x, w.ground_y + w.eye - w.crouch * 0.4 + 0.04, w.pos.y)
	var side := b.x * SIDE * clampf(back_t / 2.7, 0.6, 1.25)
	neck += side * maxf(0.0, w.solids.open(neck, neck + side * 1.4) - 0.25) / 0.75
	var far := back_t
	far *= clampf(w.solids.open(neck, neck + b.z * (back_t + 0.3)) * (back_t + 0.3) / back_t - 0.3 / back_t, 0.12, 1.0)
	for i in range(1, 9):      # nor into the ground
		var q := neck + b.z * back_t * i / 8.0
		if q.y < w.land.height(q.x, q.z) + 0.22:
			far = minf(far, back_t * (i - 1) / 8.0 + 0.1)
			break
	_back = minf(far, _back) if far < _back else lerpf(_back, far, 1.0 - exp(-dt * 4.0))
	var e := smoothstep(0.0, 1.0, rear)
	var goal := Transform3D(b, neck + b.z * _back + w.cam_shake() * 0.7)
	w.camera.global_transform = w.camera.global_transform.interpolate_with(goal, e) if e < 1.0 else goal
	w.camera.fov = lerpf(70.0, 62.0, e)
	doll.visible = doll.visible and _back > 0.55


# ---------------- on foot ----------------
func stop() -> void:
	way = PackedVector2Array()
	errand = null
	paths.busy = false
	_hold = -1.0
	_stuck = 0.0


## Walks to a spot, or up to a thing and uses it.
func send(p: Vector2, t = null) -> void:
	errand = t
	_stuck = 0.0
	w.idle_t = 0.0
	paths.start(w.land, w.pos, p, maxf(0.9, float(t["r"]) - 0.6) if t != null else 0.0)
	if not paths.busy:
		way = paths.way
	if t == null:
		_marked = p


static func _flat(t: Dictionary) -> Vector2:
	return Vector2(t["at"].x, t["at"].z)


## Where the feet want to go now, in metres a second. dir and fast: from the keys, seen from the camera.
func pace(dt: float, dir: Vector2, fast: bool) -> Vector2:
	var fwd := Vector2(sin(w.cam_yaw), cos(w.cam_yaw))
	if mode == SHOULDER or w.bot_wish != null:
		return (fwd * dir.y + Vector2(-fwd.y, fwd.x) * dir.x) * (WildScreen.RUN if fast else WildScreen.WALK)
	if w.busy or w.modal() or not w.dice.is_empty() or not w.picks.is_empty():
		if not way.is_empty() or errand != null:
			stop()
		return Vector2.ZERO
	if _hold >= 0.0:      # the button is held: on and on after the mouse
		_hold += dt
		if _hold > 0.28:
			_hold = 0.1
			var g := w.top.ground_under(w.mouse)
			if g != Vector2.INF:
				send(g)
	if paths.step():
		way = paths.way
	if errand != null:
		var at := _flat(errand)
		var on: bool = not (errand["cond"] as Callable).is_valid() or errand["cond"].call()
		if not on and not errand.has("mate"):
			stop()
			return Vector2.ZERO
		if w.pos.distance_to(at) < float(errand["r"]) - 0.35 and (on or way.is_empty()) and (way.is_empty() or w.pos.distance_to(at) < 1.3 or Paths.length(w.pos, way) < 0.35 or w.solids.open(w.eyes(), errand["at"]) > 0.9):
			_do_it()
			return Vector2.ZERO
		if not paths.busy and (way.is_empty() or way[-1].distance_to(at) > float(errand["r"]) + 0.6):      # whoever it is has walked on
			if _stuck > 0.0 and way.is_empty():
				w.note("You can't get there")
				stop()
				return Vector2.ZERO
			var t = errand
			send(at, t)
			_stuck = 0.01
	while not way.is_empty() and w.pos.distance_to(way[0]) < (0.22 if way.size() > 1 else 0.12):
		way.remove_at(0)
	if way.is_empty():
		return Vector2.ZERO
	var left := Paths.length(w.pos, way)
	_stuck = _stuck + dt if w.vel.length() < 0.35 else 0.0
	if _stuck > 1.0:
		var t = errand
		stop()
		if t != null and w.pos.distance_to(_flat(t)) < float(t["r"]):
			errand = t
			_do_it()
		return Vector2.ZERO
	var v := (way[0] - w.pos).normalized() * (WildScreen.RUN if left > HURRY or fast or w.vel.length() > 3.0 and left > 1.4 else WildScreen.WALK)
	return v * clampf(left / 0.5, 0.35, 1.0)


func _do_it() -> void:
	var t = errand
	stop()
	w.vel = Vector2.ZERO
	face(t["at"])
	w.near_thing = t
	w.use()


# ---------------- the mouse, from above ----------------
func pointing() -> bool:
	return mode == ABOVE and w.play and not w.cutscene and not w.talking and not w.busy and not w.modal() and w.dice.is_empty() and w.picks.is_empty() and not w.paused


## Is this thing there to be used now, near enough to be seen?
func offered(t: Dictionary) -> bool:
	return _flat(t).distance_to(w.pos) < 32.0 and (not (t["cond"] as Callable).is_valid() or t["cond"].call())


func look_for() -> void:
	hover = null
	_spots.clear()
	if not pointing() or w.top.k < 0.9 or w.buttons.any(func(b): return b[2] and (b[0] as Rect2).has_point(w.mouse)):
		return
	var g := w.top.ground_under(w.mouse)
	var best := 1.0
	for t in w.things:
		if not offered(t) or w.camera.is_position_behind(t["at"]):
			continue
		var at: Vector3 = t["at"]
		var foot := w.top.ground(_flat(t), 0.05)
		var a := w.top.on_screen(foot)
		var b := w.top.on_screen(at)
		_spots[t] = b
		var d := w.mouse.distance_to(Geometry2D.get_closest_point_to_segment(w.mouse, a, b)) / 44.0
		if g != Vector2.INF:
			d = minf(d, g.distance_to(_flat(t)) / 0.85)
		if d < best:
			best = d
			hover = t


func click(button: int) -> void:
	if button != MOUSE_BUTTON_LEFT or not pointing():
		return
	look_for()
	if hover != null:
		send(_flat(hover), hover)
		Sfx.play("step_leaf2", -20.0, 1.6)
		return
	var g := w.top.ground_under(w.mouse)
	if g != Vector2.INF:
		send(g)
		_hold = 0.0
		_mark_t = 0.0


func release() -> void:
	if _hold > 0.28:
		_mark_t = 9.0
	_hold = -1.0


func wheel(dy: float) -> bool:
	if w.cutscene or w.talking or not w.play:
		return false
	match mode:
		SHOULDER: back_t = clampf(back_t - dy * 0.3, NEAREST, FURTHEST)
		ABOVE: w.top.wheel(dy)
		_: return false
	return true


# ---------------- drawn over the world ----------------
func draw() -> void:
	if mode != ABOVE or w.top.k < 0.9 or not w.play:
		return
	w.top.ring(w.pos, 0.46, Color(Tactics.GOLDEN, 0.4), 1.6)
	if errand == null and not way.is_empty() and _hold < 0.28:
		var e := clampf(_mark_t * 2.5, 0.0, 1.0)
		w.top.ring(way[-1], lerpf(0.62, 0.3, e), Color(Tactics.GOLDEN, 0.95), 2.4)
	if errand != null:
		w.top.ring(_flat(errand), 0.5, Color(Tactics.GOLDEN, 0.95), 2.4)
	if Input.is_physical_key_pressed(KEY_ALT):      # everything there is to use
		for t in _spots:
			if t != hover:
				w.top.label(_spots[t] - Vector2(0, 30), t["label"], "", UI.BONE_DIM)
	if hover != null and _spots.has(hover):
		w.top.ring(_flat(hover), 0.55, Color(Tactics.GOLDEN, 0.7), 2.0)
		w.top.label(_spots[hover] - Vector2(0, 34), hover["label"], "", UI.GOLD)
