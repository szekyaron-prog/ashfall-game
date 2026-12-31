class_name Fight
extends RefCounted
## A fight by turns, with any number on each side. Nobody moves outside their own turn.
##
##   fight = Fight.new(); fight.setup(self)
##   fight.arena = Vector2(x, z); fight.radius = 9.0        # where feet may go; land.settle() counts too
##   fight.foe("cultist", actor, {"name": "Brother Ash"})    # an entry of assets/data/foes.json, and changes to it
##                                                           # set arena first: its area decides the level ("level" in the changes overrules it)
##   var won: bool = await fight.begin()
##
## A turn is TURN seconds long. Walking uses them up, PACE metres to a second, and so does everything
## else one does: whoever walks far does less. The player's side is Ally (the player and the companions,
## see party.gd). Friends who come one after the other in the order share their turn: the player goes back
## and forth between them. From the first turn on the fight is seen from above (tactics.gd), whichever view
## the player walks about in. Attacks are rolled unseen with Daggerheart dice; only the number shows.
## What is on the screen is in fight_hud.gd.

const TURN := 6.0
const PACE := 2.0            # metres walked in one second of a turn
const STRIKE := 3.0          # what a blow costs
const HOPE_TIME := 3.0       # what a success with Hope gives back, once a turn
const CELL := 0.4
const MELEE := 1.15          # from the edge of the other to striking distance
const RANGES := {"melee": 0.0, "very close": 3.2, "close": 9.0, "far": 30.0, "very far": 60.0}

static var cards := {}
static var foe_data := {}
static var by_itself := true   # in tests: turns play themselves

var w: WildScreen
var arena := Vector2.ZERO
var radius := 9.0
var back := []                # x, z, yaw: where the player stands after losing (else where they stood)
var foes: Array[Foe] = []
var allies: Array[Ally] = []
var you: Ally
var order: Array[Fighter] = []
var cur: Fighter              # whose turn it is
var eyes: Ally                # whose numbers the screen works with
var group: Array = []         # those of the party whose turn it is now
var prey: Ally                # who an enemy is going for
var staged := false           # the turns have begun: from now on it is seen from above
var _wanted: Ally             # the player would rather go on with this one
var aim: Foe                  # who the party's fighter is after
var on := false
var over := false
var won := false
var choosing := false         # it is the player's to decide and nothing is playing
var done := false             # the turn has been ended
var left := 0.0               # seconds of the turn still to use
var rounds := 0
var fear := 0
var before := {}              # the player's state when the fight began, for another try
var zones := []               # places that are about to be hit: {at, r, words}
var party_first := false
var armed := ""               # a move chosen from above that waits for its target
var top: Tactics
var bar: FightHud
var _land := {}               # cells the ground leaves free
var _grid := AStarGrid2D.new()
var _put := []                # cells closed for people
var _friends := {}            # cells where friends stand: one can pass, but not stop there
var _ways := {}               # Fighter -> way for the one whose turn it is
var _stir := 0                # goes up whenever somebody has moved


func setup(screen: WildScreen) -> void:
	w = screen


static func card(id: String) -> Dictionary:
	if cards.is_empty():
		cards = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/cards.json"))
	return cards.get(id, {})


func foe(id: String, actor: Actor, changes: Dictionary = {}) -> Foe:
	if foe_data.is_empty():
		foe_data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/foes.json"))
	var n := Foe.new()
	n.id = id
	var level := int(changes.get("level", w.area_level(arena)))
	var entry: Dictionary = (foe_data.get(id, {}) as Dictionary).duplicate()
	n.setup(self, Levels.foe(entry, level).merged(changes, true))
	n.take(actor)
	foes.append(n)
	return n


## The same for a beast that comes with others.
func pack(id: String, b: Beast, changes: Dictionary = {}) -> BeastFoe:
	if foe_data.is_empty():
		foe_data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/foes.json"))
	var n := BeastFoe.new()
	n.id = id
	n.setup(self, Levels.foe(foe_data[id], int(changes.get("level", w.area_level(arena)))).merged(changes, true))
	n.take_beast(b)
	foes.append(n)
	return n


## The camera is up, the mouse is free.
func from_above() -> bool:
	return on and staged and top.on


func alive() -> Array:
	return foes.filter(func(x): return not x.down)


func standing() -> Array:
	return allies.filter(func(x): return not x.down)


func ground(p: Vector2, up: float = 0.0) -> Vector3:
	return Vector3(p.x, w.land.height(p.x, p.y) + up, p.y)


# ---------------- dice, unseen ----------------
static func dmg_roll(spec: String, crit: bool = false) -> int:
	var s := spec.get_slice(" ", 0)
	var plus := int(s.get_slice("+", 1)) if "+" in s else (-int(s.get_slice("-", 1)) if "-" in s else 0)
	var die := s.get_slice("+", 0).get_slice("-", 0)
	if not "d" in die:
		return int(die) + plus
	var n := maxi(1, int(die.get_slice("d", 0)))
	var sides := int(die.get_slice("d", 1))
	var t := plus
	for i in n:
		t += randi_range(1, sides)
	return t + (n * sides if crit else 0)


static func marks(dmg: int, t: Array) -> int:
	return 0 if dmg <= 0 else (1 if dmg < int(t[0]) else (2 if dmg < int(t[1]) else 3))


func path_mod(gentle: int, hard: int, usual: int = 0) -> int:
	return {"Wayfarer": gentle, "Merciless": hard}.get(w.path_name, usual)


# ---------------- beginning ----------------
## Plays the whole fight. Returns true once it is won; a lost one loads the state from before it.
func begin() -> bool:
	open()
	await intro()
	await rounds_go()
	return won


func open() -> void:
	on = true
	over = false
	before = w.state.duplicate(true)
	before["pos"] = [w.pos.x, w.pos.y] if back.is_empty() else [back[0], back[1]]
	before["yaw"] = w.yaw_t if back.size() < 3 else back[2]
	before["hp"] = maxi(int(before["hp"]), ceili(float(w.stats["hp"]) * 0.67))  # a retry is never hopeless
	w.play = false
	w.vel = Vector2.ZERO
	w.tutorial = ""
	w.set_objective("")
	fear += int(w.state.get("fear", 0))
	w.state["fear"] = 0
	you = Ally.new()
	you.you = true
	you.id = "you"
	you.title = w.hero_c.get("name", "") if w.hero_c.get("name", "") != "" else "You"
	you.c = w.hero_c
	you.state = w.state
	you.rec = w.state
	you.stats = w.stats
	you.at = w.pos
	allies = [you]
	for id in Party.active(w.state):
		var a := Ally.new()
		var sheet := Party.sheet(id)
		a.id = id
		a.c = Party.grown(w.state, id).merged(Party.look(w.state, id), true)
		a.title = Party.called(id)
		a.rec = Party.record(w.state, id)
		a.state = a.rec
		a.stats = Party.stats(w.state, id)
		a.cards = sheet.get("cards", []).duplicate()
		var there = w.get("mates")
		if there is Dictionary and is_instance_valid(there.get(id)):
			a.doll = there[id]
			a.at = Vector2(a.doll.global_position.x, a.doll.global_position.z)
		else:
			a.at = w.pos + Vector2(-0.9 if allies.size() % 2 == 1 else 0.9, 0.8 * allies.size()).rotated(-w.cam_yaw)
		if a.health() > 0:
			allies.append(a)
	var boons: Dictionary = w.state.get("boons", {})
	for a in allies:
		a.f = self
		a.w = w
		a.party = true
		a.quick = Game.trait_mod(a.c, "agility")
		a.eva_bonus = int(boons.get("evasion", 0))
		a.atk_bonus = int(boons.get("attack", 0))
		a.dmg_bonus = int(boons.get("damage", 0))
		_body(a)
		if a.cards.is_empty():
			var cls = a.stats["cls"]
			var known: Array = cls["domains"] if cls else []
			card("")
			for k in cards:
				if cards[k] is Dictionary and int(cards[k].get("level", 1)) == 1 and cards[k].get("domain", "-") in known and (cards[k].get("roll", "") != "spell" or a.stats["sub"] and a.stats["sub"].get("spell")):
					a.cards.append(k)
		a.cards.append_array(Levels.cards(a.c))
	eyes = you
	top = Tactics.new(self)
	bar = FightHud.new(self)
	w.narr_y = 822.0     # above the bar
	_survey()
	for a in allies:
		if a != you:
			a.place(nearest(a.at, a))


