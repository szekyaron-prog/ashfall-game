class_name Tale
## A conversation read from a file, for any screen that films its talks (WildScreen.film_talks).
##   var did := await Tale.talk(w, "linnet", data["people"]["linnet"])
## data: hello, again, topics as in assets/data/cult.json. Besides what WildScreen._follow knows, a topic
## or an answer may have roll: {title, why, trait, diff, win, lose} and do: a word handed back to the caller,
## which also ends the talk.


static func talk(w: WildScreen, id: String, o: Dictionary, hello = null) -> String:
	var a: Actor = w.people[id]
	w.busy = true
	w.vel = Vector2.ZERO
	a._walk_to = null
	a.anim("Idle")
	var was := a.facing
	a.look(w.eyes())
	w.cams.begin(a)
	if hello != null:
		await w.converse(hello, id)
	elif w.flag("met_" + id):
		await w.converse([[id, o["again"][randi() % o["again"].size()]]])
	else:
		w.mark("met_" + id)
		w.mark(id + "_met")
		await w.converse(o["hello"], id)
	var did := ""
	while did == "":
		var open := []
		var fresh := []          # what the player found out opens these: they come first
		for i in o["topics"].size():
			var t: Dictionary = o["topics"][i]
			var key := "asked_%s_%d" % [id, i]
			if (w.flag(key) and not t.get("again", false)) or not w._open(t):
				continue
			(fresh if t.has("need") else open).append([w.fill(t["ask"]), t, key])
		open = (fresh + open).slice(0, 5)
		if open.is_empty():
			break
		var n: int = await w.choose(open.map(func(q): return q[0]) + ["Goodbye."])
		if n >= open.size():
			break
		w.mark(open[n][2])
		if open[n][0].begins_with("\""):
			await w._answer(open[n][0])
		did = await _go(w, open[n][1], id)
	w.cams.end()
	if is_instance_valid(a):
		a.facing = was
	w.busy = false
	w.refresh_objective()
	return did


## Says it, does it, asks what it asks. Returns the last "do" on the way.
static func _go(w: WildScreen, t: Dictionary, id: String) -> String:
	await w.converse(t.get("lines", []), id)
	var plain := t.duplicate()
	plain.erase("choose")
	plain.erase("roll")      # rolled below: here it ends in win or lose
	await w._follow(plain, id)
	if t.has("feeds"):
		w.state["hp"] = mini(int(w.stats["hp"]), int(w.state["hp"]) + int(t["feeds"]))
	var did: String = t.get("do", "")
	if t.has("roll"):
		var r: Dictionary = t["roll"]
		var got: Dictionary = await w.roll(r["title"], r["why"], r["trait"], int(r["diff"]))
		w.take_roll(got)
		did = await _go(w, r["win" if got["ok"] else "lose"], id)
	if t.has("choose"):
		var c: Dictionary = t["choose"][await w.choose(t["choose"].map(func(q): return q["say"]))]
		if (c["say"] as String).begins_with("\""):
			await w._answer(c["say"])
		did = await _go(w, c, id)
	return did
