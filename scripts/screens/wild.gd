class_name WildScreen
extends WorldScreen
## The shore, the forest and the den: waking up, walking, searching, the rune stones, saving. Seen out of the
## player's own eyes, over the shoulder or from above (outlook.gd). The fights are in fight.gd and den_fight.gd.

const WALK := 2.25
const RUN := 3.9
const REACH := 2.4
const STONE_ORDER := ["wave", "root", "claw", "moon"]
const FACES := 1 << 9               # the layer that near_light shines on
const LIT_IN_TALKS := 1 | FACES
const GAUGE_AT := Vector2(960, 1022)

var run_id := ""
var state := {}
var stats := {}
var zone := ""
var land: Wilds
var mood := {}
var body: Actor
var eye := 1.62

# feet and head
var pos := Vector2.ZERO
var vel := Vector2.ZERO
var yaw_t := 0.0             # where the mouse points; the head follows a little late
var pitch_t := 0.0
var play := false            # the player has control
var stride := 0.0
var _foot := 0
var bob_now := 0.0
var lean := 0.0
var ground_y := 0.0
var crouch := 0.0            # lowers the eye (reaching down, hurt)
var lids := 0.0              # closed eyes, 0 to 1

# the hands, held up in front of the eyes
const Hands = preload("res://scripts/world/hands.gd")
var hands: Hands
var left_p := Vector3(-0.2, -0.7, -0.2)
var left_w := 0.0

var things := []             # what can be used: {id, label, at, r, act, cond, glint}
var near_thing = null
var busy := false
var idle_t := 0.0
var nudge_n := 0
var art: ItemArt
var hud: Hud
var book: Book            # pack, map, journal and character page
var panel = null           # an open LootMenu or TradeMenu, over the world
var _known := {}            # the quests as last seen, to notice what changes
var _flags_were := 0
var floats := []             # numbers that hang in the air: {text, small, at, t, col, size}
var fight: Fight
var end_card := 0.0
var saved_t := 0.0
var forest_k := 0.0
var cams: TalkCam            # films conversations, in places where there is someone to talk to
var near_light: OmniLight3D
var people := {}             # id -> Actor: who can be talked to here
var company: Company         # those who came along, and those still to be met
var mates := {}              # id -> Actor: the companions walking with the player
var woods: WoodSounds        # what is heard between the trees
var faces: Faces             # portraits of the player and the companions
var top: TopCam              # the camera from above
var solids: Solids           # what stands in a camera's way
var outlook: Outlook         # which of the three views the player walks about in


static func air(zone_name: String) -> Dictionary:
	match zone_name:
		"beach":
			return {"high": Color(0.05, 0.06, 0.07), "low": Color(0.2, 0.22, 0.22), "cloud": Color(0.035, 0.04, 0.045), "glow": Color(0.95, 0.72, 0.45), "glow_power": 0.45, "cover": 0.6,
				"sun_dir": Vector3(-0.32, 0.4, -0.86), "sun": Color(1.0, 0.8, 0.58), "sun_energy": 2.2, "ambient": 1.5, "ambient_col": Color(0.42, 0.5, 0.54),
				"fog": Color(0.13, 0.15, 0.155), "fog_density": 0.012, "fog_sky": 0.35, "scatter": 0.25, "volumetric": 0.007, "shafts": 1.6, "exposure": 1.35, "saturation": 0.72}
		"valley":
			return {"high": Color(0.05, 0.06, 0.075), "low": Color(0.2, 0.2, 0.19), "cloud": Color(0.04, 0.046, 0.055), "glow": Color(0.75, 0.6, 0.42), "glow_power": 0.3, "cover": 0.6,
				"sun_dir": Vector3(-0.5, 0.3, -0.8), "sun": Color(0.8, 0.72, 0.58), "sun_energy": 1.0, "ambient": 1.5, "ambient_col": Color(0.36, 0.44, 0.5),
				"fog": Color(0.12, 0.135, 0.145), "fog_density": 0.012, "fog_sky": 0.6, "scatter": 0.25, "volumetric": 0.006, "shafts": 1.4, "exposure": 1.35, "saturation": 0.7}
		"lair":
			return {"high": Color(0, 0, 0), "low": Color(0, 0, 0), "cloud": Color(0, 0, 0), "sun_energy": 0.0, "ambient": 1.5, "ambient_col": Color(0.38, 0.48, 0.5),
				"fog": Color(0.02, 0.026, 0.026), "fog_density": 0.02, "volumetric": 0.022, "exposure": 1.5, "saturation": 0.75}
	return {"high": Color(0.035, 0.045, 0.05), "low": Color(0.125, 0.15, 0.15), "cloud": Color(0.022, 0.028, 0.032), "glow": Color(0.62, 0.68, 0.58), "glow_power": 0.24, "cover": 0.66,
		"sun_dir": Vector3(-0.32, 0.46, -0.86), "sun": Color(0.76, 0.84, 0.76), "sun_energy": 1.9, "ambient": 4.3, "ambient_col": Color(0.33, 0.41, 0.41),
		"fog": Color(0.062, 0.083, 0.086), "fog_density": 0.034, "fog_sky": 0.97, "scatter": 0.25, "volumetric": 0.012, "shafts": 1.0, "exposure": 1.35, "saturation": 0.62}


func enter(p: Dictionary) -> void:
	hero_c = (p.get("character", {}) as Dictionary).duplicate(true)      # older saves in the list keep theirs
	path_name = p.get("path", "Strenuous")
	run_id = p.get("run", "")
	stats = Game.derive(hero_c, true)
	state = {"pack": {}, "worn": {}, "zone": "beach", "pos": [-3.0, 11.5], "yaw": PI, "flags": {}, "potions": 0, "oil": 0, "coin": 0, "loot": {}, "weapon": "", "hp": stats["hp"], "stress": 0, "hope": 2, "armor": armor_max()}
	state.merge(p.get("state", {}), true)
	state["level"] = Levels.of(hero_c)
	var grew := Levels.catch_up(state)
	stats = Items.dress(stats, state)
	state["armor"] = mini(int(state["armor"]), armor_max())
	if state["zone"] == "ship":
		state["zone"] = "beach"
	build_view(0.77)
	want_capture = true
	camera.fov = 70.0
	art = ItemArt.new()
	add_child(art)
	hud = Hud.new(self, art)
	faces = Faces.new()
	add_child(faces)
	book = Book.new(self, art)
	company = Company.new(self)
	top = TopCam.new(self)
	solids = Solids.new(self)
	outlook = Outlook.new(self)
	woods = WoodSounds.new()
	viewport.add_child(woods)
	_known = Quests.snapshot(state)
	body = Actor.create(hero_c.merged({"cls": "ragged"}, true), [])
	hands = Hands.new()
	camera.add_child(hands)
	load_zone(state["zone"])
	Encounters.lay_out(self)
	if zone == "beach" and not flag("awake"):
		_wake()
	else:
		fade_to(0.0, 1.6)
		play = true
		refresh_objective()
	if grew:
		hud.tell([["Experience", {"title": "%d XP for what you have done so far" % int(state["xp"]), "kind": "main"}]])
	_level_word()


func leave() -> void:
	super()
	TopCam.cut(0.0, Vector4.ZERO, Vector4.ZERO, Vector3.ZERO)
	Sfx.scene({}, 1.0)


func armor_max() -> int:
	return stats["score"]


func flag(k: String) -> bool:
	return state["flags"].get(k, false)


func mark(k: String) -> void:
	state["flags"][k] = true
	idle_t = 0.0
	nudge_n = 0


# ---------------- places ----------------
func load_zone(z: String) -> void:
	zone = z
	state["zone"] = z
	if land:
		viewport.remove_child(body)
		land.queue_free()
		(mood["node"] as Node).queue_free()
		(mood["sun"] as Node).queue_free()
	things.clear()
	floats.clear()
	land = Wilds.new()
	viewport.add_child(land)
	land.build(z != "lair")
	mood = Mood.make(viewport, air("lair" if z == "lair" else "beach"))
	land.mirror(air("forest"), 0.06)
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
	if z == "lair":
		_dress_den()
		Sfx.scene({"amb_cave": -9.0}, 2.5)
		Music.play("music_den")
	else:
		_dress_shore()
		_dress_forest()
		forest_k = -1.0
	_sounds()


func _sounds() -> void:
	if zone == "lair":
		return
	var f := smoothstep(-4.0, -30.0, pos.y)
	var c := 1.0 - smoothstep(4.0, 26.0, absf(pos.y + 62.0))
	Sfx.loop("amb_ocean", linear_to_db(maxf(0.012, 0.42 * (1.0 - f))), 0.6)
	Sfx.loop("amb_forest", linear_to_db(maxf(0.01, 0.3 * f)) - 8.0 * woods.still, 1.0)
	Sfx.loop("amb_creek", linear_to_db(maxf(0.002, 0.26 * c)), 0.6)
	# the wood takes over under the trees and lets go only back on the sand
	if flag("awake"):
		Music.play("music_wood" if f > (0.25 if Music.piece == "music_wood" else 0.6) else "music_shore", 6.0)


