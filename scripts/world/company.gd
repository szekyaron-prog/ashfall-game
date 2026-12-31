class_name Company
extends RefCounted
## The companions in the world: those who walk behind the player, those still waiting to be met, and
## everything they say. Who they are is in party.gd, their words in assets/data/companions.json.

const GAP := 1.35            # metres between one and the next
const LOST := 15.0           # further behind than this, they catch up out of sight
const SAY_EVERY := 75.0      # seconds between remarks on the way

signal felt(id: String, amount: int)      # someone liked something, or did not
signal warmed(id: String, stage: String)  # and it has another name now

var w: WildScreen
var mates := {}              # id -> Actor
var strangers := {}          # id -> Actor: not met, or not asked yet
var trail: Array[Vector2] = []
var _land: Wilds
var _at := {}                # id -> which step of the trail they are heading for
var _still := {}             # id -> seconds since they last moved
var _quiet := 30.0           # until the next remark
var _fought := false
var _looks := {}


func _init(screen: WildScreen) -> void:
	w = screen


# ---------------- coming and going ----------------
func update(dt: float) -> void:
	if w.land != _land:
		_arrive()
	_tags()
	if w.zone in ["camp", "dream"]:   # there everyone has a place of their own
		return
	if not w.talking:
		_left()
		for id in Party.active(w.state):
			if not mates.has(id):
				_spawn(id)
		for id in mates.keys():
			if not id in Party.active(w.state):
				_dismiss(id)
	var shown: bool = not w.cutscene
	for a in mates.values():
		a.visible = shown
	var fighting: bool = w.fight != null and w.fight.on
	if _fought and not fighting:
		Party.after_fight(w)
	_fought = fighting
	if fighting or w.cutscene:
		return
	_crumbs()
	for i in Party.active(w.state).size():
		_follow(Party.active(w.state)[i], i, dt)
	if not w.busy and w.play:
		_remark(dt)


func _arrive() -> void:
	_land = w.land
	mates.clear()
	strangers.clear()
	trail.clear()
	_at.clear()
	for id in w.people.keys():   # those of the place before
		if not is_instance_valid(w.people[id]) or not w.land.is_ancestor_of(w.people[id]):
			w.people.erase(id)
	var here: Dictionary = w.land.get("spots") if w.land.get("spots") is Dictionary else {}
	for id in Party.IDS:
		var m: Dictionary = Party.sheet(id).get("meet", {})
		if m.is_empty() or m["zone"] != w.zone or not here.get(m["spot"]) is Vector2 or w.flag("joined_" + id) or w.flag(m["gone"]) or not w.holds(m.get("need", [])):
			continue
		var a := w._person(Party.look(w.state, id))
		var at: Vector2 = here[m["spot"]]
		a.snap(Vector3(at.x, w.land.height(at.x, at.y), at.y), float(m.get("yaw", 0.0)))
		a.pose("stand" if _loose(id) else m["pose"], 0.0)
		strangers[id] = a
		w.people[id] = a
		_tag(id, a, m["label"])
	if not strangers.is_empty() or not Party.active(w.state).is_empty():
		_film()
	Hearts.into_grave(w)
	if w.zone != "dream":
		Hearts.place_imps(w)


## Nettle once she is off her post.
func _loose(id: String) -> bool:
	return w.flag(id + "_free")


## There may be no camera for talking in this place yet, or one that went with the place before.
func _film() -> void:
	if w.cams == null or not is_instance_valid(w.cams.me) or not w.land.is_ancestor_of(w.cams.me):
		w.film_talks()
		w.redress()
	if not is_instance_valid(w.near_light):
		w._eyes_adjust()


