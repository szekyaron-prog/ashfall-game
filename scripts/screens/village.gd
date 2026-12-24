extends WildScreen
## Dunmarrow, played: the burial, the dusk bell, the evening among people who keep strange
## rules, and the night. Everything said and every rule is in assets/data/dunmarrow.json.

const Dunmarrow = preload("res://scripts/world/dunmarrow.gd")
const TOWARDS_EAST := PI / 2.0
const ROUNDS := [[Vector2(-20, 3), Vector2(3, 1), Vector2(13, -8)], [Vector2(22, 3.5), Vector2(5, 1.5), Vector2(-2, -10)], [Vector2(11, 12.5), Vector2(4.5, 2), Vector2(-12, 1.5)]]

var tale := {}               # dunmarrow.json
var town: Dunmarrow
var people := {}             # id -> Actor
var folk: Array[Actor] = []
var walkers := []            # {who, round, at, rest}
var night := false
var turned := false          # everyone has their back to the gate
var _seen_t := 0.0


## The simple renderer has no lit mist, which does most of the lighting here, so it gets brighter air.
static func dusk(late: bool) -> Dictionary:
	var o := _air(late)
	o["puddles"] = true
	if Mood.plain():
		o["ambient"] *= 3.6 if late else 1.5
		o["sun_energy"] *= 14.0 if late else 4.0
		o["fog"] = Color(0.075, 0.095, 0.135) if late else Color(0.24, 0.225, 0.21)
		o["fog_density"] = 0.014
		o["low"] = Color(0.09, 0.115, 0.16) if late else o["low"]
	return o


static func _air(late: bool) -> Dictionary:
	if late:
		return {"high": Color(0.014, 0.018, 0.028), "low": Color(0.04, 0.05, 0.064), "cloud": Color(0.012, 0.015, 0.02), "glow": Color(0.3, 0.34, 0.4), "glow_power": 0.14, "cover": 0.72,
			"sun_dir": Vector3(-0.45, 0.6, -0.5), "sun": Color(0.5, 0.62, 0.82), "sun_energy": 0.6, "ambient": 1.7, "ambient_col": Color(0.26, 0.34, 0.46),
			"fog": Color(0.03, 0.038, 0.05), "fog_density": 0.017, "fog_sky": 0.7, "scatter": 0.1, "volumetric": 0.014, "shafts": 0.7, "exposure": 1.4, "saturation": 0.78}
	return {"high": Color(0.045, 0.055, 0.075), "low": Color(0.2, 0.17, 0.15), "cloud": Color(0.035, 0.04, 0.05), "glow": Color(0.85, 0.5, 0.28), "glow_power": 0.4, "cover": 0.62,
		"sun_dir": Vector3(-0.85, 0.2, 0.3), "sun": Color(0.95, 0.6, 0.38), "sun_energy": 3.4, "ambient": 4.2, "ambient_col": Color(0.4, 0.44, 0.5),
		"fog": Color(0.2, 0.2, 0.205), "fog_density": 0.012, "fog_sky": 0.6, "scatter": 0.25, "volumetric": 0.01, "shafts": 1.4, "exposure": 1.75, "saturation": 0.68}


func enter(p: Dictionary) -> void:
	var st: Dictionary = p.get("state", {})
	if st.get("zone", "") != "village":
		st["zone"] = "village"
		st["pos"] = [-50.0, -4.0]
		st["yaw"] = 1.0
	p["state"] = st
	super(p)
	if not flag("v_arrive"):
		_arrive()


func _arrive() -> void:
	mark("v_arrive")
	_auto("Dunmarrow")
	await wait(2.0)
	narrate(line("v_arrive"), true)


# ---------------- the place ----------------
func load_zone(_z: String) -> void:
	zone = "village"
	state["zone"] = zone
	tale = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/dunmarrow.json"))
	lines = lines.merged(tale["narration"])
	lines["end_title"] = tale["narration"]["v_end_title"]
	lines["end_text"] = tale["narration"]["v_end_text"]
	night = flag("v_bell")
	town = Dunmarrow.new()
	land = town
	viewport.add_child(land)
	land.build(true)
	town.night(night)
	mood = Mood.make(viewport, dusk(night))
	land.mirror(dusk(night))
	viewport.add_child(body)
	_first_person_body()
	pos = Vector2(state["pos"][0], state["pos"][1])
	yaw_t = state["yaw"]
	cam_yaw = yaw_t
	ground_y = land.height(pos.x, pos.y)
	arm(state["weapon"])
	hands.set_sheathed(true)
	_cast()
	cams = TalkCam.new(self, hero_c.merged({"cls": "ragged"}, true))
	_grime(cams.me.hero)
	_unwashed(cams.me.hero)
	for m in cams.me.hero.skin_mats:   # as light as the villagers in the same shot
		m.albedo_color = m.albedo_color * Color(1.57, 1.54, 1.53)
	for mi in HeroModel._all(cams.me.hero, "MeshInstance3D"):
		(mi as MeshInstance3D).layers = 1 | FACES
	redress()
	_dress_village()
	_eyes_adjust()
	if night:
		_evening()
	else:
		_mourners()
	_sounds()


