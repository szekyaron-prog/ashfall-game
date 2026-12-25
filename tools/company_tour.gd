extends "res://tools/quest_tour.gd"
## Plays the companions: joining, walking along, rest and the camp, and prints COMPANY FAIL for what goes wrong.
## godot --headless -- --test --speed=8 --film=/tmp/f --open=village --params='{"company":"join","state":{"zone":"village","flags":{...}}}'

func fail(s: String) -> void:
	print("COMPANY FAIL ", s)


func see(ok: bool, s: String) -> void:
	print(("ok    " if ok else "COMPANY FAIL ") + s)


func tour(screen: WildScreen, what: String) -> void:
	w = screen
	while not w.play:
		await get_tree().process_frame
	await get_tree().create_timer(0.3).timeout
	w.set("test_pick", _pick)
	await call(what)
	print("TOUR DONE ", what)
	get_tree().quit()


func ask(id: String, words: Array) -> void:
	want = words.duplicate()
	await _free()
	await _reach(id)
	w.use()
	await get_tree().create_timer(0.2).timeout
	await _free()
	if not want.is_empty():
		fail("%s never offered %s" % [id, want])


## Walks somewhere by setting the wish, and gives up after a while.
func go_to(to: Vector2, run: bool = false, secs: float = 40.0) -> void:
	var t := 0.0
	while w.pos.distance_to(to) > 0.8 and t < secs:
		var d := to - w.pos
		w.yaw_t = atan2(d.x, d.y)
		w.bot_wish = {"dir": Vector2(0, 1), "run": run}
		await get_tree().process_frame
		t += get_process_delta_time()
	w.bot_wish = {"dir": Vector2.ZERO}
	if t >= secs:
		print("      (walked %d s and stopped at %s)" % [secs, w.pos])


func near(most: float, words: String) -> void:
	for id in Party.active(w.state):
		if not w.mates.has(id):
			fail("%s: %s is not there" % [words, id])
			continue
		var a: Actor = w.mates[id]
		var d := Vector2(a.global_position.x, a.global_position.z).distance_to(w.pos)
		see(d < most and d > 0.5 and absf(a.global_position.y - w.land.height(a.global_position.x, a.global_position.z)) < 0.2, "%s: %s is %.1f m away" % [words, id, d])


func join() -> void:
	await ask("p_marta", ["Come with me."])
	await ask("p_ismay", ["Come with me and look for somebody who can put him right."])
	await ask("p_oswin", ["I'm going into the woods. Come with me."])
	see(Party.active(w.state) == ["marta", "ismay", "oswin"], "three walk along: %s" % [Party.active(w.state)])
	await get_tree().create_timer(2.0).timeout
	near(20.0, "just joined")
	await go_to(Vector2(3, 1))
	await go_to(Vector2(-14, 3), true)
	near(9.0, "after a run")
	await get_tree().create_timer(3.0).timeout
	near(6.0, "standing still")
	print(w.stats["hp"], " ", w.state["companions"])
	await ask("p_ismay", ["Do you miss the sheep?", "Wait for me at the camp."])
	see(Party.active(w.state) == ["marta", "oswin"] and not w.people.has("ismay"), "Ismay went to the camp")
	await ask("p_marta", [])


## Waits until another screen is up, and takes hold of it.
func arrive(screen: String) -> void:
	var t := 0.0
	while (Game.main.current_name != screen or not is_instance_valid(Game.main.current) or not Game.main.current.play) and t < 60.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	see(t < 60.0, "arrived at %s" % screen)
	w = Game.main.current
	w.set("test_pick", _pick)
	await _free()


