extends WildScreen
## The cave of the Table. Nobody in it is an enemy until the player makes them one: they walk about, ask
## whether you have eaten, and answer what they are asked. Everything said is in assets/data/cult.json.
##
## Flags: cult_in, cult_bargain (the Host has asked for Linnet), linnet_follows (she is walking behind the player),
## cult_war (a blade is out), cult_hall and cult_cleared (who fought is dead, in the hall and at the stone),
## host_yields (he gave up his key, and lives), cell_ID and freed_ID, cult_freed (all three are out),
## linnet_stays (she waits by the stone), cult_served (she was given to them), woman_saved.
## state.cult_from = {screen, zone, pos, yaw}: where the player came in from, see cult_mouth.gd.

const Cult = preload("res://scripts/world/cult.gd")
const HALL := Vector2(600, -29)
const STONE := Vector2(600, -64)
## Where they walk, as the cave's own points: they go back and forth along it.
const ROUTES := {
	"server": [Vector2(1.9, -28.2), Vector2(1.6, -33.4), Vector2(-1.2, -35.4), Vector2(-4.2, -33.0), Vector2(-4.4, -27.0), Vector2(-1.2, -23.9), Vector2(2.2, -23.6)],
	"carver": [Vector2(20.4, -25.6), Vector2(22.6, -27.4), Vector2(19.6, -27.2), Vector2(14.0, -27.3), Vector2(8.2, -28.6), Vector2(6.4, -28.6)],
	"keeper": [Vector2(-17.2, -31.0), Vector2(-24.0, -30.8), Vector2(-31.0, -31.2), Vector2(-34.6, -31.0)],
	"singer": [Vector2(-3.6, -66.4), Vector2(-3.9, -61.4), Vector2(-1.8, -57.6), Vector2(2.6, -58.2)],
}
const AT := {"porter": Vector2(1.0, -1.9), "host": Vector2(0.3, -68.0)}
const FIGHTERS := {"hall": ["carver", "server", "keeper"], "stone": ["host", "singer", "porter"]}
const KIND := {"host": "cult_host", "carver": "cult_brute", "singer": "cult_priest"}
const BACK := {"hall": Vector2(-0.9, -19.4), "stone": Vector2(0.4, -53.6)}      # where one stands to try again
## A company of three or four finds more of them at home: who they look like, and where they come from.
const MORE := {"hall": [["singer", Vector2(5.2, -26.6)], ["porter", Vector2(-5.6, -28.4)]], "stone": [["server", Vector2(-5.4, -61.4)], ["keeper", Vector2(5.8, -66.6)]]}
const LOOTED := {"host": "cult_host", "carver": "cult_carver", "singer": "cult_singer"}

var tale := {}
var step := {}                  # who -> [index in the route, direction, seconds to stand]
var down := {}                  # who -> true: dead on the floor
var bowed := false
var linnet: Actor
var cult: Cult:
	get: return land as Cult


static func night() -> Dictionary:
	return {"high": Color(0, 0, 0), "low": Color(0, 0, 0), "cloud": Color(0, 0, 0), "sun_energy": 0.0, "ambient": 6.5, "ambient_col": Color(0.44, 0.4, 0.36),
		"fog": Color(0.026, 0.02, 0.015), "fog_density": 0.012, "volumetric": 0.012, "exposure": 1.6, "saturation": 0.78}


func enter(p: Dictionary) -> void:
	var st: Dictionary = p.get("state", {})
	if st.get("zone", "") != "cult":
		st["zone"] = "cult"
		st["pos"] = [Cult.X, -0.9]
		st["yaw"] = PI
	p["state"] = st
	super(p)
	if not flag("cult_in"):
		mark("cult_in")
		_auto("The Table")
		await wait(1.6)
		narrate(line("c_enter"), true)


