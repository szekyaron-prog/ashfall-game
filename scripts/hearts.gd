class_name Hearts
## What Ilka and Sabeth feel for the player, and the scenes that belong only to them. Their words are in
## assets/data/hearts.json, which party.gd adds to the companions. How fond they are is in the save:
## state.hearts = {id: n}. What they are to each other are flags: flirt_ID, love_ID, parted_ID.
##
## An answer may have likes {id: n} and tone, "brave" or ["brave", "playful"]: whoever hears it and likes
## that kind of answer grows fonder. Everything goes through feel(), and the player is told.

const IDS := ["ilka", "sabeth"]
const IMPS := ["crumb", "pike", "thursday"]
const TRUE_FRIEND := 14      # as fond as this, she breaks with her demon for the player

static var _all := {}


static func data() -> Dictionary:
	if _all.is_empty():
		_all = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/hearts.json"))
	return _all


# ---------------- fondness ----------------
static func of(state: Dictionary, id: String) -> int:
	return int(state.get("hearts", {}).get(id, 0))


## Fond enough for {id: n}?
static func met(state: Dictionary, need: Dictionary) -> bool:
	return need.keys().all(func(id): return of(state, id) >= int(need[id]))


static func feel(w: WildScreen, id: String, n: int) -> void:
	if n == 0:
		return
	(w.state.get_or_add("hearts", {}) as Dictionary)[id] = maxi(0, of(w.state, id) + n)
	w.note("%s %s that" % [w.shown_name(id) if w.people.has(id) else w.company.named(id), "liked" if n > 0 else "didn't like"])
	w.company.felt.emit(id, n)


## Who hears what the player says: the one spoken to, if it is one of these two, or else whoever walks along.
static func _hear(w: WildScreen, with: String) -> Array:
	return [with] if with in IDS else IDS.filter(func(id): return id in Party.active(w.state))


## What they make of an answer or a deed: {likes, tone}.
static func judge(w: WildScreen, o: Dictionary, with: String = "") -> void:
	var sum := {}
	for id in o.get("likes", {}):
		sum[id] = int(o["likes"][id])
	var tones: Array = o["tone"] if o.get("tone") is Array else ([o["tone"]] if o.has("tone") else [])
	for id in _hear(w, with):
		if tones.any(func(t): return t in data()["loves"][id]):
			sum[id] = int(sum.get(id, 0)) + 1
	for id in sum:
		feel(w, id, sum[id])


## An answer given in some other conversation, known by its words.
static func heard(w: WildScreen, text: String) -> void:
	if data()["heard"].has(text):
		judge(w, {"tone": data()["heard"][text]}, w.partner_id())


## A flag was set that they have an opinion about. Only if they were there.
static func deed(w: WildScreen, k: String) -> void:
	var o: Dictionary = data()["deeds"].get(k, {})
	for id in o:
		if id in Party.active(w.state):
			feel(w, id, int(o[id]))


# ---------------- scenes ----------------
static func event(w: WildScreen, id: String) -> void:
	match id:
		"dawn": await _dawn(w)
		"fight_berrin": await _fight_berrin(w)
		"finish": await _finish(w)


static func person(w: WildScreen, id: String, at: Vector2, yaw: float, pose: String = "stand") -> Actor:
	var a := w._person(data()["people"][id])
	a.snap(Vector3(at.x, w.land.height(at.x, at.y), at.y), yaw)
	a.pose(pose, 0.0)
	w.people[id] = a
	if w.cams:
		w.cams.face(a)
	return a


## Berrin comes for Ilka at first light.
static func _dawn(w: WildScreen) -> void:
	var o: Dictionary = data()["dawn"]
	var ilka: Actor = w.people["ilka"]
	var grave: Vector2 = w.land.spots["ilka_grave"]
	await w.fade_wait(1.0, 1.6)
	w.mark("ilka_dawn")
	out_of_grave(w)
	var at := w.land.settle(grave + Vector2(3.4, 1.6))
	var boy := person(w, "berrin", at, atan2(grave.x - at.x, grave.y - at.y), "weary")
	boy.set_weapons(["longsword"])
	ilka.look(boy.head())
	await w.wait(0.8)
	w.fade_to(0.0, 2.0)
	await w.converse(o["arrives"], "ilka")
	await w._follow({"choose": o["choose"]}, "ilka")
	await w.fade_wait(1.0, 1.2)
	boy.queue_free()
	w.people.erase("berrin")
	ilka.look(w.eyes())
	await w.wait(0.6)
	w.fade_to(0.0, 1.6)
	await w.converse(o["dead" if w.flag("berrin_dead") else "lives"], "ilka")


## She stands in it to the waist until the morning has been.
static func into_grave(w: WildScreen) -> void:
	var a: Actor = w.people.get("ilka")
	if a and not w.flag("ilka_dawn"):
		a.position.y -= 0.85


