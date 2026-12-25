extends "res://tools/company_tour.gd"
## The big forest's part: the three companions who wait in it, the bandits, Linnet, and the way into the cult's cave and back.
## godot --headless -- --test --speed=8 --film=/tmp/f --open=greatwood --params='{"harrow":"meet","state":{"zone":"greatwood",...}}'


func meet() -> void:
	await ask("m_nettle", ["Why did you rob bandits?", "Hold still. I'll cut you loose.", "\"You're in. My spoons stay where they are.\""])
	see(Party.has(w.state, "nettle"), "Nettle came along")
	await ask("m_cael", ["What do those keys open?", "Come back with me. Let's open those doors."])
	see(Party.has(w.state, "cael"), "Cael came along")
	for i in 9:
		if Party.has(w.state, "nine"):
			break
		await ask("m_nine", ["It's nine o'clock."] if i == 0 else ["You're relieved. I'll take the watch from here.", "\"The cook's.\""])
	see(Party.active(w.state).size() == 3, "all three walk along: %s" % [Party.active(w.state)])
	await get_tree().create_timer(1.0).timeout
	near(20.0, "in the hall")
	await go_to(Vector2(1010, -60), false, 25.0)
	await go_to(Vector2(1010, -50), true, 25.0)
	await get_tree().create_timer(2.5).timeout
	near(7.0, "out of the castle")
	for p in [[Vector2(930, 78), "meadow"], [Vector2(1020, 68), "mill"], [Vector2(1050, 84), "mill"], [Vector2(912, -46), "shack"], [Vector2(1010, -70), "ruin"], [Vector2(1090, 22), "bandit"], [Vector2(900, 28), "wood"]]:
		w.pos = w.land.settle(p[0])
		see(w.camp_theme() == p[1], "a camp at %s is %s" % [p[0], w.camp_theme()])
	await camp()


## Fights the three at the fire, saves, loads, and looks whether they are still lying there.
func brawl() -> void:
	w.pos = Vector2(1086, 24)
	await get_tree().create_timer(0.5).timeout
	await _free()                      # the toll scene, stepping back
	var t := Time.get_ticks_msec()
	w._brawl()
	var lost := 0
	while true:
		await get_tree().process_frame
		var c = Game.main.current
		if is_instance_valid(c) and c is WildScreen and c != w:
			w = c
			lost += 1
			break
		if is_instance_valid(w) and w.flag("g_gang_dead"):
			break
	print("BRAWL %s after %.0f s, hp %s, coin %s" % ["LOST" if lost else "won", (Time.get_ticks_msec() - t) / 1000.0, w.state["hp"], w.state["coin"]])
	if lost:
		while not w.play:
			await get_tree().process_frame
		see(w.pos.distance_to(Vector2(1081, 21.5)) < 2.0 and not w.flag("g_gang_dead"), "back outside the camp: %s" % w.pos)
		return
	await _free()
	see(w.things.any(func(q): return q["id"] == "loot_g_corrin"), "Corrin can be searched")
	await ask("loot_g_corrin", [])
	await ask("bandit_chest", [])
	var where: Array = w.state["g_fallen"].duplicate(true)
	Game.resume(Game.saves[0].duplicate(true))
	await get_tree().create_timer(0.5).timeout
	await arrive("greatwood")
	see(w.state["g_fallen"].size() == 3 and Vector2(w.gang[1].position.x, w.gang[1].position.z).distance_to(Vector2(where[1][0], where[1][1])) < 0.1, "still lying there after loading")
	see(not w.things.any(func(q): return q["id"] == "gang" and q["cond"].call()) if w.things[0].has("cond") else true, "nobody left to talk to")