## The figure everyone sees. That of the player is the one outlook.gd walks about with.
func _body(a: Ally) -> void:
	if a.you:
		a.doll = w.outlook.figure()
		a.doll.set_weapons([a.state["weapon"]] if a.state["weapon"] != "" else [])
	elif a.doll == null:
		a.doll = Actor.create(a.c, [a.state["weapon"]] if a.state["weapon"] != "" else [])
		w.land.add_child(a.doll)
		w._dusk(a.doll)
	elif a.state["weapon"] != "":
		a.doll.set_weapons([a.state["weapon"]])
	a.doll.ground = w.land.height
	a.doll._walk_to = null
	a.doll.behave("")
	a.doll.pose("stand", 0.3)
	a.doll.facing = w.cam_yaw
	a.doll.rotation.y = w.cam_yaw
	a.place(a.at)
	a.doll.anim(a.stance())


## Before the first turn. Fights with a story of their own have their own.
func intro() -> void:
	Sfx.scene({"heartbeat": -16.0}, 1.0)
	aim = nearest_of(foes, you.at)
	for n in foes:
		n.ready_stance()
		n.look(you.at)
	w.shake = 0.3
	Music.play("music_battle", 0.1)
	w.ready_weapon()
	line_up(you.at, aim.at)
	await w.wait(1.3)


## The companions come up to either side of the player, facing what is there.
func line_up(p: Vector2, ahead: Vector2) -> void:
	var side := (ahead - p).normalized().orthogonal()
	for i in range(1, allies.size()):
		var q := p + side * (1.5 * (1 if i % 2 == 1 else -1) * ceili(i / 2.0))
		allies[i].walk(way_from(allies[i], q), 2.6)


## Until everyone stands still, also those a blow has thrown back.
func at_rest() -> void:
	var t := 0.0
	while t < 4.0 and (allies + foes).any(func(x): return x.walking > 0):
		await w.tick
		t += w.get_process_delta_time()


## Up goes the camera, and from here on nobody moves but the one whose turn it is.
func take_places() -> void:
	await at_rest()
	you.place(w.pos)
	you.doll.facing = w.cam_yaw
	you.doll.anim(you.stance())
	staged = true
	top.enter()
	await w.until(func(): return top.cam.k >= 1.0)


func rounds_go() -> void:
	for x: Fighter in allies + foes:
		x.set_meta("turn", randi_range(1, 20) + x.quick + (100 if party_first and x.party else 0))
	order.assign(allies + foes)
	order.sort_custom(func(a, b): return int(a.get_meta("turn")) > int(b.get_meta("turn")))
	await take_places()
	while not over:
		rounds += 1
		var i := 0
		while i < order.size() and not over:
			var x := order[i]
			i += 1
			if x.down:
				continue
			if x.party:
				group = [x]
				while i < order.size() and (order[i].party or order[i].down):
					if not order[i].down:
						group.append(order[i])
					i += 1
				await _party_turn()
				group = []
				continue
			cur = x
			_moved()
			await _foe_turn(x)
			await at_rest()
			prey = null
			x.tick_conds()
	# the last blow may still be falling
	await w.until(func(): return not on)


# ---------------- the player's side ----------------
## The turn of one, or of several who come one after the other and share it.
func _party_turn() -> void:
	for u: Ally in group:
		u.time_left = TURN
		u.finished = false
		u.bonus_had = false
		u.stride_free = 0.0
	while not over:
		var open := group.filter(func(u): return not u.finished and not u.down)
		if open.is_empty():
			return
		var u: Ally = _wanted if _wanted in open else open[0]
		_wanted = null
		await _ally_turn(u)
		if u.finished:
			u.tick_conds()


## Can the player go on with this one now?
func can_take(a: Ally) -> bool:
	return choosing and a in group and a != cur and not a.finished and not a.down


## Goes on with somebody else who shares the turn. What the first one has left stays theirs.
func take(a: Ally) -> void:
	if can_take(a):
		_wanted = a
		armed = ""
		choosing = false


func _ally_turn(u: Ally) -> void:
	cur = u
	_moved()
	left = u.time_left
	done = false
	armed = ""
	if u.has("dazed"):
		u.finished = true
		w.add_float("Dazed", "loses the turn", u.head() + Vector3(0, 0.5, 0), UI.BONE_DIM, 40)
		await w.wait(1.2)
		return
	if aim == null or aim.down:
		aim = nearest_of(alive(), u.at)
	see_through(u)
	choosing = true
	if Game.testing and by_itself:
		_auto_turn(u)
	await w.until(func(): return done or over or _wanted != null)
	choosing = false
	u.time_left = left
	u.finished = done