func _sounds() -> void:
	var c := 1.0 - smoothstep(4.0, 26.0, absf(pos.x - Dunmarrow.stream_x(pos.y)))
	var indoors := _in_hall(pos)
	Sfx.loop("amb_creek", linear_to_db(maxf(0.004, 0.24 * c)), 0.8)
	Sfx.loop("amb_forest", -27.0 if indoors else -18.0, 0.8)
	Sfx.loop("village_wind", -24.0 if indoors else -13.0, 1.2)
	Sfx.loop("village_fire", -14.0 if indoors else linear_to_db(maxf(0.003, 0.2 * (1.0 - smoothstep(2.0, 11.0, pos.distance_to(Dunmarrow.CAMP))))), 0.8)
	Music.play("music_night" if night else "music_village", 6.0)


func _in_hall(p: Vector2) -> bool:
	var l := (p - Dunmarrow.LONG).rotated(Dunmarrow.LONG_YAW)
	return absf(l.x) < Dunmarrow.LONG_W / 2.0 and absf(l.y) < Dunmarrow.LONG_D / 2.0


static func hall(x: float, z: float) -> Vector2:
	return Dunmarrow.out_of(Dunmarrow.LONG, Dunmarrow.LONG_YAW, Vector2(x, z))


# ---------------- the people ----------------
func _person(look: Dictionary) -> Actor:
	var a := Actor.person(look["body"], "", [], look)
	land.add_child(a)
	for m in a.hero.skin_mats:
		m.albedo_color = m.albedo_color * Color(0.66, 0.57, 0.52)
	_unwashed(a.hero)
	var mud := Color(0.68, 0.59, 0.49).lerp(Color(0.84, 0.76, 0.66), a.rnd)
	if a.hero.outfit_node:   # nothing clean, nothing bright, nothing white
		for mi in HeroModel._all(a.hero.outfit_node, "MeshInstance3D"):
			for i in (mi as MeshInstance3D).mesh.get_surface_count():
				var m := (mi as MeshInstance3D).get_active_material(i) as BaseMaterial3D
				if m and not m in a.hero.skin_mats:
					m = m.duplicate()
					m.albedo_color = m.albedo_color * mud
					m.metallic = 0.0
					m.metallic_texture = null
					m.roughness_texture = null
					m.roughness = 0.88
					m.metallic_specular = 0.25
					m.emission_enabled = false
					(mi as MeshInstance3D).set_surface_override_material(i, m)
	for mi in HeroModel._all(a, "MeshInstance3D"):
		(mi as MeshInstance3D).layers = 1 | FACES
	a.ground = land.height
	a.behave("breathe")
	return a


## Hair with no shine and no glow from behind.
static func _unwashed(h: HeroModel) -> void:
	for m in h.hair_mats:
		m.albedo_color = Color(m.albedo_color.r * 0.55, m.albedo_color.g * 0.52, m.albedo_color.b * 0.5, m.albedo_color.a)
		m.roughness = 0.9
		m.metallic_specular = 0.15
		m.anisotropy_enabled = false
		m.backlight_enabled = false


func bystanders() -> Array:
	return people.values() + folk


func is_night() -> bool:
	return night


## Eyes get used to the dark: people close by are never only a black shape. The light goes with
## the camera, throws no shadow and touches nobody but the villagers.
const FACES := 1 << 9
var near_light: OmniLight3D

func _eyes_adjust() -> void:
	if near_light == null:
		near_light = OmniLight3D.new()
		near_light.light_cull_mask = FACES
		near_light.shadow_enabled = false
		near_light.omni_range = 7.0
		near_light.omni_attenuation = 0.8
		near_light.light_specular = 0.15
		near_light.position = Vector3(-0.5, 0.35, 0.0)
		camera.add_child(near_light)
	near_light.light_color = Color(1.0, 0.84, 0.66) if night else Color(0.86, 0.9, 1.0)
	near_light.light_energy = 0.55 if night else 0.35