func cave() -> void:
	await ask("cult_loaf", [])
	await _reach("cult_mouth")
	w.use()
	await get_tree().create_timer(0.5).timeout
	await arrive("cult")
	see(w.zone == "cult", "inside the cave")
	for q in w.things:
		if q["id"].contains("out") or q["id"].contains("mouth"):
			print("      way: ", q["id"], " ", q["label"])
	w.call("_out") if w.has_method("_out") else fail("no _out")
	await get_tree().create_timer(0.5).timeout
	await arrive("greatwood")
	see(w.pos.distance_to(w.wood.spots["cult_mouth"]) < 4.0, "in front of the hole again: %s" % w.pos)


func linnet() -> void:
	see(w.people.has("linnet"), "Linnet is in the wood")
	var a: Actor = w.people["linnet"]
	var from := a.position
	await get_tree().create_timer(12.0).timeout
	print("      she walked %.1f m" % a.position.distance_to(from))
	for v in w.wood.spots["wander"]:
		see(w.wood.settle(v).distance_to(v) < 0.6, "she can stand at %s" % v)
	await ask("linnet", ["\"Who are you?\"", "\"What are you so afraid of?\""])
	print("      flags ", w.state["flags"].keys().filter(func(k): return "linnet" in k or "cult" in k))


## Every kind of game that was saved before this forest existed: the player's own, read and never written, and one for each place.
func olds() -> void:
	var list := []
	var mine := OS.get_environment("APPDATA").path_join("Ashfall/save.json")
	var got = JSON.parse_string(FileAccess.get_file_as_string(mine)) if FileAccess.file_exists(mine) else null
	if got is Dictionary:
		list.append_array(got.get("saves", []))
	print("      own saves: ", list.size())
	var base: Dictionary = {"character": w.hero_c, "path": w.path_name, "run": "old"}
	for z in [["beach", [3.0, 6.0], {}], ["forest", [0.0, -60.0], {"awake": 1}], ["lair", [0.0, -436.0], {"awake": 1}], ["village", [-39.0, -1.0], {"awake": 1}], ["village", [43.0, 25.0], {"awake": 1, "v_arrive": 1, "v_empty": 1, "v_bell": 1}],
			["hollow", [299.0, -5.0], {"awake": 1, "v_bell": 1}], ["burrow", [300.0, -412.0], {"awake": 1, "v_bell": 1, "stag_dead": 1}]]:
		list.append(base.merged({"state": {"zone": z[0], "pos": z[1], "yaw": 0.0, "weapon": "longsword", "flags": z[2]}}))
	for q in list:
		var st: Dictionary = q.get("state", {})
		var was := "%s %s" % [st.get("zone", "?"), st.get("pos", [])]
		if not st.has("zone") or st["zone"] == "ship":
			print("      skipped (", was, ")")
			continue
		var old = Game.main.current
		Game.resume(q.duplicate(true))
		var t := 0.0
		while (not is_instance_valid(Game.main.current) or Game.main.current == old or not Game.main.current is WildScreen or not Game.main.current.play) and t < 40.0:
			await get_tree().process_frame
			t += get_process_delta_time()
		if t >= 40.0:
			fail("never started: " + was)
			continue
		w = Game.main.current
		w.set("test_pick", _pick)
		await _free()
		var from := w.pos
		var far := 0.0
		for i in 8:                        # can one walk away from there?
			await go_to(from + Vector2(4, 0).rotated(TAU * i / 8.0), false, 2.5)
			far = maxf(far, w.pos.distance_to(from))
			if far > 1.5:
				break
		see(w.zone == st["zone"] and far > 1.5, "%s: in %s at %s, walked %.1f m, %d things" % [was, w.zone, from, far, w.things.size()])


## Linnet is told that her father waits, and walks into the cave behind the player.
func _down_there() -> void:
	w.mark("cult_bargain")
	await ask("linnet", ["\"Your father's in the cave. He's asking for you.\"", "\"He's waiting for you. I'll take you.\""])
	see(w.flag("linnet_follows"), "she comes along")
	await _reach("cult_mouth")
	w.use()
	await get_tree().create_timer(0.5).timeout
	await arrive("cult")
	see(w.people.has("linnet"), "she is in the cave too")
	await _free()