## Everything the one whose turn it is could do: {id, name, text, meta, time, cost, group, icon, on, range, ready, why}
func moves() -> Array:
	var u := cur as Ally
	if u == null:
		return []
	var out := []
	var wp := u.weapon()
	var tr := String(wp["trait"])
	out.append(_move("strike", {"name": "Shoot" if u.far_weapon() else "Strike", "text": "%s with the %s, %s %s." % ["An attack", String(wp["name"]).to_lower(), tr, UI.fmt(Game.trait_mod(u.c, tr.to_lower()) + u.atk_bonus)],
		"roll": "weapon", "damage": "weapon", "time": STRIKE, "on": "foe", "range": String(wp["range"]).to_lower(), "group": "act", "pic": u.state["weapon"], "icon": "strike"}))
	var cls = u.stats["cls"]
	if cls:
		out.append(_move("power", {"name": cls["hope"][0], "text": POWERS.get(cls["id"], cls["hope"][1]), "time": 0.0, "cost": {"hope": 3}, "on": "self", "group": "act", "icon": "hope", "no": "Already in effect" if u.powered else ""}))
	out.append(_move("left", {"name": "Slip left", "text": "Round it to the left, facing it all the while.", "time": 0.0, "on": "side", "group": "act", "icon": "left"}))
	out.append(_move("right", {"name": "Slip right", "text": "Round it to the right, facing it all the while.", "time": 0.0, "on": "side", "group": "act", "icon": "right"}))
	out.append(_move("steady", {"name": "Steady", "text": "One slow breath. Clears a Stress, and your eyes.", "time": 1.0, "on": "self", "group": "act", "icon": "steady", "no": "" if int(u.state["stress"]) > 0 or u.blind else "You are steady"}))
	if allies.size() > 1:
		out.append(_move("raise", {"name": "Help up", "text": "Pulls a fallen friend to their feet, with 1 Hit Point.", "time": 2.0, "on": "fallen", "range": "melee", "group": "act", "icon": "help", "no": "" if allies.any(func(a): return a.down) else "Nobody is down"}))
	for id in u.cards:
		if not card(id).is_empty():
			out.append(_move(id, card(id).merged({"group": "card"})))
	for h in Items.held(u.state, "supply"):
		var o := Items.info(h[0])
		var m := {"name": o["name"], "text": o["text"], "effect": Items.effect(h[0]), "time": 1.0, "on": "self", "group": "item", "pic": h[0], "count": h[1]}
		if h[0] == "oil":
			m.merge({"on": "foe", "range": "close", "roll": "finesse", "time": 2.0}, true)
		elif o.has("card"):
			m = card(o["card"]).merged({"group": "item", "pic": h[0], "count": h[1]})
		elif not w.helps(h[0]):
			m["no"] = "Would do nothing now"
		out.append(_move("item:" + h[0], m))
	return out


const POWERS := {
	"bard": "Spend 3 Hope: everyone finds the enemy 2 easier to hit for the rest of the fight.",
	"druid": "Spend 3 Hope: +1 to attack rolls and +2 damage for the rest of the fight.",
	"guardian": "Spend 3 Hope: clears 2 Armor Slots, or softens the next two hits if you wear no armor.",
	"ranger": "Spend 3 Hope: your next hit marks 1 more Hit Point.",
	"rogue": "Spend 3 Hope: +2 Evasion until you are hit.",
	"seraph": "Spend 3 Hope: clears a Hit Point on whoever of you is hurt the most.",
	"sorcerer": "Spend 3 Hope: roll the damage of your next spell twice and keep the better one.",
	"warrior": "Spend 3 Hope: +1 to attack rolls for the rest of the fight.",
	"wizard": "Spend 3 Hope: the next enemy that would hit you has to roll again."}


func _move(id: String, o: Dictionary) -> Dictionary:
	var u := cur as Ally
	var m := o.duplicate()
	m["id"] = id
	var why := ""
	var cost: Dictionary = o.get("cost", {})
	if o.get("no", "") != "":
		why = o["no"]
	elif float(o.get("time", 0.0)) > left + 0.01:
		why = "Not enough time left"
	elif int(cost.get("hope", 0)) > int(u.state["hope"]):
		why = "Needs %d Hope" % cost["hope"]
	elif int(u.state["stress"]) + int(cost.get("stress", 0)) > int(u.stats["stress"]):
		why = "No room for more Stress"
	elif int(cost.get("hp", 0)) >= u.health() and cost.has("hp"):
		why = "It would kill you"
	elif o.has("uses") and int(u.used.get(id, 0)) >= int(o["uses"]):
		why = "Used up in this fight"
	elif o["on"] == "side" and (u.has("restrained") or left < 0.5 and u.stride_free < 1.0):
		why = "You are held fast" if u.has("restrained") else "Not enough time left"
	elif o["on"] == "around" and not alive().any(func(n): return in_range(u, n, m)):
		why = "Nobody is that near"
	elif o["on"] == "foe" and aim:
		why = why_not(m, aim)
	m["ready"] = choosing and why == ""
	m["why"] = why
	return m


## What stands in the way of using a move on somebody; "" when nothing does.
func why_not(m: Dictionary, t: Fighter) -> String:
	var u := cur as Ally
	if in_range(u, t, m):
		return ""
	if u.has("restrained"):
		return "Out of reach, and you are held fast"
	var way := way_to(t, m)
	if way.is_empty():
		return "No way to get there"
	return "" if walk_time(length(u.at, way)) + float(m["time"]) <= left + 0.01 else "Too far away for what is left of your turn"


func in_range(u: Fighter, t: Fighter, m: Dictionary) -> bool:
	if u == t:
		return true
	var far: float = float(m["area"]) if m.has("area") else maxf(MELEE + 0.25, RANGES.get(m.get("range", "melee"), 0.0))
	return u.at.distance_to(t.at) - t.size - u.size <= far


## Seconds a walk costs the one whose turn it is.
func walk_time(metres: float) -> float:
	return maxf(0.0, metres - (cur as Ally).stride_free) / PACE


func range_left() -> float:
	var u := cur as Ally
	return 0.0 if u == null or u.has("restrained") else left * PACE + u.stride_free


func _spend_walk(metres: float) -> void:
	var u := cur as Ally
	left = maxf(0.0, left - walk_time(metres))
	u.stride_free = maxf(0.0, u.stride_free - metres)


## Does a move. target: for those that need one; else the enemy looked at, or oneself.
func act(id: String, target: Fighter = null) -> void:
	if not choosing:
		return
	var m := {}
	for x in moves():
		if x["id"] == id:
			m = x
	if m.is_empty():
		return
	var u := cur as Ally
	if target is Foe and m["on"] == "foe":
		aim = target
		m["why"] = _move(id, m)["why"]
	if m["why"] != "":
		w.note(m["why"])
		return
	if target == null:
		match m["on"]:
			"foe": target = aim
			"fallen":
				target = nearest_of(allies.filter(func(a): return a.down), u.at)
			"ally": target = u
	if target and m["on"] in ["ally", "fallen"] and why_not(m, target) != "":
		w.note(why_not(m, target))
		return
	choosing = false
	armed = ""
	for k in m.get("cost", {}):
		match k:
			"hope": u.state["hope"] = int(u.state["hope"]) - int(m["cost"][k])
			"stress": u.state["stress"] = int(u.state["stress"]) + int(m["cost"][k])
			"hp": u.state["hp"] = int(u.state["hp"]) - int(m["cost"][k])
	u.used[id] = int(u.used.get(id, 0)) + 1
	if target and target != u and not in_range(u, target, m):
		var way := way_to(target, m)
		_spend_walk(length(u.at, way))
		await u.walk(way)
		_moved()
	left = maxf(0.0, left - float(m["time"]))
	if target and target != u:
		u.look(target.at)
	match id:
		"power": _power(u)
		"left", "right": await _slip(u, id)
		"steady":
			u.state["stress"] = maxi(0, int(u.state["stress"]) - 1)
			u.blind = false
			Sfx.play("gasp", -12.0, 0.8)
			w.note("Steadier")
		"raise":
			await _touch(u)
			Sfx.play("gasp", -6.0)
			await (target as Ally).rise()
		"item:draught":
			w.drink()
			await w.wait(0.4)
		"item:oil": await _oil(u, target)
		_:
			if id.begins_with("item:") and not m.has("fx"):
				w.consume(id.trim_prefix("item:"))
				await w.wait(0.4)
			else:
				if id.begins_with("item:"):
					Items.gain(u.state, id.trim_prefix("item:"), -1)
				await _use(u, m, target)
	await at_rest()
	if over:
		return
	_moved()
	if aim == null or aim.down:
		aim = nearest_of(alive(), u.at)
	choosing = true
	if int(Game.settings["autoEnd"]) == 1 and left < 0.5 and not moves().any(func(x): return x["ready"]):
		end_turn()


