extends "res://tools/harrow_tour.gd"
## Levels, XP and the encounters on the road; "whole" plays the entire game and takes every level on the way.
## godot --headless --fixed-fps 30 -- --test --speed=8 --film=/tmp/f --count=99999 --open=greatwood --params='{"levels":"road","state":{"zone":"greatwood",...}}'

const SPOT := Vector2(930, 78)
var _xp := -1


## Whenever nothing else goes on, a waiting level is taken with the first choices there are.
func _free() -> void:
	await super()
	if not is_instance_valid(w):
		return
	if int(w.state["xp"]) != _xp:
		_xp = int(w.state["xp"])
		print("XP %d level %d in %s" % [_xp, Levels.of(w.hero_c), w.zone])
	if w.play and Levels.waiting(w.hero_c, w.state):
		w.level_up()
		while w.panel is LevelMenu:      # the next one opens by itself
			_choose(w.panel)


func _choose(m: LevelMenu) -> void:
	var to := m.level
	for o in Levels.data()["advancements"]:
		if m.picks.size() < 2 and m.able(o) and o["id"] != "card":
			m.toggle(o)
	if "traits" in m.picks:
		for id in m._free_traits().slice(0, 2):
			m.toggle_trait(id)
	if m.missing() != "":
		m.toggle_card(m.offer[0])
	see(m.missing() == "", "level %d is chosen: %s %s %s" % [to, m.picks, m.traits, m.cards])
	m.take()
	see(Levels.of(w.hero_c) == to and int(w.state["level"]) == to, "level %d holds, hp %d of %d, thresholds %s" % [to, w.state["hp"], w.stats["hp"], w.stats["thr"]])


## Saves, and goes on from that save on a screen of its own.
func _again() -> void:
	w.save_now("Manual Save")
	var old := w
	Game.resume(JSON.parse_string(JSON.stringify(Game.saves[0])))
	await _screen(old)


func _screen(old: WildScreen) -> void:
	while not is_instance_valid(Game.main.current) or not Game.main.current is WildScreen or Game.main.current == old or not Game.main.current.play:
		await get_tree().process_frame
	w = Game.main.current
	w.set("test_pick", _pick)


## An encounter, tried until it is won.
func _meet(id: String, level: int) -> void:
	for i in 6:
		var now := w
		var over := {"how": ""}
		var go := func():
			over["how"] = await now.start_encounter(id, now.pos + Vector2(sin(now.cam_yaw), cos(now.cam_yaw)) * 6.0, level)
		go.call()
		while is_instance_valid(now) and over["how"] == "":
			await get_tree().process_frame
		if over["how"] == "won":
			see(w.encounter_done(id) and w.play and not w.busy, "%s is over after %d tries, hp %d" % [id, i + 1, w.state["hp"]])
			return
		await _screen(null)
		see(not w.encounter_done(id), "%s was lost and is still to come" % id)
		await _free()
	fail("%s cannot be won" % id)


## All four, one after another, with a save after each.
func road() -> void:
	var n := 0
	for q in [["wolves", 1], ["bandits_road_1", 2], ["small_wendigo", 2], ["bandits_road_2", 3]]:
		await _free()
		w.pos = w.land.settle(SPOT + Vector2(0, 14.0 * n))
		n += 1
		await get_tree().create_timer(0.3).timeout
		await _meet(q[0], q[1])
		var lie: Array = w.state["encounters"][q[0]]["lie"]
		var loot: String = "loot_" + String(Encounters.info(q[0])["loot"])
		var xp := int(w.state["xp"])
		await _again()
		see(w.encounter_done(q[0]) and int(w.state["xp"]) == xp and w.state["encounters"][q[0]]["lie"].size() == lie.size(), "%s kept: %d lie there, xp %d" % [q[0], lie.size(), xp])
		see(w.things.any(func(t): return t["id"] == loot), "there is something to search: %s" % loot)
		await ask(loot, [])
		await _free()
		Party.after_fight(w)
		w.state["hp"] = w.stats["hp"]
	print("      pack ", w.state["pack"], " coin ", w.state["coin"], " xp ", w.state["xp"])


## A lost fight gives nothing and takes nothing.
func lost() -> void:
	await _free()
	var xp := int(w.state["xp"])
	var level := Levels.of(w.hero_c)
	var old := w
	w.start_encounter("bandits_road_2", w.pos + Vector2(sin(w.cam_yaw), cos(w.cam_yaw)) * 6.0, 3)
	while w.fight == null or not w.fight.on or w.fight.rounds < 1:
		await get_tree().process_frame
	w.fight.wound(w.fight.foes[1], 99, 99)
	while is_instance_valid(old) and not old.fight.over:
		for a in old.fight.allies:
			if not a.down:
				old.fight.hurt(a, 99)
		await get_tree().process_frame
	await _screen(old)
	see(int(w.state["xp"]) == xp and Levels.of(w.hero_c) == level, "after a lost fight: xp %d, level %d" % [w.state["xp"], Levels.of(w.hero_c)])
	see(not w.encounter_done("bandits_road_2") and w.fight == null, "it can come again")
	await _meet("bandits_road_2", 1)


## A game from before there was XP: what is done is paid once, and the companions grow along.
func old_save() -> void:
	see(int(w.state["xp"]) > 0, "an old game starts with %d XP" % w.state["xp"])
	var ids := Party.active(w.state)
	var was := ids.map(func(id): return Party.stats(w.state, id)["hp"])
	await _free()
	see(Levels.of(w.hero_c) == Levels.reached(int(w.state["xp"])), "level %d" % Levels.of(w.hero_c))
	for i in ids.size():
		var s := Party.stats(w.state, ids[i])
		print("      %s hp %d -> %d thresholds %s cards %s" % [ids[i], was[i], s["hp"], s["thr"], Levels.cards(Party.grown(w.state, ids[i]))])
	var xp := int(w.state["xp"])
	await _again()
	see(int(w.state["xp"]) == xp and Levels.of(w.hero_c) == int(w.state["level"]), "saved and loaded: xp %d level %d" % [w.state["xp"], w.state["level"]])
	w.give_xp(9999, "Everything")
	await _free()
	see(int(w.state["xp"]) == Levels.needed(Levels.top()) and Levels.of(w.hero_c) == Levels.top(), "no further than level %d with %d XP" % [Levels.of(w.hero_c), w.state["xp"]])
	w.level_up()
	see(not w.panel is LevelMenu, "nothing left to choose")