func _along(way: Array) -> void:
	for p in way:
		await _free()
		await go_to(Vector2(600, 0) + p, false, 12.0)
		if is_instance_valid(w) and w.pos.distance_to(Vector2(600, 0) + p) > 3.0 and not w.busy:
			print("      stopped at ", w.pos, " on the way to ", p)


const TO_THE_STONE := [Vector2(-2, -7), Vector2(1, -14), Vector2(0, -21), Vector2(3.6, -29), Vector2(1, -36), Vector2(-2, -42), Vector2(1, -48), Vector2(0, -55), Vector2(0, -58.5)]


func _leave() -> void:
	await _free()
	await _reach("out")
	w.use()
	await get_tree().create_timer(0.5).timeout
	await arrive("greatwood")
	await _free()


## She is given to them, and the player goes back into the wood.
func serve() -> void:
	await _down_there()
	want = ["\"He is. Go to him.\""]
	await _along(TO_THE_STONE)
	while not w.flag("cult_served"):
		await get_tree().process_frame
	await _free()
	see(want.is_empty() and not w.flag("linnet_follows"), "it is done")
	await _leave()
	see(not w.people.has("linnet"), "nobody wanders in the wood any more")
	_journal()


## The player changes sides at the stone, fights, frees everybody, and tells her.
func save() -> void:
	await _down_there()
	want = ["\"Linnet, get behind me.\""]
	await _along(TO_THE_STONE)
	var t := 0.0
	while is_instance_valid(w) and not w.flag("cult_cleared") and t < 900.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	if not is_instance_valid(w):
		fail("lost the fight at the stone")
		return
	see(w.flag("cult_cleared"), "won at the stone, hp %s" % w.state["hp"])
	await _free()
	await ask("loot_cult_host", [])
	if not w.flag("cult_hall"):
		w.pos = w.land.settle(Vector2(601, -34.5))
		t = 0.0
		while is_instance_valid(w) and not w.flag("cult_hall") and t < 900.0:
			await get_tree().process_frame
			t += get_process_delta_time()
		if not is_instance_valid(w):
			fail("lost the fight in the hall")
			return
	see(w.flag("cult_hall"), "won in the hall, hp %s" % w.state["hp"])
	for id in ["jory", "aldith", "osbert"]:
		await _free()
		await ask("door_" + id, [])
		await ask(id, [])
		await _free()
		see(w.flag("freed_" + id), id + " is out")
	see(w.flag("cult_freed"), "all three are out")
	if w.things.any(func(q): return q["id"] == "linnet"):
		await ask("linnet", ["\"It's over. I have to tell you something.\"", "[Tell her all of it.]"])
	await _leave()
	if not w.flag("woman_saved"):
		await ask("linnet", ["\"It's over. I have to tell you something.\"", "[Tell her all of it.]"])
	see(w.flag("woman_saved") and w.flag("linnet_truth"), "she knows")


