extends Node
## Pictures of the Stag in every pose: godot res://tools/stag_stage.tscn -- DIR [pose:seconds ...]

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	_run(a[0], a.slice(1))


func _run(dir: String, want: Array) -> void:
	await get_tree().process_frame
	
	var w := Node3D.new()
	add_child(w)
	Mood.make(w, {"ambient": 1.2, "fog_density": 0.0, "sun_energy": 2.0, "sun_dir": Vector3(0.4, 0.7, 0.8), "exposure": 1.4})
	Kit.box(w, Vector3(60, 0.1, 60), Vector3(0, -0.05, 0), Kit.mat(Color(0.2, 0.2, 0.2)))
	var cam := Camera3D.new()
	cam.fov = 42
	w.add_child(cam)
	cam.look_at_from_position(Vector3(3.6, 2.0, 5.6), Vector3(0, 1.35, 0.1))
	cam.make_current()
	var s := Stag.new()
	w.add_child(s)
	s.steps = false
	var n := 0
	for spec in want:
		var act: String = spec.get_slice(":", 0)
		var at := float(spec.get_slice(":", 1))
		s.global_position = Vector3.ZERO
		s.goal = null
		s.play("", 0.0, 60.0)
		if act.begins_with("walk") or act == "run":
			s.goal_speed = 1.4 if act == "walk" else 5.0
			s.speed = s.goal_speed
			s.goal = Vector2(0, 90)
		else:
			s.speed = 0.0
			s.play(act.trim_suffix("+"), 0.0 if act in ["tree", "rear", "die", "die+", "listen", ""] else (3.0 if not act in ["claw", "gore", "slam", "flinch", "dodge"] else 1.4), 60.0)
			s.dead = act.begins_with("die")
		var t := 0.0
		if act == "die+":
			s.tear(true)
		while t < at:
			await get_tree().process_frame
			s._process(1.0 / 60.0)
			t += 1.0 / 60.0
		if s.goal != null:
			s.global_position = Vector3.ZERO
		s.set_process(false)
		if act.begins_with("die"):
			cam.look_at_from_position(Vector3(3.4, 1.9, 2.8), Vector3(0, 0.4, 0))
		await get_tree().process_frame
		await get_tree().process_frame
		await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(dir.path_join("p%d.png" % n))
		n += 1
		print("STAGE ", spec, " head ", s.head_pos(), " belly ", s.belly_pos(), " hand ", s.hand_pos("R"))
	print("STAGE DONE")
	get_tree().quit()