# ---------------- the place and who is in it ----------------
func load_zone(z: String) -> void:
	zone = z
	state["zone"] = z
	tale = Linnet.tale()
	lines = lines.merged(tale["narration"], true)
	things.clear()
	floats.clear()
	people.clear()
	fight = null
	land = Cult.new()
	viewport.add_child(land)
	land.build(false)
	mood = Mood.make(viewport, night())
	viewport.add_child(body)
	body.hero.visible = true
	_first_person_body()
	pos = Vector2(state["pos"][0], state["pos"][1])
	vel = Vector2.ZERO
	yaw_t = state["yaw"]
	cam_yaw = yaw_t
	pitch_t = 0.0
	ground_y = land.height(pos.x, pos.y)
	arm(state["weapon"])
	_people()
	film_talks()
	_eyes_adjust()
	_dress()
	_sounds()


func _sounds() -> void:
	if fight and fight.on:
		return
	var o := {"amb_cave": -14.0, "village_fire": -20.0}
	if not flag("cult_cleared"):
		o["village_hum"] = -22.0
	Sfx.scene(o, 2.0)
	Music.play("music_den", 5.0)


func among_trees() -> float:
	return 0.0


func why_no_rest() -> String:
	if flag("cult_war") and not holds("cult_hall|cult_cleared"):
		return "Not while they are looking for you"
	if flag("linnet_follows"):
		return "She won't lie down in here"
	return super()


func is_night() -> bool:
	return true


func shown_name(id: String) -> String:
	return tale["people"][id]["name"] if Cast.CULT.has(id) or Cast.PRISONERS.has(id) else super(id)


func _people() -> void:
	step.clear()
	down.clear()
	for id in Cast.CULT:
		var fallen: Array = state.get("cult_dead", {}).get(id, [])
		if id == "keeper" and fallen.is_empty() and flag("keeper_gone"):
			continue
		if id == "porter" and fallen.is_empty() and flag("cult_cleared"):
			continue                       # ran for it, see _battle
		var a := _person(Cast.CULT[id])
		people[id] = a
		if not fallen.is_empty():
			a.snap(cult.at3(Vector2(fallen[0], fallen[1])), fallen[2])
			_lie(id)
			continue
		var at: Vector2 = Cult.put(AT[id] if AT.has(id) else ROUTES[id][0])
		if id == "porter" and flag("cult_war"):
			at = Cult.put(Vector2(2.6, -60.0))
		a.snap(cult.at3(at), 0.0)
		match id:
			"porter":
				if not flag("cult_war"):
					a.pose("sit", 0.0)
					a.snap(cult.at3(at, -0.12), -0.9)
			"host":
				a.set_weapons(["crook"])
				if flag("host_yields"):
					_unmask(true)
				else:
					a.pose("staff", 0.0)
			"carver":
				a.set_weapons(["grace"])
			"server":
				a.pose("cup", 0.0)
		step[id] = [0, 1, randf_range(0.5, 3.0)]
	for id: String in state.get("cult_dead", {}):
		if id.begins_with("more_"):
			var at: Array = state["cult_dead"][id]
			var kind: Array = MORE[id.get_slice("_", 1)][int(id.get_slice("_", 2))]
			people[id] = _person(Cast.CULT[kind[0]])
			people[id].snap(cult.at3(Vector2(at[0], at[1])), at[2])
			_lie(id)
	if not holds("cult_freed|cult_served"):
		for id in Cult.CELLS:
			if flag("freed_" + id):
				continue
			var a := _person(Cast.PRISONERS[id])
			people[id] = a
			a.snap(cult.at3(Cult.put(Vector2(Cult.CELLS[id], Cult.DOOR - 0.75) if id != "osbert" else Vector2(Cult.CELLS[id] + 0.5, Cult.CELL - 0.6))), 0.0)
			a.pose({"jory": "beg", "aldith": "bars", "osbert": "weary"}[id], 0.0)
	if holds("linnet_follows|linnet_stays") and not holds("woman_saved|cult_served"):
		_bring_linnet(Cult.put(Vector2(-4.2, -58.6)) if flag("linnet_stays") else land.settle(pos + Vector2(0.4, 1.2)))


