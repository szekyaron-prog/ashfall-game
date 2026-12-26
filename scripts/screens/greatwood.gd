extends WildScreen
## The Harrow Wood, east of Dunmarrow: a wide forest to cross in any direction, with a dozen small stories in it.
## Everything said is in assets/data/greatwood.json. The land and its `spots` are in scripts/world/greatwood.gd.
## It is a grey, misty day until Dunmarrow's bell has rung, and night after that.

const Greatwood = preload("res://scripts/world/greatwood.gd")
const VILLAGE_ROAD := Vector2(70.0, 37.0)          # where the road comes out in Dunmarrow
const BANDITS := [      # who sits in the camp: look, spot from the fire, pose
	[{"body": "male", "hairStyle": "Long", "beard": "Full", "hair": "#2b1f18", "skin": "#b07a52", "eyes": "grey", "complexion": "Weathered", "face": {"Nose_Hump": 0.9, "Jaw_Wide": 0.7, "Brow_Heavy": 0.8}, "build": {"h": 1.06, "shoulders": 1.12, "limb": 1.1},
		"outfit": [["Ranger/Body", 2, "#6d6252"], ["Ranger/Arms", 2, "#6d6252"], ["Ranger/Bracer", 1, "#5a4a3c"], ["Ranger/Legs", 2, "#5c5448"], ["Ranger/Feet", 1, "#4c4034"], ["Gear/Belt", 1, "#3c2e24"], ["Gear/FurMantle", 1, "#3c3229"]]}, Vector2(-1.9, -1.3), "arms_crossed"],
	[{"body": "male", "hairStyle": "Cropped", "beard": "Short", "hair": "#6b4a2a", "skin": "#d9a77f", "complexion": "Weathered", "face": {"Cheeks_Hollow": 0.8, "Nose_Long": 0.7}, "build": {"wide": 0.94, "limb": 0.94},
		"outfit": [["Gear/Tunic", 1, "#4a3c30"], ["Peasant/Arms", 2, "#6c6252"], ["Peasant/Legs", 2, "#5c5448"], ["Peasant/Feet", 1, "#4c4034"], ["Gear/Belt", 1, "#3c2e24"], ["Gear/HalfCloak", 1, "#33291f"]]}, Vector2(2.0, 0.95), "warm_hands"],
	[{"body": "female", "hairStyle": "Braid", "hair": "#1c1512", "skin": "#c08a62", "eyes": "amber", "face": {"Cheekbones_High": 0.8, "Jaw_Wide": 0.2, "Nose_Hump": 0.5}, "build": {"shoulders": 1.04},
		"outfit": [["Ranger/Body", 1, "#5a5548"], ["Ranger/Arms", 1, "#5a5548"], ["Ranger/Legs", 1, "#4c463c"], ["Ranger/Feet", 1, "#4c4034"], ["Ranger/Belt", 1, "#3c2e24"], ["Gear/Scarf", 1, "#4a2420"]]}, Vector2(-1.3, 2.3), "drink"]]
const SHEPHERD := {"body": "male", "hairStyle": "Rough", "beard": "Short", "hair": "#5a4632", "skin": "#b9a08a", "complexion": "Old", "outfit": [["Peasant/Body", 1, "#6c6252"], ["Peasant/Arms", 1, "#6c6252"], ["Peasant/Legs", 1, "#5c5448"], ["Peasant/Feet", 1, "#4c4034"]]}
## What the player walks into: [flag, line, spot or place, within]
const SEEN := [["g_cross", "sign", 9.0], ["g_shack_seen", "shack_door", 13.0], ["g_ruin_seen", "ruin_gate", 22.0], ["g_mill_seen", "windmill_door", 17.0], ["g_brook", "bridge", 9.0], ["g_heads", "cult_mouth", 25.0], ["g_hall_seen", "ruin_hall", 5.0], ["g_walk", "ruin_walk", 2.6], ["g_ring_seen", "ring", 7.0]]

var night := false
var wood: Greatwood
var gang: Array[Actor] = []


