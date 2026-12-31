class_name TalkCam
extends RefCounted
## Conversations filmed from outside: over the shoulder, close, both together, and the player's own
## face. The player is a second body with a head, shown only while this is on. Shots stay on one side
## of the two people talking, and any view that is blocked is passed over. While an answer is being
## chosen the picture does not move at all.

const LONG_LINE := 4.6        # seconds: a longer line gets a second view halfway through
const FAR := 13.0             # someone further off than this is heard, not shown
const APART := 4.0            # metres: over this no shot can hold both faces
## Skins that swallow the little light there is at night.
const DARK := ["orc", "drakona", "earthkin", "emberkin", "firbolg", "galapa", "simiah", "katari", "clank"]
const TRIES := {
	"over": ["over", "close", "two", "wide"],
	"close": ["close", "over", "two", "wide"],
	"two": ["two", "wide", "over", "close"],
	"wide": ["wide", "two", "over", "close"],
	"both": ["both", "two", "over", "wide", "close"],
}
const DEED := [1.05, 1.4, 0.75, 1.85, 2.4]   # how far round from what the player is facing, for a deed

var w: WildScreen
var me: Actor
var on := false
var partner: Actor            # who the player is talking to, null while the player does something alone
var spot := Vector3.ZERO      # what they are doing it to
var side := 1.0               # which side of the line between them the camera keeps to
var kind := ""                # the shot now, "eyes" when nothing else had a clear view
var cuts := 0                 # how many so far
var held := false
var unseen := false           # nobody has noticed the player yet, so nobody looks at them
var _n := 0
var _asked := 0               # answers given in this talk
var _acted := {}              # everyone with a mood on
var _shot := {}               # pos, aim (point), fov, high (where the face sits, -1 to 1), push
var _t := 0.0
var _next := {}               # {t, who, to, kind}: the second view of a long line
var _fov := 70.0
var _lamp: OmniLight3D
var _unseen: Actor            # not drawn in this shot
var _away := []               # people left out of this shot
var _shade := {}              # its meshes -> how they cast their shadow
var _gaze := {}               # Actor -> {at: Callable, now: Vector2, base: Callable}
var _minded := []             # Actors who face the talk
var _marks := {}              # Actor -> BoneAttachment3D on the head
var _solid := []              # meshes that can stand in the way
var _tris := {}               # Mesh -> TriangleMesh


func _init(screen: WildScreen, c: Dictionary) -> void:
	w = screen
	me = Actor.create(c, [])
	w.land.add_child(me)
	me.ground = w.land.height
	me.visible = false
	me.process_mode = Node.PROCESS_MODE_DISABLED
	_lamp = OmniLight3D.new()
	_lamp.omni_range = 3.2
	_lamp.omni_attenuation = 1.3
	_lamp.light_specular = 0.25
	_lamp.light_volumetric_fog_energy = 0.0
	_lamp.visible = false
	w.land.add_child(_lamp)
	for a in w.bystanders() + [me]:   # the marks need a frame to find the heads
		face(a)


# ---------------- on and off ----------------
func begin(with: Actor) -> void:
	partner = with
	_n = 0
	_asked = 0
	_next = {}
	held = false
	if on:
		return
	on = true
	w.talking = true
	_fov = w.camera.fov
	# not nose to nose: the lens needs room between them
	var there := Vector2(with.global_position.x, with.global_position.z)
	var gap := w.pos - there
	if gap.length() < 1.35:
		w.pos = w.land.settle(there + (gap.normalized() if gap.length() > 0.05 else Vector2.DOWN) * 1.35)
	_enter(with.global_position)
	# the player on the left, the other on the right, unless that side is a wall
	side = 1.0 if _room(1.0) + 2 >= _room(-1.0) else -1.0


func _enter(towards: Vector3) -> void:
	me.process_mode = Node.PROCESS_MODE_INHERIT
	me.visible = true
	me.snap(Vector3(w.pos.x, w.land.height(w.pos.x, w.pos.y), w.pos.y), 0.0)
	me.look(towards)
	me.rotation.y = me.facing
	me.anim("Idle")
	me.behave("breathe")
	_mind(me)
	_mind(partner)
	watch_partner()
	_make_way()
	_find_solid()