func _bring_linnet(at: Vector2) -> void:
	linnet = _person(Cast.LINNET)
	people["linnet"] = linnet
	linnet.snap(cult.at3(at), PI)
	linnet.pose("huddle", 0.0)
	linnet.behave("tremble")


func _dress() -> void:
	thing("out", "Go back out", Cult.put(Vector2(0, 0.9)), 1.0, _out, Callable(), false, 2.2)
	for id in people:
		if not down.has(id) and id != "linnet" and not id in Party.IDS:
			thing(id, "Talk to " + (shown_name(id) if id in Cult.CELLS else shown_name(id).to_lower()).replace("the host", "the Host").replace("The ", "the "), Vector2(people[id].position.x, people[id].position.z), 1.35, _meet.bind(id), _can_meet.bind(id), false, 2.7)
	if linnet:
		thing("linnet", "Talk to Linnet", Vector2(linnet.position.x, linnet.position.z), 1.2, _meet.bind("linnet"), func(): return is_instance_valid(linnet) and not flag("cult_served"), false, 2.7)
	for id in Cult.CELLS:
		if flag("cell_" + id) or holds("cult_freed|cult_served"):
			cult.open_cell(id, true)
		else:
			cult.shut[id] = true
			thing("door_" + id, "Open the door" if id == "osbert" else "Break the lock", Cult.put(Vector2(Cult.CELLS[id] + 0.6, Cult.DOOR + 0.05)), 1.1, _door.bind(id), func(): return not flag("cell_" + id), false, 2.2)
	for t in [["names", "Read the end of the table", Vector2(-1.2, -25.8), 0.8, "c_names"], ["shoes", "Look at the shoes", Vector2(16.4, -23.9), 0.15, "c_boots"], ["block", "Look at the block", Vector2(21.4, -24.2), 0.85, "c_block"],
			["idol", "Look at the thing on the wall side", Vector2(0, -70.8), 1.2, "c_idol"], ["stone", "Look at the stone", Vector2(0.75, -64.0), 0.95, "c_stone"]]:
		var key: String = t[4]
		thing(t[0], t[1].replace("the thing on the wall side", "what they made"), Cult.put(t[2]), t[3], func(): await _read_once(key, key), func(): return not flag(key) and not (fight and fight.on), true, 2.5)
	thing("wall", "Look at the painting", Cult.put(Vector2(21.6, -70.4)), 1.5, _painting, Callable(), true, 3.0)
	thing("slab", "Push the slab aside", Cult.put(Cult.GATE + Vector2(-0.4, 0)), 1.2, _slab, func(): return cult.slab_shut and holds("cult_cleared|cult_served"), true, 2.6)
	thing("tomb", "Look at the tomb", Cult.put(Cult.TOMB), 0.8, func(): await _read_once("c_tomb_shut", "c_tomb_shut"), func(): return not flag("cult_freed") and not flag("c_tomb_shut"), true, 2.6)
	lootable("cult_tomb", Cult.put(Cult.TOMB), 0.8, func(): return flag("cult_freed"), 2.6)
	lootable("cult_robes", Cult.put(Cult.RACK), 1.2, func(): return flag("cult_served"), 2.5)
	thing("robes", "Look at the robes", Cult.put(Cult.RACK), 1.2, func(): await _read_once("c_robes_burnt" if flag("cult_freed") else "c_robes_not", "c_robes_not"), func(): return not flag("cult_served") and not flag("c_robes_burnt" if flag("cult_freed") else "c_robes_not"), true, 2.5)
	lootable("cult_pantry", Cult.put(Vector2(20.6, -29.0)), 0.9, Callable(), 2.4)
	lootable("cult_shoes", Cult.put(Vector2(15.2, -24.0)), 0.15, func(): return flag("c_boots"), 2.4)
	if flag("cult_served"):
		thing("comb", "Pick up the comb", Cult.put(Vector2(Cult.CELLS["jory"], -34.6)), 0.05, func(): await _reach_out(true); gain("jory_comb"); mark("comb"), func(): return not flag("comb"), true, 2.4)
	for id in down:
		_searchable(id)
	if flag("host_yields") and flag("cult_cleared"):
		_searchable("host")
	if not cult.slab_shut or flag("slab_open"):
		cult.roll_slab(true)
	if flag("cult_cleared"):
		cult.snuff(true)
	_old_things()