static func out_of_grave(w: WildScreen) -> void:
	var at: Vector2 = w.land.settle(w.land.spots["ilka_grave"] + Vector2(1.5, -0.4))
	(w.people["ilka"] as Actor).snap(Vector3(at.x, w.land.height(at.x, at.y), at.y), 0.0)
	(w.people["ilka"] as Actor).pose("weary", 0.0)


static func _fight_berrin(w: WildScreen) -> void:
	w.cams.end()
	w.state["flags"].erase("asked_ilka_wait")      # whoever loses may wait for the morning again
	w.state["flags"].erase("ilka_dawn")
	var boy: Actor = w.people["berrin"]
	boy.behave("breathe")
	boy.pose("guard", 0.3)
	w.book.close()
	var f := Fight.new()
	f.setup(w)
	f.arena = Vector2(boy.position.x, boy.position.z)
	f.radius = 8.0
	f.foe("bandit", boy, {"name": "Berrin", "attack": -1})
	w.fight = f
	if not await f.begin() or not w.is_inside_tree():
		return
	w.play = false
	w.busy = true
	w.mark("ilka_dawn")
	w.mark("berrin_dead")
	w.cams.begin(w.people["ilka"])


static func _finish(w: WildScreen) -> void:
	var o: Dictionary = data()["finish"]["refuses" if of(w.state, "sabeth") >= TRUE_FRIEND or w.flag("love_sabeth") else "takes"]
	await w.converse(o["lines"], "sabeth")
	await w._follow(o, "sabeth")


# ---------------- imps ----------------
## Three of them, wherever she has settled down.
static func place_imps(w: WildScreen) -> void:
	var s: Actor = w.people.get("sabeth")
	if s == null or not (w.zone == "camp" or w.company.strangers.has("sabeth")):
		return
	var c := Vector2(s.position.x, s.position.z)
	for i in 3:
		var at := w.land.settle(c + Vector2.from_angle(s.facing + [0.7, 2.6, -2.2][i]) * [1.5, 1.3, 1.7][i], 0.15)
		var a := person(w, IMPS[i], at, atan2(c.x - at.x, c.y - at.y), ["huddle", "arms_crossed", "stand"][i])
		a.speed_mul = 1.3


## They go where imps go when she has work to do.
static func send_imps_off(w: WildScreen) -> void:
	for id in IMPS:
		if w.people.has(id):
			var a: Actor = w.people[id]
			w.people.erase(id)
			var away := Vector2.from_angle(a.rnd * TAU) * 7.0
			var to := Vector2(a.position.x, a.position.z) + away
			a.walk_to(Vector3(to.x, w.land.height(to.x, to.y), to.y), 2.6)
			w.get_tree().create_timer(3.0).timeout.connect(func():
				if is_instance_valid(a):
					a.queue_free())


# ---------------- dreams ----------------
## Tonight's dream, or {}.
static func dream(w: WildScreen) -> Dictionary:
	for d in data()["dreams"]:
		if not w.flag(d["id"]) and w._open(d):
			return d
	return {}


## Who is in it and where they stand. The player stands at DreamDeck.YOU.
static func cast_dream(w: WildScreen, d: Dictionary) -> void:
	var look := Party.look(w.state, "sabeth")
	look["adorn"] = (look.get("adorn", []) as Array) + ["wings"]
	var a := w._person(look)
	w.people["sabeth"] = a
	var at: Vector3 = {"rail": Vector3(3.15, 0.5, 0.4), "deck": Vector3(1.2, 0, 1.4), "beside": Vector3(1.3, 0, -1.3)}[d["sabeth"]]
	a.snap(at, atan2(DreamDeck.YOU.x - at.x, DreamDeck.YOU.y - at.z))
	a.pose("sit" if d["sabeth"] == "rail" else "stand", 0.0)
	if d.get("imps", false):
		for i in 3:
			person(w, IMPS[i], Vector2(-1.3 + i * 0.55, 3.0 + 0.3 * (i % 2)), PI, "stand")
	if d.get("lender", false):
		person(w, "lender", Vector2(0.0, 2.6), PI, "stand")


## Plays it, from closed eyes to closed eyes.
static func play_dream(w: WildScreen, d: Dictionary) -> void:
	w.mark(d["id"])
	w.cams.begin(w.people["lender" if d.get("lender", false) else "sabeth"])
	await w.converse(d["lines"], "sabeth")
	await w._follow({"choose": d["choose"]}, "sabeth")
	if d.has("then"):
		await w.converse(d["then"]["lines"], "sabeth")
		await w._follow(d["then"], "sabeth")
	await w.fade_wait(1.0, 1.2)
	w.cams.end()