## The player does something alone, seen from outside: eats, knocks, listens at a door. Films until end().
## Returns false, and changes nothing, when there is no room for a camera.
func begin_deed(mood: String, at: Vector3) -> bool:
	if on:
		return false
	partner = null
	spot = at
	on = true
	held = false
	_next = {}
	_shot = {}
	w.talking = true
	_fov = w.camera.fov
	_enter(at)
	if Acting.MOODS.get(mood, {}).get("turned", false):   # with their back to it
		me.facing += PI
		me.rotation.y = me.facing
		unwatch(me)
		me.behave("breathe")
	act(me, mood, true)
	me.visible = false      # until the shot is found the player still sees through their own eyes
	_show("eyes", {"pos": w.cam_p, "aim": w.cam_p - w.camera.global_basis.z, "fov": _fov, "high": 0.0, "off": 0.0, "push": 0.0}, me)
	_lamp.visible = false
	for i in 3:            # the pose needs a moment to reach the bones
		await w.tick
	var h := face(me)
	var u := Vector3(at.x - w.pos.x, 0, at.z - w.pos.y)
	u = u.normalized() if u.length() > 0.05 else Vector3(sin(me.facing), 0, cos(me.facing))
	var mid := h.lerp(at, 0.25)
	mid.y = lerpf(h.y, at.y, 0.3) - 0.08
	for back in [2.3, 1.7, 1.25]:
		for turn in DEED:
			for s in [1.0, -1.0]:
				var p: Vector3 = mid + u.rotated(Vector3.UP, turn * s) * back
				p.y = h.y + 0.12
				var o := {"pos": p, "aim": mid, "fov": _fit(p, mid, 1.45, 30.0, 52.0), "high": 0.12, "off": 0.0, "push": 0.035}
				if _clear(o, "deed", me, null):
					_show("deed", o, me)
					return true
	end()
	return false


# ---------------- moods ----------------
## Puts a mood on someone, on top of what they do and under where they look.
func act(a: Actor, mood: String, at_once: bool = false) -> void:
	var had: bool = _gaze.has(a)
	var at: Callable = _gaze[a]["at"] if had else Callable()
	var now: Vector2 = _gaze[a]["now"] if had else Vector2.ZERO
	if had:   # the gaze goes back on top
		a.layer.overlay = _gaze[a]["base"]
		_gaze.erase(a)
	if a.acting != "":   # and the movement of the last mood comes off
		a.behave(a.mode if a.mode != "" else "breathe")
	Acting.play(a, mood, at_once)
	_acted[a] = true
	if had:
		_watch(a, at)
		_gaze[a]["now"] = now


func calm(a: Actor) -> void:
	if _acted.has(a):
		_acted.erase(a)
		Acting.rest(a)


## Someone takes in what was just said or done: their face, for a moment, before they answer.
func react(a: Actor) -> void:
	held = false
	_next = {}
	_cut("close", a, me if a != me else partner)


## Everyone standing near turns to look, one after the other, and shows what they think.
func all_react(mood: String, reach: float = 9.0) -> void:
	for a in w.bystanders():
		if a == partner or a == me or not a.visible or a.walking() or a.global_position.distance_to(me.global_position) > reach:
			continue
		_late(a, mood, 0.1 + 0.5 * a.rnd)


func _late(a: Actor, mood: String, delay: float) -> void:
	await w.wait(delay)
	if on and is_instance_valid(a):
		_watch(a, func(): return face(me))
		act(a, mood)


## Nobody walks through the talk or stands where the player stands.
func _make_way() -> void:
	for a in w.bystanders():
		if a == partner:
			continue
		if a.walking() and a.global_position.distance_to(me.global_position) < 4.0:
			a._walk_to = null
			a.anim("Idle")
		for who in [me, partner]:
			if who == null:
				continue
			var d: Vector3 = a.global_position - who.global_position
			d.y = 0.0
			if d.length() < 1.0:
				var away := d.normalized() if d.length() > 0.05 else Vector3.RIGHT
				var at := w.land.settle(Vector2(who.global_position.x, who.global_position.z) + Vector2(away.x, away.z) * 1.3)
				a.snap(Vector3(at.x, w.land.height(at.x, at.y), at.y), a.facing)