static func weather(late: bool) -> Dictionary:
	var o := {"high": Color(0.1, 0.125, 0.14), "low": Color(0.3, 0.34, 0.34), "cloud": Color(0.1, 0.12, 0.13), "glow": Color(0.72, 0.74, 0.62), "glow_power": 0.1, "cover": 0.72,
		"sun_dir": Vector3(-0.5, 0.5, 0.62), "sun": Color(0.92, 0.9, 0.74), "sun_energy": 3.0, "ambient": 5.4, "ambient_col": Color(0.44, 0.52, 0.5),
		"fog": Color(0.17, 0.205, 0.2), "fog_density": 0.017, "fog_sky": 0.86, "scatter": 0.14, "volumetric": 0.008, "shafts": 0.8, "exposure": 1.45, "saturation": 0.8}
	if late:
		o = {"high": Color(0.012, 0.017, 0.026), "low": Color(0.05, 0.066, 0.08), "cloud": Color(0.012, 0.016, 0.022), "glow": Color(0.36, 0.44, 0.5), "glow_power": 0.2, "cover": 0.6,
			"sun_dir": Vector3(-0.35, 0.55, -0.75), "sun": Color(0.55, 0.7, 0.86), "sun_energy": 2.6, "ambient": 5.6, "ambient_col": Color(0.27, 0.36, 0.44),
			"fog": Color(0.036, 0.05, 0.06), "fog_density": 0.019, "fog_sky": 0.94, "scatter": 0.2, "volumetric": 0.009, "shafts": 0.7, "exposure": 1.4, "saturation": 0.68}
	if Mood.plain():
		o["ambient"] *= 2.0 if late else 0.9
		o["sun_energy"] *= 4.0 if late else 1.1
	return o


func enter(p: Dictionary) -> void:
	var st: Dictionary = p.get("state", {})
	if st.get("zone", "") != "greatwood":
		st["zone"] = "greatwood"
		st["pos"] = [Greatwood.ENTRY.x, Greatwood.ENTRY.y]
		st["yaw"] = PI / 2.0
	p["state"] = st
	super(p)
	if not flag("g_in"):
		mark("g_in")
		_auto("The Harrow Wood")
		await wait(2.0)
		narrate(line("g_enter"), true)