func end_turn() -> void:
	if choosing:
		choosing = false
		done = true


## Walks to a spot clicked from above.
func go_there(p: Vector2) -> void:
	var u := cur as Ally
	if not choosing or u == null or u.has("restrained"):
		return
	var way := reach(u, way_from(u, p), range_left())
	if way.is_empty():
		return
	choosing = false
	_spend_walk(length(u.at, way))
	await u.walk(way)
	_moved()
	choosing = not over


func _slip(u: Ally, side: String) -> void:
	var d := u.at - aim.at
	var step := minf(3.4, range_left())
	var a := (step / maxf(2.0, d.length())) * (1.0 if side == "left" else -1.0)
	var way := reach(u, way_from(u, aim.at + d.rotated(a)), range_left())
	Sfx.play("step_stone2", -6.0)
	_spend_walk(length(u.at, way))
	await u.walk(way, 3.9)


## The hidden attack roll of someone in the party. n: against whom.
func attack_roll(u: Ally, n: Foe, trait_id: String, more: int = 0) -> Dictionary:
	var adv := more + (1 if n.has("vulnerable") else 0) - (1 if u.blind else 0)
	u.blind = false
	var r := WorldScreen.throw_values(Game.trait_mod(u.c, trait_id) + u.atk_bonus, n.difficulty(), adv)
	if r["crit"]:
		u.state["stress"] = maxi(0, int(u.state["stress"]) - 1)
	if r["hope"]:
		u.state["hope"] = mini(6, int(u.state["hope"]) + 1)
	else:
		fear = mini(12, fear + 1)
	return r


func show_roll(r: Dictionary, n: Foe, miss_word: String = "Miss") -> void:
	var word := "Critical" if r["crit"] else ("Hit" if r["ok"] else miss_word)
	w.add_float(str(r["total"]), "%s, with %s" % [word, "Hope" if r["hope"] else "Fear"], n.head() + Vector3(0, 0.75, 0), UI.GOLD if r["crit"] else (WorldScreen.BOLD_OK if r["ok"] else UI.BONE_DIM), 52)


func _with_hope(u: Ally, r: Dictionary) -> void:
	if r["ok"] and r["hope"] and not u.bonus_had and not alive().is_empty():
		u.bonus_had = true
		left = minf(TURN, left + HOPE_TIME)
		w.note("Hope holds. You have time for more.")


## A strike, a card or a scroll.
func _use(u: Ally, m: Dictionary, target: Fighter) -> void:
	var struck: Array = []
	match m["on"]:
		"foe": struck = [target]
		"around": struck = alive().filter(func(n): return in_range(u, n, m))
		"field": struck = alive()
	var does: Dictionary = m.get("does", {})
	if not m.has("roll"):      # nothing to roll: it helps
		await _gesture(u)
		_help(u, target if target else u, does, m)
		await w.wait(0.7)
		return
	var trait_id: String = u.spell_trait() if m["roll"] == "spell" else String(u.weapon()["trait"]).to_lower()
	var weapon_dice: bool = m.get("damage", "") == "weapon"
	var first: Dictionary = attack_roll(u, struck[0], trait_id, int(m.get("adv", 0)))
	var rolls := []
	for n: Foe in struck:       # one throw against everybody's own Difficulty
		var r := first.duplicate()
		r["ok"] = r["crit"] or int(r["total"]) >= n.difficulty()
		rolls.append(r)
	var by_hand: bool = weapon_dice and not u.far_weapon()
	if by_hand:
		if not first["ok"]:
			struck[0].dodge()
		await _blow(u)
	else:
		var fx: String = "arrow" if weapon_dice and u.state["weapon"] == "shortbow" else m.get("fx", "spark")
		await _throw(u, struck, rolls, fx, m["on"])
	for i in struck.size():
		var n: Foe = struck[i]
		var r: Dictionary = rolls[i]
		show_roll(r, n)
		if not r["ok"]:
			if not by_hand:
				n.dodge()
			if by_hand and i == 0:
				Sfx.play("hit_wood", -10.0, 0.7)
				w.shake = 0.2
			continue
		if m.has("damage"):
			var spec := damage_of(u, m)
			var dmg := dmg_roll(spec, r["crit"]) + u.dmg_bonus
			if u.volatile and not weapon_dice:
				dmg = maxi(dmg, dmg_roll(spec, r["crit"]) + u.dmg_bonus)
			var k := marks(dmg, n.thr) + (1 if u.follow_up else 0)
			if by_hand:
				Sfx.play("hit_flesh", 0.0)
				w.shake = 0.55
			wound(n, k, dmg)
		if not n.down:
			_afflict(n, does, u)
	if rolls.any(func(r): return r["ok"]):
		u.follow_up = false
		if not weapon_dice:
			u.volatile = false
	await w.wait(0.75)
	_with_hope(u, first)


## The dice of a move with everything in them. Proficiency adds dice to weapons and cards, not to scrolls.
func damage_of(u: Ally, m: Dictionary) -> String:
	var by_weapon: bool = m["damage"] == "weapon"
	var s := String(u.weapon()["damage"] if by_weapon else m["damage"]).get_slice(" ", 0)
	if by_weapon or m.has("domain"):
		s = Levels.dice(s, u.c)
	var plus := int(m.get("plus", 0)) + (int(s.get_slice("+", 1)) if "+" in s else 0)
	return s.get_slice("+", 0) + ("+%d" % plus if plus > 0 else "")


func _afflict(n: Foe, does: Dictionary, u: Ally) -> void:
	var words := {"vulnerable": "Vulnerable", "restrained": "Held fast", "dazed": "Dazed", "spellbound": "Sees only %s" % ("you" if u == you else u.title)}
	for k in words:
		if does.has(k):
			n.conds[k] = int(does[k])
			if k == "spellbound":
				n.bound_to = u
			w.add_float(words[k], "", n.chest() + Vector3(0, -0.2, 0), Color8(186, 110, 206), 34)
	if does.has("push"):
		n.thrown(u.at, float(does["push"]))