func _cast() -> void:
	for id in Cast.VILLAGE:
		people[id] = _person(Cast.VILLAGE[id])
	for look in Cast.FOLK:
		folk.append(_person(look))


func _put(a: Actor, p: Vector2, at: Vector2, pose_name: String = "stand", solid: bool = false) -> void:
	a._walk_to = null
	a.snap(town.at3(p), atan2(at.x - p.x, at.y - p.y))
	a.pose(pose_name, 0.0)
	a.anim("Idle")
	if solid:
		land.block(p, 0.32)


## Round the open grave.
func _mourners() -> void:
	var g := Dunmarrow.GRAVE
	_put(people["oswin"], g + Vector2(2.6, -0.2), g, "oratory")
	_put(people["godric"], g + Vector2(1.9, -2.0), g, "proud")
	_put(people["bett"], g + Vector2(-0.3, -1.75), g, "weary")
	_put(people["ismay"], g + Vector2(-3.4, -2.2), g, "arms_crossed")
	_put(people["mosk"], g + Vector2(2.2, 2.1), g, "stand")
	_put(people["marta"], g + Vector2(-5.2, -3.9), g, "arms_crossed")
	_put(people["tibb"], g + Vector2(1.0, -2.3), g, "stand")
	var spots := [Vector2(-1.3, -2.1), Vector2(-2.3, -1.6), Vector2(-1.7, 2.4), Vector2(-2.7, 1.7), Vector2(-0.6, 2.9), Vector2(-3.3, 0.6)]
	for i in folk.size():
		_put(folk[i], g + spots[i], g, ["stand", "weary", "stand", "arms_crossed", "proud", "stand"][i])


## Where everyone goes after the bell.
func _evening() -> void:
	var fire := hall(2.6, 0)
	_put(people["godric"], Vector2(2.6, -2.2), Vector2(18, 14), "proud", true)
	_put(people["oswin"], town.spots["chapel_step"], Vector2(20, 5), "drink", true)
	_put(people["ismay"], town.spots["barn_side"], Vector2(30, 22), "arms_crossed", true)
	_put(people["marta"], Vector2(-7.9, 5.7), Vector2(-1, 4), "arms_crossed", true)
	_put(people["bett"], hall(2.1, -1.35), fire, "warm_hands", true)
	_put(people["mosk"], hall(-4.2, 1.3), hall(-4.0, -0.35), "drink", true)
	_put(people["tibb"], Vector2(4.6, 2.2), Vector2(-1.5, 0.5))
	_put(folk[3], hall(4.0, 0.9), fire, "weary", true)
	_put(folk[4], hall(-1.6, 1.45), hall(-3.0, -0.35), "arms_crossed", true)
	_put(folk[5], Vector2(-13.2, -7.4), Vector2(-13, 0), "weary", true)
	walkers.clear()
	for i in 3:
		_put(folk[i], ROUNDS[i][0], ROUNDS[i][1])
		walkers.append({"who": folk[i], "round": ROUNDS[i], "at": 0, "step": 1, "rest": 1.0 + i})


func shown_name(id: String) -> String:
	return "" if id == "" else tale["people"][id]["night" if night else "day"]


