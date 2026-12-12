extends Node
## Screenshot tour used by the automated build: visits every screen,
## saves a PNG of each, then quits. Run: godot -- --shots=DIR

func run(main: Node, dir: String) -> void:
	print("SHOTS START ", dir)
	DirAccess.make_dir_recursive_absolute(dir)
	var tree = main.get_tree()
	if "--only-keep" in OS.get_cmdline_user_args():
		await _keep(main, tree, dir, {})
		print("SHOTS DONE avg fps=%d" % Engine.get_frames_per_second())
		tree.quit()
		return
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
	for i in 7:
		cr.step = i
		cr.queue_redraw()
		await _frames(tree, 20)
		_save(main, dir, "07_create_step%d" % (i + 1))
	# real models: face sliders and animations
	if cr.real:
		cr.step = 5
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
			cr.step = 5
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
	await _keep(main, tree, dir, cr.c.duplicate(true))
	print("SHOTS DONE avg fps=%d" % Engine.get_frames_per_second())
	tree.quit()


## The castle testing hall: overview, a walk, a run onto the dais, camera turns.
func _keep(main: Node, tree: SceneTree, dir: String, hero: Dictionary) -> void:
	main.go("keep", {"character": hero} if not hero.is_empty() else {})
	await _frames(tree, 60)
	var k = main.current
	_save(main, dir, "10_keep_start")
	k.move_to(Vector3(-2.0, 0, -5.2), false)
	await _frames(tree, 50)
	_save(main, dir, "10_keep_walk")
	await _frames(tree, 150)
	_save(main, dir, "10_keep_window")
	k.move_to(Vector3(10.0, 0.36, 1.5), true)
	await _frames(tree, 90)
	_save(main, dir, "10_keep_run")
	await _frames(tree, 120)
	k.dist_goal = 15.0
	k.yaw_goal = PI * 0.75
	await _frames(tree, 60)
	_save(main, dir, "10_keep_dais_turned")
	k.yaw_goal = 0.0
	k.dist_goal = 6.0
	k.action("Attack")
	await _frames(tree, 30)
	_save(main, dir, "10_keep_attack")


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