## Short rests, the camp, everyone in it, the talk by the fire, a night, and back.
func camp() -> void:
	var from := w.pos
	var screen: String = Game.main.current_name
	var zone: String = w.zone
	w.state["hp"] = 2
	w.state["stress"] = 3
	for id in Party.joined(w.state):
		Party.record(w.state, id)["hp"] = 1
	for i in 3:
		w.rest()
		await get_tree().process_frame
		w.panel.rest()
		await get_tree().create_timer(0.2).timeout
		await _free()
	see(int(w.state["short_rests"]) == 3 and int(w.state["hp"]) > 2 and int(w.state["stress"]) < 3, "short rests: hp %s stress %s fear %s" % [w.state["hp"], w.state["stress"], w.state["fear"]])
	w.rest()
	await get_tree().process_frame
	w.panel.rest()
	see(w.panel != null, "a fourth short rest is refused")
	w.panel.make_camp()
	await arrive("camp")
	print("      theme ", w.state["camp"]["theme"])
	see(w.people.size() == Party.joined(w.state).size(), "at the camp: %s" % [w.people.keys()])
	await go_to(Vector2(600, 1.4), false, 12.0)
	await get_tree().create_timer(0.3).timeout
	await _free()
	see(w.told, "the evening's talk")
	for id in Party.joined(w.state):
		await ask("m_" + id, [])
	await ask("bed", [])
	see(w._slept() and int(w.state["hp"]) == int(w.stats["hp"]), "slept: hp %s stress %s fear %s" % [w.state["hp"], w.state["stress"], w.state["fear"]])
	for id in Party.joined(w.state):
		var r := Party.record(w.state, id)
		see(int(r["hp"]) == int(Party.stats(w.state, id)["hp"]) and int(r["nights"]) >= 1, "%s: %s" % [id, r])
	see(int(w.state["short_rests"]) == 0, "short rests again")
	var kept: Dictionary = Game.saves[0]
	see(kept["state"]["zone"] == "camp" and Chapters.of_save(kept) != "", "saved at the camp, chapter %s" % Chapters.of_save(kept))
	Game.resume(kept.duplicate(true))
	await get_tree().create_timer(0.5).timeout
	await arrive("camp")
	for t in ["pack", "hero", "map", "journal"]:
		w.book.open(t)
		await get_tree().process_frame
		await get_tree().process_frame
	for id in ["marta"] if Party.has(w.state, "marta") else []:
		w.book.open("pack")
		w.book._turn_to(id)
		w.gain("feather_charm")
		w.book.use("feather_charm")
		see(Party.worn(w.state, id, "charm") == "feather_charm" and not Items.has(w.state, "feather_charm"), "gave her the charm: %s" % [Party.stats(w.state, id)["evasion"]])
		w.book.use("feather_charm")
		see(Items.has(w.state, "feather_charm"), "and took it back")
		w.book.open("hero")
		await get_tree().process_frame
	w.book.close()
	await ask("out", [])
	await get_tree().create_timer(0.5).timeout
	await arrive(screen)
	see(w.zone == zone and w.pos.distance_to(from) < 1.5 and not w.state.has("camp"), "back where we were: %s %s" % [w.zone, w.pos])
	await get_tree().create_timer(1.0).timeout
	near(6.0, "after the camp")


## Every topic of every companion, one after the other, as after many nights: nobody gets stuck.
func words() -> void:
	for id in Party.joined(w.state):
		for i in 12:
			var o: Array = w.company.offers(id).filter(func(q): return not q[2].has("stay") and not q[2].has("back"))
			if o.is_empty():
				break
			await ask("m_" + id, [o[0][0]])
		print("      %s: %s" % [id, w.state["flags"].keys().filter(func(k): return k.begins_with("asked_" + id))])
	print("      pack: ", w.state["pack"])


## Pictures for looking at: the camp from the way in, from the other side, and one face, then the pages.
## Run without --headless. "shot" in the params is where they go.
func pictures() -> void:
	var dir := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--film="):
			dir = a.split("=")[1]
	w.tutorial = ""
	w.fade_a = 0.0
	w.fade_goal = 0.0
	if w.zone != "camp":
		await get_tree().create_timer(1.0).timeout
		await _snap(dir, "walk")
		var a := Vector2(w.mates.values()[0].global_position.x, w.mates.values()[0].global_position.z)
		w.yaw_t = atan2(a.x - w.pos.x, a.y - w.pos.y)
		await get_tree().create_timer(0.6).timeout
		await _snap(dir, "party")
		return
	w.told = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--themes="):      # several kinds of camp in one run, each from the way in and from the side
			for t in a.split("=")[1].split(","):
				w.state["camp"]["theme"] = t
				w.state["pos"] = [600.0, 6.4]
				w.state["yaw"] = PI
				w.load_zone("camp")
				await get_tree().create_timer(0.6).timeout
				await _snap(dir, t + "_a")
				w.pos = Vector2(605.6, 3.4)
				w.yaw_t = atan2(599.0 - w.pos.x, -2.5 - w.pos.y)
				await get_tree().create_timer(0.8).timeout
				await _snap(dir, t + "_b")
			return
	await get_tree().create_timer(0.8).timeout
	await _snap(dir, "a")
	if not "--one" in OS.get_cmdline_user_args():
		w.pos = Vector2(605.6, 3.4)
		w.yaw_t = atan2(600.0 - w.pos.x, -1.5 - w.pos.y)
		await get_tree().create_timer(0.6).timeout
		await _snap(dir, "b")
	if "--pages" in OS.get_cmdline_user_args():
		for t in [["hero", "nettle"], ["pack", "marta"], ["hero", "you"], ["map", "you"]]:
			w.book.open(t[0])
			w.book._turn_to(t[1])
			await get_tree().create_timer(0.8).timeout
			await _snap(dir, "page_" + t[0] + "_" + t[1])
		w.book.close()
		w.panel = RestMenu.new(w, false)
		await get_tree().create_timer(0.8).timeout
		await _snap(dir, "rest")
		w.panel = null


func _snap(dir: String, what: String) -> void:
	print("DRAW ", Time.get_ticks_msec() / 1000)
	for i in (4 if what.begins_with("page") or what == "rest" else 2):    # drawing is off in between: it is slow without a graphics card
		await get_tree().process_frame
		RenderingServer.force_draw(false)
	var img := get_viewport().get_texture().get_image()
	img.save_jpg("%s/%s.jpg" % [dir, what], 0.85)
	print("SHOT ", what)