# ---------------- things to use ----------------
func _dress_village() -> void:
	for id in people:
		var a: Actor = people[id]
		thing("p_" + id, "", Vector2.ZERO, 1.4, _talk.bind(id), func(): return night, false, 2.7)
		things[-1]["who"] = a
	for i in folk.size():
		thing("f_%d" % i, "", Vector2.ZERO, 1.4, _mutter.bind(i), func(): return night, false, 2.4)
		things[-1]["who"] = folk[i]
	for h in Dunmarrow.HOUSES:
		var id: String = h["id"]
		thing("door_" + id, "Stand at the door", town.spots["door_" + id], 1.5, _door.bind(id), func(): return night, false, 2.3)
		thing("sill_" + id, "Look at the loaf", town.spots["sill_" + id], 1.3, _loaf.bind(id), func(): return night and town.spots["loaf_" + id].visible, true, 2.2)
	thing("bowls", "Look at the bowls", town.spots["bowls"], 1.4, _bowls, Callable(), true, 2.6)
	thing("bed", "Lie down", town.spots["bed"], 0.6, _bed, func(): return night, true, 2.3)
	thing("north", "Look at the north gate", Dunmarrow.NORTH + Vector2(0, 0.3), 1.4, _north, Callable(), true, 3.0)
	thing("barn", "Look at the barn door", town.spots["barn_door"], 1.4, _barn, Callable(), true, 2.8)
	thing("graves", "Read the crosses", town.spots["old_graves"], 0.5, func(): await _read_once("v_graves", "v_graves"); clue("graves"), Callable(), true, 3.0)
	thing("bier", "Look at the body", Dunmarrow.GRAVE + Vector2(0, -0.4), 0.7, func(): await _read_once("v_bier", "v_bier"), Callable(), false, 2.4)
	thing("skulls", "Look at the skulls", town.spots["skulls"], 1.6, func(): await _read_once("v_skulls", "v_skulls"), Callable(), true, 2.6)
	thing("fold", "Look at the sheep", town.spots["fold"], 0.9, func(): await _read_once("v_fold", "v_fold"), Callable(), false, 3.0)
	thing("well", "Look into the well", Dunmarrow.WELL, 0.9, func(): await _read_once("v_well", "v_well"), Callable(), true, 2.6)
	for t in tale.get("things", []):   # what the quests add, from the data file
		var at: Vector2 = town.spots[t["spot"]] if t["spot"] is String else Vector2(t["spot"][0], t["spot"][1])
		var off: Array = t.get("off", [0.0, 0.0])
		thing(t["id"], t["label"], at + Vector2(off[0], off[1]), t.get("up", 1.0), _quest_thing.bind(t), func(): return night and _open(t), true, t.get("r", REACH))
	Ship.crate(land, town.at3(hall(6.0, 0.9)), 0.55, Dunmarrow.LONG_YAW + 0.1)
	land.block(hall(6.0, 0.9), 0.4)
	lootable("hall_chest", hall(6.0, 0.9), 0.5, func(): return night)
	lootable("mill_sack", town.spots["mill_door"] + Vector2(1.3, 0.1), 0.35)
	preload("res://scripts/world/ship_props.gd").new().sack(land, town.at3(town.spots["mill_door"] + Vector2(1.3, 0.1)), 1.0)
	thing("hill", "Take the hill path into the wood", Vector2(-56.6, -8.1), 1.3, _to_hollow, func(): return night, true, 3.0)
	thing("mill", "Read the note", town.spots["mill_door"], 1.4, func(): await _read_once("v_mill", "v_mill"), Callable(), true, 2.6)


## Up the path the player came down by, and into the Hollow Wood (hollow.gd).
func _to_hollow() -> void:
	busy = true
	play = false
	narrate(line("v_hill"), true)
	await fade_wait(1.0, 1.8)
	Game.go("hollow", {"character": hero_c, "path": path_name, "run": run_id, "state": state})


func _spent(id: String) -> bool:
	match id:
		"hill": return flag("stag_told")
		"bowls": return flag("v_bowls")
		"north": return flag("v_gate")
		"barn": return flag("clue_barn")
		"graves", "bier", "skulls", "fold", "well", "mill": return flag("v_" + id)
	if id.begins_with("sill_"):
		return flag("v_loaf_leave")
	return false


## A flag, "a|b" for either of them, or a list for all of them.
func holds(spec) -> bool:
	if spec is Array:
		return spec.all(holds)
	return Array((spec as String).split("|")).any(flag)


## Is this topic, answer or thing on offer now?
func _open(t: Dictionary) -> bool:
	return holds(t.get("need", [])) and not (t.has("unless") and holds(t["unless"]))


## What follows from a topic, an answer or a thing, once its lines are said. It may ask a question of its own.
func _follow(t: Dictionary, with: String = "") -> void:
	if t.has("sets"):
		mark(t["sets"])
	if t.has("clue"):
		clue(t["clue"])
	if t.has("note"):
		note(t["note"])
	if t.has("gain") and has_method("gain"):   # the pack of the new inventory
		call("gain", t["gain"])
	if t.has("potions"):
		state["potions"] = mini(Items.DRAUGHTS_MAX, int(state["potions"]) + int(t["potions"]))
		note("Red draught")
	if t.has("hope"):
		state["hope"] = mini(6, int(state["hope"]) + int(t["hope"]))
	if t.has("stress"):
		state["stress"] = clampi(int(state["stress"]) + int(t["stress"]), 0, int(stats["stress"]))
	if t.has("choose"):
		var o: Dictionary = t["choose"][await choose(t["choose"].map(func(c): return c["say"]))]
		if o.has("sound"):
			Sfx.play(o["sound"], -6.0)
		if talking and (o["say"] as String).begins_with("\""):
			await _answer(o["say"])
		await converse(o["lines"], with)
		await _follow(o, with)