func end() -> void:
	if not on:
		return
	on = false
	held = false
	_next = {}
	_all_back()
	RenderingServer.global_shader_parameter_set("cut_on", 0.0)
	w.talking = false
	_behind_lens(null)
	w.camera.fov = _fov
	_lamp.visible = false
	me.visible = false
	me.process_mode = Node.PROCESS_MODE_DISABLED
	for a in _gaze:
		if is_instance_valid(a):
			(a as Actor).layer.overlay = _gaze[a]["base"]
			if is_instance_valid(_gaze[a]["head"]):
				_gaze[a]["head"].set("watch", null)
	_gaze.clear()
	for a in _acted:
		if is_instance_valid(a) and a.acting != "":
			a.behave("breathe")
			Acting.rest(a, 0.0 if a == me else 0.6)
	_acted.clear()
	for a in _minded:
		if is_instance_valid(a):
			(a as Actor).hero.attend(false)
	_minded.clear()
	# back behind the player's eyes, still facing them
	var g := WorldScreen.aim_at(eyes(), face(partner))
	w.yaw_t = g.x
	w.pitch_t = clampf(g.y, -0.5, 0.4)
	w.cam_yaw = w.yaw_t
	w.cam_pitch = w.pitch_t


## Someone in the talk faces it: their standing goes on, but the head stays where the body is turned.
func _mind(a: Actor) -> void:
	if a and a.hero and not a in _minded:
		_minded.append(a)
		a.hero.attend(true)


## The player looks at whoever they are talking to. Again after every me.behave().
func watch_partner() -> void:
	_watch(me, func(): return face(partner))


## Someone looks at the player.
func watch(a: Actor) -> void:
	if not unseen and a != me:
		_watch(a, func(): return face(me))


## Moves the player during a cut.
func stand(at: Vector2, towards: Vector3) -> void:
	w.pos = w.land.settle(at)
	me.snap(Vector3(w.pos.x, w.land.height(w.pos.x, w.pos.y), w.pos.y), 0.0)
	me.look(towards)
	me.rotation.y = me.facing
	_find_solid()


func eyes() -> Vector3:
	return Vector3(w.pos.x, w.land.height(w.pos.x, w.pos.y) + w.eye, w.pos.y)


# ---------------- what to show ----------------
## Someone speaks for about `secs`. Call after Actor.behave(), which this adds a gaze to.
func line(who: Actor, secs: float) -> void:
	_mind(who)
	held = false
	var to: Actor = partner if who == me else me
	if who != me:
		if who.global_position.distance_to(me.global_position) > FAR:
			_cut("close", me, who)
			return
		partner = who
		if not unseen:
			_watch(who, func(): return face(me))
	var k: String = "over" if who == me else ["over", "close", "over", "two", "close"][_n % 5]
	_n += 1
	_cut(k, who, to)
	_next = {}
	if secs > LONG_LINE:
		# the listener's face, or closer in on the one talking
		var react := _n % 2 == 1
		_next = {"t": secs * 0.52, "who": to if react else who, "to": who if react else to, "kind": "close" if react or k != "close" else "over"}


## The narrator speaks: the two of them together, or the one being described.
func aside() -> void:
	held = false
	_next = {}
	_n += 1
	if face(partner).distance_to(face(me)) > APART:
		_cut("close", me, partner)
	elif _n % 2 == 0:
		_cut("close", partner, me)
	else:
		_cut("two", partner, me)


## The player is choosing: the two of them face to face, or one over the other's shoulder, and
## perfectly still.
func choosing() -> void:
	_next = {}
	match _asked % 4:
		1:
			_cut("over", partner, me)
		3:
			_cut("over", me, partner)
		_:
			_cut("both", partner, me)
	_asked += 1
	held = true


## The two of them trade: the other face straight on, high in the picture, with room for the trays below.
func front() -> void:
	_next = {}
	_front_from()
	held = true