func _spawn(id: String) -> void:
	_film()
	var a: Actor = w.people.get(id) if is_instance_valid(w.people.get(id)) else null
	if a == null:
		a = w._person(Party.look(w.state, id))
		var back := Vector2(sin(w.yaw_t), cos(w.yaw_t))
		var i := mates.size()
		var at := w.land.settle(w.pos - back * (1.5 + i * 0.5) + Vector2(-back.y, back.x) * [0.8, -0.8, 0.1][i % 3])
		a.snap(Vector3(at.x, w.land.height(at.x, at.y), at.y), w.yaw_t)
	a._walk_to = null
	a.ground = w.land.height
	a.pose("stand", 0.4)
	a.behave("breathe")
	a.anim("Idle")
	mates[id] = a
	strangers.erase(id)
	w.people[id] = a
	w.mates = mates
	w.cams.face(a)
	_looks[id] = JSON.stringify(Party.look(w.state, id)["outfit"])
	_at[id] = maxi(0, trail.size() - 1)
	_still[id] = 9.0
	if not w.things.any(func(t): return t["id"] in ["p_" + id, "m_" + id]):
		_tag(id, a, "Talk to " + Party.called(id))
	else:
		for t in w.things:
			if t["id"] == "m_" + id:
				t["label"] = "Talk to " + Party.called(id)


func _dismiss(id: String) -> void:
	var a: Actor = mates[id]
	mates.erase(id)
	w.people.erase(id)
	w.things = w.things.filter(func(t): return not t["id"] in ["m_" + id, "p_" + id])
	if w.near_thing != null and w.near_thing["id"] in ["m_" + id, "p_" + id]:
		w.near_thing = null
	if is_instance_valid(a):
		a.queue_free()


## Some things a companion will not stay for.
func _left() -> void:
	for id in Party.joined(w.state):
		var o: Dictionary = Party.sheet(id).get("leaves", {})
		if not o.is_empty() and w.flag(o["when"]) and not w.busy and not w.talking:
			var walked: bool = id in Party.active(w.state)
			Party.leave(w.state, id)
			if walked:
				w.narrate("You look back. %s isn't there." % Party.called(id))


## Different clothes, after the pack has been open.
func redress() -> void:
	for id in mates:
		var o: Array = Party.look(w.state, id)["outfit"]
		var k := JSON.stringify(o)
		if _looks.get(id, "") != k and is_instance_valid(mates[id]):
			_looks[id] = k
			mates[id].hero.set_outfit(o)
			WildScreen._grime_clothes(mates[id].hero)
			for mi in HeroModel._all(mates[id].hero.outfit_node, "MeshInstance3D"):
				(mi as MeshInstance3D).layers = WildScreen.LIT_IN_TALKS


# ---------------- walking along ----------------
func _crumbs() -> void:
	if trail.is_empty() or trail[-1].distance_to(w.pos) > 0.45:
		if not trail.is_empty() and trail[-1].distance_to(w.pos) > 6.0:   # the player was moved
			trail.clear()
			for id in _at:
				_at[id] = 0
		trail.append(w.pos)
		if trail.size() > 160:
			trail = trail.slice(60)
			for id in _at:
				_at[id] = maxi(0, _at[id] - 60)


func _follow(id: String, n: int, dt: float) -> void:
	var a: Actor = mates.get(id)
	if a == null or a.walking() or w.talking:
		if a and w.talking and not a.walking():
			a.anim("Idle")
		return
	var here := Vector2(a.global_position.x, a.global_position.z)
	var last := maxi(0, trail.size() - 1 - roundi((n + 1) * GAP / 0.45))
	var far := here.distance_to(w.pos)
	if far > LOST:
		var to := trail[maxi(0, mini(last, trail.size() - 12))]
		here = w.land.settle(to + Vector2(0.3 * n, 0.0))
		_at[id] = last
	while _at[id] < last and here.distance_to(trail[_at[id]]) < 0.7:
		_at[id] += 1
	var step := Vector2.ZERO
	var goal := trail[clampi(_at[id], 0, trail.size() - 1)]
	var left := here.distance_to(goal) + maxi(0, last - _at[id]) * 0.45
	var speed := 0.0
	if left > (0.75 if _still[id] > 0.4 else 0.3) and far > 1.1:   # they don't shuffle after every half step
		speed = clampf(0.9 + left * 1.1, 1.1, 4.4)
		step = (goal - here).normalized() * minf(speed * dt, here.distance_to(goal))
	# out of the player's way, and out of each other's
	for o in [w.pos] + mates.values().filter(func(m): return m != a).map(func(m): return Vector2(m.global_position.x, m.global_position.z)):
		var d: Vector2 = here - o
		var room := 0.95 if o == w.pos else 0.7
		if d.length() < room:
			var away := d.normalized() if d.length() > 0.02 else Vector2.from_angle(n * 2.1)
			step += away * (room - d.length()) * minf(1.0, dt * 5.0)
	var was := here
	here = w.land.settle(here + step)
	var moved := here.distance_to(was) / maxf(dt, 0.0001)
	a.position = Vector3(here.x, w.land.height(here.x, here.y), here.y)
	if speed > 0.0 and moved > 0.35:
		_still[id] = 0.0
		a.facing = atan2(step.x, step.y)
		a.anim("Run" if speed > 2.9 else "Walk")
	else:
		_still[id] += dt
		if _still[id] > 0.25:
			a.anim("Idle")
		if speed > 0.0 and _at[id] < last and _still[id] > 1.0:   # stuck on something: on to the next step
			_at[id] += 1
			_still[id] = 0.3
		elif _still[id] > 1.2 and far > 1.0:
			var side := (float(n) - 1.0) * 0.7   # they look where the player looks, more or less
			a.facing = lerp_angle(a.facing, w.cam_yaw + side, minf(1.0, dt * 1.5))