func _quest_thing(t: Dictionary) -> void:
	await _reach_out(t.get("low", false))
	busy = true
	vel = Vector2.ZERO
	await converse(t["lines"])
	await _follow(t)
	busy = false
	refresh_objective()


## Something learned: once each, noted in the pack.
func clue(id: String) -> void:
	if not flag("clue_" + id):
		mark("clue_" + id)
		note("You learned something")


var test_pick = null          # tests: always this answer, clamped, or a function that picks one


func choose(options: Array) -> int:
	if talking:
		cams.choosing()
	if Game.testing and test_pick != null:
		await wait(0.2)
		if test_pick is Callable:
			return test_pick.call(options)
		return mini(int(test_pick), options.size() - 1)
	return await super(options)


# ---------------- talking ----------------
## Where the player's own eyes are, wherever the camera is.
func eyes() -> Vector3:
	return cams.eyes()


func _turn_to(p: Vector3) -> void:
	var g := aim_at(cam_p, p)
	yaw_t = g.x
	pitch_t = clampf(g.y, -0.5, 0.4)


## Says lines from the data file, looking at whoever speaks. "*" is the person being talked to.
func converse(ls: Array, with: String = "") -> void:
	for l in ls:
		var id: String = with if l[0] == "*" else l[0]
		if people.has(id):
			var a: Actor = people[id]
			await _speak(a, shown_name(id), l[1], id)
		else:
			if talking:
				cams.aside()
			await say("Behind the door" if (l[0] as String).begins_with("door_") else "", l[1], 0.0, l[0])


## One person's line, with the camera on them if this is a conversation.
func _speak(a: Actor, who: String, text: String, voice: String) -> void:
	if talking:
		cams.unwatch(a)
	else:
		_turn_to(a.head())
	a.behave("talk")
	if talking:
		cams.line(a, Sfx.length(voice, text))
	await say(who, text, 0.0, voice)
	if talking:
		cams.unwatch(a)
	a.behave("breathe")


## What the player picked, said out loud by the player. Lines in brackets are not said.
func _answer(text: String) -> void:
	text = text.trim_prefix("\"").trim_suffix("\"")
	var me := cams.me
	cams.unwatch(me)
	me.behave("talk")
	cams.watch_partner()
	cams.line(me, 0.0)
	await say(hero_c.get("name", "") if hero_c.get("name", "") != "" else "You", text, 1.1 + text.length() * 0.035)
	me.behave("breathe")
	cams.watch_partner()


func _talk(id: String) -> void:
	busy = true
	vel = Vector2.ZERO
	var a: Actor = people[id]
	var o: Dictionary = tale["people"][id]
	a._walk_to = null
	a.anim("Idle")
	var was := a.facing
	a.look(eyes())
	cams.begin(a)
	if night and id in ["oswin", "mosk"]:   # the cup comes down to talk
		a.pose("stand", 0.4)
	if flag("met_" + id):
		await converse([[id, o["again"][randi() % o["again"].size()]]])
	else:
		mark("met_" + id)
		await converse(o["hello"])
	while true:
		var open := []
		var fresh := []   # what the player found out opens these: they come first
		for i in o["topics"].size():
			var t: Dictionary = o["topics"][i]
			var key := "asked_%s_%d" % [id, i]
			if (flag(key) and not t.get("again", false)) or not _open(t) or (t.get("until", "") == "bell" and night):
				continue
			(fresh if t.has("need") else open).append([fill(t["ask"]), t["lines"], t, key])
		open = fresh + open
		for t in tale["shared"]:
			if id != "marta" and id != "mosk" and not flag("asked_%s_%s" % [id, t["id"]]):
				open.append([t["ask"], t["lines"], t, "asked_%s_%s" % [id, t["id"]]])
		if open.is_empty() and (Trade.info(id).is_empty() or not night):
			break
		open = open.slice(0, 5)
		var shop: bool = night and not Trade.info(id).is_empty()
		var n: int = await choose(open.map(func(q): return q[0]) + ([Trade.info(id)["ask"]] if shop else []) + ["Goodbye."])
		if shop and n == open.size():
			await _trade(id)
			continue
		if n >= open.size():
			break
		var t: Dictionary = open[n][2]
		mark(open[n][3])
		await _answer(open[n][0])
		await converse(open[n][1], id)
		await _follow(t, id)
		if t.get("id", "") == "fever":
			state["fever"] = int(state.get("fever", 0)) + 1
			if int(state["fever"]) == 2:
				await converse([["", line("v_fever_again")]])
		if t.has("unease"):
			await upset(int(t["unease"]))
			if not talking:   # walked out of the village
				break
	cams.end()
	if night and id in ["oswin", "mosk"]:
		a.pose("drink", 0.6)
	a.facing = was
	busy = false
	refresh_objective()