func load_zone(_z: String) -> void:
	zone = "greatwood"
	state["zone"] = zone
	lines = lines.merged(JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/greatwood.json"))["narration"], true)
	night = flag("v_bell")
	wood = Greatwood.new()
	land = wood
	viewport.add_child(land)
	land.build(true)
	wood.night(true)
	mood = Mood.make(viewport, weather(night))
	land.mirror(weather(night))
	viewport.add_child(body)
	body.hero.visible = true
	_first_person_body()
	pos = Vector2(state["pos"][0], state["pos"][1])
	vel = Vector2.ZERO
	yaw_t = state["yaw"]
	cam_yaw = yaw_t
	ground_y = land.height(pos.x, pos.y)
	arm(state["weapon"])
	hands.set_sheathed(true)
	_dress_wood()
	_dress_camp()
	CultMouth.build(self, wood.spots["cult_mouth"], wood.spots["cult_yaw"])
	Linnet.place(self, wood.spots["wander"])
	Byways.place(self)
	_sounds()


func _sounds() -> void:
	if fight and fight.on:
		return
	var c := 1.0 - smoothstep(3.0, 22.0, absf(pos.x - Greatwood.brook_x(pos.y)))
	var f := 1.0 - smoothstep(2.0, 14.0, pos.distance_to(Greatwood.BANDITS))
	Sfx.loop("amb_forest", -13.0 - 8.0 * woods.still, 1.0)
	Sfx.loop("village_wind", -18.0 if not night else -16.0, 1.2)
	Sfx.loop("amb_creek", linear_to_db(maxf(0.002, 0.22 * c)), 0.8)
	Sfx.loop("village_fire", linear_to_db(maxf(0.002, 0.2 * f)), 0.8)
	Music.play("music_night" if night else "music_wood", 6.0)


func among_trees() -> float:
	return 1.0


# ---------------- things to find ----------------
func _read(id: String, label: String, spot, up: float, r: float = REACH, off := Vector2.ZERO) -> void:
	var at: Vector2 = (wood.spots[spot] if spot is String else spot) + off
	thing(id, label, at, up, func(): await _read_once("g_" + id, "g_" + id), Callable(), true, r)


func _dress_wood() -> void:
	thing("back", "Take the road back to Dunmarrow", Vector2(852.5, 30), 1.2, _to_village, Callable(), false, 3.4)
	_read("sign", "Read the signpost", "sign", 1.7, 2.8)
	_read("wayside", "Read the shrine", "wayside", 1.1, 2.7)
	_read("shoes", "Look at the little shoes", "shoes", 0.2, 2.6)
	_read("lea_grave", "Read the stone", "lea_grave", 0.6, 2.7, Vector2(-0.9, 0))
	_read("pond", "Look into the pond", "pond", 0.3, 2.8)
	_read("mill_door", "Try the mill door", "windmill_door", 1.2, 2.6)
	_read("trampled", "Kneel in the flattened wheat", "trampled", 0.2, 2.8)
	_read("cage", "Look at the cage", "cage", 1.7, 3.0)
	_read("seat", "Look at the lord's seat", "ruin_seat", 1.0, 2.8, Vector2(0, -0.6))
	_read("lookout", "Look out over the wood", "ruin_walk", 1.3, 2.4, Vector2(-0.6, 0))
	_read("table", "Read what lies on the table", "shack_table", 1.0, 2.4)
	_read("marks", "Look at the notches by the door", "shack_marks", 1.4, 2.3, Vector2(0.2, 0.3))
	thing("ring", "Step into the ring", wood.spots["ring"], 0.2, _ring, Callable(), true, 2.6)
	thing("shack_bed", "Lie down for a while", wood.spots["shack_bed"], 0.6, _rest, func(): return not flag("g_rested"), true, 2.4)
	thing("snare", "Look at the snare", wood.spots["snare"], 0.3, _snare, func(): return not flag("g_snare"), true, 2.6)
	lootable("g_scarecrow", wood.spots["scarecrow"] + Vector2(-0.3, 0.1), 1.3, Callable(), 2.6)
	lootable("g_cart", wood.spots["cart"], 0.8, Callable(), 2.6)
	lootable("g_tower", wood.spots["ruin_tower"], 0.4, Callable(), 2.6)
	Ship.crate(land, land.at3(wood.spots["ruin_tower"], 0.0), 0.55, 0.4)
	land.block(wood.spots["ruin_tower"], 0.42)
	# a young fir with a wire in it
	var s: Vector2 = wood.spots["snare"]
	Kit.beam(land, land.at3(s + Vector2(-0.6, 0), -0.1), land.at3(s + Vector2(-0.1, 0.1), 0.95), 0.02, wood.dark)
	Kit.beam(land, land.at3(s + Vector2(-0.1, 0.1), 0.95), land.at3(s, 0.12), 0.004, wood.iron, 4)
	# the man who came down the trail from the other side, and sat down
	_dead(SHEPHERD, wood.spots["runner"], 0.9, "dead_sit")
	lootable("g_runner", wood.spots["runner"], 0.5, Callable(), 2.7)
	# whoever defended the hall, a long time ago
	_dead({"body": "male", "hairStyle": "Bald", "skin": "#8a7a66", "complexion": "Old", "face": {"Cheeks_Hollow": 1.0, "Face_Aged": 1.0}, "outfit": [["Peasant/Legs", 1, "#3c3830"], ["Peasant/Body", 1, "#3c3830"], ["Gear/Mail", 1, "#4a4440"]]}, Greatwood.RUIN + Vector2(3.6, -11.6), -0.7, "dead_sit")
	lootable("g_warden", Greatwood.RUIN + Vector2(3.4, -11.2), 0.5, Callable(), 2.7)


func _spent(id: String) -> bool:
	return flag("g_" + id)


func _to_village() -> void:
	busy = true
	play = false
	await fade_wait(1.0, 1.4)
	state["zone"] = "village"
	state["pos"] = [VILLAGE_ROAD.x, VILLAGE_ROAD.y]
	state["yaw"] = -PI / 2.0
	Game.go("village", {"character": hero_c, "path": path_name, "run": run_id, "state": state})


func _ring() -> void:
	if flag("g_ring"):
		narrate(line("g_ring_again"), true)
		return
	mark("g_ring")
	busy = true
	Sfx.play("village_hum", -14.0, 0.8)
	narrate(line("g_ring"), true)
	await wait(2.4)
	busy = false
	var r: Dictionary = await roll("The Ring", line("g_ring_why"), "instinct", 12)
	take_roll(r)
	if r["ok"]:
		state["hope"] = mini(6, int(state["hope"]) + 1)
		narrate(line("g_ring_ok"), true)
	else:
		state["stress"] = mini(int(stats["stress"]), int(state["stress"]) + 1)
		narrate(line("g_ring_fail"), true)


func _rest() -> void:
	mark("g_rested")
	busy = true
	await fade_wait(1.0, 1.6)
	state["hp"] = mini(int(stats["hp"]), int(state["hp"]) + 2)
	state["stress"] = maxi(0, int(state["stress"]) - 2)
	narrate(line("g_rest"), true)
	await wait(2.6)
	busy = false
	fade_to(0.0, 2.0)


func _snare() -> void:
	mark("g_snare")
	await _reach_out(true)
	var r: Dictionary = await roll("The Snare", line("g_snare_why"), "finesse", 11)
	take_roll(r)
	if r["ok"]:
		narrate(line("g_snare_ok"), true)
		gain("wolf_pelt")
	else:
		hurt(1)
		shake = 0.5
		Sfx.play("hit_flesh", -8.0)
		narrate(line("g_snare_fail"), true)


# ---------------- the camp ----------------
func _dress_camp() -> void:
	gang.clear()
	var c := Greatwood.BANDITS
	for b in BANDITS:
		var a := Actor.person(b[0]["body"], "", [], b[0])
		land.add_child(a)
		_dusk(a)
		a.ground = land.height
		a.snap(land.at3(c + b[1]), atan2(-(b[1] as Vector2).x, -(b[1] as Vector2).y))
		var fell: Array = state.get("g_fallen", [])
		if not fell.is_empty():              # there was a fight about it
			var f: Array = fell[gang.size()]
			a.snap(land.at3(Vector2(f[0], f[1])), f[2])
			a.pose("dead_side", 0.0)
			if a.hero.player:
				a.hero.player.speed_scale = 0.0
		else:
			a.pose(b[2], 0.0)
			a.behave("breathe")
		gang.append(a)
	if flag("g_gang_dead"):
		_strip()
	thing("gang", "Talk to the man by the fire", Vector2.ZERO, 1.4, _toll, func(): return flag("g_toll") and not holds("g_paid|g_thrown|g_gang_dead"), false, 2.8)
	things[-1]["at"] = land.at3(c + BANDITS[0][1], 1.4)
	thing("bandit_chest", "Open their crate", wood.spots["bandit_chest"], 0.5, _bandit_chest, func(): return not Loot.empty(state, "g_bandits") and not (fight and fight.on), true, 2.5)


func bystanders() -> Array:
	return super() + ([] if flag("g_gang_dead") else gang)


## They want a toll. Nobody has to like it, and nobody has to pay it.
func _toll() -> void:
	mark("g_toll")
	busy = true
	vel = Vector2.ZERO
	var a := gang[0]
	a.pose("stand", 0.5)
	a.look(cam_p)
	var g := aim_at(cam_p, a.head())
	yaw_t = g.x
	pitch_t = clampf(g.y, -0.5, 0.4)
	await say("Corrin", line("g_toll_1"))
	await say("Corrin", line("g_toll_2"))
	var o := ["Pay the toll. (8 pennies)", "\"I've just walked out of Dunmarrow. Do I look as if I have money?\"", "Put your hand on your blade and say nothing.", "Step back."]
	if int(state["coin"]) < 8:
		o.remove_at(0)
	var n: int = await choose(o) + (4 - o.size())
	match n:
		0:
			state["coin"] = int(state["coin"]) - 8
			Sfx.play("pickup", -8.0, 1.3)
			mark("g_paid")
			await say("Corrin", line("g_toll_paid"))
			await say("Corrin", line("g_toll_rumour"))
		1, 2:
			busy = false
			var r: Dictionary = await roll("Talk Your Way In" if n == 1 else "Stare Them Down", line("g_toll_why"), "presence" if n == 1 else "strength", 12)
			take_roll(r)
			busy = true
			if r["ok"]:
				mark("g_paid")
				await say("Corrin", line("g_toll_talked" if n == 1 else "g_toll_stared"))
				await say("Corrin", line("g_toll_rumour"))
			else:
				await say("Corrin", line("g_toll_no"))
				if n == 2:
					await _brawl()
					return
				await _throw_out()
		_:
			await say("Corrin", line("g_toll_back"))
	a.pose("arms_crossed", 0.6)
	busy = false


func _bandit_chest() -> void:
	if holds("g_chest_free|g_gang_dead"):
		await search("g_bandits")
		return
	await _reach_out(true)
	var r: Dictionary = await roll("Light Fingers", line("g_chest_why"), "finesse", 13 if flag("g_paid") else 14)
	take_roll(r)
	if r["ok"]:
		mark("g_chest_free")
		narrate(line("g_chest_ok"), true)
		await search("g_bandits")
	else:
		await say("Corrin", line("g_chest_no"))
		await _brawl()


## Three of them, and no more talking.
func _brawl() -> void:
	busy = true
	vel = Vector2.ZERO
	mark("g_toll")
	book.close()
	var f := Fight.new()
	f.setup(self)
	f.arena = Greatwood.BANDITS
	f.radius = 10.0
	f.back = [1081.0, 21.5, PI / 2.0]
	var many := Party.active(state).size() - 1         # one alone has it hard enough, four of them do not
	for i in gang.size():
		gang[i].behave("breathe")
		gang[i].set_weapons([["longsword", "battleaxe", "shortbow"][i]])
		gang[i].pose("guard", 0.3)
		gang[i].look(eyes())
		var n := f.foe("bandit_archer" if i == 2 else "bandit", gang[i], {"name": ["Corrin", "Bandit", "Bandit Archer"][i]})
		n.hp_max = maxi(2, n.hp_max + (many if many >= 0 else -1))
		n.hp = n.hp_max
		if many < 0:
			n.o["attack"] = int(n.o.get("attack", 0)) - 1
	fight = f
	var won := await f.begin()
	if not won or not is_inside_tree():
		return
	mark("g_gang_dead")
	state["g_fallen"] = gang.map(func(a): return [snappedf(a.position.x, 0.01), snappedf(a.position.z, 0.01), snappedf(a.facing, 0.01)])
	_strip()
	busy = false
	play = true
	narrate(line("g_fight_won"), true)
	_sounds()
	_auto("The Harrow Wood")


func _strip() -> void:
	lootable("g_corrin", Vector2(gang[0].position.x, gang[0].position.z), 0.35, func(): return not (fight and fight.on), 2.7)


## Out on the road, a little poorer and a little sorer.
func _throw_out() -> void:
	busy = true
	mark("g_thrown")
	Sfx.play("hit_flesh", -3.0)
	shake = 1.0
	hurt(1)
	state["coin"] = maxi(0, int(state["coin"]) - 5)
	await fade_wait(1.0, 0.6)
	pos = Vector2(1066.0, 7.0)
	vel = Vector2.ZERO
	yaw_t = -PI / 2.0
	cam_yaw = yaw_t
	ground_y = land.height(pos.x, pos.y)
	await wait(0.9)
	fade_to(0.0, 1.8)
	narrate(line("g_thrown"), true)
	busy = false


# ---------------- every frame ----------------
func _triggers() -> void:
	for s in SEEN:
		if not flag(s[0]) and pos.distance_to(wood.spots[s[1]]) < s[2]:
			mark(s[0])
			narrate(line(s[0]))
			return
	if not flag("g_lea") and pos.distance_to(Greatwood.LEA) < Greatwood.LEA_R - 5.0:
		mark("g_lea")
		narrate(line("g_lea"))
	elif not flag("g_toll") and pos.distance_to(Greatwood.BANDITS) < 6.0:
		_toll()


func _nudge() -> void:
	var all: Array = lines["g_nudge"]
	narrate(all[nudge_n % all.size()])
	nudge_n += 1


func _weather(dt: float) -> void:
	if int(time) != int(time - dt) and not cutscene:
		_sounds()
	if holds("g_gang_dead") or fight and fight.on:
		return
	for a in gang:                          # nobody walks through anybody
		var p := Vector2(a.position.x, a.position.z)
		if not talking and p.distance_to(pos) < 0.62:
			pos = land.settle(p + (pos - p).normalized() * 0.62)


func is_night() -> bool:
	return night


# ---------------- saving ----------------
func save_now(kind: String) -> bool:
	if not can_save() and kind != "Auto Save":
		return false
	return _store("The Harrow Wood", kind)


func can_skip() -> bool:
	return false
