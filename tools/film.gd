extends Node
## Test camera: plays a screen by itself and saves a picture every few seconds.
## godot -- --test --film=DIR --open=intro --params='{"stage":"after"}' --every=1.5 --count=40 [--call=name]
## --walk: only the "bot" steps, to their end, without any pictures (works with --headless).
## --cuts: a picture at every line and camera cut instead, after the first --from=N. params "talk": "marta" starts that conversation.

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
	if "--cuts" in OS.get_cmdline_user_args() or p.get("company", "") == "pictures" or p.get("still", false):      # "still": drawn only for the shots of the bot
		RenderingServer.render_loop_enabled = false
	main.go(o["open"], p)
	var tree := main.get_tree()
	while main.current_name != o["open"]:
		await tree.process_frame
	if p.has("bot"):
		var bot = load("res://tools/bot.gd").new()
		add_child(bot)
		if "--walk" in OS.get_cmdline_user_args():      # no pictures: only the walk, to its end
			await bot.run(main.current, p["bot"])
			tree.quit()
			return
		bot.run(main.current, p["bot"])
	if p.has("clips"):      # the films of the choice of view
		var clips = load("res://tools/view_clips.gd").new()
		add_child(clips)
		await clips.film(main.current, p["clips"], dir)
		return
	if p.has("quests"):
		var tour = load("res://tools/quest_tour.gd").new()
		add_child(tour)
		tour.run(main.current, [int(p["quests"])])
	if p.has("byways"):
		var tour = load("res://tools/byways_tour.gd").new()
		add_child(tour)
		tour.tour(main.current, p["byways"])
	if p.has("harrow"):
		var tour = load("res://tools/harrow_tour.gd").new()
		add_child(tour)
		tour.tour(main.current, p["harrow"])
	if p.has("levels"):
		var tour = load("res://tools/levels_tour.gd").new()
		add_child(tour)
		tour.tour(main.current, p["levels"])
	if p.has("opening"):
		var tour = load("res://tools/opening_tour.gd").new()
		add_child(tour)
		tour.tour(main)
	if p.has("company"):
		var tour = load("res://tools/company_tour.gd").new()
		add_child(tour)
		tour.tour(main.current, p["company"])
	if p.has("answers"):
		_answer(main, p["answers"])
	if o["call"] != "":
		main.current.call(o["call"])
		main.current.fade_to(0.0, 0.1)
	if "--cuts" in OS.get_cmdline_user_args():
		await _cuts(main, dir, int(o["count"]), p.get("talk", ""))
		tree.quit()
		return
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


## One picture for every line and every camera cut, drawing nothing in between: fast without a
## graphics card. Combine with --fixed-fps.
func _cuts(main: Node, dir: String, count: int, talk: String) -> void:
	var tree := main.get_tree()
	var w: WorldScreen = main.current
	w.viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	w.viewport.scaling_3d_scale = 0.6
	if talk != "":   # straight into a conversation, from where a player would stand
		var a: Actor = w.get("people")[talk] if w.get("people").has(talk) else w.get("folk")[int(talk)]
		await tree.create_timer(0.3).timeout
		var f := a.global_position + Basis(Vector3.UP, a.facing).z * 1.9
		w.set("pos", w.get("land").settle(Vector2(f.x, f.z)))
		w.set("ground_y", w.get("land").height(f.x, f.z))
		w.set("test_pick", 0)
		if w.get("people").has(talk):
			w.call("_talk", talk)
		else:
			w.call("_mutter", int(talk))
	var last := ""
	var n := 0
	var idle := 0
	var from := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--from="):
			from = int(a.split("=")[1])
	while n < count and idle < (900 if n == 0 else 150) and is_instance_valid(w) and main.current == w:
		await tree.process_frame
		idle += 1
		if idle % 100 == 0:
			print("quiet for %d frames, %d s, talking %s" % [idle, Time.get_ticks_msec() / 1000, w.talking])
		var cams = w.get("cams")
		var now := "%s|%s|%s|%s" % [w.sub_text, w.picks, cams.cuts if cams else 0, w.get("steady")]
		if now == last or (w.sub_text == "" and w.picks.is_empty()):
			continue
		last = now
		idle = 0
		if not w.picks.is_empty():   # the mouse must not move the picture while an answer is chosen
			var on: Node3D = w.get("ship") if w.get("ship") else w.viewport.get_camera_3d().get_parent_node_3d()
			var at := func(): return (on.global_transform.affine_inverse() if on else Transform3D.IDENTITY) * w.camera.global_transform
			await tree.process_frame
			var was: Transform3D = at.call()
			for i in 3:
				w.mouse_move(Vector2.ZERO, Vector2(90, 40))
				await tree.process_frame
			var is_now: Transform3D = at.call()
			print("cut still=%s open=%s" % [was.is_equal_approx(is_now), not w.picks.is_empty()])
		if n < from:
			n += 1
			continue
		for i in 6:
			await tree.process_frame
		var t0 := Time.get_ticks_msec()
		RenderingServer.force_draw(false)
		RenderingServer.force_draw(false)
		print("drawn in %d ms, at %d s" % [Time.get_ticks_msec() - t0, Time.get_ticks_msec() / 1000])
		(main.get_viewport().get_texture().get_image() as Image).save_jpg(dir.path_join("%03d.jpg" % n), 0.88)
		print("cut %03d %s | %s | %s" % [n, cams.kind if cams else "", w.sub_who, w.sub_text if w.sub_text != "" else str(w.picks)])
		n += 1
	if is_instance_valid(w):
		print("CUTS STATE talking=%s busy=%s play=%s fov=%.0f pos=%s body=%s eye=%.2f" % [w.talking, w.get("busy"), w.get("play"), w.camera.fov, w.get("pos"), w.get("body").visible if w.get("body") else "-", w.cam_p.y])
	print("CUTS DONE after %d s" % (Time.get_ticks_msec() / 1000))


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
