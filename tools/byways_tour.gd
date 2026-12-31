extends "res://tools/quest_tour.gd"
## Plays the small quests of scripts/world/byways.gd to their ends, set down next to each thing in turn.
## godot --headless -- --test --speed=8 --film=/tmp/f --open=greatwood --params='{"byways":"one","state":{"zone":"greatwood",...}}'
## "one" and "two" are the two ways out of every quest, "tibb" is Dunmarrow's side (open the village, after the bell),
## "ground" asks whether feet can get to everything. A step is [thing id, what to answer...]; words in capitals are done by _do.

const PLANS := {
	"one": [["way_tobin", "\"Whose shoes are these?\"", "\"Where did the children go?\"", "\"What does the map say again?\""], ["b_dot"], ["b_lise"], ["b_bigkit"], ["b_smallkit"], ["RELOAD"], ["b_wren"], ["way_tobin", "\"I found all five.\"", "\"There are forty-one graves behind the chapel in Dunmarrow.\""],
		["way_gunn", "\"A crow stole your eye?\"", "\"Can't you get another one?\""], ["CROW"], ["loot_b_nest"], ["way_gunn", "\"About your eye.\"", "\"Not yet.\""], ["way_gunn", "\"About your eye.\"", "\"Here. I'd wash it first.\""],
		["way_osk", "\"What happened to her?\"", "\"Is there anything I can do?\""], ["b_blue"], ["b_white"], ["b_red"], ["way_osk", "\"I've got all three.\"", "Give him the ribbon."],
		["way_pim", "\"Who are you waiting for?\"", "\"What happened to the horse?\"", "\"Tell me about the light.\""], ["b_mare"], ["RELOAD"], ["way_pim", "\"Duchess is back.\""], ["FLAG", "freed_jory"], ["way_pim", "\"I found Jory. He's alive.\"", "\"He said he needs a wash.\"", "\"What will you do now?\""],
		["b_notes", "Write: \"It gets better.\""], ["b_candle"], ["AWAY"], ["b_better2"], ["b_swap"],
		["way_dunstan", "\"What are you hiding from?\"", "\"Can you get down?\""], ["WOLVES"], ["way_dunstan", "\"The wolves are dead.\""], ["GONE", "dunstan"],
		["way_washer", "\"Whose shirts are they?\"", "\"Is one of them mine?\""], ["way_una", "\"Why are you carrying a door?\"", "\"Where are you going?\"", "\"The front is...\"", "\"The side that gets rained on.\""], ["AWAY"], ["GONE", "washer"], ["GONE", "una"], ["GONE", "ebba"], ["b_shirt"],
		["b_alder"], ["FLAG", "b_spade"], ["b_alder", "Bury the man."], ["b_maud", "Bury the woman."], ["b_edmund", "Bury the soldier."], ["RELOAD"], ["SEE"],
		["HAS", "tobin_shoes", "drover_gloves", "wenna_ring", "lucky_button", "rivets"], ["HASNT", "glass_eye", "wenna_ribbon", "child_map", "candle"]],
	"two": [["way_gunn", "\"A crow stole your eye?\""], ["CROW"], ["loot_b_nest"], ["WEAR", "glass_eye"], ["way_gunn", "\"About your eye.\"", "\"What will you pay for it?\""], ["HASNT", "glass_eye"],
		["way_osk", "\"What happened to her?\"", "\"Is there anything I can do?\""], ["b_blue"], ["b_white"], ["b_red"], ["way_osk", "\"I've got all three.\"", "Keep the ribbon to yourself."], ["HAS", "wenna_ribbon"],
		["way_pim", "\"Who are you waiting for?\"", "\"What happened to the horse?\""], ["FLAG", "cult_served"], ["way_pim", "\"Jory isn't coming back.\""], ["b_mare"], ["way_pim", "\"Duchess is back.\""],
		["b_notes", "Write: \"Who are you all?\""], ["AWAY"], ["b_who2"]],
	"three": [["way_gunn", "\"A crow stole your eye?\""], ["CROW"], ["loot_b_nest"], ["way_gunn", "\"About your eye.\"", "\"The crow got away.\""], ["HAS", "glass_eye"]],
	"tibb": [["p_tibb", "Do you ever go outside the fence?"], ["FLAG", "g_ruin_seen", "g_mill_seen", "g_ring_seen", "b_saw_fall", "b_saw_hole"],
		["p_tibb", "There really is a castle.", "\"Yes. He asked how you were.\"", "I saw the mill that goes round by itself.", "I found where the toads have meetings.", "The hill does leak. It's a waterfall.", "\"Like a lot of people being pleased at once.\"", "There's a bridge with no river under it.", "That's your whole list."],
		["graves"], ["p_mosk", "Does anybody else need a grave?"], ["FLAG", "b_alder", "b_maud", "b_edmund"], ["p_mosk", "I buried all three."], ["HAS", "tibb_stone", "digger_gloves"], ["HASNT", "spade", "tibb_list"]]}


