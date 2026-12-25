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
