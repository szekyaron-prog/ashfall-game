class_name Hearts
## How every companion feels about the player, and the scenes that belong only to Ilka and Sabeth.
## It goes down as well as up. Someone gone cold closes up, says so at the camp, and in the end leaves.
##
## The level is in the save, state.hearts = {id: n}, from LOW (hostile) to HIGH (close); STAGES gives it a
## word and draw_bar() shows it on their page of the book. It changes through
##   likes {id: n}   on an answer or a topic: exactly this
##   tone            on an answer: "brave" or ["brave", "playful"]. Whoever hears it and likes or dislikes that
##                   kind of answer (tastes in hearts.json) goes up or down by one
##   deeds           flags they have an opinion about, if they were there; own: also if they were not
## The player is told each time. Romance with Ilka or Sabeth is counted apart, in
## state.romance, and only flirting raises it (flirt: "ilka" on an answer). Flags: flirt_ID, love_ID, parted_ID.
## Nothing goes further than flirting before the flag chapter_two.

const IDS := ["ilka", "sabeth"]          # those who can be loved
const IMPS := ["crumb", "pike", "thursday"]
const LOW := -10
const HIGH := 20
const SHUT := -3             # from here down they keep their own business to themselves
const WARN := -5             # they say at the camp that something is wrong
const GO := -8               # and leave, if they have said so before
## From this level on it is called this.
const STAGES := [[-10, "Hostile"], [-5, "Cold"], [-1, "Wary"], [3, "Friendly"], [8, "Trusting"], [14, "Close"]]

static var _all := {}


static func data() -> Dictionary:
	if _all.is_empty():
		_all = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/hearts.json"))
	return _all


# ---------------- how they feel ----------------
static func of(state: Dictionary, id: String) -> int:
	return int(state.get("hearts", {}).get(id, 0))


## How often the player has flirted with one of the two. Friendship doesn't count here.
static func romance(state: Dictionary, id: String) -> int:
	return int(state.get("romance", {}).get(id, 0))


## Is what a topic asks for there? heart {id: n} is fondness, romance {id: n} is flirting.
static func met(state: Dictionary, t: Dictionary) -> bool:
	return t.get("heart", {}).keys().all(func(id): return of(state, id) >= int(t["heart"][id])) \
		and t.get("romance", {}).keys().all(func(id): return romance(state, id) >= int(t["romance"][id]))


static func stage(state: Dictionary, id: String) -> String:
	if state.get("flags", {}).get("love_" + id, false):
		return "In love"
	var out := ""
	for s in STAGES:
		if of(state, id) >= int(s[0]):
			out = s[1]
	return out


static func _add(state: Dictionary, id: String, n: int) -> void:
	(state.get_or_add("hearts", {}) as Dictionary)[id] = clampi(of(state, id) + n, LOW, HIGH)


## {id: n}, and one line on the screen for all of them.
static func feel(w: WildScreen, sum: Dictionary) -> void:
	var up := []
	var down := []
	for id in sum:
		var n := int(sum[id])
		if n == 0:
			continue
		var was := stage(w.state, id)
		_add(w.state, id, n)
		var who: String = w.shown_name(id) if not w.flag("joined_" + id) else Party.called(id)
		(up if n > 0 else down).append(who)
		w.company.felt.emit(id, n)
		if stage(w.state, id) != was and w.flag("joined_" + id):
			w.company.warmed.emit(id, stage(w.state, id))
	var hud: Variant = w.get("talk_hud")      # the signs at the top left, where there are any
	if hud:
		for id in sum:
			hud.approve(w.shown_name(id) if not w.flag("joined_" + id) else Party.called(id), int(sum[id]))
		return
	var said := []
	if not up.is_empty():
		said.append("%s liked that" % _and(up))
	if not down.is_empty():
		said.append("%s didn't like that" % _and(down))
	if not said.is_empty():
		w.note(". ".join(said))


static func _and(names: Array) -> String:
	return names[0] if names.size() == 1 else ", ".join(names.slice(0, -1)) + " and " + names[-1]


