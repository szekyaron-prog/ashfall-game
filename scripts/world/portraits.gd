class_name Portraits
extends RefCounted
## Takes the faces of everyone in a fight, one after another, with a lamp and a lens of their own
## that nobody else is seen by. The pictures are in Fighter.face_pic once they are ready.

const LAYER := 1 << 15
const SIZE := Vector2i(192, 240)


static func take(w: WildScreen, who: Array) -> void:
	var view := SubViewport.new()
	view.size = SIZE
	view.world_3d = w.viewport.world_3d
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.msaa_3d = Viewport.MSAA_4X
	w.add_child(view)
	var cam := Camera3D.new()
	cam.cull_mask = LAYER
	cam.fov = 24.0
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.035, 0.026, 0.026)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.42, 0.4, 0.45)
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.3
	cam.environment = e
	view.add_child(cam)
	var lamps := []
	for l in [[Color(1.0, 0.8, 0.58), 2.2], [Color(0.5, 0.62, 0.95), 1.2]]:
		var o := OmniLight3D.new()
		o.light_color = l[0]
		o.light_energy = l[1]
		o.omni_range = 7.0
		o.light_cull_mask = LAYER
		o.light_volumetric_fog_energy = 0.0
		w.land.add_child(o)
		lamps.append(o)
	for x: Fighter in who:
		var n := x.node()
		if x.face_pic or n == null or not is_instance_valid(n):
			continue
		var seen := n.visible
		n.visible = true
		var was := {}
		for m in HeroModel._all(n, "GeometryInstance3D"):
			was[m] = m.layers
			m.layers = LAYER
		var beast := x is BeastFoe
		var at := x.head() + Vector3(0, 0.02 if not beast else -0.05, 0)
		var fwd := (n.global_basis.z * Vector3(1, 0, 1)).normalized()
		if beast:
			fwd = (at - x.chest()) * Vector3(1, 0, 1)
			fwd = fwd.normalized() if fwd.length() > 0.1 else n.global_basis.z
		var side := fwd.cross(Vector3.UP)
		var far := 4.4 if beast else 1.35 * clampf((n as Actor).hero.height / 1.8, 0.6, 1.5)
		cam.look_at_from_position(at + (fwd + side * 0.32).normalized() * far + Vector3(0, 0.04 * far, 0), at)
		lamps[0].global_position = at + (fwd * 0.9 - side * 0.8 + Vector3.UP * 0.6) * far * 0.8
		lamps[1].global_position = at + (-fwd * 0.5 + side * 1.0 + Vector3.UP * 0.3) * far * 0.8
		view.render_target_update_mode = SubViewport.UPDATE_ONCE
		if DisplayServer.get_name() == "headless":
			await w.tick
		else:
			await RenderingServer.frame_post_draw
		if not is_instance_valid(w) or not w.is_inside_tree():
			return
		var img := view.get_texture().get_image()
		if img and not img.is_empty():
			img.generate_mipmaps()
			x.face_pic = ImageTexture.create_from_image(img)
		for m in was:
			if is_instance_valid(m):
				m.layers = was[m]
		n.visible = seen
	for l in lamps:
		if is_instance_valid(l):
			l.queue_free()
	view.queue_free()