## The trader lays things out, and has a word for how it went.
func _trade(id: String) -> void:
	var o := Trade.info(id)
	await _answer(o["ask"])
	await converse([[id, o["hello"]]])
	cams.watch_partner()
	cams.front()
	var m := TradeMenu.new(self, id)
	panel = m
	if Game.testing and not test_trade:
		m.close()
	else:
		await m.closed
	if not m.dealt:
		await converse([[id, o["none"]]])


var test_trade := false       # tests: leave the trade open


## They count their things here. All of them.
func _stolen(n: int) -> void:
	await wait(0.6)
	await say("", "Nobody shouts. But in the next room somebody stops talking.")
	await upset(n)


func _mutter(i: int) -> void:
	busy = true
	vel = Vector2.ZERO
	var a := folk[i]
	var was := a.facing
	a._walk_to = null
	a.anim("Idle")
	a.look(eyes())
	cams.begin(a)
	var o: Array = tale["people"]["folk"]["again"]
	var n := int(state.get("mutter", 0))
	state["mutter"] = n + 1
	await _speak(a, tale["people"]["folk"]["night"], o[n % o.size()], "folk_m" if i % 2 == 0 else "folk_f")
	cams.end()
	a.facing = was
	busy = false


# ---------------- the rules ----------------
## The village minds. First kindness, then silence, then the far side of the bridge.
func upset(n: int) -> void:
	var u: int = int(state.get("unease", 0)) + n
	var steps: Array = tale["unease"]
	state["unease"] = u
	await converse(steps[clampi(u - 1, 0, steps.size() - 1)])
	if u >= steps.size():
		await fade_wait(1.0, 1.4)
		cams.end()
		pos = Vector2(-42.5, 1.4)
		yaw_t = TOWARDS_EAST
		cam_yaw = yaw_t
		ground_y = land.height(pos.x, pos.y)
		state["unease"] = 2
		await wait(0.8)
		fade_to(0.0, 2.0)
		narrate(line("v_outside"), true)


func _door(id: String) -> void:
	busy = true
	vel = Vector2.ZERO
	var more: Array = tale["doors"].get("more", {}).get(id, []).filter(_open)
	var n: int = await choose(more.map(func(m): return m["say"]) + ["Hum, and wait.", "Knock three times, slowly.", "Leave it."]) - more.size()
	if n < 0:
		var m: Dictionary = more[n + more.size()]
		await converse(m["lines"])
		await _follow(m)
	elif n == 0:
		Sfx.play("village_hum", -9.0)
		await wait(2.2)
		await converse(tale["doors"]["hum"] if not flag("v_hummed") else [])
		mark("v_hummed")
		mark("hummed_" + id)
		var later: Dictionary = tale["doors"].get("hum_later", {}).get(id, {})
		await say("Behind the door", later["line"] if later and holds(later["when"]) else tale["doors"]["hum_after"][id], 0.0, "door_" + id)
	elif n == 1:
		for i in 3:
			Sfx.play("village_knock", -3.0)
			shake = 0.08
			await wait(0.95)
		if id == "bett" and not flag("clue_room"):
			await wait(0.8)
			await converse(tale["doors"]["knock_bett"])
			clue("room")
		else:
			await converse(tale["doors"]["knock"])
		await upset(1)
	busy = false


func _loaf(id: String) -> void:
	await _reach_out()
	busy = true
	await say("", line("v_loaf_leave"))
	mark("v_loaf_leave")
	if await choose(["Eat it.", "Put it back."]) == 0:
		town.spots["loaf_" + id].visible = false
		Sfx.play("pickup", -8.0, 0.7)
		state["stress"] = mini(stats["stress"], int(state["stress"]) + 1)
		await say("", line("v_loaf"))
		clue("loaf")
		await upset(1)
	busy = false


