extends Node
## Screenshot tour used by the automated build: visits every screen,
## saves a PNG of each, then quits. Run: godot -- --shots=DIR
## With --ui it only visits the menus, the HUD and the book (pack, map, journal, character), world hidden.

const HERO := {"name": "Vesna Ashborn", "ancestry": "human", "community": "wanderborne", "cls": "rogue", "subclass": "nightwalker", "body": "female", "hairStyle": "Tied Back", "hair": "#3a2418", "traits": {"agility": 1, "strength": -1, "finesse": 2, "instinct": 0, "presence": 1, "knowledge": 0}, "experiences": ["Grave Robber", "Silver Tongue"], "face": {}}
const SHORE := {"zone": "beach", "pos": [4, -68], "yaw": 3.6, "weapon": "longsword", "potions": 3, "oil": 1, "hope": 4, "stress": 2, "coin": 23, "pack": {"longsword": 1, "dagger": 1, "hunter_hood": 1, "hunter_bracers": 1, "sea_boots": 1, "gaoler_gloves": 1, "kettle_hat": 1, "wolf_pelt": 1, "signet": 1, "locket": 1, "biscuit": 2, "spoon": 1},
	"worn": {"head": "kettle_hat", "hands": "hunter_bracers", "feet": "sea_boots"}, "found": ["The Contrition", "The Gap in the Bluff", "Hunter's Camp", "The Creek"],
	"flags": {"awake": true, "armed": true, "net": true, "forest": true, "key": true, "captain_body": true, "camp": true}}
const TOWN := {"zone": "village", "pos": [-7, 1], "yaw": 1.6, "weapon": "dagger", "potions": 2, "hope": 3, "stress": 1, "unease": 1, "coin": 64, "pack": {"longsword": 1, "dagger": 1, "bent_nail": 1, "pear_pie": 1, "vigil_helm": 1, "vigil_pauldrons": 1, "vigil_plate": 1, "vigil_gauntlets": 1, "vigil_cuisses": 1, "vigil_greaves": 1, "beast_pelt": 1, "beast_claw": 2, "wolf_pelt": 3,
	"hunter_jerkin": 1, "hunter_breeches": 1, "hunter_boots": 1, "fur_mantle": 1, "feather_charm": 1, "grave_pennies": 1, "barley_bread": 2, "dark_ale": 1, "rivets": 1, "candle": 2}, "worn": {"head": "vigil_helm", "shoulders": "vigil_pauldrons", "body": "vigil_plate", "hands": "vigil_gauntlets", "legs": "vigil_cuisses", "feet": "vigil_greaves"}, "found": ["The Well", "The Hunter's Fire", "The Chapel", "The Mill"],
	"flags": {"awake": true, "armed": true, "net": true, "gate": true, "won": true, "captain_body": true, "tutorial_done": true, "v_arrive": true, "v_empty": true, "v_buried": true, "met_marta": true, "met_bett": true, "met_ismay": true}}


func run(main: Node, dir: String) -> void:
	print("SHOTS START ", dir)
	DirAccess.make_dir_recursive_absolute(dir)
	var tree = main.get_tree()
	if "--ui" in OS.get_cmdline_user_args():
		await _ui(main, tree, dir)
		tree.quit()
		return
	var t0 := Time.get_ticks_msec()
	var steps = [
		["01_title", "title", {}],
		["02_main", "main", {}],
		["03_load", "load", {}],
		["04_options", "options", {}],
		["05_path", "path", {}],
		["05_view", "view", {}],
		["06_create_ancestry", "create", {"path": "Strenuous", "fresh": true}],
	]
	for s in steps:
		await _visit(main, tree, s[1], s[2])
		_save(main, dir, s[0])
	# walk the creation steps with a random hero
	var cr = main.current
	cr.randomize_all()
	cr.c["name"] = "Vesna Ashborn"
	cr.c["experiences"] = ["Grave Robber", "Silver Tongue"]
	for i in 8:
		cr.step = i
		cr.queue_redraw()
		await _frames(tree, 20)
		_save(main, dir, "07_create_step%d" % (i + 1))
	# real models: face sliders and animations
	if cr.real:
		cr.step = 6
		cr.look_tab = 0
		cr.queue_redraw()
		await _frames(tree, 30)
		_save(main, dir, "07b_look_body")
		cr.look_tab = 1
		cr.queue_redraw()
		await _frames(tree, 30)
		_save(main, dir, "07b_look_hair")
		cr.look_tab = 2
		for k in cr.real.face_keys().slice(0, 4):
			cr.c["face"][k] = 0.8
		cr.queue_redraw()
		await _frames(tree, 30)
		_save(main, dir, "07c_look_face")
		cr.look_tab = 0
		for anim in cr.real.anim_list():
			cr.play_anim(anim)
			cr.queue_redraw()
			await _frames(tree, 25)
			_save(main, dir, "07d_anim_%s" % anim)
		for k in ["warrior", "guardian", "seraph", "rogue", "ranger", "bard", "wizard", "sorcerer", "druid"]:
			cr.pick("cls", k)
			cr.step = 6
			cr.queue_redraw()
			await _frames(tree, 30)
			_save(main, dir, "07f_class_%s" % k)
		for b in HeroModel.body_types(cr.c["ancestry"]):
			cr.pick("body", b)
			cr.queue_redraw()
			await _frames(tree, 30)
			_save(main, dir, "07e_body_%s" % b)
	# a few different ancestries on the stage
	for a in ["dwarf", "orc", "halfling", "giant", "drakona", "katari", "faun", "ribbet", "galapa", "clank", "fungril", "faerie", "aetheris", "earthkin", "emberkin", "skykin", "tidekin", "gnome"]:
		cr.pick("ancestry", a)
		cr.step = 0
		cr.queue_redraw()
		await _frames(tree, 20)
		_save(main, dir, "08_model_%s" % a)
	main.go("prologue", {"character": cr.c.duplicate(true), "path": "Strenuous"})
	await _frames(tree, 30)
	main.current.roll()
	await _frames(tree, 70)
	_save(main, dir, "09_prologue")
	# the opening: heavy scenes, and the build machine draws them without a graphics card
	var hero_c: Dictionary = cr.c.duplicate(true)
	for s in [["10_ship", "intro", {"path": "Strenuous"}], ["11_wood", "wild", {"path": "Strenuous", "character": hero_c, "state": SHORE.duplicate(true)}], ["12_village", "village", {"path": "Strenuous", "character": hero_c, "state": TOWN.duplicate(true)}]]:
		if Time.get_ticks_msec() - t0 > 960000:
			print("shot skipped, out of time: ", s[0])
			continue
		main.go(s[1], s[2])
		await _frames(tree, 3)
		while main.current_name != s[1]:
			await tree.process_frame
		main.current.viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		main.current.viewport.scaling_3d_scale = 0.3
		main.current.fade_a = 0.0
		main.current.fade_goal = 0.0
		if s[0] != "10_ship":
			await _book(main, tree, dir, s[0])
		await _frames(tree, 8)
		_save(main, dir, s[0])
	# the dice: the picker, a roll waiting, a roll read
	await _visit(main, tree, "dice", {})
	_save(main, dir, "13_dice_styles")
	var tb: DiceTable = main.current.table
	Game.testing = false     # or the table would close itself before the picture
	tb.open({"title": "Snare", "why": "Something thin is pulled tight across the path.", "diff": 11, "mod": 1, "parts": [["Agility", 1]], "adv": 1},
		{"h": 9, "f": 4, "a": 3, "total": 17, "crit": false, "hope": true, "ok": true, "diff": 11, "mod": 1})
	await _frames(tree, 20)
	_save(main, dir, "13_dice_ready")
	tb.press()
	tb.press()
	while tb.state == "rolling":
		await tree.process_frame
	tb.press()
	await _frames(tree, 6)
	_save(main, dir, "13_dice_read")
	Game.testing = true
	print("SHOTS DONE avg fps=%d" % Engine.get_frames_per_second())
	tree.quit()


