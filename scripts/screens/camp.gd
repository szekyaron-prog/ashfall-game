extends WildScreen
## The camp: a small place of its own, in the likeness of wherever the company stopped. Everyone who
## has joined is here, also those who don't walk along. state.camp says where to go back to.

const Ground = preload("res://scripts/world/camp_ground.gd")

var camp: Ground
var told := false            # tonight's talk by the fire has been


static func night(theme: String, dawn: bool) -> Dictionary:
	var o: Dictionary
	if theme in Ground.INDOORS:
		o = {"high": Color(0, 0, 0), "low": Color(0, 0, 0), "cloud": Color(0, 0, 0), "sun_energy": 0.0, "ambient": 3.2, "ambient_col": Color(0.36, 0.4, 0.44),
			"fog": Color(0.016, 0.019, 0.021), "fog_density": 0.016, "volumetric": 0.018, "exposure": 1.45, "saturation": 0.75}
	else:
		o = {"high": Color(0.014, 0.019, 0.03), "low": Color(0.05, 0.064, 0.08), "cloud": Color(0.012, 0.016, 0.021), "glow": Color(0.36, 0.42, 0.48), "glow_power": 0.22, "cover": 0.55,
			"sun_dir": Vector3(-0.35, 0.6, -0.65), "sun": Color(0.55, 0.68, 0.84), "sun_energy": 1.7, "ambient": 3.6, "ambient_col": Color(0.28, 0.36, 0.44),
			"fog": Color(0.034, 0.044, 0.056), "fog_density": 0.02, "fog_sky": 0.9, "scatter": 0.18, "volumetric": 0.011, "shafts": 0.7, "exposure": 1.4, "saturation": 0.74}
		if dawn:
			o.merge({"high": Color(0.05, 0.06, 0.08), "low": Color(0.23, 0.21, 0.2), "cloud": Color(0.05, 0.05, 0.058), "glow": Color(0.8, 0.55, 0.38), "sun": Color(0.85, 0.7, 0.55), "sun_dir": Vector3(0.75, 0.22, -0.5),
				"ambient": 4.6, "fog": Color(0.13, 0.135, 0.145)}, true)
	if Mood.plain():
		o["ambient"] *= 1.8
		o["sun_energy"] *= 3.0
	return o


func enter(p: Dictionary) -> void:
	var st: Dictionary = p.get("state", {})
	var c: Dictionary = st.get_or_add("camp", {"screen": "wild", "zone": st.get("zone", "beach"), "pos": st.get("pos", [-3.0, 11.5]), "yaw": st.get("yaw", PI), "theme": "wood"})
	if st.get("zone", "") != "camp":
		st["zone"] = "camp"
		st["pos"] = [Ground.ENTRY.x, Ground.ENTRY.y]
		st["yaw"] = PI
	st["camp"] = c
	p["state"] = st
	super(p)
	told = state["camp"].get("told", false)
	if not state["camp"].get("told", false):
		_auto("The Camp")
	if not flag("camped"):
		mark("camped")
		tutorial = line("tut_camp")
		_clear_tutorial("tut_camp", 12.0)


# ---------------- the place ----------------
func load_zone(z: String) -> void:
	zone = z
	state["zone"] = z
	if land:
		viewport.remove_child(body)
		land.queue_free()
	things.clear()
	floats.clear()
	people.clear()
	camp = Ground.new()
	camp.theme = state["camp"]["theme"]
	camp.who = Party.joined(state)
	land = camp
	viewport.add_child(land)
	land.build(true)
	_air_again()
	viewport.add_child(body)
	body.hero.visible = true
	_first_person_body()
	pos = Vector2(state["pos"][0], state["pos"][1])
	vel = Vector2.ZERO
	yaw_t = state["yaw"]
	cam_yaw = yaw_t
	pitch_t = -0.05
	ground_y = land.height(pos.x, pos.y)
	arm(state["weapon"])
	hands.set_sheathed(true)
	for id in Party.joined(state):
		_settle_in(id)
	film_talks()
	redress()
	_eyes_adjust()
	thing("bed", "Lie down and sleep", Ground.BED, 0.35, _sleep, func(): return not _slept(), true, 2.6)
	thing("out", "Break camp", Ground.OUT, 1.2, _break_camp, Callable(), true, 3.0)
	thing("fire", "Sit by the fire", Ground.C, 0.5, _evening, func(): return not told and not _slept(), true, 2.6)
	_sounds()


func _air_again() -> void:
	if not mood.is_empty():
		(mood["node"] as Node).queue_free()
		(mood["sun"] as Node).queue_free()
	var o := night(camp.theme, _slept())
	mood = Mood.make(viewport, o)
	land.mirror(o)


func _sounds() -> void:
	var t := camp.theme
	Sfx.scene({"village_fire": -15.0, ("amb_cave" if camp.in_cave() else ("amb_ocean" if t == "shore" else "village_wind")): -14.0 if t != "shore" else -17.0}.merged({} if camp.in_cave() or t == "shore" else {"amb_forest": -23.0}), 2.0)
	Music.play("music_night", 6.0)


func among_trees() -> float:
	return 0.6 if state["camp"]["theme"] in ["wood", "hollow", "bandit", "shack", "ruin"] else 0.0