## The robes are worn, burnt or waiting, depending on whose friend the player was.
func _old_things() -> void:
	cult.robes.visible = not flag("cult_freed") and not Loot.opened(state, "cult_robes")
	cult.ash.visible = flag("cult_freed")


func _searchable(id: String) -> void:
	if LOOTED.has(id):
		var what: String = "cult_host_alive" if id == "host" and flag("host_yields") else LOOTED[id]
		var at := Vector2(people[id].position.x, people[id].position.z) + (Vector2(0.9, 0.3) if what == "cult_host_alive" else Vector2.ZERO)
		lootable(what, at, 0.35, func(): return not (fight and fight.on), 2.7)


func loot(id: String) -> Dictionary:
	var took: Dictionary = await super(id)
	if is_inside_tree():
		if took.has("crook") and people.has("host"):
			people["host"].set_weapons([])
		if took.has("cult_key"):
			narrate(line("c_key"), true)
		_old_things()
		if not took.is_empty():
			_auto("The Table")
	return took


# ---------------- in and out ----------------
func _out() -> void:
	busy = true
	play = false
	narrate(line("c_leave") if not flag("cult_cleared") else "", true)
	await fade_wait(1.0, 1.3)
	var to: Dictionary = state.get("cult_from", {"screen": "hollow", "zone": "hollow", "pos": [Cult.X / 2.0, 7.4], "yaw": PI})
	state["zone"] = to["zone"]
	state["pos"] = to["pos"]
	state["yaw"] = to["yaw"]
	Game.go(to["screen"], {"character": hero_c, "path": path_name, "run": run_id, "state": state})


# ---------------- talking ----------------
func _can_meet(id: String) -> bool:
	if down.has(id) or not people.has(id) or fight and fight.on:
		return false
	if id in Cult.CELLS:                 # with the key in hand it is the lock that matters
		return flag("cell_" + id) or not Items.has(state, "cult_key")
	return not flag("cult_war") or id == "host" and flag("host_yields") and flag("cult_cleared")


func _meet(id: String) -> void:
	var o: Dictionary = tale["people"][id]

	if id in Cult.CELLS and flag("cell_" + id):
		await _let_go(id)
		return
	if id == "host" and flag("host_yields"):
		narrate(line("c_won_host"), true)
		return
	if flag("cult_served") and not id in Cult.CELLS:
		await _pass_the_time(id, o)
		return
	if id == "linnet" and flag("linnet_stays") and not flag("cult_freed"):
		narrate(line("c_linnet_waits"), true)
		return
	if id == "keeper":
		people[id].pose("stand", 0.4)
	var did := await Tale.talk(self, id, o)
	match did:
		"war":
			mark("cult_war")
			await _battle("hall")
		"fight":
			mark("cult_war")
			narrate(line("c_war_host"), true)
			await _battle("stone")
		"leave":
			people[id].walk_to(cult.at3(Cult.put(Vector2(-10.5, -30.0))), 1.3)
	if id == "linnet" and flag("woman_saved"):
		await _she_goes()
	if not flag("cult_war"):
		_auto("The Table")


## After she was given to them they have nothing to explain any more.
func _pass_the_time(id: String, o: Dictionary) -> void:
	busy = true
	vel = Vector2.ZERO
	cams.begin(people[id])
	await converse([[id, (o.get("after", o["again"]) as Array).pick_random()]])
	cams.end()
	busy = false


func _she_goes() -> void:
	busy = true
	await fade_wait(1.0, 1.2)
	things = things.filter(func(t): return t["id"] != "linnet")
	people.erase("linnet")
	linnet.queue_free()
	linnet = null
	busy = false
	fade_to(0.0, 1.6)
	_auto("The Table")