## Straight at the face if there is room; otherwise the nearest free place round it.
func _front_from() -> void:
	for turn in [0.0, 0.35, -0.35, 0.7, -0.7, 1.05, -1.05]:
		for back in [1.0, 0.8]:
			var o := _plan("front", partner, me, side, back)
			var h: Vector3 = o["aim"]
			o["pos"] = h + ((o["pos"] as Vector3) - h).rotated(Vector3.UP, turn)
			if _clear(o, "front", partner, me):
				_show("front", o, partner)
				_lamp.light_energy *= 1.6
				return
	_cut("close", partner, me)
	_shot.merge({"aim": face(partner), "high": 0.4, "off": 0.0, "push": 0.0}, true)
	_lamp.light_energy *= 2.0


# ---------------- the shots ----------------
func _plan(k: String, who: Actor, to: Actor, s: float, back: float = 1.0) -> Dictionary:
	var h := face(who)
	var l := face(to)
	var u := Vector3(h.x - l.x, 0, h.z - l.z)
	u = u.normalized() if u.length() > 0.01 else Vector3.FORWARD
	# the same side of the line for both people, whichever way round they are named
	var r := Vector3(-u.z, 0, u.x) * s * (1.0 if who == partner else -1.0)
	match k:
		"over":
			var down := clampf(l.y - h.y, 0.0, 0.8)   # past a tall shoulder at someone small: higher and wider
			var p := l - u * 0.95 * back + r * (0.42 + down * 0.45)
			p.y = lerpf(l.y, h.y, 0.25) + 0.1 + down * 0.4
			var small := down > 0.3
			return {"pos": p, "aim": h, "fov": _fit(p, h, 0.72 if small else 0.95, 14.0 if small else 23.0, 36.0), "high": 0.3, "off": 0.24 * (-s if who == partner else s), "push": 0.03}
		"close":
			var p := h + (-u * 0.92 + r * 0.42) * 1.25 * back
			p.y = h.y - 0.02
			return {"pos": p, "aim": h, "fov": _fit(p, h, 0.62, 20.0, 34.0), "high": 0.12, "off": 0.0, "push": 0.05}
		"front":
			var p := h - u * 1.5 * back
			p.y = h.y
			return {"pos": p, "aim": h, "fov": _fit(p, h, 1.15, 26.0, 46.0), "high": 0.46, "off": 0.0, "push": 0.0}
		"both":   # side on, from the waist up, with the answers written below them
			var m := (h + l) / 2.0
			var wide := maxf(Vector2(h.x - l.x, h.z - l.z).length() / 0.56, 1.9)
			var tall := maxf(wide * 9.0 / 16.0, absf(h.y - l.y) + 1.05)
			var p := m + (r + u * 0.16 * (-1.0 if who == partner else 1.0)).normalized() * tall / 2.0 / tan(deg_to_rad(15.5)) * back
			p.y = m.y - 0.06
			return {"pos": p, "aim": m, "fov": 31.0 / back, "high": 0.42, "off": 0.0, "push": 0.0}
		"two":
			var m := (h + l) / 2.0
			var gap := Vector2(h.x - l.x, h.z - l.z).length()
			var p := m + r * (1.3 + gap * 0.75) * back - u * 0.55
			p.y = m.y + 0.02
			return {"pos": p, "aim": m, "fov": 40.0, "high": 0.22, "off": 0.0, "push": 0.03}
	var m := (h + l) / 2.0
	var gap := Vector2(h.x - l.x, h.z - l.z).length()
	var p := m + r * (1.5 + gap * 0.5) * back - u * (0.9 + gap * 0.6)
	p.y = maxf(h.y, l.y) + 0.45
	return {"pos": p, "aim": m, "fov": 46.0, "high": 0.2, "off": 0.0, "push": 0.02}


## The lens angle that shows `tall` metres at that distance.
static func _fit(p: Vector3, at: Vector3, tall: float, lo: float, hi: float) -> float:
	return clampf(rad_to_deg(2.0 * atan(tall / 2.0 / maxf(0.3, p.distance_to(at)))), lo, hi)