func _help(u: Ally, t: Ally, does: Dictionary, m: Dictionary) -> void:
	Sfx.play("success", -10.0)
	if does.has("heal"):
		var n := mini(dmg_roll(String(does["heal"])), t.health_max() - t.health())
		t.state["hp"] = t.health() + n
		w.add_float("+%d" % n, "Hit Points", t.head() + Vector3(0, 0.4, 0), WorldScreen.BOLD_OK, 48)
	if does.has("calm"):
		t.state["stress"] = maxi(0, int(t.state["stress"]) - int(does["calm"]))
	if does.has("hope"):
		t.state["hope"] = mini(6, int(t.state["hope"]) + int(does["hope"]))
	if does.has("evasion"):
		t.eva_once += int(does["evasion"])
	if does.has("brace"):
		t.brace += int(does["brace"])
	if does.has("stride"):
		u.stride_free += float(does["stride"])
	if not does.has("heal"):
		w.note(m["name"])


func _power(u: Ally) -> void:
	Sfx.play("success", -10.0)
	w.note(u.stats["cls"]["hope"][0])
	match String(u.stats["cls"]["id"]):
		"bard":
			for n in foes:
				n.diff -= 2
			u.powered = true
		"druid":
			u.atk_bonus += 1
			u.dmg_bonus += 2
			u.powered = true
		"guardian":
			if int(u.stats["score"]) > 0:
				u.state["armor"] = mini(int(u.stats["score"]), int(u.state["armor"]) + 2)
			else:
				u.brace = 2
		"ranger": u.follow_up = true
		"rogue": u.eva_once = 2
		"seraph":
			var t: Ally = standing().reduce(func(a, b): return a if a.health_max() - a.health() >= b.health_max() - b.health() else b)
			_help(u, t, {"heal": "1"}, {"name": ""})
		"sorcerer": u.volatile = true
		"warrior":
			u.atk_bonus += 1
			u.powered = true
		"wizard": u.not_this = true


# ---------------- how it looks ----------------
## One blow with what is in the hand. Returns when it lands.
func _blow(u: Ally) -> void:
	u.doll.hero.play("Attack")
	await w.wait(0.42)
	Sfx.play("swing", -5.0, 0.95)
	await w.wait(0.08)


func _touch(u: Ally) -> void:
	u.doll.hero.play("Interact")
	await w.wait(0.7)


func _gesture(u: Ally) -> void:
	u.doll.hero.play("Cast")
	await w.wait(0.6)


const FX := {     # colour, how fast, sound, its pitch
	"chaos": [Color(0.75, 0.3, 1.0), 0.32, "thunder", 1.6], "spark": [Color(0.45, 0.75, 1.0), 0.32, "thunder", 1.8], "frost": [Color(0.6, 0.9, 1.0), 0.26, "hit_wood", 1.7],
	"light": [Color(1.0, 0.86, 0.5), 0.28, "success", 1.4], "thorn": [Color(0.4, 0.75, 0.25), 0.4, "rope_cut", 0.7], "shadow": [Color(0.5, 0.15, 0.6), 0.34, "swing", 0.6],
	"force": [Color(0.7, 0.8, 1.0), 0.2, "crash", 1.4], "charm": [Color(1.0, 0.45, 0.6), 0.45, "vision_voice", 1.6], "fire": [Color(1.0, 0.45, 0.12), 0.4, "crash", 1.2], "arrow": [Color(0.5, 0.4, 0.3), 0.22, "swing", 1.8],
	"blade": [Color(0.9, 0.9, 0.95), 0.2, "swing", 1.0]}


## Light gathers in the hand and flies to each of them; an arrow is drawn and let go.
func _throw(u: Ally, at_whom: Array, rolls: Array, fx: String, how: String) -> void:
	var look: Array = FX.get(fx, FX["spark"])
	var arrow := fx == "arrow"
	u.doll.hero.play("Attack" if arrow else "Cast")
	var held: Node3D = null if arrow else _orb(u.doll.bone_point("LeftHand"), look[0], 0.07)
	Sfx.play("rope_cut" if arrow else "vision_voice", -12.0 if arrow else -9.0, 0.5 if arrow else 1.6)
	var t := 0.0
	while t < 0.75:
		await w.tick
		t += w.get_process_delta_time()
		if held:
			held.global_position = u.doll.bone_point("LeftHand")
			held.scale = Vector3.ONE * (0.12 + t * 0.45)
	var from: Vector3 = held.global_position if held else u.head()
	if held:
		held.queue_free()
	Sfx.play("swing", -6.0, 1.6)
	var goals := []
	for i in at_whom.size():
		goals.append(at_whom[i].chest() + (Vector3.ZERO if rolls[i]["ok"] else Vector3(1.1, 0.7, -0.8)))
	await fly(from, goals, fx)
	for i in at_whom.size():
		if rolls[i]["ok"]:
			Sfx.play_at(look[2], at_whom[i].node(), -9.0, look[3])
			_burst(goals[i], fx)
	if how in ["around", "field"]:
		w.shake = 0.5


## Things that fly from one point to several, and arrive together.
func fly(from: Vector3, goals: Array, fx: String) -> void:
	var look: Array = FX.get(fx, FX["spark"])
	var things := []
	for g: Vector3 in goals:
		var n: Node3D
		if fx == "arrow":
			n = Node3D.new()
			w.land.add_child(n)
			Kit.cyl(n, 0.006, 0.006, 0.75, Vector3.ZERO, Kit.mat(Color(0.3, 0.22, 0.14), 0.8), Vector3(90, 0, 0), 6)
			Kit.cyl(n, 0.0, 0.016, 0.06, Vector3(0, 0, -0.4), Kit.mat(Color(0.4, 0.4, 0.42), 0.4, 0.8), Vector3(-90, 0, 0), 6)
			n.global_position = from
			if from.distance_to(g) > 0.1:
				n.look_at(g)
		else:
			n = _orb(from, look[0], 0.045)
		things.append(n)
	var secs: float = look[1]
	var t := 0.0
	while t < secs:
		await w.tick
		t += w.get_process_delta_time()
		for i in things.size():
			things[i].global_position = from.lerp(goals[i], minf(1.0, t / secs)) + Vector3(0, sin(minf(1.0, t / secs) * PI) * 0.25, 0)
	for n in things:
		n.queue_free()


func _orb(p: Vector3, col: Color, r: float) -> Node3D:
	var orb := Kit.ball(w.land, r, p, Kit.glow(col, 7.0))
	orb.global_position = p
	Kit.lamp(orb, Vector3.ZERO, col, 2.4, 9.0)
	return orb


func _burst(p: Vector3, fx: String) -> void:
	if fx in ["arrow", "blade"]:
		return
	var col: Color = FX[fx][0]
	var s := Mood.smoke(w.land, p, 14, 0.3, Vector3(0.2, 0.25, 0.2), Color(col.r * 0.6, col.g * 0.6, col.b * 0.6, 0.55), 2.0, 0.7)
	s.one_shot = true
	s.explosiveness = 0.95
	var l := Kit.lamp(w.land, w.land.to_local(p), col, 3.5, 7.0)
	var tw := w.create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.6)
	tw.tween_callback(l.queue_free)
	if fx == "fire":
		var fire := Mood.fire(w.land, w.land.to_local(p) - Vector3(0, 0.5, 0), 1.2, 3.0, 8.0)
		w.get_tree().create_timer(1.6).timeout.connect(func():
			if is_instance_valid(fire):
				fire.queue_free())


