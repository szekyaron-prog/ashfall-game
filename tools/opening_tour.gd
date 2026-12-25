extends Node
## Plays the very start in one go: the ship, the voice, a new character, the wreck, and waking on the shore.
## Prints OPENING FAIL for what goes wrong.
## godot --headless --fixed-fps 25 -- --test --film=/tmp/f --open=intro --params='{"hero":false,"opening":true,"path":"Strenuous"}'

func see(ok: bool, s: String) -> void:
	print(("ok    " if ok else "OPENING FAIL ") + s)


func tour(main: Node) -> void:
	if not await _reach(main, "create"):
		return
	var cr = main.current
	see(cr.c["name"] != "", "the name given to the voice is in the sheet: %s" % cr.c["name"])
	var called: String = cr.c["name"]
	for i in cr.STEPS.size() * 2:
		if main.current != cr:
			break
		_fill(cr)
		see(cr.is_done(cr.STEPS[cr.step][0]), "step %s is done" % cr.STEPS[cr.step][0])
		await get_tree().create_timer(0.3).timeout
		var last: bool = cr.step == cr.STEPS.size() - 1
		cr.next()
		if last:
			break
		await get_tree().process_frame
	if not await _reach(main, "intro"):
		return
	see(main.current.stage == "after" and main.current.hero_c["name"] == called, "back on deck as %s" % called)
	if not await _reach(main, "wild"):
		return
	var w = main.current
	while not w.play:
		await get_tree().process_frame
	see(w.hero_c["name"] == called and w.zone == "beach", "awake on the shore: %s, %s" % [w.hero_c["name"], w.zone])
	see(w.run_id != "" and Game.saves.size() > 0 and Game.saves[0]["run"] == w.run_id, "the game is saved")
	print("TOUR DONE opening")
	get_tree().quit()


## What a player clicks on this page.
func _fill(cr) -> void:
	match cr.STEPS[cr.step][0]:
		"ancestry": cr.pick("ancestry", "faun")
		"community": cr.pick("community", cr.d["COMMUNITIES"][0]["id"])
		"class": cr.pick("cls", "ranger")
		"subclass": cr.pick("subclass", Game.by_id(cr.d["CLASSES"], "ranger")["subclasses"][0]["id"])
		"traits": cr.suggest()
		"align":
			for i in cr.align["questions"].size():
				cr.answer(i % 2)
			cr.reply(true)
		"bio":
			cr.c["experiences"] = ["Grave Robber", "Silver Tongue"]


func _reach(main: Node, screen: String) -> bool:
	var t := 0.0
	while main.current_name != screen or main.current == null:
		await get_tree().process_frame
		t += get_process_delta_time()
		if t > 900.0:
			see(false, "never came to %s, still at %s" % [screen, main.current_name])
			get_tree().quit()
			return false
	await get_tree().process_frame
	print("      %s after %d s" % [screen, t])
	return true