func _cut(k: String, who: Actor, to: Actor) -> void:
	if face(who).distance_to(face(to)) > APART:
		k = "close"
	for t in (TRIES[k] if face(who).distance_to(face(to)) <= APART else ["close"]):
		for back in [1.0, 0.8]:
			var o := _plan(t, who, to, side, back)
			if _clear(o, t, who, to):
				_show(t, o, who)
				return
	for t in ["over", "close"]:   # better to cross the line than to look at a wall
		var o := _plan(t, who, to, -side)
		if _clear(o, t, who, to):
			_show(t, o, who)
			return
	# boxed in: the player's own eyes, always a free view
	var seen := who if who != me else partner
	_show("eyes", {"pos": eyes(), "aim": face(seen), "fov": 46.0, "high": 0.2, "off": 0.0, "push": 0.0}, seen)


func _show(k: String, o: Dictionary, who: Actor) -> void:
	kind = k
	cuts += 1
	_shot = o
	_all_back()
	if k == "both":
		_clear_middle(o["pos"])
	_t = 0.0
	_behind_lens(null)
	me.visible = k != "eyes"
	if k == "close":   # a talking hand must not wave right in front of the lens
		for a in [me, partner]:
			if a != null and a != who and face(a).distance_to(o["pos"]) < 1.5:
				_behind_lens(a)
	# a little light on the face, from the lens side and above, so the night stays night
	var p: Vector3 = o["pos"]
	var h := face(who)
	var d := (p - h).normalized()
	var strong := 1.0
	if k == "both" and partner:   # one light for two faces
		h = (face(me) + face(partner)) / 2.0
		strong = 1.9
	elif k == "deed":
		strong = 1.8
	_lamp.global_position = h + (d + d.cross(Vector3.UP) * 0.9 * side).normalized() * 1.15 * (1.0 if k != "both" else 1.3) + Vector3(0, 0.45, 0)
	_lamp.light_color = Color(1.0, 0.72, 0.48) if w.is_night() else Color(0.86, 0.88, 0.95)
	_lamp.light_energy = strong * (0.6 if w.is_night() else 0.2) * (2.2 if who.hero and who.hero.ancestry in DARK else 1.0)
	_lamp.visible = true


## Somebody right behind the two, seen between their faces, would look like part of the talk.
func _clear_middle(p: Vector3) -> void:
	var a2 := Vector2(p.x, p.z)
	var l := Vector2(me.global_position.x, me.global_position.z) - a2
	var r := Vector2(partner.global_position.x, partner.global_position.z) - a2
	for a in w.bystanders():
		if a == me or a == partner or not a.visible or _acted.has(a):
			continue
		var d := Vector2(a.global_position.x, a.global_position.z) - a2
		if d.length() < maxf(l.length(), r.length()) + 6.0 and absf(l.angle_to(d)) + absf(d.angle_to(r)) < absf(l.angle_to(r)) + 0.05:
			a.visible = false
			_away.append(a)


func _all_back() -> void:
	for a in _away:
		if is_instance_valid(a):
			a.visible = true
	_away.clear()