## Who hears what the player says: a companion spoken to hears it alone, or else whoever walks along.
static func _hear(w: WildScreen, with: String) -> Array:
	return [with] if with in Party.IDS else Party.active(w.state).duplicate()


## What they make of an answer or a topic: {likes, tone}.
static func judge(w: WildScreen, o: Dictionary, with: String = "") -> void:
	if o.has("flirt"):
		(w.state.get_or_add("romance", {}) as Dictionary)[o["flirt"]] = romance(w.state, o["flirt"]) + 1
		w.mark("flirt_" + o["flirt"])
	var sum := {}
	for id in o.get("likes", {}):
		sum[id] = int(o["likes"][id])
	var tones: Array = o["tone"] if o.get("tone") is Array else ([o["tone"]] if o.has("tone") else [])
	for id in _hear(w, with) if not tones.is_empty() else []:
		var taste: Dictionary = data()["tastes"][id]
		for t in tones:
			var n := int(t in taste["likes"]) - int(t in taste["dislikes"])
			if n != 0:
				sum[id] = clampi(int(sum.get(id, 0)) + n, -3, 3)
				((w.state.get_or_add("tastes", {}) as Dictionary).get_or_add(id, {}) as Dictionary)[t] = n
	feel(w, sum)


## An answer given somewhere else in the game, known by its words.
static func heard(w: WildScreen, text: String) -> void:
	if data()["heard"].has(text):
		judge(w, {"tone": data()["heard"][text]}, w.partner_id())


## A flag was set that they have an opinion about.
static func deed(w: WildScreen, k: String) -> void:
	var sum: Dictionary = (data()["own"].get(k, {}) as Dictionary).duplicate()
	var o: Dictionary = data()["deeds"].get(k, {})
	for id in o:
		if id in Party.active(w.state):
			sum[id] = int(sum.get(id, 0)) + int(o[id])
	if k.begins_with("joined_") and k.trim_prefix("joined_") in Party.IDS:
		_add(w.state, k.trim_prefix("joined_"), 2)      # coming along says it already
	if k.begins_with("asked_") and w.zone == "camp":      # an evening's talk
		var id := k.get_slice("_", 1)
		if id in Party.IDS and not id in IDS:
			sum[id] = int(sum.get(id, 0)) + 1
	feel(w, sum)


## A save from before there were levels: what the flags tell of the way they came together.
static func catch_up(state: Dictionary) -> void:
	if state.has("hearts"):
		return
	state["hearts"] = {}
	var flags: Dictionary = state["flags"]
	for id in Party.joined(state):
		var n := 2
		for k in flags:
			n += int(data()["own"].get(k, {}).get(id, 0)) + int(data()["deeds"].get(k, {}).get(id, 0))
		for t in Party.sheet(id)["topics"]:
			if t.get("place", "") == "camp" and flags.get("asked_%s_%s" % [id, t["id"]], false):
				n += 1
		_add(state, id, n)


## What someone has to say at the camp when it has gone wrong between them and the player, or {}.
static func strain(w: WildScreen) -> Dictionary:
	for id in Party.joined(w.state):
		if not w.people.has(id):
			continue
		var warned: bool = w.flag("night_warn_" + id)
		if warned and of(w.state, id) <= GO:
			return {"id": "goes_" + id, "who": [id]}.merged(data()["strain"][id]["goes"])
		if not warned and of(w.state, id) <= WARN:
			return {"id": "warn_" + id, "who": [id]}.merged(data()["strain"][id]["warn"])
	return {}


# ---------------- the bar ----------------
const COLD := Color8(92, 122, 150)
const WARM := Color8(196, 74, 62)


