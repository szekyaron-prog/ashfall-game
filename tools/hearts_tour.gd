extends "res://tools/company_tour.gd"
## Plays Ilka's and Sabeth's story and prints COMPANY FAIL for what goes wrong.
## godot --headless -- --test --speed=8 --film=/tmp/f --open=greatwood --params='{"hearts":"grave","state":{"zone":"greatwood","pos":[1041,-30],"yaw":3.1,"flags":{"v_arrive":true,"g_in":true}}}'
## "grave" (talked out of it), "duel" (Berrin dies), "pond", all on open=greatwood; "nights" and "coat" on open=camp.

func fond(id: String) -> int:
	return Hearts.of(w.state, id)


func grave() -> void:
	await ask("m_ilka", ["Whose grave is that?", "Who's coming in the morning?", "And you're just going to let him kill you?", "I'll wait here with you.", "To Ilka: \"Tell him what you told me.\"", "I'm going north, in the end. Come with me."])
	see(w.flag("berrin_lives") and Party.has(w.state, "ilka"), "Berrin lives and Ilka comes along")
	see(fond("ilka") >= 2, "she liked it: %d" % fond("ilka"))
	await get_tree().create_timer(1.5).timeout
	near(6.0, "after the morning")


func duel() -> void:
	await ask("m_ilka", ["Whose grave is that?", "Who's coming in the morning?", "I'll wait here with you.", "Draw your weapon. \"You'll have to get past me.\"", "I'm going north. Come with me."])
	see(w.flag("berrin_dead") and Party.has(w.state, "ilka"), "Berrin is dead and Ilka comes along")
	await ask("m_ilka", ["You're very quiet with me."])


func pond() -> void:
	see(w.people.has("crumb"), "the imps are about")
	await ask("m_sabeth", ["What do you want from me?", "Do you want help with that boot?", "You looked different in the dream.", "You could come with us.", "\"I liked the dreams.\""])
	see(Party.has(w.state, "sabeth") and w.flag("flirt_sabeth"), "Sabeth comes along: %d" % fond("sabeth"))
	await get_tree().create_timer(4.0).timeout
	see(not w.people.has("crumb"), "the imps have gone")


## Night after night at the camp, saying yes to both, until one has to be chosen.
func nights() -> void:
	var yes := ["\"I like it when you do this.\"", "\"You didn't know, Ilka.\"", "Go straight at her.", "\"Send it to Berrin.\"", "\"You'd made the corners square.\"", "Do it slowly, and tell her what you're doing.", "\"No. Stay.\"", "\"Why didn't you do it?\"",
		"\"You don't have to do it with me.\"", "\"What do I get if I tell you?\"", "\"Next time he comes, wake me. I'll be there.\"", "\"There's room for two under it.\"", "\"Come here, then. I'm awake.\"", "\"Who are you?\"", "Take her hand.", "\"I was hoping you'd come.\"", "\"Ilka.\"",
		"\"You can't have either. Get off my ship.\"", "\"Wait. I didn't mean it.\"", "\"I take it back.\""]
	w.set("test_pick", func(options: Array) -> int:
		for k in want + yes:
			if k in options:
				want.erase(k)
				return options.find(k)
		return options.size() - 1)
	for n in 6:
		await go_to(Vector2(600, 1.6), false, 12.0)
		await get_tree().create_timer(0.3).timeout
		await _free()
		for id in Hearts.IDS:
			if not Party.has(w.state, id):
				continue
			for i in 14:
				var o: Array = w.company.offers(id).filter(func(q): return not q[2].has("stay") and not q[2].has("back") and not q[2].get("last", false) and not (q[2].get("again", false) and w.flag(q[3])))
				if o.is_empty():
					break
				await ask("m_" + id, [o[0][0]])
		await ask("bed", [])
		await get_tree().create_timer(1.0).timeout
		await _free()
		see(w.zone == "camp" and w.people.has("ilka"), "night %d: %s  %s" % [n + 1, w.state.get("hearts"), w.state["flags"].keys().filter(func(k): return k.begins_with("dream_") or k.begins_with("love_") or k.begins_with("flirt_") or k.begins_with("parted_") or k.begins_with("lender") or k.begins_with("night_"))])
		w.state["camp"] = {"screen": "greatwood", "zone": "greatwood", "pos": [952, 30], "yaw": 0.0, "theme": "wood"}
		w.told = false
		w.load_zone("camp")
		await get_tree().create_timer(0.3).timeout
	print("      asked: ", w.state["flags"].keys().filter(func(k): return k.begins_with("asked_ilka") or k.begins_with("asked_sabeth")))


## How it ends with the Man in the Coat, each way.
func coat() -> void:
	var kept: Dictionary = w.state["flags"].duplicate()
	for way in ["\"Who signed your paper?\" (She told you her real name.)", "\"Show me the paper.\"", "\"Take something of mine instead.\"", "\"Sabeth. Do what you came for.\""]:
		w.state["flags"] = kept.duplicate()
		w.state["hearts"] = {}
		want = [way]
		var d := Hearts.dream(w)
		see(d.get("id", "") == "dream_4", "the last dream is on")
		w.busy = true
		w.play = false
		await w._dream(d)
		w.fade_to(0.0, 0.1)
		w.busy = false
		w.play = true
		see(want.is_empty() and w.flag("sabeth_free"), "%s: %s" % [way, w.state["flags"].keys().filter(func(k): return not kept.has(k))])


# ---------------- pictures ----------------
var dir := ""


func shots() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--film="):
			dir = a.split("=")[1]
		elif a.begins_with("--scene="):
			await call("shot_" + a.split("=")[1])


func look_at_them(at: Vector3, to: Vector3, fov: float, what: String) -> void:
	var c := Camera3D.new()
	w.land.add_child(c)
	c.fov = fov
	c.position = at
	c.look_at_from_position(at, to)
	c.make_current()
	await get_tree().create_timer(0.3).timeout
	await _snap(dir, what)
	c.queue_free()


func shot_dream() -> void:
	await _shoot_dream(0)


func shot_coat() -> void:
	await _shoot_dream(2)


func _shoot_dream(n: int) -> void:
	w.busy = true
	w.play = false
	w.set_process(true)
	want = []
	w._dream(Hearts.data()["dreams"][n])
	await get_tree().create_timer(2.6).timeout
	w.fade_a = 0.0
	w.fade_goal = 0.0
	await _snap(dir, "dream%d_talk" % n)
	var s: Vector3 = (w.people["sabeth"] as Actor).head()
	await look_at_them(Vector3(-1.6, 1.6, 0.9), s + Vector3(0.2, -0.3, 0), 50.0, "dream%d_wide" % n)
	await look_at_them(s + Vector3(-1.1, 0.0, -0.35), s, 32.0, "dream%d_face" % n)


func _shoot(id: String, name_as: String) -> void:
	w.play = false
	w.tutorial = ""
	w.fade_a = 0.0
	w.fade_goal = 0.0
	w.hands.visible = false
	var a: Actor = w.people[id]
	var f := a.global_basis.z.normalized()
	var r := a.global_basis.x.normalized()
	await look_at_them(a.head() + f * 3.4 + r * 0.8 + Vector3(0, 0.1, 0), a.head() - Vector3(0, 0.7, 0), 45.0, name_as + "_wide")
	await look_at_them(a.head() + f * 1.3 + r * 0.3, a.head(), 30.0, name_as + "_face")


func shot_grave() -> void:
	await _shoot("ilka", "grave")


func shot_pond() -> void:
	await _shoot("sabeth", "pond")


func shot_camp() -> void:
	for id in Hearts.IDS:
		await _shoot(id, "camp_" + id)