## Whoever the camera stands next to without showing them. Their shadow stays.
func _behind_lens(a: Actor) -> void:
	if is_instance_valid(_unseen):
		for m in HeroModel._all(_unseen, "GeometryInstance3D"):
			(m as GeometryInstance3D).cast_shadow = _shade.get(m, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	_shade.clear()
	_unseen = a
	if a:
		for m in HeroModel._all(a, "GeometryInstance3D"):
			_shade[m] = (m as GeometryInstance3D).cast_shadow
			(m as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


# ---------------- every frame ----------------
func view(dt: float) -> void:
	for a in w.bystanders():
		if a.walking() and a.global_position.distance_to(me.global_position) < 3.2:
			a._walk_to = null
			a.anim("Idle")
	_turn_heads(dt)
	if _shot.is_empty():
		_cut("over", partner, me)
	if not held:
		_t += dt * Game.story_speed
	if not _next.is_empty() and _t >= float(_next["t"]):
		var n := _next
		_next = {}
		_cut(n["kind"], n["who"], n["to"])
	var p: Vector3 = _shot["pos"]
	if kind == "front":   # they shift about while they wait, and stay in the middle
		var to := (face(partner) - (_shot["aim"] as Vector3)) * minf(1.0, dt * 3.0)
		_shot["aim"] += to
		_shot["pos"] += to
		p = _shot["pos"]
	var at: Vector3 = _shot["aim"]
	p += (at - p).normalized() * minf(_t, 9.0) * float(_shot["push"])
	var g := WorldScreen.aim_at(p, at)
	var half := deg_to_rad(float(_shot["fov"])) / 2.0
	var pitch := g.y - atan(tan(half) * float(_shot["high"]))
	var yaw := g.x + atan(tan(half) * 16.0 / 9.0 * float(_shot["off"]))
	w.camera.fov = _shot["fov"]
	w.camera.global_transform = Transform3D(Basis.from_euler(Vector3(pitch, yaw + PI, 0), EULER_ORDER_YXZ), p)
	w.cam_p = p
	_open_view(p)


## Boughs and grass between the lens and the faces dissolve (shaders/cut.gdshaderinc).
func _open_view(p: Vector3) -> void:
	var seen: Vector3 = _shot["aim"]
	var wide := 0.45
	if kind in ["both", "two", "wide", "eyes"] and partner:
		seen = (face(me) + face(partner)) / 2.0 if kind != "eyes" else face(partner)
		wide += face(me).distance_to(face(partner)) / 2.0 if kind != "eyes" else 0.0
	elif kind == "deed":
		wide = 0.8
	seen += (seen - p).normalized() * 0.35   # a little behind them too
	RenderingServer.global_shader_parameter_set("cut_on", 1.0)
	RenderingServer.global_shader_parameter_set("cut_at", Vector4.ZERO)
	RenderingServer.global_shader_parameter_set("cut_who", Vector4(seen.x, seen.y, seen.z, wide * 1.3))
	RenderingServer.global_shader_parameter_set("cut_eye", p)


## Between the eyes, wherever the pose has put the head.
func face(a: Actor) -> Vector3:
	if a == null:
		return spot
	if a.hero == null or a.hero.skeleton == null:
		return a.global_position + Vector3(0, 1.6, 0)
	if not _marks.has(a):
		var m := BoneAttachment3D.new()
		a.hero.skeleton.add_child(m)
		m.bone_name = "mixamorig_Head"
		_marks[a] = m
	var at := _marks[a] as Node3D
	return a.head() if at.position.y < 0.2 else at.global_transform * Vector3(0, 0.08, 0)   # not posed yet


## Turns a head to follow a point, on top of whatever the body is doing.
func _watch(a: Actor, at: Callable) -> void:
	if a.layer == null:
		return
	var o := {"at": at, "now": Vector2.ZERO, "base": a.layer.overlay, "head": a.meta_head()}
	if _gaze.has(a):
		o["now"] = _gaze[a]["now"]
	_gaze[a] = o
	var base: Callable = o["base"]
	a.layer.overlay = func(p, t):
		if base.is_valid():
			base.call(p, t)
		var g: Vector2 = o["now"]
		p["head"] = p["head"] + Vector3(-g.y, g.x, 0)


## Lets go of a gaze, before Actor.behave() puts something else in its place.
func unwatch(a: Actor) -> void:
	if _gaze.has(a):
		_gaze.erase(a)


func _turn_heads(dt: float) -> void:
	for a in _gaze:
		var o: Dictionary = _gaze[a]
		var there: Vector3 = (o["at"] as Callable).call()
		if is_instance_valid(o["head"]):   # the eyes go there too
			o["head"].set("watch", there)
		var g := WorldScreen.aim_at(face(a), there)
		var goal := Vector2(clampf(rad_to_deg(wrapf(g.x - (a as Actor).rotation.y, -PI, PI)), -48.0, 48.0), clampf(rad_to_deg(g.y), -28.0, 28.0))
		o["now"] = (o["now"] as Vector2).lerp(goal, 1.0 - exp(-dt * 5.0))


# ---------------- is the view free? ----------------
func _room(s: float) -> int:
	var n := 0
	for k in ["over", "close", "two"]:
		for pair in [[partner, me], [me, partner]]:
			if _clear(_plan(k, pair[0], pair[1], s), k, pair[0], pair[1]):
				n += 1
	return n


func _clear(o: Dictionary, k: String, who: Actor, to: Actor) -> bool:
	var p: Vector3 = o["pos"]
	if p.y < w.land.height(p.x, p.z) + 0.3:
		return false
	if not w.land.lens_fits(Vector2(p.x, p.z)):
		return false
	if k == "over":   # past the shoulder, not through it
		var l := face(to)
		var a2 := Vector2(p.x, p.z)
		var b2 := Vector2(face(who).x, face(who).z)
		var c2 := Vector2(l.x, l.z)
		var q2 := Geometry2D.get_closest_point_to_segment(c2, a2, b2)
		var y := lerpf(p.y, face(who).y, a2.distance_to(q2) / maxf(0.01, a2.distance_to(b2)))
		if q2.distance_to(c2) < (0.36 if y < l.y - 0.2 else 0.2):
			return false
	var targets := [face(who)]
	if k in ["two", "wide", "both"]:
		targets.append(face(to))
		for a in w.bystanders():   # a third person in the middle would look like the one talking
			if a == who or a == to:
				continue
			var q := Geometry3D.get_closest_point_to_segment(a.global_position, who.global_position, to.global_position)
			if q.distance_to(a.global_position) < 0.8:
				return false
	for at in targets:
		if not _people_clear(p, at, [who, to]):
			return false
		var back: Vector3 = (p - at).normalized() * 0.3
		var across: Vector3 = back.cross(Vector3.UP).normalized() * 0.11
		for d in [Vector3.ZERO, across, -across, Vector3.DOWN * 0.18]:   # nor half a face behind a post
			if _hit(p, at + back + d):
				return false
	# nothing pressed against the lens
	var f: Vector3 = ((o["aim"] as Vector3) - p).normalized()
	var r := f.cross(Vector3.UP).normalized()
	for d in [r * 0.3, -r * 0.3, Vector3.UP * 0.2, Vector3.DOWN * 0.2]:
		if _hit(p, p + f * 0.25 + d):
			return false
	return true


func _people_clear(p: Vector3, at: Vector3, but: Array) -> bool:
	for a in w.bystanders():
		if a in but or not a.visible:
			continue
		var h: Vector3 = face(a)
		var q := Geometry3D.get_closest_point_to_segment(Vector3(h.x, minf(maxf(p.y, at.y), h.y), h.z), p, at)
		if Vector2(q.x - h.x, q.z - h.z).length() < 0.36 and q.y < h.y + 0.25:
			return false
	return true


func _find_solid() -> void:
	_solid.clear()
	var here := AABB(me.global_position - Vector3(9, 4, 9), Vector3(18, 9, 18))
	var todo: Array[Node] = [w.land]
	while not todo.is_empty():
		var n: Node = todo.pop_back()
		if n is Actor:
			continue
		todo.append_array(n.get_children())
		var m := n as MeshInstance3D
		if m == null or m.mesh == null or not m.is_visible_in_tree() or m.material_override == w.land.ground_m:
			continue
		var mat := m.get_active_material(0) as BaseMaterial3D
		if mat and mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		var box := m.global_transform * m.mesh.get_aabb()
		if box.get_longest_axis_size() > 0.12 and box.intersects(here):
			_solid.append([m, box])


func _hit(a: Vector3, b: Vector3) -> bool:
	for s in _solid:
		if not is_instance_valid(s[0]) or not (s[1] as AABB).grow(0.01).intersects_segment(a, b):
			continue
		var m := s[0] as MeshInstance3D
		if not _tris.has(m.mesh):
			_tris[m.mesh] = m.mesh.generate_triangle_mesh()
		var tm: TriangleMesh = _tris[m.mesh]
		if tm == null:
			continue
		var inv := m.global_transform.affine_inverse()
		if not tm.intersect_segment(inv * a, inv * b).is_empty():
			return true
	return false