# ---------------- prompts ----------------
func _tag(id: String, a: Actor, label: String) -> void:
	w.thing("m_" + id, label, Vector2(a.global_position.x, a.global_position.z), 1.35, talk.bind(id),
		func(): return is_instance_valid(a) and (strangers.has(id) or float(_still.get(id, 9.0)) > 0.8), false, 2.4)
	w.things[-1]["mate"] = a


## The words over someone's head go where they go.
func _tags() -> void:
	for t in w.things:
		if t.has("mate") and is_instance_valid(t["mate"]):
			var a: Actor = t["mate"]
			t["at"] = Vector3(a.global_position.x, minf(a.head().y - 0.25, a.global_position.y + 1.35), a.global_position.z)


# ---------------- talking ----------------
## The name shown over their lines: not theirs until they have joined.
func named(id: String) -> String:
	return Party.character(id)["name"] if w.flag("joined_" + id) or not Party.sheet(id).has("meet") else Party.sheet(id)["meet"]["name"]


## What can be asked of someone now, as [what is said, lines, topic, flag once asked].
func offers(id: String) -> Array:
	var o := Party.sheet(id)
	var all: Array = []
	if o.is_empty():
		return all
	var mine := Party.has(w.state, id)
	all = o["topics"] if mine else (o["meet"]["topics"] if o.has("meet") else o["village"])
	var nights := int(Party.record(w.state, id)["nights"]) if mine else 0
	var fresh := []
	var out := []
	var last := []
	for t in all:
		var key := "asked_%s_%s" % [id, t["id"]]
		if (w.flag(key) and not t.has("join") and not t.get("again", false)) or not w._open(t) or (t.get("place", "") == "camp" and w.zone != "camp") or nights < int(t.get("rests", 0)) or (t.get("place", "") == "camp" and Hearts.of(w.state, id) <= Hearts.SHUT):
			continue
		(last if t.get("last", false) else fresh if t.has("need") or t.has("place") else out).append([w.fill(t["ask"]), t["lines"], t, key])
	out = fresh + out + last
	if mine:
		if id in Party.active(w.state):
			out = out.slice(0, 4) + [["Wait for me at the camp.", o["stay"], {"stay": id}, ""]]
		else:
			out = [["Come with me.", o["back"], {"back": id}, ""]] + out.slice(0, 4)
	return out


## After what they said: someone comes along, or stays behind.
func follow_up(t: Dictionary) -> void:
	if t.has("join") and not Party.has(w.state, t["join"]):
		var came := Party.join(w.state, t["join"])
		w.mark("joined_" + t["join"])
		if t["join"] == "sabeth":
			Hearts.send_imps_off(w)
		w.note("%s joins you" % Party.called(t["join"]))
		Sfx.play("draw_blade", -14.0, 0.7)
		if not came:
			w.note("Four is a crowd: %s goes ahead to the camp" % Party.called(t["join"]))
	if t.has("stay"):
		Party.stay(w.state, t["stay"])
		w.note("%s waits at the camp" % Party.called(t["stay"]))
	if t.has("parts"):
		var id: String = t["parts"]
		await w.fade_wait(1.0, 1.2)
		Party.leave(w.state, id)
		if w.people.has(id):
			(w.people[id] as Actor).queue_free()
			w.people.erase(id)
		if id == "sabeth":
			Hearts.send_imps_off(w)
		w.things = w.things.filter(func(q): return q["id"] != "m_" + id)
		w.near_thing = null
		w.note("%s has left you" % Party.called(id))
		await w.wait(0.6)
		w.fade_to(0.0, 1.4)
	if t.has("back"):
		if Party.full(w.state):
			var all := Party.active(w.state).duplicate()
			var n: int = await w.choose(all.map(func(id): return "%s stays behind." % Party.called(id)) + ["On second thought, wait here."])
			if n >= all.size():
				return
			Party.stay(w.state, all[n])
			w.note("%s waits at the camp" % Party.called(all[n]))
		Party.walk(w.state, t["back"])
		w.note("%s comes along" % Party.called(t["back"]))