func is_night() -> bool:
	return true


func _slept() -> bool:
	return state.get("camp", {}).get("slept", false)


# ---------------- the people ----------------
## Someone in their own place by the fire.
func _settle_in(id: String) -> void:
	var c := Party.look(state, id)
	if c.has("at_camp") and Party.worn(state, id, "body") == "":      # out of the leathers, unless there is armor
		c["outfit"] = c["at_camp"]
	var a := _person(c)
	var at: Vector2 = camp.spots[id]
	a.snap(land.at3(at), atan2(Ground.C.x - at.x, Ground.C.y - at.y))
	a.pose(camp_pose(id), 0.0)
	people[id] = a
	company._tag(id, a, "Talk to " + Party.called(id))
	if not camp_pose(id) in ["sit", "kneel"]:
		land.block(at, 0.3)


func camp_pose(id: String) -> String:
	return Party.sheet(id).get("camp", {}).get("pose", "stand")


## Traders trade here too.
func _spent(id: String) -> bool:
	return id == "out"


## What is said by the fire, one talk for each camp.
func _evening() -> void:
	if told:
		return
	told = true
	state["camp"]["told"] = true
	busy = true
	vel = Vector2.ZERO
	var n := _tonight()
	if n.is_empty():
		await _reach_out()
		busy = true
		narrate("You hold your hands out to the fire. It's glad of the company, or it's just burning.", true)
	else:
		mark("night_" + n["id"])
		await converse(Party.sheet(n["leaves"])["leaves"]["lines"] if n.has("leaves") else n["lines"])
		if n.has("choose") or n.has("parts"):
			await _follow(n, n["who"][0])
	busy = false


func _tonight() -> Dictionary:
	var bad := Hearts.strain(self)
	if not bad.is_empty():
		return bad
	for n in Party.data()["nights"]:
		if flag("night_" + n["id"]):
			continue
		if n.has("leaves"):
			if flag("left_" + n["leaves"]):
				return n
			continue
		if _open(n) and n["who"].all(func(id): return people.has(id)) and not (n["id"] == "first" and people.is_empty()):
			return n
	return {}


# ---------------- the night ----------------
## Somebody else is in the player's sleep. The screen is dark before and after.
func _dream(d: Dictionary) -> void:
	zone = "dream"
	viewport.remove_child(body)
	land.queue_free()
	things.clear()
	floats.clear()
	people.clear()
	land = DreamDeck.new()
	viewport.add_child(land)
	land.build(true)
	(mood["node"] as Node).queue_free()
	(mood["sun"] as Node).queue_free()
	mood = Mood.make(viewport, DreamDeck.air())
	viewport.add_child(body)
	pos = DreamDeck.YOU
	Hearts.cast_dream(self, d)
	film_talks()
	redress()
	_eyes_adjust()
	Sfx.scene({"amb_cave": -12.0, "amb_ocean": -24.0}, 1.5)
	Music.play("music_night", 6.0)
	await wait(0.6)
	fade_to(0.0, 2.4)
	await Hearts.play_dream(self, d)
	floats.clear()
	load_zone("camp")


func _sleep() -> void:
	if not told and not _tonight().is_empty():
		await _evening()
	busy = true
	var m := RestMenu.new(self, true)
	panel = m
	if Game.testing and test_rest:
		m.rest()
	else:
		await m.closed
	if not m.rested:
		busy = false
		return
	play = false
	await fade_wait(1.0, 2.0)
	state["camp"]["slept"] = true
	var d := Hearts.dream(self)
	if d.is_empty():
		_air_again()
	else:
		await _dream(d)
	pos = land.settle(Ground.BED + Vector2(0.9, 0.7))
	yaw_t = atan2(Ground.C.x - pos.x, Ground.C.y - pos.y)
	cam_yaw = yaw_t
	pitch_t = -0.05
	ground_y = land.height(pos.x, pos.y)
	Sfx.loop("village_fire", -24.0, 1.0)
	await wait(1.0)
	fade_to(0.0, 2.6)
	narrate(m.words(), true)
	play = true
	busy = false
	_auto("The Camp")


var test_rest := true        # tests: rest at once with the moves the menu proposes


## Back to where they stopped.
func _break_camp() -> void:
	busy = true
	if not _slept():
		if await choose(["Leave without sleeping.", "Stay."]) == 1:
			busy = false
			return
	play = false
	var c: Dictionary = state["camp"]
	state["zone"] = c["zone"]
	state["pos"] = c["pos"]
	state["yaw"] = c["yaw"]
	state.erase("camp")
	await fade_wait(1.0, 1.4)
	Game.go(c["screen"], {"character": hero_c, "path": path_name, "run": run_id, "state": state})


func why_no_rest() -> String:
	return "Your bed is by the fire"


# ---------------- every frame ----------------
func _triggers() -> void:
	if not told and not _slept() and pos.distance_to(Ground.C) < 2.9:
		_evening()


func _nudge() -> void:
	pass


func _weather(_dt: float) -> void:
	pass


## No swords among friends.
func holster() -> void:
	pass


func save_now(kind: String) -> bool:
	if not can_save() and kind != "Auto Save":
		return false
	return _store("The Camp", kind)


func can_skip() -> bool:
	return false
