extends Node
## Screenshot tour used by the automated build: visits every screen,
## saves a PNG of each, then quits. Run: godot -- --shots=DIR

func run(main: Node, dir: String) -> void:
	print("SHOTS START ", dir)
	DirAccess.make_dir_recursive_absolute(dir)
	var tree = main.get_tree()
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
	# a few different ancestries on the stage
	for a in ["drakona", "fungril", "faerie", "clank"]:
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
