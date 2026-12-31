extends "res://tools/bot.gd"
## Photographs conversations: every line, reaction, deed and list of answers of the steps it is given.
## godot -- --test --cuts --speed=1 --film=DIR --open=village --params="{'talks':[['p_marta','Why isn\'t it a wolf?']], ...}"
## A step is [thing id, what to answer...], as in quest_tour.gd. "--dry" prints what would be photographed,
## "--only=004,017" takes just those
## (works with --headless).

var want := []
var n := 0


func run(screen: WildScreen, steps: Array) -> void:
	w = screen
	var dry := "--dry" in OS.get_cmdline_user_args()
	var dir := ""
	var only := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = Array(a.split("=")[1].split(","))
		if a.begins_with("--film="):
			dir = a.split("=", true, 1)[1]
	w.viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	w.viewport.scaling_3d_scale = 0.7
	while not w.play:
		await get_tree().process_frame
	# the 3D view is drawn only for the pictures. The render loop itself stays on: without it every change
	# to a skeleton waits for the graphics card
	RenderingServer.render_loop_enabled = true
	var view := func(m): w.viewport.render_target_update_mode = m
	view.call(SubViewport.UPDATE_DISABLED)
	w.set("test_pick", _pick)
	w.test_hold = 1.4
	for s in steps:
		want = s.slice(1)
		var t = w.things.filter(func(x): return x["id"] == s[0])
		if t.is_empty():
			print("TALK FAIL no ", s[0])
			continue
		t = t[0]
		var at := Vector2(t["at"].x, t["at"].z)
		var from := Vector2(0, 1.6)
		if t.has("who"):
			at = Vector2(t["who"].global_position.x, t["who"].global_position.z)
			from = Vector2(sin(t["who"].facing), cos(t["who"].facing)) * 1.8
		w.pos = w.land.settle(at + from)
		w.ground_y = w.land.height(w.pos.x, w.pos.y)
		w.near_thing = t
		w.narr_q.clear()
		w.narr = ""
		w.fade_a = 0.0
		await get_tree().process_frame
		w.near_thing = t
		(t["act"] as Callable).call()
		var last := ""
		var idle := 0
		while idle < 40:
			await get_tree().process_frame
			idle = 0 if w.busy else idle + 1
			var now := "%s|%s|%s|%s" % [w.sub_text, w.picks, w.cams.cuts, w.cams.on]
			if now == last or not (w.cams.on or w.sub_text != "" or not w.picks.is_empty()):
				continue
			last = now
			if w.sub_text == "" and w.picks.is_empty() and w.cams.on and w.cams.partner and w.cams.kind != "close":
				continue
			while not w.picks.is_empty() and not want.is_empty() and String(want[0]).begins_with("+"):
				var extra := String(want.pop_front()).substr(1).split(":")
				if extra.size() > 1:
					w.talk_hud.approve(extra[0], int(extra[1]))
				else:
					w.talk_hud.reading = true
			for i in 14:      # let the pose settle
				await get_tree().process_frame
			print("%03d %-5s %-8s me=%-8s them=%-8s | %s | %s" % [n, w.cams.kind if w.cams.on else "-", s[0], w.cams.me.acting, w.cams.partner.acting if w.cams.partner else "-", w.sub_who, w.sub_text if w.sub_text != "" else str(w.picks)])
			if not dry and (only.is_empty() or "%03d" % n in only):
				view.call(SubViewport.UPDATE_ALWAYS)
				for i in 2:
					await get_tree().process_frame
				await RenderingServer.frame_post_draw
				view.call(SubViewport.UPDATE_DISABLED)
				(get_viewport().get_texture().get_image() as Image).save_jpg(dir.path_join("%03d.jpg" % n), 0.9)
				print("at %d s" % (Time.get_ticks_msec() / 1000))
			n += 1
		if not want.is_empty():
			print("TALK FAIL %s never offered %s" % [s[0], want])
	print("TALKS DONE")
	get_tree().quit()


func _pick(options: Array) -> int:
	if not want.is_empty():
		var i := options.find(want[0])
		if i >= 0:
			want.pop_front()
			return i
	return options.size() - 1