func _unmask(at_once: bool = false) -> void:
	var h: Actor = people["host"]
	h.hero.set_outfit(Cast.CULT["host"]["outfit"].filter(func(g): return not g[0] in ["Cult/GoatSkull", "Cult/RagHood"]))
	for mi in HeroModel._all(h, "MeshInstance3D"):
		(mi as MeshInstance3D).layers = LIT_IN_TALKS
	if at_once:
		h.snap(cult.at3(Cult.put(Vector2(1.15, -64.2))), 1.2)
		h.set_weapons([])
		h.pose("kneel", 0.0)


# ---------------- the cells ----------------
func _door(id: String) -> void:
	await _reach_out()
	busy = true
	if id == "osbert":
		narrate(line("c_unlocked"), true)
		_swing(id)
	elif Items.has(state, "cult_key"):
		narrate(line("c_open"), true)
		_swing(id)
	else:
		var quiet := flag("keeper_gone")
		var r: Dictionary = await roll("The Lock", "Break it open", "strength", 12)
		take_roll(r)
		Sfx.play("door_clang", -2.0)
		shake = 0.5
		if r["ok"]:
			_swing(id)
		if not quiet and not holds("cult_war|cult_cleared|cult_served"):
			narrate(line("c_break_ok" if r["ok"] else "c_break_fail"), true)
			narrate(line("c_war"))
			mark("cult_war")
			_to_arms()
		elif r["ok"]:
			narrate(line("c_break_quiet") if quiet and not flag("cult_war") else line("c_open"), true)
		else:
			state["stress"] = mini(int(stats["stress"]), int(state["stress"]) + 1)
			note("Marked a Stress")
	busy = false
	refresh_objective()
	_auto("The Table")


func _swing(id: String) -> void:
	mark("cell_" + id)
	Sfx.play("chain", -6.0, 0.8)
	cult.open_cell(id)


## Everybody who will fight goes where the fight will be; nobody comes running down the passage.
func _to_arms() -> void:
	for id in FIGHTERS["hall"]:
		if people.has(id) and not down.has(id):
			people[id].snap(cult.at3(Cult.put([Vector2(0.4, -34.6), Vector2(3.4, -31.4), Vector2(-4.4, -34.2)][FIGHTERS["hall"].find(id)])), 0.0)
	if people.has("porter") and not down.has("porter"):
		people["porter"].pose("stand", 0.0)
		people["porter"].snap(cult.at3(Cult.put(Vector2(2.6, -60.0))), 0.0)


## Behind an open door: out they go, once there is nobody left to stop them.
func _let_go(id: String) -> void:
	if not (flag("cult_cleared") and flag("cult_hall")):
		narrate(line("c_wait"), true)
		return
	busy = true
	vel = Vector2.ZERO
	var a: Actor = people[id]
	cams.begin(a)
	await converse(tale["people"][id]["freed"])
	cams.end()
	for g in {"jory": ["scroll_mending", "scroll_cinders", "scroll_hush"], "aldith": ["wat_whetstone"], "osbert": []}[id]:
		gain(g)
	mark("freed_" + id)
	await fade_wait(1.0, 0.9)
	people.erase(id)
	things = things.filter(func(t): return t["id"] != id)
	a.queue_free()
	if Cult.CELLS.keys().all(func(k): return flag("freed_" + k)):
		mark("cult_freed")
		state["hope"] = mini(6, int(state["hope"]) + 2)
		narrate(line("c_all_out"), true)
		_old_things()
	busy = false
	fade_to(0.0, 1.2)
	refresh_objective()
	_auto("The Table")


