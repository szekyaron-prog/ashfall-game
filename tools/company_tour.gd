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
