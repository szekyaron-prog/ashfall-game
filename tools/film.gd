extends Node
## Test camera: plays a screen by itself and saves a picture every few seconds.
## godot -- --test --film=DIR --open=intro --params='{"stage":"after"}' --every=1.5 --count=40 [--call=name]

func run(main: Node, dir: String) -> void:
	# fail fast when any script does not compile
	var bad := false
	for d in ["res://scripts/", "res://scripts/world/", "res://scripts/screens/"]:
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".gd"):
				var g = load(d + f)
				bad = bad or g == null or not g.can_instantiate()
	if bad or "--check" in OS.get_cmdline_user_args():
		print("CHECK ", "FAILED" if bad else "DONE")
		main.get_tree().quit()
		return
	DirAccess.make_dir_recursive_absolute(dir)
	var o := {"open": "intro", "params": "{}", "every": "1.5", "count": "20", "call": ""}
	for a in OS.get_cmdline_user_args():
		for k in o:
			if a.begins_with("--%s=" % k):
				o[k] = a.split("=", true, 1)[1]
	var p = JSON.parse_string(String(o["params"]).replace("'", "\""))
	if p == null:
		p = {}
	if not p.has("character") and p.get("hero", true):
		seed(int(p.get("seed", 5)))
		var cr = load("res://scripts/screens/creation.gd").new()
		cr.randomize_all()
		cr.c["name"] = "Vesna"
		cr.c["cls"] = p.get("cls", "warrior")
		cr.c["ancestry"] = p.get("ancestry", "human")
		cr.c["body"] = "female"
		cr.c["hairStyle"] = "Ponytail"
		cr.c["skin"] = "#d9a77f"
		cr.c["subclass"] = null
		for k in cr.d["CLASSES"]:
			if k["id"] == cr.c["cls"]:
				cr.c["subclass"] = k["subclasses"][0]["id"]
		cr.suggest()
		p["character"] = cr.c.duplicate(true)
		cr.free()
	randomize()
	main.go(o["open"], p)
	var tree := main.get_tree()
	while main.current_name != o["open"]:
		await tree.process_frame
	if p.has("bot"):
		var bot = load("res://tools/bot.gd").new()
		add_child(bot)
		bot.run(main.current, p["bot"])
	if p.has("answers"):
		_answer(main, p["answers"])
	if o["call"] != "":
		main.current.call(o["call"])
	var rec := AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, rec)  # after the limiter: what the player hears
	rec.set_recording_active(true)
	var t0 := Time.get_ticks_msec()
	RenderingServer.viewport_set_measure_render_time(_rid(main), true)
	for i in int(o["count"]):
		var f0 := Engine.get_process_frames()
		var s0 := Time.get_ticks_msec()
		await tree.create_timer(float(o["every"])).timeout
		var fps := (Engine.get_process_frames() - f0) * 1000.0 / (Time.get_ticks_msec() - s0)
		var img: Image = main.get_viewport().get_texture().get_image()
		if img:   # none without a graphics card
			img.save_jpg(dir.path_join("%03d.jpg" % i), 0.86)
		print("film %03d gpu=%.1fms cpu=%.1fms t=%.1f fps=%.0f screen=%s vram=%dMB draws=%d prims=%dk" % [i, RenderingServer.viewport_get_measured_render_time_gpu(_rid(main)), RenderingServer.viewport_get_measured_render_time_cpu(_rid(main)), (Time.get_ticks_msec() - t0) / 1000.0, fps, main.current_name,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
	var mix := rec.get_recording()
	if mix:
		mix.save_to_wav(dir.path_join("mix.wav"))
	print("FILM DONE")
	tree.quit()


## Creation screen: answers the alignment questions one by one, then asks again.
func _answer(main: Node, picks: Array) -> void:
	var cr = main.current
	cr.step = 5
	for a in picks:
		await main.get_tree().create_timer(1.0).timeout
		cr.answer(int(a))
		cr.queue_redraw()
	print("BOT ALIGNMENT ", cr.c["alignment"], " done=", cr.step_done("align") if cr.has_method("step_done") else "?")


func _rid(main: Node) -> RID:
	var v = main.current.get("viewport") if main.current else null
	return v.get_viewport_rid() if v is SubViewport else main.get_viewport().get_viewport_rid()