## How deep in a wood the player is, 0 to 1. Decides how much of WoodSounds is heard.
func among_trees() -> float:
	return smoothstep(-4.0, -30.0, pos.y) if zone != "lair" else 0.0


## Cold, dirty and wet: skin painted for a bright menu stage would glow out here.
static func _dusk(a: Actor) -> void:
	if a.hero:
		_grime(a.hero)


static func _grime(h: HeroModel) -> void:
	for m in h.skin_mats:
		m.albedo_color = m.albedo_color * Color(0.42, 0.37, 0.34)
	_grime_clothes(h)


static func _grime_clothes(h: HeroModel) -> void:
	if h.cls == "ragged" and h.outfit_node:   # eleven days in the hold
		for mi in HeroModel._all(h.outfit_node, "MeshInstance3D"):
			for i in (mi as MeshInstance3D).mesh.get_surface_count():
				var cloth := (mi as MeshInstance3D).get_active_material(i) as BaseMaterial3D
				if cloth:
					cloth = cloth.duplicate()
					cloth.albedo_color = cloth.albedo_color * (Color(0.4, 0.34, 0.28) if cloth.resource_name in ["Cloth_Peasant", "Skin_body"] else Color(0.72, 0.68, 0.62))
					(mi as MeshInstance3D).set_surface_override_material(i, cloth)


## The player's own body: no head or hair in the way of the eyes.
func _first_person_body() -> void:
	if body.hero.skeleton == null:
		return
	eye = clampf(body.head().y - body.global_position.y + 0.09, 1.2, 1.95)
	body.hero.set_hair("")
	if body.hero.neck_node:
		body.hero.neck_node.visible = false
	_dusk(body)
	var sk := body.hero.skeleton
	var i := sk.find_bone("mixamorig_Head")
	if i >= 0:
		sk.set_bone_pose_scale(i, Vector3.ONE * 0.001)
		var lay := body.layer
		var gone := [i, sk.find_bone("mixamorig_LeftArm"), sk.find_bone("mixamorig_RightArm")]   # the arms are in hands.gd
		lay.overlay = func(_p, _t):
			for k in gone:
				sk.set_bone_pose_scale(k, Vector3.ONE * 0.001)
		lay.to({"spine": Vector3(0.05, 0, 0)}, 0.0)