# ---------------- blades ----------------
## where: "hall" or "stone". Whoever stands there and hasn't given up.
func _battle(where: String) -> void:
	busy = true
	vel = Vector2.ZERO
	book.close()
	var ids: Array = FIGHTERS[where].filter(func(id): return people.has(id) and not down.has(id) and not (id == "host" and flag("host_yields")))
	_to_arms()
	if where == "stone" and Party.active(state).is_empty() and "porter" in ids:      # against one alone, two are enough
		ids.erase("porter")
		things = things.filter(func(t): return t["id"] != "porter")
		people["porter"].queue_free()
		people.erase("porter")
	if where == "stone":
		for id in ids:
			people[id].snap(cult.at3(Cult.put({"host": Vector2(1.6, -67.4), "singer": Vector2(-3.6, -65.0), "porter": Vector2(4.2, -62.6)}[id])), 0.0)
		if flag("host_yields"):
			_unmask(true)
	for i in clampi(Party.active(state).size() - 1, 0, 2):
		var id := "more_%s_%d" % [where, i]
		if not people.has(id):
			people[id] = _person(Cast.CULT[MORE[where][i][0]])
		people[id].snap(cult.at3(Cult.put(MORE[where][i][1])), 0.0)
		ids.append(id)
	for id in ids:
		people[id].behave("breathe")
		people[id].pose("staff" if id == "host" else "guard", 0.3)
		people[id].look(eyes())
	var won := await _fight(ids, where)
	if not won or not is_inside_tree():
		return
	var dead: Dictionary = state.get_or_add("cult_dead", {})
	for id in ids:
		var a: Actor = people[id]
		down[id] = true                   # where and how it fell is the fight's business
		dead[id] = [snappedf(a.position.x, 0.01), snappedf(a.position.z, 0.01), snappedf(a.facing, 0.01)]
		_searchable(id)
	busy = false
	play = true
	if where == "hall":
		mark("cult_hall")
		narrate(line("c_hall_won"), true)
	else:
		mark("cult_cleared")
		if flag("linnet_follows"):
			state["flags"].erase("linnet_follows")
			mark("linnet_stays")
		cult.snuff()
		narrate(line("c_won"), true)
		if flag("host_yields"):
			narrate(line("c_won_host"))
			_searchable("host")
	_sounds()
	refresh_objective()
	_auto("The Table")


func _fight(ids: Array, where: String) -> bool:
	var f := Fight.new()
	f.setup(self)
	f.arena = HALL if where == "hall" else STONE
	f.radius = 7.0 if where == "hall" else 8.6
	var q: Vector2 = Cult.put(BACK[where])
	f.back = [q.x, q.y, PI]
	var many := Party.active(state).size() - 1         # one alone has it hard enough, four of them do not
	for id: String in ids:
		if id in ["server", "keeper", "porter"] or id.begins_with("more_"):       # what was under the robe
			people[id].set_weapons(["dagger"])
		var n := f.foe(KIND.get(id, "cultist"), people[id], {"name": "One of the Table" if id.begins_with("more_") else shown_name(id)})
		n.hp_max = maxi(2, n.hp_max + (many if many >= 0 else -2))
		n.hp = n.hp_max
		if many < 0:
			n.o["attack"] = int(n.o.get("attack", 0)) - 1
	fight = f
	return await f.begin()


func _lie(id: String) -> void:
	down[id] = true
	var a: Actor = people[id]
	a._walk_to = null
	a.behave("")
	a.pose("dead_side", 0.0)
	if a.hero.player:
		a.hero.player.speed_scale = 0.0


# ---------------- what they asked for ----------------
func _brought() -> void:
	busy = true
	vel = Vector2.ZERO
	mark("cult_brought")
	var host: Actor = people["host"]
	host._walk_to = null
	host.snap(cult.at3(Cult.put(Vector2(0.9, -61.9))), 0.0)
	host.pose("staff", 0.0)
	var by := land.settle(pos + Vector2(-1.1, -0.5))
	linnet.snap(cult.at3(by), PI)
	linnet.anim("Idle")
	linnet.look(host.head())
	host.look(linnet.head())
	_bow(true)
	await dash(land.settle(Vector2(600.4, -59.0)), 1.6)
	cams.begin(host)
	await _scene("brought")
	var n := await choose(["\"He is. Go to him.\"", "[Say nothing.]", "\"Linnet, get behind me.\""])
	if n == 0:
		await _answer("\"He is. Go to him.\"", "there")
	elif n == 1:
		await deed("silent")
	elif n == 2:
		await _answer("\"Linnet, get behind me.\"", "brave")
		await _scene("refuse")
		cams.end()
		mark("cult_war")
		linnet.walk_to(cult.at3(Cult.put(Vector2(-4.2, -58.6))), 3.0)
		await _battle("stone")
		return
	await _scene("give")
	cams.end()
	await _supper()