func _oil(u: Ally, n: Foe) -> void:
	Items.gain(u.state, "oil", -1)
	var r := attack_roll(u, n, "finesse")
	await _touch(u)
	show_roll(r, n, "Splash")
	Sfx.play("crash", -16.0, 1.8)
	await burn(n)
	wound(n, 2 if r["ok"] else 1, 0)
	await w.wait(1.2)
	_with_hope(u, r)


func burn(n: Foe) -> void:
	_burst(n.chest(), "fire")
	await w.wait(0.1)


# ---------------- wounds ----------------
func wound(n: Foe, k: int, dmg: int) -> void:
	n.hp = maxi(0, n.hp - k)
	w.add_float("−%d" % k, "%d damage" % dmg if dmg > 0 else "fire", n.chest() + Vector3(0, 0.2, 0), WorldScreen.FEAR_RED, 52)
	n.cover = false
	n.bleed()
	if int(Game.settings["goreLevel"]) > 0:
		var p := Mood.smoke(w.land, n.chest(), 10 * int(Game.settings["goreLevel"]), 0.22, Vector3(0.15, 0.15, 0.15), Color(0.16, 0.006, 0.004, 0.9), 2.4, 0.7)
		p.one_shot = true
		p.explosiveness = 0.95
	if n.hp > 0:
		n.flinch()
		return
	n.down = true
	if int(n.o.get("xp", 0)) > 0 and int(w.state.get("xp", 0)) < Levels.needed(Levels.top()):
		w.note("+%d XP" % int(n.o["xp"]))
	if alive().is_empty():
		_win()
	else:
		n.fall()
		_moved()


## Damage to someone in the party: thresholds, armor, and what it feels like from inside.
func hurt(t: Ally, dmg: int) -> void:
	t.eva_once = 0
	var n := marks(dmg, t.stats["thr"] if t.stats["thr"] else [6, 12])
	var soak := ""
	if n > 0 and t.brace > 0:
		t.brace -= 1
		n -= 1
		soak = ", braced"
	elif n > 0 and int(t.state["armor"]) > 0:
		t.state["armor"] = int(t.state["armor"]) - 1
		n -= 1
		soak = ", armor took some"
	t.state["hp"] = maxi(0, t.health() - n)
	w.add_float("−%d" % n if n > 0 else "Blocked", "%d damage%s" % [dmg, soak], t.head() + Vector3(0, 0.3, 0), WorldScreen.FEAR_RED, 48)
	Sfx.play("hit_flesh", 1.0, 0.85)
	w.shake = 0.35
	if t.health() > 0:
		t.flinch()
		return
	t.fall()
	if standing().is_empty():
		_lose()
	else:
		w.note("%s is down" % t.title if t != you else "You are down. The others fight on.")
		_moved()


# ---------------- the other side ----------------
## One enemy's turn: to the nearest of the party, and at them.
func _foe_turn(n: Foe) -> void:
	n.cover = false
	await w.wait(0.25)
	if n.has("dazed"):
		w.add_float("Dazed", "loses its turn", n.head() + Vector3(0, 0.4, 0), UI.BONE_DIM, 40)
		await w.wait(1.0)
		return
	var t := choose_target(n)
	if t == null:
		return
	await watch(t)
	var spell: Array = n.o.get("cards", [])
	if not spell.is_empty() and fear > 0 and randf() < 0.5:
		fear -= 1
		await _foe_card(n, t, card(spell.pick_random()))
		return
	if not n.has("restrained"):
		await _close_in(n, t)
	if n.at.distance_to(t.at) <= n.reach_to(t) + 0.15:
		await foe_attack(n, t, "")
		if fear >= 2 and not over and not t.down and randf() < 0.25 + 0.15 * int(Game.settings["aiAggro"]):
			fear -= 2
			w.add_float("Fear", "strikes again", n.head() + Vector3(0, 0.5, 0), Color8(186, 110, 206), 36)
			await w.wait(0.5)
			await foe_attack(n, t, "")
	n.settle_down()
	await w.wait(0.3)


func choose_target(n: Foe) -> Ally:
	if n.has("spellbound") and n.bound_to and not n.bound_to.down:
		return n.bound_to as Ally
	var all := standing()
	if all.is_empty():
		return null
	if randf() < 0.1 * int(Game.settings["aiAggro"]):      # the bold ones go for whoever is weakest
		return all.reduce(func(a, b): return a if a.health() <= b.health() else b)
	return nearest_of(all, n.at) as Ally


## Within reach, or as near as this turn allows. Those who throw keep their distance.
func _close_in(n: Foe, t: Fighter) -> void:
	var d := n.at.distance_to(t.at)
	var pace := float(n.o.get("pace", 6.0))
	if n.is_far():
		if d < 3.2:
			var off := (n.at - t.at).normalized()
			for a in [0.0, 0.7, -0.7, 1.3, -1.3]:
				var p := t.at + off.rotated(a) * 6.0
				if is_free(p, n):
					await n.walk(reach(n, way_from(n, p), pace))
					break
			n.look(t.at)
		return
	if d <= n.reach_to(t):
		n.look(t.at)
		return
	var way := reach(n, way_round(n, t, n.reach_to(t) - 0.1), pace)
	await n.walk(way)
	n.look(t.at)
	_moved()


func foe_attack(n: Foe, t: Ally, kind: String) -> void:
	n.look(t.at)
	await w.wait(0.25)
	var roll := randi_range(1, 20)
	var other := randi_range(1, 20)
	if n.has("spellbound"):
		roll = mini(roll, other)
	elif t.has("vulnerable") or _hemmed_in(n, t):
		roll = maxi(roll, other)
	var plus := int(n.o.get("attack", 0)) + path_mod(-1, 1)
	var total := roll + plus
	if t.not_this and total >= t.evasion():
		t.not_this = false
		total = randi_range(1, 20) + plus
		w.note("Not this time")
	var hit := total >= t.evasion() or roll == 20
	await n.swing(kind)
	Sfx.play("swing", -3.0, 0.7)
	if n.is_far():
		await fly(n.chest(), [t.chest() + (Vector3.ZERO if hit else Vector3(0.6, 0.5, 0))], n.o.get("fx", "shadow"))
	w.add_float(str(total), "Hits" if hit else "Misses", n.head() + Vector3(0, 0.45, 0), WorldScreen.FEAR_RED if hit else UI.BONE_DIM, 44)
	if hit:
		hurt(t, maxi(1, dmg_roll(n.o.get("damage", "d6")) + int(n.o.get("more_damage", 0)) + path_mod(-2, 1)))
	else:
		t.dodge()
	await w.wait(0.7)


## Has another of its pack got them by the leg?
func _hemmed_in(n: Foe, t: Ally) -> bool:
	return n.o.get("pack", false) and foes.any(func(x): return x != n and not x.down and x.o.get("pack", false) and x.at.distance_to(t.at) < x.reach_to(t) + 0.4)