func _bowls() -> void:
	await _reach_out()
	busy = true
	await say("", line("v_bowls"))
	mark("v_bowls")
	clue("bowls")
	if night and not flag("v_bowls_eat") and await choose(["Take one down and eat from it.", "Leave them alone."]) == 0:
		mark("v_bowls_eat")
		for a in [people["bett"], folk[3], folk[4], people["mosk"]]:
			a.pose("stand", 0.6)
			a.look(eyes())
		Sfx.play("step_wood2", -6.0, 0.7)
		await say("", line("v_bowls_eat"))
	
		cams.begin(people["mosk"])
		await converse(tale["bowls"])
		cams.end()
		await upset(1)
	busy = false


func _north() -> void:
	busy = true
	turned = true
	for a in people.values() + folk:   # away from the gate, all of them
		(a as Actor)._walk_to = null
		a.anim("Idle")
		a.facing = atan2(a.global_position.x - Dunmarrow.NORTH.x, a.global_position.z - Dunmarrow.NORTH.y)
	await say("", line("v_gate"))
	mark("v_gate")
	if await choose(["Look through the crack.", "Walk away."]) == 0:
		await dash(land.settle(Dunmarrow.NORTH + Vector2(0, 0.7)), 1.2)
		_turn_to(Vector3(Dunmarrow.NORTH.x, ground_y + 1.0, Dunmarrow.NORTH.y - 1.0))
		await say("", line("v_gate_crack"))
		clue("gate")
		await upset(1)
	turned = false
	busy = false


func _barn() -> void:
	await _reach_out()
	busy = true
	await say("", line("v_barn"))
	clue("barn")
	if night and not flag("v_barn_listen") and await choose(["Put your ear to the wood.", "Step back."]) == 0:
		mark("v_barn_listen")
		Sfx.play("village_hum", -16.0, 0.82)
		await wait(1.6)
		await say("", line("v_barn_listen"))
	busy = false


# ---------------- the burial and the bell ----------------
func _burial() -> void:
	mark("v_buried")
	play = false
	busy = true
	vel = Vector2.ZERO
	bot_wish = null
	var b: Dictionary = tale["burial"]
	cams.begin(people["oswin"])
	cams.unseen = true
	await converse(b["start"].slice(0, 3))
	cams.unseen = false
	# during the cut the player has come up to them, and the priest and Bett have stepped out to meet them
	var g := Dunmarrow.GRAVE
	_put(people["oswin"], g + Vector2(-3.9, -1.0), g + Vector2(-5.7, -0.3), "stand")
	_put(people["bett"], g + Vector2(-3.8, 0.1), g + Vector2(-5.7, -0.3), "weary")
	cams.stand(g + Vector2(-5.7, -0.3), town.at3(g))
	for a in people.values() + folk:
		a.look(eyes())
	(people["oswin"] as Actor).pose("stand", 0.6)
	await converse(b["start"].slice(3))
	cams.partner = people["oswin"]
	var n: int = await choose(["Put the cloak on.", "\"I'll keep my shirt, thanks.\""])
	if n == 1:
		await _answer("I'll keep my shirt, thanks.")
	if n == 0:
		mark("v_cloak")
	await converse(b["take"] if n == 0 else b["refuse"])
	Sfx.play("pickup", -10.0, 0.6)
	await converse(b["end"])
	await _bell()


func _bell() -> void:
	Sfx.play("village_bell", -4.0)
	await fade_wait(1.0, 2.6)
	cams.end()
	mark("v_bell")
	night = true
	(mood["node"] as Node).queue_free()
	(mood["sun"] as Node).queue_free()
	mood = Mood.make(viewport, dusk(true))
	land.mirror(dusk(true))
	town.night(true)
	_eyes_adjust()
	_evening()
	pos = Vector2(26.5, 5.6)
	yaw_t = -PI / 2.0
	pitch_t = 0.0
	cam_yaw = yaw_t
	ground_y = land.height(pos.x, pos.y)
	Sfx.play("village_bell", -6.0)
	await wait(1.6)
	fade_to(0.0, 2.6)
	busy = false
	play = true
	narrate(line("v_bell"), true)
	refresh_objective()
	_auto("Dunmarrow After Dark")