func _scene(key: String) -> void:
	await converse(tale["scenes"][key].map(func(l): return [l[0], line(l[1]) if lines.has(l[1]) else l[1]] + l.slice(2)))


## Nothing of it is shown.
func _supper() -> void:
	play = false
	await fade_wait(1.0, 2.0)
	Music.stop(2.0)
	Sfx.scene({"heartbeat": -14.0}, 1.0)
	mark("cult_served")
	state["flags"].erase("linnet_follows")
	things = things.filter(func(t): return not t["id"] in ["linnet", "jory", "aldith", "osbert"])
	people.erase("linnet")
	linnet.queue_free()
	linnet = null
	for id in Cult.CELLS:
		if people.has(id):
			people[id].queue_free()
			people.erase(id)
		cult.open_cell(id, true)
	narrate(line("c_long"), true)
	await wait(4.2)
	narrate(line("c_sing"), true)
	Sfx.loop("village_hum", -10.0, 2.0)
	await wait(5.4)
	# at the table, all of them, and one place more
	_bow(false)
	var seats := {"host": Vector2(-1.2, -34.6), "server": Vector2(0.3, -27.2), "carver": Vector2(-2.7, -30.2), "keeper": Vector2(-2.7, -28.0), "singer": Vector2(0.3, -31.4), "porter": Vector2(0.3, -29.4)}
	for id in seats:
		if people.has(id):
			people[id].behave("breathe")
			people[id].snap(cult.at3(Cult.put(seats[id])), 0.0)
			people[id].look(cult.at3(Cult.put(Vector2(-1.2, -29.5))))
			people[id].rotation.y = people[id].facing
			step[id] = [0, 1, 1e9]
			if id != "host":
				people[id].pose("cup", 0.0)
	pos = land.settle(Cult.put(Vector2(0.9, -25.4)))
	ground_y = land.height(pos.x, pos.y)
	yaw_t = atan2(people["server"].position.x - pos.x, people["server"].position.z - pos.y)
	cam_yaw = yaw_t
	fade_to(0.0, 2.5)
	cams.begin(people["server"])
	await _scene("supper")
	var ate: bool = await choose(["[Eat.]", "[Put the bowl down.]"]) == 0
	await deed("sup" if ate else "putback")
	await converse([["", line("c_ate_her" if ate else "c_not_ate")]])
	Sfx.play("vision_drone", -8.0)
	shake = 0.3
	for id in people:
		people[id].look(eyes())
	for k in ["c_guest_1", "c_guest_2", "c_guest_3"]:
		await converse([["", line(k)]])
	cams.end()
	cams.begin(people["host"])
	await _scene("gift")
	cams.end()
	gain("grace")
	gain("scroll_guest")
	gain("grace_bowl", 2)
	if ate:
		mark("cult_ate_her")
		gain("guest_tooth")
		state["boons"] = {"evasion": 1, "attack": 1, "damage": 2}
		note("The next fight is easier. You don't ask why.")
	else:
		state["stress"] = maxi(0, int(state["stress"]) - 1)
	_robes_are_yours()
	for id in seats:
		if people.has(id):
			step[id] = [0, 1, randf_range(3.0, 9.0)] if ROUTES.has(id) else [0, 1, 1e9]
	play = true
	busy = false
	_sounds()
	refresh_objective()
	_auto("The Table")


func _robes_are_yours() -> void:
	mark("slab_open")
	cult.roll_slab(true)


func _bow(on: bool) -> void:
	bowed = on
	for id in people:
		if Cast.CULT.has(id) and id != "host" and not down.has(id):
			people[id]._walk_to = null
			people[id].anim("Idle")
			people[id].behave("breathe")
			people[id].pose("bow_down" if on else ("cup" if id == "server" else "stand"), 0.9)