func _foe_card(n: Foe, t: Ally, m: Dictionary) -> void:
	n.look(t.at)
	w.add_float(m["name"].trim_prefix("Scroll of the ").trim_prefix("Scroll of "), "", n.head() + Vector3(0, 0.45, 0), Color8(186, 110, 206), 40)
	actor_cast(n)
	await w.wait(0.7)
	var all: bool = m["on"] in ["around", "field"]
	var who: Array = standing() if all else [t]
	await fly(n.chest(), who.map(func(a): return a.chest()), m.get("fx", "shadow"))
	for a: Ally in who:
		var total := randi_range(1, 20) + int(n.o.get("attack", 0)) + 1
		var hit := total >= a.evasion()
		w.add_float(str(total), "Hits" if hit else "Misses", a.head() + Vector3(0, 0.45, 0), WorldScreen.FEAR_RED if hit else UI.BONE_DIM, 48)
		if not hit:
			continue
		_burst(a.chest(), m.get("fx", "shadow"))
		if m.has("damage"):
			hurt(a, maxi(1, dmg_roll(m["damage"]) - 2 + int(n.o.get("more_damage", 0)) + path_mod(-2, 1)))
		for k in ["vulnerable", "restrained", "dazed"]:
			if m.get("does", {}).has(k) and not a.down:
				a.conds[k] = 1
	await w.wait(0.7)


func actor_cast(n: Foe) -> void:
	n.actor.hero.play("Cast")


# ---------------- who the screen works with ----------------
func see_through(u: Ally) -> void:
	if eyes != u:
		eyes.hand_back()
		eyes = u
		u.take_over()


## On an enemy's turn: whoever it comes for.
func watch(t: Ally) -> void:
	prey = t


func look_at_goal() -> Vector3:
	var n: Fighter = cur if cur is Foe else aim
	if n == null or n.down and alive().size() > 0:
		n = nearest_of(alive(), eyes.at)
	return Vector3.ZERO if n == null else n.head().lerp(n.chest(), 0.35)


# ---------------- endings ----------------
func _win() -> void:
	over = true
	won = true
	choosing = false
	w.state.erase("boons")
	you.state.erase("boons")
	await ending()
	close()


## After the last enemy falls. Fights with a story of their own have their own.
func ending() -> void:
	var n: Foe = foes.back()
	for x in foes:
		if x.hp <= 0 and x == aim:
			n = x
	n.fall()
	Sfx.scene({}, 2.0)
	Music.sting("music_victory")
	await w.wait(2.6)


func close() -> void:
	see_through(you)
	await top.leave()
	for x in allies:
		x.stop_here()
	w.yaw_t = w.cam_yaw
	w.pitch_t = w.cam_pitch
	on = false
	w.narr_y = 870.0
	w.play = true
	Party.after_fight(w)
	w._sounds()
	w.refresh_objective()
	w.give_xp(foes.reduce(func(sum, n): return sum + int(n.o.get("xp", 0)), 0), "")


func _lose() -> void:
	if over:
		return
	over = true
	choosing = false
	w.shake = 1.6
	w.blur = 1.0
	Sfx.scene({"heartbeat": -8.0}, 0.6)
	Music.sting("music_defeat")
	await w.fade_wait(1.0, 2.2)
	w.narrate(w.line("lose"), true)
	await w.wait(3.4)
	w.narrate(w.line("retry"), true)
	await w.wait(2.6)
	Game.resume({"character": you.c, "path": w.path_name, "run": w.run_id, "state": before})


# ---------------- the ground ----------------
func spot(c: Vector2i) -> Vector2:
	return arena + Vector2(c) * CELL


func cell(p: Vector2) -> Vector2i:
	return Vector2i(((p - arena) / CELL).round())


func _survey() -> void:
	var n := ceili(radius / CELL)
	_grid.region = Rect2i(-n, -n, 2 * n + 1, 2 * n + 1)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	_land.clear()
	for y in range(-n, n + 1):
		for x in range(-n, n + 1):
			var c := Vector2i(x, y)
			var p := spot(c)
			var ok: bool = p.distance_to(arena) <= radius and w.land.settle(p, 0.36).distance_to(p) < 0.04
			_grid.set_point_solid(c, not ok)
			if ok:
				_land[c] = true


## Somebody has moved: ways are looked for again.
func _moved() -> void:
	_ways.clear()
	_stir += 1


## Closes the cells enemies stand on. Friends let each other through.
func _people(u: Fighter) -> void:
	for c in _put:
		_grid.set_point_solid(c, false)
	_put.clear()
	_friends.clear()
	for x: Fighter in allies + foes:
		if x == u or x.down:
			continue
		var r := x.size + u.size - 0.12
		var n := ceili(r / CELL)
		var m := cell(x.at)
		for i in range(-n, n + 1):
			for j in range(-n, n + 1):
				var c := m + Vector2i(i, j)
				if not _land.has(c) or _grid.is_point_solid(c) or spot(c).distance_to(x.at) >= r:
					continue
				if x.party == u.party:
					_friends[c] = true
				else:
					_grid.set_point_solid(c, true)
					_put.append(c)


func is_free(p: Vector2, u: Fighter) -> bool:
	_people(u)
	var c := cell(p)
	return _free(c)


func _free(c: Vector2i) -> bool:
	return _land.has(c) and not _grid.is_point_solid(c) and not _friends.has(c)


func _open_cell(p: Vector2, far: int = 5) -> Vector2i:
	var m := cell(p)
	var best := Vector2i(9999, 0)
	var bd := 1e9
	for r in far + 1:
		for i in range(-r, r + 1):
			for j in range(-r, r + 1):
				if maxi(absi(i), absi(j)) != r:
					continue
				var c := m + Vector2i(i, j)
				if _free(c) and spot(c).distance_to(p) < bd:
					bd = spot(c).distance_to(p)
					best = c
		if best.x != 9999:
			break
	return best


func nearest(p: Vector2, u: Fighter) -> Vector2:
	_people(u)
	var c := _open_cell(p, ceili(radius / CELL))
	return p if c.x == 9999 else spot(c)


static func nearest_of(all: Array, p: Vector2) -> Fighter:
	var best: Fighter = null
	for x in all:
		if best == null or x.at.distance_to(p) < best.at.distance_to(p):
			best = x
	return best


## The points of a way on foot; empty when there is none.
func way_from(u: Fighter, goal: Vector2) -> PackedVector2Array:
	_people(u)
	return _way(u, goal)


func _way(u: Fighter, goal: Vector2) -> PackedVector2Array:
	var a := _open_cell(u.at)
	var b := _open_cell(goal, 2)
	var out := PackedVector2Array()
	if a.x == 9999 or b.x == 9999:
		return out
	var cells := _grid.get_id_path(a, b)
	if cells.is_empty():
		return out
	# straight on wherever nothing is in between
	var from := u.at
	var i := 0
	while i < cells.size():
		var j := cells.size() - 1
		while j > i and not _clear(from, spot(cells[j])):
			j -= 1
		from = spot(cells[j])
		out.append(from)
		i = j + 1
	return out


func _clear(a: Vector2, b: Vector2) -> bool:
	var n := ceili(a.distance_to(b) / 0.2)
	for i in range(1, n + 1):
		var c := cell(a.lerp(b, float(i) / n))
		if not _land.has(c) or _grid.is_point_solid(c):
			return false
	return true