func tour(screen: WildScreen, plan_name: String) -> void:
	w = screen
	quests = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/quests_byways.json"))["quests"]
	while not w.play:
		await get_tree().process_frame
	if plan_name == "ground":
		_ground()
		get_tree().quit()
		return
	for s in PLANS[plan_name]:
		if s[0] == (s[0] as String).to_upper():
			await _do(s)
			continue
		want = s.slice(1)
		w.set("test_pick", _pick)
		await _free()
		await _reach(s[0])
		w.use()
		await get_tree().create_timer(0.3).timeout
		await _free()
		if not want.is_empty():
			print("QUEST FAIL %s never offered %s" % [s[0], want])
		print("STEP %s hope=%s stress=%s coin=%s" % [s, w.state["hope"], w.state["stress"], w.state["coin"]])
		_journal()
	for q in quests:
		print("QUEST %-13s %s" % [q["id"], Quests.status(q, w.state["flags"])])
	print("TOUR DONE ", plan_name, " xp=", w.state.get("xp", 0), " pack=", w.state["pack"])
	get_tree().quit()


func _do(s: Array) -> void:
	await _free()
	match s[0]:
		"FLAG":
			for f in s.slice(1):
				w.mark(f)
			await get_tree().create_timer(0.4).timeout
			_journal()
		"RELOAD":
			await _reload()
			while not w.play:
				await get_tree().process_frame
		"AWAY":
			var was := w.pos
			w.pos = w.land.settle(Vector2(1190, 30))
			await get_tree().create_timer(1.0).timeout
			w.pos = was
			await get_tree().create_timer(0.6).timeout
		"WOLVES":
			(w.state.get_or_add("encounters", {}) as Dictionary)["wolves"] = {"zone": w.zone, "lie": []}
			await get_tree().create_timer(1.0).timeout
		"CROW":
			for p in Byways.PERCHES.slice(0, -1):
				w.pos = w.land.settle(p + Vector2(0, 2.0))
				await get_tree().create_timer(4.0).timeout
			print("CROW on stake %s of %d" % [w.state.get("b_perch", 0), Byways.PERCHES.size() - 1])
			if int(w.state.get("b_perch", 0)) != Byways.PERCHES.size() - 1:
				print("QUEST FAIL the crow did not get home")
		"SEE":
			for p in [Vector2(1040, -188), Vector2(1200, -107)]:
				w.pos = w.land.settle(p)
				await get_tree().create_timer(0.8).timeout
			if not (w.flag("b_saw_fall") and w.flag("b_saw_hole")):
				print("QUEST FAIL not seen: fall %s, hole %s" % [w.flag("b_saw_fall"), w.flag("b_saw_hole")])
		"GONE":
			if w.people.has(s[1]) or w.things.any(func(t): return t["id"] == "way_" + s[1]):
				print("QUEST FAIL still there: ", s[1])
		"WEAR": w.wear(s[1])
		"HAS", "HASNT":
			for id in s.slice(1):
				if Items.has(w.state, id) != (s[0] == "HAS"):
					print("QUEST FAIL %s %s" % [s[0], id])
			if s[0] == "HASNT" and s.slice(1).any(func(id): return id in w.state.get("worn", {}).values()):
				print("QUEST FAIL still worn")
	print("DID ", s)


## Can one walk from the road to within reach of every find and everybody?
func _ground() -> void:
	const STEP := 0.6
	var org := w.land.settle(w.pos)
	var ok := {Vector2i.ZERO: true}
	var todo := [Vector2i.ZERO]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = c + d
			if ok.has(q):
				continue
			var p := org + Vector2(q) * STEP
			ok[q] = w.land.settle(p).distance_to(p) < 0.04
			if ok[q]:
				todo.append(q)
	for t in w.things:
		if not (t["id"].begins_with("b_") or t["id"].begins_with("way_") or t["id"] == "loot_b_nest"):
			continue
		var at := Vector2(t["at"].x, t["at"].z)
		var best := 1e9
		var m := Vector2i(((at - org) / STEP).round())
		for x in range(-9, 10):
			for y in range(-9, 10):
				if ok.get(m + Vector2i(x, y), false):
					best = minf(best, (org + Vector2(m + Vector2i(x, y)) * STEP).distance_to(at))
		var by := w.land.call("road_d", at) as float
		print("%s %-13s at (%.1f, %.1f) feet get to %.2f m, use from %.1f, road %.0f m, height %.1f, level %d" % ["OK  " if best < float(t["r"]) - 0.4 else "QUEST FAIL", t["id"], at.x, at.y, best, t["r"], by, w.land.height(at.x, at.y), w.area_level(at)])
	print("GROUND DONE, %d places" % ok.size())
