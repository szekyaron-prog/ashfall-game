class_name Linnet
extends Node
## The woman in the grey shift. She walks about the wood from one place to the next, stops when she sees
## somebody, and waits, frightened, to be spoken to. Any screen can have her, after its land and body are there:
##   Linnet.place(self, [Vector2(960, 30), ...])      the places she wanders between; null when she isn't in the wood any more
## She goes with the player once she has been told that her father is waiting (flag linnet_follows).

const SEES := 15.0
var w: WildScreen
var a: Actor
var spots := []
var goal := Vector2.ZERO
var rest := 0.0
var near := false
var back := 0.0


static func tale() -> Dictionary:
	var tale: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/cult.json"))
	Acting.mark(tale, "cult")
	return tale


static func gone(screen: WildScreen) -> bool:
	return screen.holds("woman_saved|cult_served|linnet_stays")


static func place(screen: WildScreen, where: Array) -> Linnet:
	if gone(screen) or where.is_empty():
		return null
	var l := Linnet.new()
	l.w = screen
	l.spots = where.map(func(p): return screen.land.settle(p))
	screen.land.add_child(l)
	l._enter()
	return l


func _enter() -> void:
	w.lines.merge(tale()["narration"])
	if w.cams == null:
		w.film_talks()
	a = w._person(Cast.LINNET)
	w.people["linnet"] = a
	var at: Vector2
	if w.flag("linnet_follows"):
		at = w.land.settle(w.pos - Vector2(sin(w.yaw_t), cos(w.yaw_t)) * 1.6)
	else:                       # somewhere else every time, never right in front of the player
		var far := spots.filter(func(p): return p.distance_to(w.pos) > 24.0)
		at = (far if not far.is_empty() else spots).pick_random()
	a.snap(Vector3(at.x, w.land.height(at.x, at.y), at.y), randf() * TAU)
	goal = spots.pick_random()
	a.expression({"Eyes_Large": 1.0, "Brow_Heavy": -0.6})
	a.pose("huddle", 0.0)
	a.behave("tremble")
	w.thing("linnet", "Talk to the frightened woman" if not w.flag("met_linnet") else "Talk to Linnet", at, 1.2, talk, Callable(), false, 3.0)
	if w.cams and not w.cams._marks.has(a):
		w.cams.face(a)


func flat() -> Vector2:
	return Vector2(a.global_position.x, a.global_position.z)


func thing() -> Dictionary:
	for t in w.things:
		if t["id"] == "linnet":
			return t
	return {}


func _process(dt: float) -> void:
	if not is_instance_valid(a) or not is_instance_valid(w) or w.talking or a.hero == null:
		return
	var p := flat()
	var to := p.distance_to(w.pos)
	var t := thing()
	if not t.is_empty():
		t["at"] = a.global_position + Vector3(0, 1.2, 0)
	if w.flag("linnet_follows"):
		follow(a, w, dt)
		return
	if to < SEES + (4.0 if near else 0.0):
		if not near:
			near = true
			a._walk_to = null
			a.anim("Idle")
			a.pose("huddle", 0.4)
			a.behave("tremble")
			if not w.flag("met_linnet") and not w.busy:
				w.narrate(w.line("l_seen"), true)
		a.look(Vector3(w.pos.x, 0, w.pos.y))
		if not w.flag("met_linnet") and to < 7.0 and not w.flag("linnet_bolted"):
			w.mark("linnet_bolted")          # two steps back, and there she stays
			w.narrate(w.line("l_bolt"), true)
			back = 0.9
		if back > 0.0:
			back -= dt
			_step(p + (p - w.pos).normalized() * dt * 1.7)
			a.anim("Walk")
			if back <= 0.0:
				a.anim("Idle")
		return
	if near:
		near = false
		rest = 1.0
	rest -= dt
	if rest > 0.0:
		return
	if p.distance_to(goal) < 1.2:
		rest = randf_range(2.0, 6.0)         # stands and listens for a while
		goal = spots.pick_random()
		a.anim("Idle")
		return
	var d := (goal - p).normalized()
	a.facing = atan2(d.x, d.y) + 0.7 * maxf(0.0, sin(a.mode_t * 0.6) - 0.6)
	_step(p + d * dt * 1.35)
	a.anim("Walk")
	if flat().distance_to(p) < dt * 0.3:     # walked up against something
		goal = spots.pick_random()


func _step(q: Vector2) -> void:
	q = w.land.settle(q)
	a.position = Vector3(q.x, w.land.height(q.x, q.y), q.y)


## Walks two steps behind the player, wherever the player can walk.
static func follow(who: Actor, screen: WildScreen, dt: float) -> void:
	var p := Vector2(who.global_position.x, who.global_position.z)
	var gap := screen.pos - p
	if gap.length() < 1.9:
		who.anim("Idle")
		who.look(Vector3(screen.pos.x, 0, screen.pos.y))
		return
	var v := clampf((gap.length() - 1.4) * 1.6, 0.9, 3.9)
	var q := screen.land.settle(p + gap.normalized() * v * dt)
	if gap.length() > 14.0:                  # lost between the trees: she turns up again behind the player
		q = screen.land.settle(screen.pos - Vector2(sin(screen.yaw_t), cos(screen.yaw_t)) * 3.0)
	who.position = Vector3(q.x, screen.land.height(q.x, q.y), q.y)
	who.facing = atan2(gap.x, gap.y)
	who.anim("Run" if v > 2.6 else "Walk")


func talk() -> void:
	a.pose("huddle", 0.2)
	var did := await Tale.talk(w, "linnet", tale()["people"]["linnet"])
	var t := thing()
	if not t.is_empty():
		t["label"] = "Talk to Linnet"
	if w.flag("woman_saved"):
		await leave()
	elif did == "follow":
		a.pose("stand", 0.6)
		a.behave("breathe")
	else:
		a.behave("tremble")
		w._auto("The Harrow Wood")


## She has somewhere to go now.
func leave() -> void:
	w.busy = true
	await w.fade_wait(1.0, 1.0)
	w.things = w.things.filter(func(q): return q["id"] != "linnet")
	w.people.erase("linnet")
	a.queue_free()
	a = null
	w.busy = false
	w.fade_to(0.0, 1.4)
	w._auto("The Harrow Wood")
