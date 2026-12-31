class_name Faces
extends Node
## Takes the portraits of the player and the companions: head and shoulders, photographed once for
## each set of clothes and remembered. get_face() gives null until the picture is ready.

const SIZE := 192
static var _done := {}       # who and what they wear -> Texture2D, kept for the whole game

var view: SubViewport
var _want := {}              # key -> [look, outfit]
var _busy := false


func _ready() -> void:
	view = SubViewport.new()
	view.size = Vector2i(SIZE, SIZE)
	view.transparent_bg = true
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(view)
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.4, 0.42, 0.5)
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = e
	view.add_child(we)
	for l in [[Vector3(-2, 2.4, 3), Color(1.0, 0.85, 0.68), 1.9], [Vector3(3, 1.0, -1.5), Color(0.45, 0.6, 0.95), 1.4]]:
		var d := DirectionalLight3D.new()
		d.light_color = l[1]
		d.light_energy = l[2]
		view.add_child(d)
		d.look_at_from_position(l[0], Vector3.ZERO)


## The portrait of "you" or a companion, as they look now.
func of(w, id: String) -> Texture2D:
	var c: Dictionary = w.hero_c if id == "you" else Party.look(w.state, id)
	var outfit: Array = Items.outfit(w.state) if id == "you" else c["outfit"]
	return look(id, c, outfit)


## The portrait of anyone: their character, and what they have on.
func look(id: String, c: Dictionary, outfit: Array) -> Texture2D:
	var k := id + JSON.stringify([c.get("name", ""), c.get("skin"), c.get("hairStyle"), c.get("face"), outfit]).md5_text()
	if not _done.has(k) and not _want.has(k) and HeroModel.available() and DisplayServer.get_name() != "headless":
		_want[k] = [c, outfit]
		_work()
	return _done.get(k)


func _work() -> void:
	if _busy:
		return
	_busy = true
	while not _want.is_empty():
		var k: String = _want.keys()[0]
		var h := HeroModel.new()
		view.add_child(h)
		h.dress_as({"cls": "", "hairStyle": "", "face": {}}.merged(_want[k][0], true), [], _want[k][1])
		h.play("Idle")
		var cam := Camera3D.new()
		cam.fov = 20.0
		cam.near = 0.05
		view.add_child(cam)
		await get_tree().process_frame
		await get_tree().process_frame
		if not is_inside_tree():
			return
		var at := Vector3(0, h.height * 0.92, 0)
		if h.skeleton:
			var i := h.skeleton.find_bone("mixamorig_Head")
			var see: Vector3 = (h.skeleton.global_transform * h.skeleton.get_bone_global_pose(i)).basis.z
			h.rotation.y -= atan2(see.x, see.z)      # whichever way they were looking just then
			at = h.skeleton.global_transform * (h.skeleton.get_bone_global_pose(i) * Vector3(0, 0.07, 0))
		cam.look_at_from_position(at + Vector3(-0.35, 0.03, 1.45), at + Vector3(0, -0.02, 0))
		view.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		if not is_inside_tree():
			return
		var img := view.get_texture().get_image()
		if img and not img.is_empty():
			img.generate_mipmaps()
			_done[k] = ImageTexture.create_from_image(img)
		h.free()
		cam.free()
		_want.erase(k)
	_busy = false