# ---------------- the night ----------------
func _bed() -> void:
	busy = true
	await say("", line("v_bed"))
	if await choose(["Sleep.", "Not yet."]) == 1:
		busy = false
		return
	_auto("Dunmarrow After Dark")
	play = false
	await fade_wait(1.0, 2.0)
	var at := hall(4.5, -2.35)
	var up := hall(-2.0, 0.4)
	for k in 4:   # they have gone to bed too
		var a: Actor = [people["bett"], people["mosk"], folk[3], folk[4]][k]
		_put(a, hall(-5.2 + k * 1.5, 2.45), hall(-5.2 + k * 1.5, -3.0), "supine")
	cutscene = true
	cut_to(town.at3(at, 0.85), town.at3(up, 1.6))
	cam_roll = 0.5
	lids = 1.0
	Sfx.scene({"village_wind": -15.0, "village_fire": -20.0}, 2.0)
	Music.stop(4.0)
	await say("", line("v_night_1"))
	fade_a = 0.0
	fade_goal = 0.0
	await _lids(0.45, 1.8)
	await _lids(0.15, 1.2)
	for i in 3:
		Sfx.play("village_knock", -9.0 + i * 2.0, 0.72)
		shake = 0.12
		await wait(1.7)
	await say("", line("v_night_2"))
	Sfx.loop("village_hum", -14.0, 3.0)
	await glide(town.at3(at, 0.95), town.at3(hall(-5.0, 2.3), 0.5), 3.0, 0.2)
	await say("", line("v_night_3"))
	Sfx.scene({"heartbeat": -9.0, "village_hum": -20.0}, 1.5)
	Music.play("music_vision", 3.0)
	await glide(town.at3(at, 0.9), town.at3(hall(4.9, 2.2), 0.6), 4.0, 0.35)
	await say("", line("v_night_4"))
	Sfx.play("gasp", -5.0, 0.7)
	lids = 1.0
	fade_a = 0.82
	fade_goal = 0.82
	Sfx.scene({}, 2.0)
	Music.play("music_menu", 2.0, 17.1)
	want_capture = false
	var t := 0.0
	while t < 1.5:
		await tick
		t += get_process_delta_time()
		lids = maxf(0.0, 1.0 - t)
		end_card = t / 1.5
	lids = 0.0


# ---------------- guidance and every frame ----------------
func _nudge() -> void:
	narrate(line("v_nudge_bury" if not flag("v_buried") else ("v_nudge_eve" if not flag("met_marta") else "v_nudge_bed")))
	nudge_n += 1


func _triggers() -> void:
	if not flag("v_empty") and pos.x > -18.0:
		mark("v_empty")
		narrate(line("v_empty"), true)
	if not flag("v_buried") and pos.distance_to(Dunmarrow.GRAVE) < 7.6:
		_burial()


func _weather(dt: float) -> void:
	if int(time) != int(time - dt) and not cutscene:
		_sounds()
	for t in things:   # labels that walk about
		if t.has("who"):
			var a: Actor = t["who"]
			t["at"] = a.global_position + Vector3(0, 0.95 if a == people["tibb"] else 1.35, 0)
			t["label"] = "Talk to " + (_lower(shown_name(t["id"].trim_prefix("p_"))) if t["id"].begins_with("p_") else "the villager")
	if not night or cutscene or turned:
		return
	for w in walkers:
		var a: Actor = w["who"]
		if a.walking() or (busy and a.global_position.distance_to(eyes()) < 5.0):
			continue
		w["rest"] -= dt
		if w["rest"] > 0.0:
			continue
		w["at"] += w["step"]
		if w["at"] >= w["round"].size() or w["at"] < 0:
			w["step"] = -w["step"]
			w["at"] += w["step"] * 2
			w["rest"] = randf_range(2.0, 6.0)
			continue
		a.walk_to(town.at3(w["round"][w["at"]]), 0.95 + 0.25 * mini(3, int(state.get("unease", 0))))
	# "I'm not following you. I'm walking where you walk."
	var tb: Actor = people["tibb"]
	_seen_t -= dt
	if flag("met_tibb") and not busy and _seen_t <= 0.0:
		_seen_t = 0.5
		var at := Vector2(tb.global_position.x, tb.global_position.z)
		if at.distance_to(pos) > 4.2:
			var goal := land.settle(at + (pos - at).normalized() * 1.6)
			tb.walk_to(town.at3(goal), 1.9)
		elif not tb.walking():
			tb.look(eyes())


static func _lower(s: String) -> String:
	return s.replace("The ", "the ")


## Nobody walks into a village with a sword up.
func holster() -> void:
	if state["weapon"] != "" and play and not busy and not modal():
		note("Not among these people")


# ---------------- saving ----------------
func save_now(kind: String) -> bool:
	if not can_save() and kind != "Auto Save":
		return false
	return _store("Dunmarrow After Dark" if night else "Dunmarrow", kind)


func can_skip() -> bool:
	return false