## The menus over every chapter, then the HUD and the book in both places.
func _ui(main: Node, tree: SceneTree, dir: String) -> void:
	var saves: Array = Game.saves
	for id in Chapters.ALL:
		var st := {"zone": {"den": "lair", "wood": "beach", "night": "village"}.get(id, id), "pos": [0, -50 if id == "wood" else 5], "flags": {"v_bell": id == "night"}}
		Game.saves = [] if id == "ship" else [{"name": Chapters.ALL[id][1], "path": "Strenuous", "progress": 20, "kind": "Auto Save", "date": "2026-12-24T15:00:00", "hero": "Vesna", "character": HERO, "state": st}]
		main.go("credits")
		await _frames(tree, 12)
		await _visit(main, tree, "main", {})
		_save(main, dir, "menu_" + id)
	await _visit(main, tree, "load", {})
	_save(main, dir, "load")
	Game.saves = saves
	for s in [["shore", "wild", SHORE], ["town", "village", TOWN]]:
		main.go(s[1], {"path": "Strenuous", "character": HERO, "state": s[2].duplicate(true)})
		while main.current_name != s[1]:
			await tree.process_frame
		main.current.land.visible = false
		main.current.fade_a = 0.0
		main.current.fade_goal = 0.0
		await _frames(tree, 30)
		_save(main, dir, s[0] + "_hud")
		await _book(main, tree, dir, s[0])
		await _panel(main, tree, dir, s[0], LootMenu.new(main.current, "deer_belly" if s[0] == "town" else "captain"))
		if s[0] == "town":
			var shop := TradeMenu.new(main.current, "marta")
			shop.give = {"beast_pelt": 1, "wolf_pelt": 2}
			shop.want = {"hunter_boots": 1, "oil": 1}
			await _panel(main, tree, dir, "town_trade", shop)


## A loot or trade window.
func _panel(main: Node, tree: SceneTree, dir: String, name: String, p: Object) -> void:
	main.current.panel = p
	await _frames(tree, 40)
	_save(main, dir, name if name.contains("_") else name + "_loot")
	p.close()


func _book(main: Node, tree: SceneTree, dir: String, name: String) -> void:
	for t in Book.TABS:
		main.current.book.open(t[0])
		await _frames(tree, 25)
		_save(main, dir, "%s_%s" % [name, t[0]])
	main.current.book.close()


func _visit(main: Node, tree: SceneTree, screen: String, params: Dictionary) -> void:
	main.go(screen, params)
	await _frames(tree, 50)


## Waits n pictures. The build machine has no graphics card, so the 3D stage is only drawn for the last two.
func _frames(tree: SceneTree, n: int) -> void:
	for i in n:
		var at = Game.main.current
		var stage = at.get("viewport") if at and Game.main.current_name == "create" else null
		if stage:
			stage.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			stage.scaling_3d_scale = 0.6
			stage.msaa_3d = Viewport.MSAA_2X
			stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS if i >= n - 2 else SubViewport.UPDATE_DISABLED
		await tree.process_frame


func _save(main: Node, dir: String, name: String) -> void:
	var img = main.get_viewport().get_texture().get_image()
	img.save_png(dir.path_join(name + ".png"))
	print("shot ", name)