## The shortest way to a place this far from the middle of somebody.
func way_round(u: Fighter, t: Fighter, far: float) -> PackedVector2Array:
	_people(u)
	var spots := []
	for i in 16:
		var p := t.at + (u.at - t.at).normalized().rotated(TAU * i / 16.0) * far
		var c := cell(p)
		if _free(c) and spot(c).distance_to(t.at) < far + 0.3:
			spots.append(p)
	spots.sort_custom(func(a, b): return a.distance_to(u.at) < b.distance_to(u.at))
	for p in spots.slice(0, 6):
		var way := _way(u, p)
		if not way.is_empty():
			return way
	return PackedVector2Array()


## The way for the one whose turn it is to where a move reaches somebody. Remembered until someone moves.
func way_to(t: Fighter, m: Dictionary) -> PackedVector2Array:
	var far: float = maxf(MELEE, RANGES.get(m.get("range", "melee"), 0.0) - 0.3) + t.size + cur.size
	var key := [t, far]
	if not _ways.has(key):
		_ways[key] = way_round(cur, t, far)
	return _ways[key]


static func length(from: Vector2, way: PackedVector2Array) -> float:
	var n := 0.0
	for p in way:
		n += from.distance_to(p)
		from = p
	return n


## As much of a way as fits into so many metres.
static func cut(from: Vector2, way: PackedVector2Array, metres: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in way:
		var d := from.distance_to(p)
		if d > metres:
			if metres > 0.15:
				out.append(from.lerp(p, metres / d))
			return out
		out.append(p)
		metres -= d
		from = p
	return out


## How far every spot is on foot for the one whose turn it is, up to a limit: {cell: metres}.
## whole: with the places where friends stand, though nobody can stop there.
func reachable(limit: float, whole: bool = false) -> Dictionary:
	_people(cur)
	var from := _open_cell(cur.at)
	var far := {from: spot(from).distance_to(cur.at)}
	var todo := [from]
	var i := 0
	while i < todo.size():
		var c: Vector2i = todo[i]
		i += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
			var q: Vector2i = c + d
			var n: float = far[c] + d.length() * CELL
			if n > limit or n >= far.get(q, 1e9) - 0.001 or not _land.has(q) or _grid.is_point_solid(q):
				continue
			far[q] = n
			todo.append(q)
	if not whole:
		for c in _friends:
			far.erase(c)
	return far


## As much of a way as fits into so many metres, and does not end on top of a friend.
func reach(u: Fighter, way: PackedVector2Array, metres: float) -> PackedVector2Array:
	_people(u)
	var out := cut(u.at, way, metres)
	var long := length(u.at, out)
	while long > 0.2 and not out.is_empty() and _friends.has(cell(out[out.size() - 1])):
		long -= 0.2
		out = cut(u.at, way, long)
	return out if long > 0.2 else PackedVector2Array()


# ---------------- every frame ----------------
func update(dt: float) -> void:
	if not on or you == null:
		return
	Music.danger = not over and standing().any(func(a): return a.health() <= 2)
	for n in foes:
		if n != cur:
			n.settle_down()
	if not over or alive().size() > 0:
		_keep_looking(dt)
	for a in allies:
		a.stand_easy()


func _keep_looking(dt: float) -> void:
	var at := look_at_goal()
	if at == Vector3.ZERO:
		return
	var g := WorldScreen.aim_at(w.cam_p, at)
	w.yaw_t = lerp_angle(w.yaw_t, g.x, 1.0 - exp(-dt * 3.4))
	w.pitch_t = lerpf(w.pitch_t, clampf(g.y, -0.7, 0.6), 1.0 - exp(-dt * 3.0))


## Before outlook.gd moves the camera: where it should look.
func view(dt: float) -> void:
	if on and top:
		top.view(dt)


func draw() -> void:
	if on and not over and bar:
		bar.draw()


# ---------------- input ----------------
func press(e: InputEventKey) -> void:
	var k := e.keycode
	if k == KEY_HOME:
		top.cam.centre()
	elif k >= KEY_F1 and k <= KEY_F4:
		if k - KEY_F1 < allies.size():
			take(allies[k - KEY_F1])
	elif k == KEY_SPACE or k == KEY_ENTER:
		end_turn()
	elif k == KEY_TAB:
		next_target()
	elif not choosing:
		return
	elif k >= KEY_1 and k <= KEY_9:
		var a := bar.numbered()
		if k - KEY_1 < a.size():
			choose_move(a[k - KEY_1])
	elif k == KEY_H:
		act("item:draught")


func next_target() -> void:
	var a := alive()
	if not a.is_empty():
		aim = a[(a.find(aim) + 1) % a.size()]


## A button or a number was pressed. Helping others, and hitting one of many, waits for a click on whom.
func choose_move(m: Dictionary) -> void:
	if armed == m["id"]:
		armed = ""
		return
	armed = ""
	if (m["on"] == "ally" and standing().size() > 1) or (m["on"] == "foe" and alive().size() > 1):
		if m["ready"] or m["on"] == "foe" and choosing and m["why"].begins_with("Too far"):
			armed = m["id"]
			return
	act(m["id"])


## Somebody was clicked on: a portrait, or a figure from above.
func pick(x: Fighter) -> void:
	if armed != "":
		var id := armed
		for m in moves():
			if m["id"] == id and (m["on"] == "foe") == (x is Foe):
				armed = ""
				act(id, x)
		return
	if x is Foe and not x.down:
		aim = x
	elif x is Ally:
		take(x)


func escape() -> bool:
	if armed != "":
		armed = ""
		return true
	return false


# ---------------- tests ----------------
## Plays a turn by itself, sensibly enough.
func _auto_turn(u: Ally) -> void:
	await w.wait(0.5)
	for i in 12:
		await w.until(func(): return choosing or over or done)
		if over or done or cur != u:
			return
		var all := moves()
		var can := {}
		for m in all:
			if m["ready"]:
				can[m["id"]] = m
		if zones.any(func(z): return z["at"].distance_to(u.at) < z["r"] + 0.3) and not u.has("restrained"):
			var z: Dictionary = zones[0]
			var best := Vector2.INF
			var far := reachable(range_left())
			for c in far:
				var p := spot(c)
				if p.distance_to(z["at"]) > float(z["r"]) + 0.7 and (best == Vector2.INF or far[c] < far[cell(best)]):
					best = p
			if best != Vector2.INF:
				await go_there(best)
				continue
		if u.health() <= 2 and can.has("item:draught"):
			await act("item:draught")
			continue
		if can.has("power"):
			await act("power")
			continue
		if can.has("raise"):
			await act("raise")
			continue
		var hits := all.filter(func(m): return m["ready"] and m["on"] in ["foe", "around", "field"])
		if hits.is_empty():
			break
		var hurting := hits.filter(func(m): return m.has("damage"))      # mostly what wounds
		if not hurting.is_empty() and randf() < 0.85:
			hits = hurting
		await act(hits.pick_random()["id"])
	if not over and cur == u:
		if left > 0.5 and not aim.down:
			await go_there(aim.at + (u.at - aim.at).normalized() * (aim.size + 1.6))
		end_turn()
