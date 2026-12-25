extends Node
## Portraits of the beasts for the fight HUD: godot res://tools/beast_faces.tscn -- --test
## Writes assets/ui/fight/face_*.webp. --only=wolf makes that one alone.

func _ready() -> void:
	await get_tree().process_frame
	for o in [["damwright", Beast, Vector3(0.75, 0.1, 1.0), 2.6, 0.0], ["stag", Stag, Vector3(0.7, 0.05, 1.0), 1.9, 0.14], ["wolf", Wolf, Vector3(0.8, 0.12, 1.0), 1.25, 0.0], ["yearling", Stag, Vector3(-0.6, 0.1, 1.0), 1.4, 0.1]]:
		if Array(OS.get_cmdline_user_args()).any(func(a): return a.begins_with("--only=") and a != "--only=" + String(o[0])):
			continue
		var view := SubViewport.new()
		view.size = Vector2i(384, 384)
		view.own_world_3d = true
		view.msaa_3d = Viewport.MSAA_4X
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(view)
		Mood.make(view, {"ambient": 2.0, "fog_density": 0.0, "sun_energy": 2.4, "sun": Color(1.0, 0.85, 0.68), "sun_dir": Vector3(-0.5, 0.6, 0.8), "exposure": 1.3})
		var wall := Kit.box(view, Vector3(30, 30, 0.1), Vector3(0, 0, -4), Kit.mat(Color(0.006, 0.004, 0.004)))
		wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var b: Beast = o[1].new()
		if o[0] == "yearling":
			b.set("size", YearlingFight.SIZE)
		view.add_child(b)
		if o[0] == "yearling":
			YearlingFight.pale(b as Stag)
		b.play("", 0.0, 60.0)
		for i in 20:
			await get_tree().process_frame
		var cam := Camera3D.new()
		cam.fov = 28.0
		view.add_child(cam)
		var at := b.head_pos() + Vector3(0, o[4], 0)
		cam.look_at_from_position(at + (o[2] as Vector3).normalized() * o[3], at)
		cam.make_current()
		for i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := view.get_texture().get_image()
		img.resize(192, 192, Image.INTERPOLATE_LANCZOS)
		img.save_webp("res://assets/ui/fight/face_%s.webp" % o[0], true, 0.9)
		view.free()
	get_tree().quit()