func _slab() -> void:
	busy = true
	mark("slab_open")
	cult.roll_slab()
	shake = 0.3
	await wait(2.4)
	busy = false
	_auto("The Table")


func _painting() -> void:
	await _reach_out()
	narrate(line("c_wall"), true)
	narrate(line("c_wall_ash"))
	mark("c_wall")
	if flag("word_name"):                # the third word: somebody painted it
		mark("word_home")


# ---------------- every frame ----------------
func _triggers() -> void:
	var q := pos - Vector2(Cult.X, 0)
	var seen := func(key: String) -> void:
		if not flag(key):
			mark(key)
			narrate(line(key), true)
	var with_her := flag("linnet_follows") and linnet != null
	if with_her and not bowed and q.y < -15.0 and not flag("cult_war"):
		_bow(true)
		narrate(line("c_kneel"), true)
	if with_her and not flag("cult_war") and q.y < -57.4:
		_brought()
		return
	if flag("cult_war"):
		if not flag("cult_hall") and pos.distance_to(HALL) < 7.0:
			_battle("hall")
			return
		if not flag("cult_cleared") and pos.distance_to(STONE) < 9.0:
			narrate(line("c_war_host"), true)
			_battle("stone")
			return
	if pos.distance_to(HALL) < 7.4:
		seen.call("c_hall")
	elif q.y > -33.0 and q.x < -10.5:
		if flag("cult_served"):
			seen.call("c_empty")
		elif not holds("cult_freed|cult_cleared"):
			seen.call("c_cells")
	elif q.x > 17.6 and q.y > -34.0:
		seen.call("c_larder")
	elif q.x > 15.0 and q.y < -60.0:
		seen.call("c_old")
	elif pos.distance_to(STONE) < 9.6 and not with_her:
		seen.call("c_sanctum")


func _weather(dt: float) -> void:
	if fight and fight.on:
		return
	for id in people:
		var a: Actor = people[id]
		if down.has(id) or id in Party.IDS:      # the company looks after its own
			continue
		for t in things:
			if t["id"] == id:
				t["at"] = a.global_position + Vector3(0, 1.35, 0)
		var p := Vector2(a.position.x, a.position.z)
		if not busy and not talking and p.distance_to(pos) < 0.62 and not id in Cult.CELLS:
			pos = land.settle(p + (pos - p).normalized() * 0.62)
	if talking or busy or not play:
		return
	if linnet and flag("linnet_follows"):
		Linnet.follow(linnet, self, dt)
	if bowed or flag("cult_war"):
		return
	for id in ROUTES:
		if not people.has(id) or down.has(id) or not step.has(id):
			continue
		if id == "keeper" and flag("keeper_gone"):
			continue
		var a: Actor = people[id]
		var s: Array = step[id]
		if a.walking():
			if Vector2(a.position.x, a.position.z).distance_to(pos) < 1.3 or near_thing != null and near_thing["id"] == id:        # after you
				a._walk_to = null
				a.anim("Idle")
				a.look(eyes())
				s[2] = 2.0
			continue
		s[2] -= dt
		if s[2] > 0.0:
			continue
		var r: Array = ROUTES[id]
		if s[0] + s[1] < 0 or s[0] + s[1] >= r.size():
			s[1] = -s[1]
		s[0] += s[1]
		a.walk_to(cult.at3(Cult.put(r[s[0]])), 0.8)
		s[2] = randf_range(0.6, 5.0)
	var h: Actor = people.get("host")
	if h and not down.has("host") and not flag("host_yields") and pos.distance_to(STONE) < 11.0:
		h.look(eyes())


func _nudge() -> void:
	narrate(line("c_nudge_served" if flag("cult_served") else ("c_nudge_won" if flag("cult_cleared") else "c_nudge")))
	nudge_n += 1


func _spent(id: String) -> bool:
	return id == "wall" and flag("c_wall")


# ---------------- saving ----------------
func save_now(kind: String) -> bool:
	if not can_save() and kind != "Auto Save":
		return false
	return _store("The Table", kind)


func can_skip() -> bool:
	return false