## The whole game from waking up on the shore to the table under the wood. Slow: takes some minutes.
func whole() -> void:
	await ask("knight", [])
	await ask("dagger", [])
	await ask("captain", [])
	await ask("chest", [])
	await ask("net", [])
	see(not w.land.net_shut, "the way inland is open")
	for id in ["camp", "creek", "shrine", "rhyme"]:
		await ask(id, [])
	for id in WildScreen.STONE_ORDER:
		await ask("stone_" + id, [])
	see(w.flag("gate"), "the root gate is open")
	await get_tree().create_timer(5.0).timeout
	await ask("straw", [])
	await ask("mouth", [])
	await _until(func(): return w.zone == "lair" and w.play and not w.busy)
	see(w.zone == "lair", "in the den")
	await go_to(Vector2(0, -415), false, 20.0)
	await _free()
	await ask("bones", [])
	await go_to(Vector2(0, -436), false, 20.0)
	await go_to(Vector2(0, -440), false, 8.0)
	await _won("won", "lair")
	see(w.flag("won"), "the Damwright is dead, hp %s" % w.state["hp"])
	await _free()
	await ask("exit", [])
	await arrive("village")
	await go_to(Vector2(-17, 0), true, 30.0)
	await _free()
	var Dun = load("res://scripts/world/dunmarrow.gd")
	w.pos = w.land.settle(Dun.GRAVE + Vector2(-6.5, 0))
	await _until(func(): return w.flag("v_bell") and w.play and not w.busy)
	see(w.flag("v_bell"), "the burial is over and the bell has rung")
	for s in STEPS:
		if s[0] == "reload":
			continue
		await ask(s[0], s.slice(1))
	await ask("p_marta", ["Is there anything else out there?", "The stag talks?"])
	_journal()
	await ask("p_marta", ["Come with me."])
	await ask("p_ismay", ["Come with me and look for somebody who can put him right."])
	print("      with us: ", Party.active(w.state))
	await ask("hill", [])
	await arrive("hollow")
	await go_to(Vector2(301, -4), false, 12.0)
	await go_to(Vector2(295, -16), false, 15.0)
	await _free()
	await go_to(Vector2(303, -30), false, 20.0)
	await _free()
	await go_to(Vector2(298, -43), false, 20.0)
	await _until(func(): return w.flag("stag_seen") and w.play and not w.busy)
	await go_to(Vector2(300, -56), false, 20.0)
	await _won("stag_dead", "hollow")
	see(w.flag("stag_dead"), "the stag is dead, hp %s" % w.state["hp"])
	await _free()
	await get_tree().create_timer(4.0).timeout
	for q in w.things.duplicate():
		if q["id"].begins_with("loot_"):
			await ask(q["id"], [])
	await ask("mouth", [])
	await _until(func(): return w.zone == "burrow" and w.play and not w.busy)
	await go_to(Vector2(300, -418), false, 20.0)
	await go_to(Vector2(302, -427.5), false, 15.0)
	see(w.flag("den_soldier"), "the soldier in its den is found")
	for q in w.things.duplicate():
		if q["id"].begins_with("loot_"):
			await ask(q["id"], [])
	await ask("out", [])
	await _until(func(): return w.zone == "hollow" and w.play and not w.busy)
	await ask("back", [])
	await arrive("village")
	await ask("p_marta", ["I found them both."])       # she walks along by now, and can still be told
	await camp()
	await _free()
	await ask("east_road", [])
	await arrive("greatwood")
	await ask("linnet", ["\"Who are you?\"", "\"What are you so afraid of?\""])
	print("      worn ", w.state["worn"], " pack ", w.state["pack"].size(), " coin ", w.state["coin"], " hp ", w.state["hp"], "/", w.stats["hp"])
	await save()
	_journal()
	for q in quests:
		print("QUEST %-10s %-12s %s" % [q["kind"], q["id"], "DONE" if w.holds(q["done"]) else "open"])


func _until(done: Callable, most: float = 240.0) -> void:
	var t := 0.0
	while t < most and not (is_instance_valid(w) and done.call()):
		await get_tree().process_frame
		t += get_process_delta_time()


## Until a flag says the fight is won. A lost one starts again by itself, on a new screen.
func _won(key: String, zone: String) -> void:
	var t := 0.0
	var tries := 1
	while t < 1500.0:
		var c = Game.main.current
		if c is WildScreen and c != w:
			w = c
			w.set("test_pick", _pick)
			tries += 1
			await _until(func(): return w.play)
			for i in 20:                 # back into its reach
				if w.fight == null or not w.fight.on:
					await go_to(w.pos + Vector2(0, -2), false, 2.0)
		if is_instance_valid(w) and w.flag(key):
			break
		await get_tree().process_frame
		t += get_process_delta_time()
	print("      %s: %s after %d tries" % [zone, key, tries])


## Marta walks along, and is told about the two soldiers.
func told_her() -> void:
	await ask("p_marta", ["I found them both."])
	see(w.flag("stag_told"), "Marta knows about both men")