func talk(id: String) -> void:
	var a: Actor = w.people[id]
	var o := Party.sheet(id)
	var stranger := not Party.has(w.state, id)
	w.busy = true
	w.vel = Vector2.ZERO
	a._walk_to = null
	a.anim("Idle")
	var was := a.facing
	var low: bool = stranger and not _loose(id) and o["meet"]["pose"] in ["kneel", "kneel_bound"]
	if not low:
		a.look(w.eyes())
	var pose: Variant = w.camp_pose(id)
	if pose != "" and not pose in ["sit", "kneel"]:
		a.pose("stand", 0.4)
	w.cams.begin(a)
	if stranger and not w.flag("met_" + id):
		w.mark("met_" + id)
		await w.converse(o["meet"]["hello"], id)
	else:
		var m: Dictionary = o.get("meet", {})
		var again: Array = o["again"] if not stranger else m["then"]["again"] if m.has("then") and w.holds(m["then"]["need"]) else m["again"]
		await w.converse([[id, again[randi() % again.size()]]], id)
	while true:
		var open := offers(id)
		if open.size() > 6:
			open = open.slice(0, 5) + [open[-1]]
		var n: int = await w.choose(open.map(func(q): return q[0]) + ["Goodbye." if stranger else "Later."], open.map(func(q): return w.roll_tag(q[2])))
		if n >= open.size():
			break
		if open[n][3] != "":
			w.mark(open[n][3])
		await w._answer(open[n][0])
		await w.converse(open[n][1], id)
		await w._follow(open[n][2], id)
		if stranger and _loose(id):
			low = false
			a.pose("stand", 0.7)
		if ["stay", "back", "join"].any(func(k): return open[n][2].has(k)) or (stranger and Party.has(w.state, id)):
			break
	w.cams.end()
	if pose != "":
		a.pose(pose, 0.6)
	if not mates.has(id) or low:
		a.facing = was
	await off_to_camp(id)
	w.busy = false
	w.refresh_objective()


## Whoever was just sent to the camp goes there while nobody is looking.
func off_to_camp(id: String) -> void:
	if w.zone == "camp" or id in Party.active(w.state) or not Party.has(w.state, id) or not (mates.has(id) or strangers.has(id)):
		return
	await w.fade_wait(1.0, 0.8)
	if w.people.has(id):
		mates[id] = w.people[id]
		strangers.erase(id)
		_dismiss(id)
	w.fade_to(0.0, 1.0)


# ---------------- on the way ----------------
func _remark(dt: float) -> void:
	if w.modal() or w.narr != "" or w.sub_text != "" or w.vel.length() < 0.5:
		return
	_quiet -= dt * Game.story_speed
	if _quiet > 0.0:
		return
	_quiet = SAY_EVERY * randf_range(0.8, 1.5)
	var open := []
	for id in mates:
		var all: Array = Party.sheet(id).get("remarks", [])
		for i in all.size():
			var r: Dictionary = all[i]
			if not w.flag("said_%s_%d" % [id, i]) and w._open(r) and (not r.has("zone") or w.zone in String(r["zone"]).split("|")):
				open.append([1 if r.has("zone") or r.has("need") else 0, id, i])
	if open.is_empty():
		return
	open.shuffle()
	open.sort_custom(func(a, b): return a[0] > b[0])
	var o: Array = open[0]
	w.state["flags"]["said_%s_%d" % [o[1], o[2]]] = true
	w.say(Party.called(o[1]), Party.sheet(o[1])["remarks"][o[2]]["line"], 0.0, o[1])
