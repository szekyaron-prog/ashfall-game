extends Node
## Screenshot tour used by the automated build: visits every screen,
## saves a PNG of each, then quits. Run: godot -- --shots=DIR

func run(main: Node, dir: String) -> void:
	print("SHOTS START ", dir)
	DirAccess.make_dir_recursive_absolute(dir)
	var tree = main.get_tree()
	var t0 := Time.get_ticks_msec()
	var steps = [
		["01_title", "title", {}],
		["02_main", "main", {}],
		["03_load", "load", {}],
		["04_options", "options", {}],
		["05_path", "path", {}],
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
	var awake := {"zone": "beach", "pos": [4, -68], "yaw": 3.6, "weapon": "longsword", "flags": {"awake": true, "armed": true, "net": true, "forest": true}}
	for s in [["10_ship", "intro", {"path": "Strenuous"}], ["11_wood", "wild", {"path": "Strenuous", "character": hero_c, "state": awake}], ["12_village", "village", {"path": "Strenuous", "character": hero_c}]]:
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


func _visit(main: Node, tree: SceneTree, screen: String, params: Dictionary) -> void:
	main.go(screen, params)
	await _frames(tree, 50)


func _frames(tree: SceneTree, n: int) -> void:
	for i in n:
		await tree.process_frame


func _save(main: Node, dir: String, name: String) -> void:
	var img = main.get_viewport().get_texture().get_image()
	img.save_png(dir.path_join(name + ".png"))
	print("shot ", name)