## Puts what is worn on the body under the eyes, on the hands before them and on the player seen in talks.
func redress() -> void:
	for q in [[body.hero, ["head", "shoulders", "cloak"]], [hands.hero, ["head", "shoulders", "cloak", "legs", "feet"]], [cams.me.hero if cams else null, []]]:
		var h: HeroModel = q[0]
		if h == null or h.skeleton == null:
			continue
		var was := h.outfit_node
		h.set_outfit(Items.outfit(state, q[1]))
		if h.outfit_node == was:
			continue
		_grime_clothes(h)
		for mi in HeroModel._all(h.outfit_node, "MeshInstance3D"):
			if h == hands.hero:
				(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			elif h != body.hero:
				(mi as MeshInstance3D).layers = LIT_IN_TALKS
	outlook.redress()


func arm(id: String) -> void:
	if id != "" and int(state["pack"].get(id, 0)) <= 0:   # saves from before the pack
		Items.gain(state, id)
	state["weapon"] = id
	hands.dress(hero_c, id)
	_grime(hands.hero)
	redress()
	hands.set_sheathed(id == "" or _put_away())


## Is the weapon in its scabbard? (Kept in the save.)
func _put_away() -> bool:
	return bool(state.get("sheathed", false))


## R: into the scabbard, or out of it.
func holster() -> void:
	if state["weapon"] == "" or not play or busy or modal() or hands.is_attacking():
		return
	state["sheathed"] = not _put_away()
	if outlook.outside():
		hands.set_sheathed(_put_away())
		Sfx.play("sheathe" if _put_away() else "draw_blade", -7.0)
	elif _put_away():
		hands.sheathe()
	else:
		hands.draw()
	if tutorial == line("tut_holster"):
		tutorial = ""


## A fight does not wait for a scabbard.
func ready_weapon() -> void:
	if state["weapon"] == "":
		return
	state["sheathed"] = false
	if outlook.outside():      # the figure has it in its hand
		if hands.is_sheathed():
			Sfx.play("draw_blade", -7.0)
		hands.set_sheathed(false)
		return
	hands.draw()
	await until(func(): return hands.is_out() or outlook.outside())


## Something new for the pack, with a word on the screen.
func gain(id: String, n: int = 1) -> void:
	Items.gain(state, id, n)
	if n > 0:
		var o := Items.info(id)
		note(o["name"] if n == 1 else "%d × %s" % [n, o["name"]])


## Puts a thing on, or takes it off again.
func wear(id: String) -> void:
	var slot: String = Items.info(id).get("slot", "")
	if slot == "" or Items.info(id).get("fixed", false):
		return
	var on := Items.is_worn(state, id)
	if slot == "weapon":
		state["sheathed"] = false
		arm("" if on else id)
	else:
		# Armor Slots already marked stay marked, whatever is put on over them
		var marked := armor_max() - int(state["armor"])
		state["dents"] = marked if int(state["armor"]) > 0 else maxi(marked, int(state.get("dents", 0)))
		state["worn"][slot] = "" if on else id
		stats = Items.dress(Game.derive(hero_c, true), state)
		state["armor"] = maxi(0, armor_max() - int(state["dents"]))
		state["stress"] = mini(int(state["stress"]), int(stats["stress"]))
		redress()
	Sfx.play("pickup", -9.0, 0.7 if on else 1.0)


## Would eating, drinking or using this do anything now?
func helps(id: String) -> bool:
	var o := Items.info(id)
	return (o.has("heal") and int(state["hp"]) < int(stats["hp"])) or (o.has("calm") and int(state["stress"]) > 0) or (o.has("mend") and int(state["armor"]) < armor_max())


## Eats, drinks or uses one of a thing.
func consume(id: String) -> bool:
	if not Items.has(state, id):
		return false
	if not helps(id):
		note({"mend": "Your armor is whole", "eat": "You are not hurt"}.get(Items.info(id)["use"], "You don't need it now"))
		return false
	var o := Items.info(id)
	Items.gain(state, id, -1)
	if o.has("heal"):
		var n := mini(randi_range(int(o["heal"][0]), int(o["heal"][1])), int(stats["hp"]) - int(state["hp"]))
		state["hp"] = int(state["hp"]) + n
		note("+%d Hit Point%s" % [n, "" if n == 1 else "s"])
	if o.has("calm"):
		var n := mini(int(o["calm"]), int(state["stress"]))
		state["stress"] = int(state["stress"]) - n
		note("−%d Stress" % n)
	if o.has("mend"):
		state["armor"] = mini(armor_max(), int(state["armor"]) + int(o["mend"]))
		note("Armor mended")
	Sfx.play("hit_wood" if o.has("mend") else "pickup", -12.0, 1.6 if o.has("mend") else 0.8)
	return true


# ---------------- levels ----------------
## How strong the enemies are where someone stands: 1 to 3. A land can say it with an area_level(p) of its own.
func area_level(p: Vector2) -> int:
	if land and land.has_method("area_level"):
		return int(land.call("area_level", p))
	return {"cult": 3}.get(zone, 1)


## XP for the whole company. why: what for, shown with it; "" shows only the sum. Quests pay by
## themselves ("xp" in quests.json), and so do fights.
func give_xp(amount: int, why: String = "") -> void:
	var n := Levels.add(state, amount)
	if n <= 0:
		return
	if why != "":
		hud.tell([["+%d XP" % n, {"title": why, "kind": "side"}]])
	_level_word()


var _told_level := 1

## Says it when a level is waiting, once for each.
func _level_word() -> void:
	var to := Levels.reached(int(state["xp"]))
	if not Levels.waiting(hero_c, state) or to <= _told_level:
		return
	_told_level = to
	hud.tell([["Level %d" % to, {"title": "You have grown stronger", "kind": "main"}]])
	var words := "Press L to choose what you have learned."
	tutorial = words
	await wait(12.0)
	if tutorial == words:
		tutorial = ""


## L: takes the level that is waiting, or says how far it is.
func level_up() -> void:
	if not play or busy or modal() or talking:
		return
	if not Levels.waiting(hero_c, state):
		note("Level %d is as far as this chapter goes" % Levels.top() if Levels.of(hero_c) >= Levels.top() else "%d XP until level %d" % [Levels.needed(Levels.of(hero_c) + 1) - int(state["xp"]), Levels.of(hero_c) + 1])
		return
	vel = Vector2.ZERO
	tutorial = ""
	panel = LevelMenu.new(self)


## The chosen level comes into force, for the player and the companions. New slots come empty of harm.
func take_level(choice: Dictionary) -> void:
	var was := {}
	var ids: Array = state.get("companions", {}).keys()
	for id in ids:
		was[id] = Party.stats(state, id)
	var mine := stats
	hero_c = Levels.grown(hero_c, choice)
	state["level"] = Levels.of(hero_c)
	stats = Items.dress(Game.derive(hero_c, true), state)
	state["hp"] = int(state["hp"]) + int(stats["hp"]) - int(mine["hp"])
	for id in ids:
		var r: Dictionary = state["companions"][id]
		if r.has("hp"):
			r["hp"] = int(r["hp"]) + int(Party.stats(state, id)["hp"]) - int(was[id]["hp"])
	Sfx.play("success", -6.0)


# ---------------- things on the road ----------------
## Something attacks (assets/data/encounters.json: wolves, bandits_road_1, bandits_road_2, small_wendigo).
## at: the middle of the fight, 4 to 8 m from the player. level: 0 for that of the place. Returns "won"; a lost
## fight loads the state from before it, so whatever remembers that it happened has to be set afterwards.
func start_encounter(id: String, at: Vector2, level: int = 0) -> String:
	return await Encounters.start(self, id, at, level)


func encounter_done(id: String) -> bool:
	return Encounters.done(state, id)


# ---------------- rest ----------------
## T: an hour's rest here, or a camp for the night.
func rest() -> void:
	if not play or busy or modal() or talking:
		return
	var why := why_no_rest()
	if why != "":
		note(why)
		return
	if tutorial == line("tut_rest"):
		tutorial = ""
	mark("tut_rest")
	busy = true
	vel = Vector2.ZERO
	var m := RestMenu.new(self, false)
	panel = m
	if Game.testing and test_camp:
		m.make_camp()
	else:
		await m.closed
	if m.camp:
		await _make_camp()
	elif m.rested:
		await fade_wait(1.0, 1.0)
		await wait(0.6)
		fade_to(0.0, 1.4)
		narrate(m.words(), true)
		save_now("Auto Save")
	busy = false


var test_camp := false        # tests: T goes straight to the camp


## Why this is no place to sit down, "" if it is one.
func why_no_rest() -> String:
	if fight and fight.on:
		return "Not with that looking at you"
	return "" if flag("awake") else "You have only just got up"


## What the camp looks like if it is made here: one of the themes in camp_ground.gd. A land with several
## kinds of country in it says so itself, or has spots named after them.
func camp_theme() -> String:
	if land.has_method("camp_theme"):
		return land.call("camp_theme", pos)
	match zone:
		"beach": return "shore" if pos.y > -10.0 else "wood"
		"lair": return "cave"
		"village", "hollow", "burrow", "cult": return zone
	var best := "wood"
	var far := 38.0
	var here: Dictionary = land.get("spots") if land.get("spots") is Dictionary else {}
	for k in here:
		var kind := String(k).get_slice("_", 0)
		if here[k] is Vector2 and kind in ["meadow", "mill", "shack", "ruin", "bandit"] and pos.distance_to(here[k]) < far:
			far = pos.distance_to(here[k])
			best = kind
	return best


func _make_camp() -> void:
	play = false
	state["camp"] = {"screen": Game.main.current_name, "zone": zone, "pos": [snappedf(pos.x, 0.01), snappedf(pos.y, 0.01)], "yaw": snappedf(yaw_t, 0.01), "theme": camp_theme()}
	await fade_wait(1.0, 1.4)
	Game.go("camp", {"character": hero_c, "path": path_name, "run": run_id, "state": state})


# ---------------- looting and trading ----------------
## Puts something to search into the world: a body, a chest, a sack. id is its entry in
## assets/data/loot.json. The prompt goes away for good once everything is taken.
func lootable(id: String, at: Vector2, up: float = 0.35, cond := Callable(), r: float = REACH) -> void:
	thing("loot_" + id, Loot.info(id).get("label", "Search"), at, up, search.bind(id),
		func(): return not Loot.empty(state, id) and (not cond.is_valid() or cond.call()), true, r)


## Reaches out, says what there is to say, and opens the list.
func search(id: String) -> Dictionary:
	await _reach_out(true)
	return await loot(id)


## Opens what a body or a box holds and waits until the player is done. Returns what was taken, {thing: how many}.
func loot(id: String) -> Dictionary:
	var o := Loot.info(id)
	var fresh := not Loot.opened(state, id)
	busy = true
	vel = Vector2.ZERO
	if fresh and o.has("text"):
		narrate(line(o["text"]), true)
	if fresh and o.has("sets"):
		mark(o["sets"])
	if Loot.empty(state, id):
		if o.has("again"):
			narrate(line(o["again"]), true)
		busy = false
		return {}
	var m := LootMenu.new(self, id)
	panel = m
	if Game.testing and test_loot != "leave":
		m.take_all()
	if panel == m:
		await m.closed
	busy = false
	refresh_objective()
	if o.has("theft") and not m.took.is_empty():
		await _stolen(int(o["theft"]))
	return m.took


var test_loot := ""          # tests: "leave" keeps the menu open instead of taking everything


## Somebody owned that.
func _stolen(_n: int) -> void:
	pass


## A blade in the hand when one is needed and one is carried.
func draw_blade() -> void:
	if state["weapon"] == "":
		for h in Items.held(state, "weapon"):
			if Items.info(h[0])["slot"] == "weapon":
				arm(h[0])
				return


func _dead(c: Dictionary, at: Vector2, yaw: float, p: String) -> Actor:
	var a := Actor.person(c.get("body", "male"), "", [], c)
	land.add_child(a)
	_dusk(a)
	a.snap(Vector3(at.x, land.height(at.x, at.y) - 0.03, at.y), yaw)
	a.pose(p, 0.0)
	if a.hero.player:
		a.hero.player.speed_scale = 0.0
	land.block(at, 0.35)
	return a


func _blade(id: String, at: Vector3, rot: Vector3) -> Node3D:
	var n: Node3D = (load(HeroModel.weapon_for(id)) as PackedScene).instantiate()
	land.add_child(n)
	n.global_position = at
	n.rotation = rot
	return n


## A small four-pointed glint.
static func spark() -> Texture2D:
	if not Kit._tex.has("spark"):
		var img := Image.create(64, 64, true, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var d := Vector2(absf(x - 31.5), absf(y - 31.5)) / 31.5
				var core := exp(-d.length() * 11.0)
				var ray := exp(-d.x * 26.0) * exp(-d.y * 4.5) + exp(-d.y * 26.0) * exp(-d.x * 4.5)
				img.set_pixel(x, y, Color(1, 1, 1, clampf((core + ray * 0.6) * (1.0 - smoothstep(0.7, 1.0, d.length())), 0.0, 1.0)))
		img.generate_mipmaps()
		Kit._tex["spark"] = ImageTexture.create_from_image(img)
	return Kit._tex["spark"]


func thing(id: String, label: String, at: Vector2, up: float, act: Callable, cond := Callable(), glint: bool = true, r: float = REACH) -> void:
	var t := {"id": id, "label": label, "at": Vector3(at.x, land.height(at.x, at.y) + up, at.y), "r": r, "act": act, "cond": cond}
	if glint:
		var q := QuadMesh.new()
		q.size = Vector2(0.34, 0.34)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.albedo_texture = spark()
		m.albedo_color = Color(1.0, 0.82, 0.5, 0.0)
		m.disable_fog = true
		m.no_depth_test = false
		t["glint"] = Kit.shape(land, q, t["at"] + Vector3(0, 0.12, 0), m)
		(t["glint"] as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	things.append(t)


# ---------------- talking ----------------
## Sets up the camera for conversations: call it from load_zone once the land and the body are there.
## The people who can be talked to belong in `people`.
func film_talks() -> void:
	cams = TalkCam.new(self, hero_c.merged({"cls": "ragged"}, true))
	_grime(cams.me.hero)
	_unwashed(cams.me.hero)
	for m in cams.me.hero.skin_mats:   # as light as the villagers in the same shot
		m.albedo_color = m.albedo_color * Color(1.57, 1.54, 1.53)
	for mi in HeroModel._all(cams.me.hero, "MeshInstance3D"):
		(mi as MeshInstance3D).layers = 1 | FACES


## The name over the lines of someone in `people`.
func shown_name(id: String) -> String:
	return company.named(id) if id in Party.IDS else id.capitalize()


## How someone sits or stands here while nobody talks to them, "" for no way in particular.
func camp_pose(_id: String) -> String:
	return ""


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
	if t.has("gain"):
		gain(t["gain"])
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
	if t.has("roll"):
		var q: Dictionary = t["roll"]
		var r: Dictionary = await roll(q["title"], q["why"], q["trait"], int(q["diff"]))
		take_roll(r)
		var o: Dictionary = q["ok" if r["ok"] else "fail"]
		await converse(o["lines"], with)
		await _follow(o, with)
	await company.follow_up(t)


## Something learned: once each, noted in the pack.
func clue(id: String) -> void:
	if not flag("clue_" + id):
		mark("clue_" + id)
		note("You learned something")


var test_pick = null          # tests: always this answer, clamped, or a function that picks one


func choose(options: Array) -> int:
	if talking and cams:
		cams.choosing()
	if Game.testing and test_pick != null:
		await wait(0.2)
		if test_pick is Callable:
			return test_pick.call(options)
		return mini(int(test_pick), options.size() - 1)
	return await super(options)


## Where the player's own eyes are, wherever the camera is.
func eyes() -> Vector3:
	return cams.eyes() if cams else Vector3(pos.x, land.height(pos.x, pos.y) + eye, pos.y)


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


# ---------------- people ----------------
## Someone from cast.gd: grubby, standing on the ground, lit by near_light.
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


## Eyes get used to the dark: people close by are never only a black shape. The light goes with
## the camera, throws no shadow and touches nobody but the villagers.
func _eyes_adjust() -> void:
	if not is_instance_valid(near_light):
		near_light = OmniLight3D.new()
		near_light.light_cull_mask = FACES
		near_light.shadow_enabled = false
		near_light.omni_range = 7.0
		near_light.omni_attenuation = 0.8
		near_light.light_specular = 0.15
		near_light.position = Vector3(-0.5, 0.35, 0.0)
		camera.add_child(near_light)
	near_light.light_color = Color(1.0, 0.84, 0.66) if is_night() else Color(0.86, 0.9, 1.0)
	near_light.light_energy = 0.55 if is_night() else 0.35


# ---------------- the shore ----------------
func _dress_shore() -> void:
	_dead(Cast.CREW[0], Vector2(-9, 9), 0.6, "dead_side")
	_dead(Cast.SHIP["captain"], Vector2(8.5, 14.6), 2.2, "supine")
	_dead(Cast.SHIP["gaoler"], Vector2(14.5, 4.5), -1.0, "supine")
	_dead(Cast.CREW[2], Vector2(-20, 5), 0.3, "prone")
	if Items.has(state, "longsword"):   # saves from before the pockets
		state["flags"]["sword"] = true
	if not flag("sword"):
		var s := _blade("longsword", Vector3(-8.2, land.height(-8.2, 9.7) + 0.62, 9.7), Vector3(PI + 0.2, 0.7, 0.16))
		s.name = "Sword"
	if not Items.has(state, "dagger"):
		var g := _blade("dagger", Vector3(0.2, land.height(0.2, 5.9) + 0.56, 5.9), Vector3(PI, 0.4, 0.3))
		g.name = "Dagger"
	thing("knight", "Take the knight's longsword", Vector2(-8.6, 9.4), 0.5, _take_sword, func(): return not flag("sword"))
	lootable("knight", Vector2(-8.6, 9.4), 0.5, func(): return flag("sword"))
	thing("dagger", "Work the dagger loose", Vector2(0.2, 5.9), 0.6, _take_dagger, func(): return not Items.has(state, "dagger"))
	thing("captain", "Search Captain Hasp", Vector2(8.5, 14.6), 0.35, _captain, func(): return not Loot.empty(state, "captain"))
	lootable("gaoler", Vector2(14.5, 4.5))
	lootable("sailor", Vector2(-20, 5))
	Ship.crate(land, Vector3(25, land.height(25, 9) - 0.12, 9), 0.75, 0.5)
	land.block(Vector2(25, 9), 0.6)
	thing("chest", "Open the sea chest", Vector2(25, 9), 0.6, _chest)
	var w := Kit.sea(land, Vector2(3.4, 2.4), Vector3(-24, land.height(-24, 1.5) + 0.05, 1.5), 1.0)
	(w.material_override as ShaderMaterial).set_shader_parameter("swell", 0.0)
	(w.material_override as ShaderMaterial).set_shader_parameter("foam_amount", 0.0)
	(w.material_override as ShaderMaterial).set_shader_parameter("pool", 1.0)
	thing("pool", "Look into the tide pool", Vector2(-24, 1.5), 0.1, func(): await _read_once("pool", "pool"))
	thing("wreck", "Touch the wreck", Vector2(-12.6, 12.4), 1.1, func(): await _read_once("wreck", "wreck"), Callable(), false)
	thing("net", "Cut through the rigging", Vector2(1.1, -8.2), 1.3, _net, func(): return land.net_shut, true, 3.0)
	if flag("net"):
		land.cut_net(true)


func _reach_out(low: bool = false) -> void:
	busy = true
	if outlook.outside():
		if near_thing != null:
			outlook.face(near_thing["at"])
		outlook.gesture("Interact")
		await wait(0.9)
		busy = false
		return
	var t := 0.0
	while t < 0.9:
		await tick
		t += get_process_delta_time() * Game.story_speed
		var e := sin(clampf(t / 0.9, 0.0, 1.0) * PI)
		left_w = e
		left_p = Vector3(-0.2, -0.6, -0.25).lerp(Vector3(-0.05, -0.16, -0.62), e)
		crouch = maxf(crouch, e * (0.55 if low else 0.1))
	left_w = 0.0
	busy = false


func _read_once(first: String, again: String) -> void:
	await _reach_out(true)
	narrate(line(again if flag(first) else first), true)
	mark(first)


func _swap(id: String, gone: String) -> void:
	Sfx.play("pickup", -4.0)
	state["sheathed"] = false
	arm(id)
	hands.set_sheathed(true)
	hands.draw()
	var n := land.get_node_or_null(gone)
	if n:
		n.visible = false


func _take_sword() -> void:
	await _reach_out(true)
	mark("sword")
	_swap("longsword", "Sword")
	narrate(line("knight"), true)
	_armed()


func _take_dagger() -> void:
	if Items.has(state, "dagger"):
		return
	await _reach_out()
	_swap("dagger", "Dagger")
	narrate(line("dagger"), true)
	_armed()


func _armed() -> void:
	var first := not flag("armed")
	mark("armed")
	refresh_objective()
	if first:
		_auto("The Wreck of the Contrition")
		tutorial = line("tut_menu")
		await _clear_tutorial("tut_menu", 9.0)
		if tutorial == "":
			tutorial = line("tut_holster")
			_clear_tutorial("tut_holster", 9.0)


func _captain() -> void:
	var had := flag("captain_body")
	if had and not Loot.opened(state, "captain"):   # saves from before the menu: the letter is taken
		Loot.left(state, "captain", run_id).erase("writ")
	await search("captain")
	if flag("captain_body") and not had:
		mark("captain_body")
		narrate(line("writ"))


func _chest() -> void:
	if flag("chest") or flag("key"):
		if not flag("chest"):
			Sfx.play("door_clang", -13.0, 1.5)
		mark("chest")
		await search("sea_chest")
	else:
		await _reach_out(true)
		narrate(line("chest_locked"), true)


func _net() -> void:
	draw_blade()
	if state["weapon"] == "":
		await _reach_out()
		narrate(line("net_no_blade"), true)
		return
	busy = true
	for i in 3:
		await strike_motion()
		Sfx.play("rope_cut", -4.0, 0.85 + i * 0.12)
		shake = 0.25
	land.cut_net(false)
	mark("net")
	narrate(line("net_cut"), true)
	refresh_objective()
	busy = false


# ---------------- the forest ----------------
func _dress_forest() -> void:
	thing("creek", "Drink from the creek", Vector2(1.5, -58.6), 0.1, _creek, Callable(), true, 2.8)
	thing("camp", "Search the hunter's camp", Vector2(13.4, -38.6), 0.3, _camp, Callable(), true, 3.0)
	thing("shrine", "Read the shrine", Vector2(0, -85.6), 1.2, func(): await _read_once("shrine", "shrine"); refresh_objective(), Callable(), true, 2.8)
	thing("straw", "Look up at the straw figures", Vector2(0, -106.4), 2.6, func(): await _read_once("straw", "straw"), Callable(), false, 3.0)
	thing("rhyme", "Read the words in the bark", Wilds.RHYME + Vector2(0.55, 0.25), 1.6, func(): await _read_once("rhyme", "rhyme"), Callable(), true, 2.6)
	# grooves in a trunk by the path
	var tp := Vector2(-3.4, -33.0)
	var tree := land.plant(land, "fir_a", Vector3(tp.x, land.height(tp.x, tp.y) - 0.1, tp.y), 0.4, 1.1)
	land.block(tp, 0.6)
	var sap := Kit.mat(Color(0.42, 0.24, 0.1), 0.25)
	for i in 4:
		var a := 1.0 + i * 0.16
		var o := Vector3(sin(a) * 0.4, 0, cos(a) * 0.4)
		Kit.beam(land, tree.position + o + Vector3(0, 2.75 - i * 0.05, 0), tree.position + o * 1.08 + Vector3(0.05, 1.7, 0), 0.022, sap)
	thing("claw_tree", "Look at the grooves", tp + Vector2(0.7, 0.5), 1.5, func(): await _read_once("claw_tree", "claw_tree"))
	for id in STONE_ORDER:
		var n: Node3D = land.stones[id]["node"]
		var f := Vector2(n.position.x + sin(n.rotation.y) * 0.5, n.position.z + cos(n.rotation.y) * 0.5)
		thing("stone_" + id, "Touch the stone", f, 1.3, _stone.bind(id), func(): return not flag("gate"), true, 2.7)
	thing("gate", "Pull at the roots", Vector2(0, -102.4), 1.4, func(): await _reach_out(); narrate(line("gate_shut"), true), func(): return land.gate_shut, false, 2.6)
	thing("mouth", "Enter the den", Vector2(0, -112.2), 1.1, _enter_den, Callable(), true, 2.8)
	if flag("gate"):
		land.open_gate(true)
		for id in STONE_ORDER:
			land.light_stone(id, true, 0.01)
	else:
		for id in state.get("lit", []):
			land.light_stone(id, true, 0.01)


func _creek() -> void:
	await _reach_out(true)
	Sfx.play("splash", -16.0, 1.5)
	if not flag("creek"):
		mark("creek")
		state["hp"] = mini(stats["hp"], int(state["hp"]) + 2)
		state["stress"] = maxi(0, int(state["stress"]) - 2)
		narrate(line("creek"), true)
	else:
		narrate(line("creek_again"), true)


func _camp() -> void:
	mark("camp")
	await search("camp")


func _stone(id: String) -> void:
	await _reach_out()
	var lit: Array = state.get("lit", [])
	if id in lit:
		return
	if STONE_ORDER[lit.size()] == id:
		lit = lit + [id]
		state["lit"] = lit
		land.light_stone(id, true)
		Sfx.play("rune%d" % lit.size(), -5.0)
		idle_t = 0.0
		if lit.size() == 4:
			await _open_gate()
		else:
			narrate(line("stone_right"), true)
	else:
		for s in STONE_ORDER:
			land.light_stone(s, false, 0.5)
		state["lit"] = []
		Sfx.play("fail", -8.0, 0.7)
		shake = 0.4
		narrate(line("stone_wrong"), true)


func _open_gate() -> void:
	mark("gate")
	narrate(line("stone_done"), true)
	Sfx.play("stone_grind", -5.0)
	shake = 0.8
	land.open_gate(false)
	refresh_objective()
	_auto("The Drowned Wood")


func _enter_den() -> void:
	play = false
	busy = true
	narrate(line("lair_mouth"), true)
	await fade_wait(1.0, 1.5)
	state["pos"] = [0.0, -401.2]
	state["yaw"] = PI
	load_zone("lair")
	play = true
	busy = false
	refresh_objective()
	_auto("The Den")
	await wait(0.4)
	fade_to(0.0, 2.5)
	narrate(line("lair_enter"), true)


# ---------------- the den ----------------
func _dress_den() -> void:
	thing("bones", "Search the bones", Vector2(1.0, -428.4), 0.2, _bones)
	thing("exit", "Follow the water down", Vector2(2.2, -471.0), 1.2, _ending, func(): return flag("won"), true, 3.2)
	var string := Kit.mat(Color(0.3, 0.26, 0.2), 0.8)
	if not flag("trap"):
		Kit.beam(land, Vector3(-1.0, 0.28, -412.0), Vector3(-3.9, 0.3, -412.0), 0.006, string).name = "Wire"
	if flag("won"):
		land.break_dam(true)
	var den := DenFight.new()
	fight = den
	den.setup(self)
	if not flag("won"):
		den.place()
	elif state.has("beast_at"):
		den.lay_dead(Vector2(state["beast_at"][0], state["beast_at"][1]), float(state["beast_at"][2]))


func _bones() -> void:
	mark("bones")
	await search("bones")


func _trap() -> void:
	mark("trap")
	play = false
	vel = Vector2.ZERO
	var r: Dictionary = await roll("Snare", line("trap_why"), "agility", 11, [], 1 if flag("claw_tree") else 0)
	take_roll(r)
	var w := land.get_node_or_null("Wire")
	if r["ok"]:
		narrate(line("trap_ok"), true)
		if w:
			w.visible = false
		await dash(pos + Vector2(0, -1.6), 1.6)
	else:
		if w:
			w.visible = false
		var l := land.plant(land, "log", Vector3(-2.4, 4.0, pos.y - 1.4), PI / 2.0, 0.55, "dead")
		var t := 0.0
		while t < 0.45:
			await tick
			t += get_process_delta_time()
			l.position = Vector3(-2.4, lerpf(4.0, 0.5, t * t / 0.2025), pos.y - 1.4 + t * 1.6)
		Sfx.play("hit_wood", 0.0, 0.8)
		Sfx.play("hit_flesh", -3.0)
		shake = 1.3
		blur = 0.7
		ease_blur(0.0, 2.5)
		hurt(1)
		narrate(line("trap_fail"), true)
	play = true


## Hope and Fear from a roll the player made outside the fight.
func take_roll(r: Dictionary) -> void:
	if r["crit"]:
		state["stress"] = maxi(0, int(state["stress"]) - 1)
	if r["hope"]:
		state["hope"] = mini(6, int(state["hope"]) + 1)


## Outside the fight wounds never kill.
func hurt(n: int) -> void:
	state["hp"] = maxi(1, int(state["hp"]) - n)


func _ending() -> void:
	play = false
	busy = true
	var goal := land.settle(Vector2(2.0, -473.4))
	dash(goal, 1.2)
	await fade_wait(1.0, 1.6)
	state["pos"] = [2.2, -470.0]
	mark("tutorial_done")
	_auto("Beyond the Den")
	Sfx.scene({"amb_creek": -13.0, "amb_forest": -22.0}, 3.0)
	Music.play("music_menu", 2.5, 17.1)   # where the cellos begin the lament
	# out on the hillside above the mill
	cutscene = true
	body.visible = false
	land.den.visible = false
	(mood["node"] as Node).queue_free()
	(mood["sun"] as Node).queue_free()
	mood = Mood.make(viewport, air("valley"))
	var v: Node3D = preload("res://scripts/world/valley.gd").new()
	v.position = Vector3(0, 0, -700)
	land.add_child(v)
	v.build(land)
	cut_to(Vector3(1.6, 10.6, -699.0), Vector3(0.5, 5.0, -730.0))
	await wait(0.6)
	fade_to(0.0, 3.0)
	glide(Vector3(2.6, 6.6, -711.5), Vector3(1.0, 2.6, -729.0), 12.0)
	await wait(2.2)
	narrate(line("after"), true)
	await wait(9.8)
	if ResourceLoader.exists("res://scripts/screens/village.gd"):   # down to Dunmarrow
		await fade_wait(1.0, 2.5)
		Game.go("village", {"character": hero_c, "path": path_name, "run": run_id, "state": state})
		return
	await fade_wait(0.82, 2.5)
	want_capture = false
	var t := 0.0
	while t < 1.5:
		await tick
		t += get_process_delta_time()
		end_card = t / 1.5


# ---------------- waking ----------------
func _wake() -> void:
	cutscene = true
	fade_a = 1.0
	fade_goal = 0.0
	fade_rate = 100.0
	lids = 1.0
	blur = 1.0
	var g := land.height(pos.x, pos.y)
	var feet := Vector3(pos.x, g, pos.y)
	cam_p = feet + Vector3(0, 0.16, 0)
	cam_yaw = aim_at(cam_p, Vector3(9, 0.6, 15)).x
	cam_pitch = 0.05
	cam_roll = 1.25
	Sfx.scene({"heartbeat": -12.0, "tinnitus": -17.0, "amb_ocean": -22.0}, 2.0)
	Music.stop(1.0)
	await wait(2.0)
	await say("", line("wake_1"))
	Sfx.scene({"heartbeat": -15.0, "tinnitus": -26.0, "amb_ocean": -10.0}, 5.0)
	await _lids(0.62, 1.6)
	await _lids(1.0, 0.7)
	await wait(0.7)
	await _lids(0.35, 1.5)
	await _lids(0.8, 0.35)
	await _lids(0.12, 0.9)
	Sfx.play("gasp", -8.0, 0.9)
	ease_blur(0.6, 3.0)
	await glide(feet + Vector3(0.05, 0.24, 0), Vector3(-8, 0.7, 12), 3.4, 0.9)
	var r: Dictionary = await roll("Get up", line("wake_roll_why"), "strength", 10)
	take_roll(r)
	Sfx.play("step_sand1", -6.0, 0.8)
	await glide(feet + Vector3(0, 0.5, 0), feet + Vector3(-0.4, 0.0, -1.0), 1.8, 0.35)
	if not r["ok"]:
		await glide(feet + Vector3(0.1, 0.95, -0.1), feet + Vector3(0.4, 0.4, -2.0), 1.0, -0.25)
		Sfx.play("body_fall", -3.0)
		shake = 0.8
		await glide(feet + Vector3(0.25, 0.2, -0.2), feet + Vector3(1.4, 0.05, -1.2), 0.42, 1.1, 1.8)
		_lids(0.7, 0.15)
		await wait(0.9)
		_lids(0.1, 0.8)
		await glide(feet + Vector3(0, 0.55, 0), feet + Vector3(0, 0, -1.2), 2.2, 0.2)
	await wait(0.5)
	# one knee, then up, heavily
	await glide(feet + Vector3(0.05, 0.9, 0), feet + Vector3(0.2, 0.2, -1.6), 1.3, -0.12)
	Sfx.play("gasp", -13.0, 0.8)
	narrate(line(_outcome("wake", r)), true)
	if not r["hope"]:
		state["stress"] = mini(stats["stress"], int(state["stress"]) + 1)
	ease_blur(0.3, 3.0)
	await glide(feet + Vector3(0, eye - 0.22, 0), feet + Vector3(0, 0.5, -2.4), 1.8, 0.1)
	await glide(feet + Vector3(0, eye, 0), Vector3(4.0, 1.5, 0), 1.6, -0.04)
	await wait(1.4)
	var s: Dictionary = await roll("Look around", line("look_roll_why"), "instinct", 12)
	take_roll(s)
	narrate(line(_outcome("look", s)), true)
	if s["ok"]:
		mark("keen")
		await glide(feet + Vector3(0, eye, 0), Vector3(-8.4, 0.7, 9.4), 2.6)
		await wait(1.6)
		await glide(feet + Vector3(0, eye, 0), Vector3(1.1, 2.6, -8.5), 3.0)
		await wait(1.2)
	else:
		ease_blur(0.55, 1.0)
		await glide(feet + Vector3(0, eye - 0.05, 0), Vector3(15, 1.0, 14), 2.8, 0.05)
		await glide(feet + Vector3(0, eye, 0), Vector3(-4, 1.8, -7), 3.4, 0.0)
	ease_blur(0.0, 3.0)
	_stand_free()


func cut_to(p: Vector3, at: Vector3) -> void:
	cam_p = p
	var g := aim_at(p, at)
	cam_yaw = g.x
	cam_pitch = g.y
	cam_roll = 0.0


static func _outcome(key: String, r: Dictionary) -> String:
	return key + ("" if r["ok"] else "_fail") + ("_hope" if r["hope"] else "_fear")


func _stand_free() -> void:
	_glide_id += 1
	lids = 0.0
	mark("awake")
	cutscene = false
	yaw_t = cam_yaw
	pitch_t = cam_pitch
	cam_roll = 0.0
	play = true
	fade_goal = 0.0
	refresh_objective()
	_auto("The Wreck of the Contrition")
	tutorial = line("tut_move")
	await until(func(): return stride > 4.0)
	tutorial = line("tut_interact")
	_clear_tutorial("tut_interact", 14.0)


func _clear_tutorial(key: String, secs: float) -> void:
	await wait(secs)
	if tutorial == line(key):
		tutorial = ""


func _lids(goal: float, secs: float) -> void:
	var a := lids
	var t := 0.0
	while t < secs:
		await tick
		t += get_process_delta_time() * Game.story_speed
		lids = lerpf(a, goal, smoothstep(0.0, 1.0, t / secs))


func can_skip() -> bool:
	return zone == "beach" and not flag("awake")


func skip() -> void:
	state["flags"]["awake"] = true
	Game.go("wild", {"character": hero_c, "path": path_name, "run": run_id, "state": state})


# ---------------- guidance ----------------
func refresh_objective() -> void:
	var q := Quests.tracked(state)
	set_objective("" if q.is_empty() else Quests.hint(q, state["flags"]))


## Tells the player when a quest begins, moves or ends, wherever the flag was set.
func _follow_quests() -> void:
	var h: int = state["flags"].hash()
	if h == _flags_were or cutscene:
		return
	_flags_were = h
	var now := Quests.snapshot(state)
	var news := Quests.news(_known, now)
	var got := 0
	for o in Levels.owed(state):
		var n := Levels.add(state, o[0])
		got += n
		for x in news:
			if n > 0 and x[1]["title"] == o[1]:
				x[0] += "  ·  +%d XP" % n
	hud.tell(news)
	if got > 0:
		_level_word()
	_known = now
	refresh_objective()


func _nudge() -> void:
	var key := ""
	if zone == "lair":
		key = "nudge_lair" if not flag("won") else ""
	elif flag("gate"):
		key = "nudge_gate"
	elif flag("net"):
		var all: Array = lines["nudge_forest"]
		if not flag("shrine"):
			key = "nudge_camp" if not flag("camp") and nudge_n % 2 == 0 else ("nudge_shrine_far" if pos.y > -72.0 else "")
			if key == "":
				narrate(all[0])
		else:
			narrate(all[mini(1 + nudge_n, all.size() - 1)])
	elif flag("armed"):
		key = "nudge_net"
	else:
		narrate((lines["nudge_beach"] as Array)[1 - nudge_n % 2])
	if key != "":
		narrate(line(key))
	nudge_n += 1


## A short note of something gained.
func note(s: String) -> void:
	floats.append({"text": s, "small": "", "at": null, "t": 0.0, "col": UI.GOLD, "size": 34})


# ---------------- saving ----------------
func can_save() -> bool:
	return play and not busy and (fight == null or not fight.on)


func save_now(kind: String) -> bool:
	if not can_save() and kind != "Auto Save":
		return false
	var where := "The Den" if zone == "lair" else ("The Drowned Wood" if pos.y < -10.0 else "The Wreck of the Contrition")
	return _store(where, kind)


func _auto(where: String) -> void:
	_store(where, "Auto Save")


func _store(where: String, kind: String) -> bool:
	if not (fight and fight.on):
		state["pos"] = [snappedf(pos.x, 0.01), snappedf(pos.y, 0.01)]
		state["yaw"] = snappedf(yaw_t, 0.01)
	var prog := 2
	for f in ["armed", "net", "shrine", "gate", "won", "tutorial_done"]:
		prog += 1 if flag(f) else 0
	Game.store_save({"name": where, "path": path_name, "progress": prog, "kind": kind, "tint": {"The Den": "amber", "The Drowned Wood": "verdant"}.get(where, "crimson"),
		"hero": hero_c.get("name", ""), "character": hero_c, "run": run_id, "state": state.duplicate(true)})
	saved_t = 2.2
	return true


# ---------------- every frame ----------------
func modal() -> bool:
	return book.on() or panel != null or end_card > 0.0 or (fight != null and fight.from_above())


func free_mouse() -> bool:
	return outlook.free_mouse()


## Lines about the keys differ from view to view: "tut_move" can have a "tut_move_third" and a "tut_move_above".
func line(key: String) -> String:
	if outlook and outlook.mode > 0:
		var other: String = key + ["", "_third", "_above"][outlook.mode]
		if lines.has(other):
			return super(other)
	return super(key)


## V, Options and the pause menu.
func change_view(to: int) -> void:
	var told := ""
	for k in ["tut_move", "tut_interact", "tut_holster", "tut_menu"]:
		if tutorial != "" and tutorial == line(k):
			told = k
	outlook.change(to)
	if told != "":
		tutorial = line(told)


func pause_items() -> Array:
	var out := super()
	out.insert(1, ["View: " + Outlook.NAMES[outlook.mode], func(): change_view((outlook.mode + 1) % 3)])
	return out


func wish() -> Vector2:
	var w := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		w.y += 1
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		w.y -= 1
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		w.x += 1
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		w.x -= 1
	return w.normalized()


var bot_wish = null          # tests steer with this instead of the keyboard: {dir: Vector2, run: bool}


func update(dt: float) -> void:
	if land == null:
		return
	crouch = move_toward(crouch, 0.0, dt * 1.4)
	saved_t = maxf(0.0, saved_t - dt)
	for f in floats:
		f["t"] += dt
	floats = floats.filter(func(f): return f["t"] < 2.4)
	book.update(dt)
	hud.update(dt)
	if panel:
		panel.update(dt)
	_follow_quests()
	if play:
		_walk(dt)
	if fight:
		fight.update(dt)
	company.update(dt)
	_view(dt)
	if fight:
		fight.view(dt)
	outlook.view(dt)
	_look_for_things(dt)
	if zone != "lair":
		_weather(dt)
	if woods:
		woods.step(dt, camera.global_transform, among_trees(), is_night(), play and not cutscene and not talking and not busy and not modal() and dice.is_empty() and not (fight and fight.on))
	if play and not busy and tutorial == "" and not flag("tut_rest") and int(state["hp"]) <= int(stats["hp"]) - 2 and why_no_rest() == "":
		mark("tut_rest")
		tutorial = line("tut_rest")
		_clear_tutorial("tut_rest", 9.0)
	if play and not modal() and dice.is_empty():
		idle_t += dt
		if idle_t > 70.0 and narr == "":
			idle_t = 0.0
			_nudge()
		if not busy:
			_triggers()


func _triggers() -> void:
	if zone != "lair" and not flag("straw_seen") and pos.y < -103.6:
		mark("straw_seen")
		narrate(line("straw"), true)
	if zone == "lair":
		if not flag("trap") and pos.y < -410.6:
			_trap()
		elif not flag("won") and not fight.on and pos.y < -437.6:
			book.close()
			draw_blade()
			fight.begin()
	elif not flag("forest") and pos.y < -22.0:
		mark("forest")
		narrate(line("enter_forest"), true)
		refresh_objective()
		_auto("The Drowned Wood")


func _walk(dt: float) -> void:
	var w := wish()
	var running := Input.is_physical_key_pressed(KEY_SHIFT)
	if bot_wish != null:
		w = bot_wish["dir"]
		running = bot_wish.get("run", false)
	if busy or modal() or not dice.is_empty():
		w = Vector2.ZERO
	var want: Vector2
	if outlook.mode != Outlook.EYES:
		want = outlook.pace(dt, w, running)
	else:
		var fwd := Vector2(sin(cam_yaw), cos(cam_yaw))
		var right := Vector2(-fwd.y, fwd.x)
		var most := RUN if running and w.y > 0.1 else WALK
		if w.y < -0.1:
			most *= 0.7
		want = (fwd * w.y + right * w.x) * most
	# weight: slow to start, slow to stop
	var quick := 1.0 if outlook.mode == Outlook.EYES else 2.2      # seen from outside, a slow start looks like sliding
	vel = vel.lerp(want, 1.0 - exp(-dt * quick * (3.4 if want.length() > vel.length() else 4.6)))
	step_to(pos + vel * dt, dt)
	lean = lerpf(lean, -w.x * 0.018, 1.0 - exp(-dt * 4.0))


## Moves the feet, with collisions, footsteps and the bob of the head.
func step_to(goal: Vector2, dt: float) -> void:
	var was := pos
	pos = land.settle(goal)
	var d := pos.distance_to(was)
	if dt > 0.0 and d / dt < vel.length():
		vel = vel.limit_length(maxf(0.2, d / dt * 1.2))
	stride += d
	var n := int(stride / 0.82)
	if n != _foot:
		_foot = n
		var s := land.surface_at(pos)
		if s == "splash":
			Sfx.play("splash", -19.0, randf_range(1.3, 1.7))
		else:
			Sfx.play("step_%s%d" % [s, 1 + randi() % 3], -14.0 + minf(4.0, vel.length()), randf_range(0.88, 1.08))
	var speed := d / maxf(0.0001, dt)
	bob_now = lerpf(bob_now, clampf(speed / WALK, 0.0, 1.45), 1.0 - exp(-dt * 5.0))


## Carries the player to a spot (used by the fight and scenes).
func dash(goal: Vector2, speed: float) -> void:
	var t := 0.0
	while pos.distance_to(goal) > 0.12 and t < 4.0:
		await tick
		var dt := get_process_delta_time()
		t += dt
		var d := goal - pos
		vel = vel.lerp(d.normalized() * minf(speed, d.length() * 4.0 + 0.5), 1.0 - exp(-dt * 6.0))
		step_to(pos + vel * dt, dt)
	vel = Vector2.ZERO


## For the conversation camera: who else could be standing in the picture, and the light to match.
func bystanders() -> Array:
	return people.values()


func is_night() -> bool:
	return false


func base_fov() -> float:
	return 70.0 if outlook == null else lerpf(70.0, 62.0, smoothstep(0.0, 1.0, outlook.rear))


func _view(dt: float) -> void:
	if talking and cams:
		cams.view(dt)
		body.visible = false
		hands.visible = false
		hands.process_mode = Node.PROCESS_MODE_DISABLED
		return
	var set_bob: float = [0.0, 0.5, 1.0][clampi(int(Game.settings.get("headBob", 2)), 0, 2)]
	var ph := stride / 0.82 * PI
	var amp := bob_now * set_bob
	var sway := 1.0
	if not picks.is_empty():   # hold still while an answer is chosen
		amp = 0.0
		sway = 0.0
	if not cutscene:
		ground_y = lerpf(ground_y, land.height(pos.x, pos.y), 1.0 - exp(-dt * 11.0))
		cam_yaw = lerp_angle(cam_yaw, yaw_t, 1.0 - exp(-dt * 13.0))
		cam_pitch = lerpf(cam_pitch, pitch_t, 1.0 - exp(-dt * 13.0))
		cam_p = Vector3(pos.x, ground_y + eye - crouch, pos.y)
		bob_now = lerpf(bob_now, 0.0, 1.0 - exp(-dt * 2.0)) if not play else bob_now
	var b := Basis.from_euler(Vector3(cam_pitch + sin(ph * 2.0) * 0.0045 * amp + sin(time * 1.5) * 0.0035 * sway, cam_yaw + PI + sin(ph) * 0.004 * amp, cam_roll + lean + sin(ph) * 0.0065 * amp), EULER_ORDER_YXZ)
	var off := b.x * sin(ph) * 0.034 * amp + Vector3.UP * (-absf(sin(ph)) * 0.052 * amp + sin(time * 1.5) * 0.006 * sway)
	camera.global_transform = Transform3D(b, cam_p + off + cam_shake())
	# the body under the eyes
	body.visible = not cutscene
	hands.process_mode = Node.PROCESS_MODE_DISABLED if cutscene else Node.PROCESS_MODE_INHERIT
	if cutscene:
		hands.visible = false
	if cutscene:
		return
	var fwd := Vector3(sin(cam_yaw), 0, cos(cam_yaw))
	body.position = Vector3(cam_p.x, ground_y - crouch * 0.7, cam_p.z) - fwd * 0.2
	body.facing = cam_yaw
	body.rotation.y = cam_yaw
	body.anim("Idle" if vel.length() < 0.4 else ("Run" if vel.length() > 3.0 else "Walk"))
	var fighting: bool = fight != null and fight.on
	hands.up_goal = 0.0 if state["weapon"] == "" else (1.0 if fighting else 0.7)   # lower while walking
	if fighting and state["weapon"] != "" and hands.is_sheathed():
		state["sheathed"] = false
		hands.draw()
	hands.move_speed = bob_now * set_bob
	hands.reach_w = left_w
	hands.reach_at = left_p


## One blow with whatever is in hand. Returns when it lands, or goes past.
func strike_motion(hit: bool = true) -> void:
	if outlook.outside():
		outlook.gesture("Attack")
		await wait(0.42)
		Sfx.play("swing", -5.0, 0.95)
		return
	await ready_weapon()
	hands.blow(hit)
	await wait(0.27 * Game.story_speed)
	Sfx.play("swing", -5.0, 1.35 if state["weapon"] == "dagger" else 0.95)
	await until(func(): return hands._contact_sent or not hands.is_attacking())   # on a slow computer the blow may already be past


func _look_for_things(_dt: float) -> void:
	near_thing = null
	var behind := outlook.mode == Outlook.SHOULDER
	var best := 0.45 if behind else 0.72
	var f := -camera.global_transform.basis.z
	outlook.look_for()
	var from := camera.global_position if outlook.mode == Outlook.EYES else eyes()
	for t in things:
		var on: bool = not (t["cond"] as Callable).is_valid() or t["cond"].call()
		var to: Vector3 = t["at"] - from
		var flat := Vector2(to.x, to.z).length()
		if t.has("glint"):
			var a := 0.0
			var reach := 26.0 if flag("keen") and t["id"] in ["knight", "dagger", "net", "captain"] else 13.0
			if on and not cutscene and not talking and not _spent(t["id"]):
				a = (1.0 - smoothstep(reach * 0.6, reach, flat)) * (0.35 + 0.65 * pow(maxf(0.0, sin(time * 2.1 + t["at"].x)), 6.0)) * 0.9
			((t["glint"] as MeshInstance3D).material_override as StandardMaterial3D).albedo_color.a = a
		if not on or not play or busy or modal() or flat > t["r"] or outlook.above():
			continue
		var k := f.dot(to.normalized()) if flat > 0.5 else 1.0
		if behind:      # what the figure faces counts, and what the lens is turned to
			k = f.dot((t["at"] - camera.global_position).normalized()) * 0.7 + 0.3 * (1.0 - flat / float(t["r"]))
		if k > best:
			best = k
			near_thing = t


func _spent(id: String) -> bool:
	match id:
		"dagger": return Items.has(state, "dagger")
		"captain", "camp", "bones": return Loot.empty(state, id)
		"chest": return Loot.empty(state, "sea_chest")
		"creek", "shrine", "pool", "claw_tree", "rhyme": return flag(id)
	return id.begins_with("stone_") and id.trim_prefix("stone_") in state.get("lit", [])


func _weather(dt: float) -> void:
	var k := smoothstep(-6.0, -26.0, pos.y)
	if absf(k - forest_k) > 0.002:
		forest_k = k
		var a := air("beach")
		var b := air("forest")
		var e: Environment = mood["env"]
		e.ambient_light_energy = lerpf(a["ambient"], b["ambient"], k)
		e.ambient_light_color = (a["ambient_col"] as Color).lerp(b["ambient_col"], k)
		e.fog_light_color = (a["fog"] as Color).lerp(b["fog"], k)
		e.fog_density = lerpf(a["fog_density"], b["fog_density"], k)
		e.fog_sky_affect = lerpf(a["fog_sky"], b["fog_sky"], k)
		if e.volumetric_fog_enabled:
			e.volumetric_fog_density = lerpf(a["volumetric"], b["volumetric"], k)
		var s: DirectionalLight3D = mood["sun"]
		s.light_color = (a["sun"] as Color).lerp(b["sun"], k)
		s.light_energy = lerpf(a["sun_energy"], b["sun_energy"], k) * Mood.sun_k()
		s.light_volumetric_fog_energy = lerpf(a["shafts"], b["shafts"], k)
	if int(time) != int(time - dt) and not cutscene:
		_sounds()


# ---------------- input ----------------
func mouse_move(_p: Vector2, rel: Vector2) -> void:
	if book.on() and not paused:
		book.drag(rel)
		return
	if not paused and (fight and fight.from_above() or outlook.free_mouse()):
		if picks.is_empty() and dice.is_empty() and panel == null:
			top.drag(rel)
		return
	if paused or cutscene or talking or not picks.is_empty() or not play or modal() or not dice.is_empty() or (fight and fight.on):
		return
	var k := 0.0011 * (0.5 + int(Game.settings["camSpeed"]) * 0.25)
	yaw_t -= rel.x * k
	pitch_t = clampf(pitch_t - rel.y * k, -1.25, 1.2) if outlook.mode == Outlook.EYES else clampf(pitch_t - rel.y * k, -0.95, 0.7)


func click(p: Vector2, button: int) -> void:
	if panel and button != MOUSE_BUTTON_LEFT:
		panel.press(p, button)
	elif book.on() and (button != MOUSE_BUTTON_LEFT or not buttons.any(func(b): return b[2] and (b[0] as Rect2).has_point(p))):
		book.press(p, button)
	elif fight and fight.from_above() and not buttons.any(func(b): return b[2] and (b[0] as Rect2).has_point(p)):
		fight.top.click(p, button)
	elif outlook.pointing() and not buttons.any(func(b): return b[2] and (b[0] as Rect2).has_point(p)):
		outlook.click(button)
	else:
		super(p, button)


func mouse_up(_p: Vector2, _button: int) -> void:
	book.release()
	outlook.release()


func wheel(dy: float) -> void:
	if panel and not paused:
		panel.wheel(dy)
	elif book.on() and not paused:
		book.wheel(dy)
	elif fight and fight.from_above() and not paused:
		top.wheel(dy)
	elif not paused and picks.is_empty() and dice.is_empty():
		outlook.wheel(dy)


func press(e: InputEventKey) -> void:
	if panel:
		panel.key(e)
		return
	if end_card > 0.0 or talking:
		return
	if book.on():
		book.key(e)
		return
	if fight and fight.on:
		fight.press(e)
		return
	var k := e.physical_keycode if e.physical_keycode != 0 else e.keycode
	if outlook.above() and k in [KEY_E, KEY_Q, KEY_SPACE, KEY_HOME, KEY_H]:      # E and Q turn the view
		if k in [KEY_SPACE, KEY_HOME]:
			top.centre()
		elif k == KEY_H:
			drink()
		return
	match k:
		KEY_E:
			use()
		KEY_V:
			if play and not busy:
				change_view((outlook.mode + 1) % 3)
		KEY_TAB, KEY_I:
			_open_book("pack")
		KEY_M:
			_open_book("map")
		KEY_J:
			_open_book("journal")
		KEY_C:
			_open_book("hero")
		KEY_F5:
			if save_now("Manual Save"):
				note("Saved")
			else:
				note("You cannot save here")
		KEY_Q:
			drink()
		KEY_R:
			holster()
		KEY_T:
			rest()
		KEY_L:
			level_up()


func _open_book(tab: String) -> void:
	if play and not busy:
		book.open(tab)
		if tutorial == line("tut_menu"):
			tutorial = ""


func use() -> void:
	if near_thing != null and play and not busy and not book.on():
		idle_t = 0.0
		if tutorial == line("tut_interact"):
			tutorial = ""
		(near_thing["act"] as Callable).call()


func drink() -> bool:
	if int(state["potions"]) <= 0 or int(state["hp"]) >= int(stats["hp"]):
		note("No draught left" if int(state["potions"]) <= 0 else "You are not hurt")
		return false
	state["potions"] = int(state["potions"]) - 1
	var n := randi_range(1, 4)
	state["hp"] = mini(stats["hp"], int(state["hp"]) + n)
	Sfx.play("pickup", -8.0, 0.8)
	note("+%d Hit Point%s" % [n, "" if n == 1 else "s"])
	return true


func escape() -> bool:
	if panel:
		panel.close()
		return true
	if book.on():
		book.close()
		return true
	return fight != null and fight.on and fight.escape()


# ---------------- drawing ----------------
func add_float(text: String, small: String, at: Vector3, col: Color, size: int = 74) -> void:
	floats.append({"text": text, "small": small, "at": at, "t": 0.0, "col": col, "size": size})


func draw_hud() -> void:
	if lids > 0.0:
		_draw_lids()
	if cutscene or end_card > 0.0:
		return
	if panel:   # drawn later, over the black bars
		return
	for f in floats:
		_draw_float(f)
	if book.on():
		book.draw()
		return
	if talking:
		return
	if fight and fight.on:
		fight.draw()
		return
	outlook.draw()
	if near_thing != null:
		var p := camera.unproject_position(near_thing["at"])
		p = Vector2(clampf(p.x, 300, 1620), clampf(p.y, 160, 720))
		var w := UI.text_width(near_thing["label"], "fell", 28)
		draw_rect(Rect2(p.x - w / 2 - 44, p.y - 24, w + 74, 48), Color(0, 0, 0, 0.5))
		UI.diamond(self, Vector2(p.x - w / 2 - 20, p.y), 17, UI.GOLD, true, 2.0)
		UI.text(self, "E", "serif_b", 20, UI.GOLD, Vector2(p.x - w / 2 - 20, p.y), "c")
		UI.text(self, near_thing["label"], "fell", 28, UI.BONE, Vector2(p.x + 14, p.y), "c", 0, true)
	elif play and not outlook.above():
		draw_circle(Vector2(960, 540), 2.2, Color(1, 1, 1, 0.28))
	var much := int(Game.settings["hud"])   # 0 everything, 1 the hint goes away after a while, 2 nothing
	if much < 2 and flag("awake"):
		hud.draw_compass()
		hud.draw_gauge(GAUGE_AT)
		hud.portraits.party()
		hud.draw_hint(clampf(minf(obj_t * 1.5, 99.0 if much == 0 else (14.0 - obj_t) * 0.8), 0.0, 1.0))
	hud.draw_news()
	if tutorial != "":
		var ls := UI.wrap_text(tutorial, "fell", 26, 520)
		var y := 60.0
		draw_rect(Rect2(40, 44, 560, ls.size() * 34 + 32), Color(0, 0, 0, 0.45))
		for l in ls:
			UI.text(self, l, "fell", 26, UI.BONE, Vector2(60, y), "tl", 0, true)
			y += 34
	if saved_t > 0.0:
		UI.text(self, "Game saved", "fell_i", 24, UI.with_a(UI.GOLD, int(minf(1.0, saved_t) * 255)), Vector2(1872, 1024), "tr", 0, true)


func _draw_lids() -> void:
	var col := Color(0.02, 0.004, 0.004)
	var n := 48
	for i in n:
		var a := Vector2(1920.0 * i / n, 0)
		var b := Vector2(1920.0 * (i + 1) / n, 0)
		var oa := (1.0 - lids) * 760.0 * (0.25 + 0.75 * sin(PI * i / n))
		var ob := (1.0 - lids) * 760.0 * (0.25 + 0.75 * sin(PI * (i + 1) / n))
		if 560 - minf(oa, ob) > 1.0:
			draw_primitive([a, b, Vector2(b.x, maxf(0, 560 - ob)), Vector2(a.x, maxf(0, 560 - oa))], [col, col, col, col], [])
		if 560 + minf(oa, ob) * 0.75 < 1079.0:
			draw_primitive([Vector2(a.x, 1080), Vector2(b.x, 1080), Vector2(b.x, minf(1080, 560 + ob * 0.75)), Vector2(a.x, minf(1080, 560 + oa * 0.75))], [col, col, col, col], [])

func _draw_float(f: Dictionary) -> void:
	var t: float = f["t"]
	var a := clampf(minf(t * 9.0, (2.4 - t) * 1.6), 0.0, 1.0)
	var p := Vector2(960, 700 - t * 26.0)
	if f["at"] != null:
		if camera.is_position_behind(f["at"]):
			return
		p = camera.unproject_position(f["at"]) - Vector2(0, 34.0 * (1.0 - exp(-t * 3.0)))
		p = Vector2(clampf(p.x, 200, 1720), clampf(p.y, 170, 760))
	var pop := 1.0 + 0.5 * exp(-t * 12.0)
	UI.text(self, f["text"], "serif_b" if f["at"] != null else "fell", int(f["size"] * pop), UI.with_a(f["col"], int(a * 255)), p, "c", 0, true)
	if f["small"] != "":
		UI.text(self, f["small"], "fell", 25, UI.with_a(UI.BONE, int(a * 235)), p + Vector2(0, f["size"] * 0.62), "c", 0, true)


## Nothing is said over an open book.
func _draw_words() -> void:
	if not book.on() and not panel is TradeMenu:
		super()


func draw_over() -> void:
	if panel:
		panel.draw()
		for f in floats:
			_draw_float(f)
	if end_card <= 0.0:
		return
	var a := int(end_card * 255)
	UI.text(self, line("end_title"), "black", 92, UI.with_a(UI.BONE, a), Vector2(960, 340), "tc")
	var y := 490.0
	for l in UI.wrap_text(line("end_text"), "fell_i", 32, 860):
		UI.text(self, l, "fell_i", 32, UI.with_a(UI.BONE_DIM, a), Vector2(960, y), "tc")
		y += 42
	if end_card >= 1.0:
		var b := Rect2(800, 720, 320, 64)
		UI.button(self, b, "Main Menu", btn(b, func(): Game.go("main")), true, true, 27)