## From hostile on the left to close on the right, filled from the middle outwards.
static func draw_bar(w: WildScreen, id: String, r: Rect2) -> void:
	var n := of(w.state, id)
	var love := stage(w.state, id) == "In love"
	var col := COLD if n < 0 else Color8(170, 140, 92).lerp(WARM, clampf(n / 14.0, 0.0, 1.0))
	UI.text(w, "How %s feels about you" % Party.called(id), "fell_i", 22, UI.BONE_DIM, r.position, "tl")
	UI.text(w, stage(w.state, id), "serif_b", 25, col.lightened(0.35), Vector2(r.end.x, r.position.y - 2), "tr")
	var at := func(k: float) -> float: return r.position.x + r.size.x * (k - LOW) / float(HIGH - LOW)
	var y := r.position.y + 40.0
	var bar := Rect2(r.position.x, y, r.size.x, 12)
	w.draw_rect(bar, Color(0, 0, 0, 0.6))
	var a: float = at.call(minf(0, n))
	w.draw_rect(Rect2(a, y, at.call(maxf(0, n)) - a, 12), col)
	w.draw_rect(Rect2(a, y, at.call(maxf(0, n)) - a, 4), col.lightened(0.25))
	UI.rect(w, UI.with_a(UI.BONE, 80), bar, true)
	for s in STAGES.slice(1):
		w.draw_rect(Rect2(at.call(s[0]), y, 1, 12), UI.with_a(UI.BONE, 90))
	UI.diamond(w, Vector2(at.call(n), y + 6), 12, Color8(20, 14, 14))
	UI.diamond(w, Vector2(at.call(n), y + 6), 9, WARM.lightened(0.2) if love else col.lightened(0.3))
	UI.text(w, "Hostile", "fell_i", 17, UI.with_a(UI.BONE, 130), Vector2(bar.position.x, y + 19), "tl")
	if id in IDS:      # and besides that, a mark for every time there was something else in the air
		for i in 5:
			UI.diamond(w, Vector2(bar.get_center().x + (i - 2) * 20, y + 30), 6, WARM.lightened(0.15) if i < romance(w.state, id) else UI.with_a(UI.BONE, 70), i >= romance(w.state, id))
	UI.text(w, "Close", "fell_i", 17, UI.with_a(UI.BONE, 130), Vector2(bar.end.x, y + 19), "tr")
	w.tip(Rect2(r.position - Vector2(0, 6), Vector2(r.size.x, 92)), stage(w.state, id), _noticed(w.state, id), "", "How they feel")


## What the player has found out about what they like to hear.
static func _noticed(state: Dictionary, id: String) -> String:
	var known: Dictionary = state.get("tastes", {}).get(id, {})
	var good := known.keys().filter(func(t): return int(known[t]) > 0)
	var bad := known.keys().filter(func(t): return int(known[t]) < 0)
	var spark := " The marks show how often you've flirted." if id in IDS else ""
	if good.is_empty() and bad.is_empty():
		return "What you say and do changes this. You don't know yet what %s likes to hear." % Party.called(id) + spark
	var out := []
	if not good.is_empty():
		out.append("Likes answers that are %s." % _and(good))
	if not bad.is_empty():
		out.append("Doesn't like answers that are %s." % _and(bad))
	return " ".join(out) + spark


# ---------------- scenes ----------------
static func event(w: WildScreen, id: String) -> void:
	match id:
		"dawn": await _dawn(w)
		"fight_berrin": await _fight_berrin(w)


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
	boy.visible = false      # the camera may still have its eye on him, so he goes with the land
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
	w.busy = true
	w.mark("ilka_dawn")
	w.mark("berrin_dead")
	w.cams.begin(w.people["ilka"])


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
	if d.get("voss", false):
		person(w, "voss", Vector2(0.0, 2.6), PI, "stand")


## Plays it, from closed eyes to closed eyes.
static func play_dream(w: WildScreen, d: Dictionary) -> void:
	w.mark(d["id"])
	w.cams.begin(w.people["voss" if d.get("voss", false) else "sabeth"])
	await w.converse(d["lines"], "sabeth")
	await w._follow({"choose": d["choose"]}, "sabeth")
	if d.has("then"):
		await w.converse(d["then"]["lines"], "sabeth")
		await w._follow(d["then"], "sabeth")
	await w.fade_wait(1.0, 1.2)
	w.cams.end()
