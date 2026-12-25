extends Node2D
## Menu backdrop: the place the newest save stands in, seen through moving fog, with ash in the air.

const FOG := {"ship": [0.55, Color(0.27, 0.34, 0.42)], "beach": [0.8, Color(0.33, 0.35, 0.36)], "wood": [1.0, Color(0.45, 0.52, 0.48)],
	"den": [0.5, Color(0.2, 0.26, 0.28)], "burrow": [0.5, Color(0.2, 0.26, 0.28)], "cult": [0.35, Color(0.2, 0.15, 0.11)], "greatwood": [0.9, Color(0.3, 0.38, 0.38)], "hollow": [0.8, Color(0.2, 0.28, 0.32)], "village": [1.0, Color(0.4, 0.49, 0.58)], "night": [0.95, Color(0.15, 0.21, 0.36)]}

var scene: ColorRect
var film: VideoStreamPlayer
var ash: GPUParticles2D
var chapter := ""
var par = Vector2.ZERO
var push = 0.0
var dim = 1.0


func _ready() -> void:
	scene = ColorRect.new()
	scene.size = Vector2(1920, 1080)
	var mat = ShaderMaterial.new()
	mat.shader = preload("res://shaders/menu_scene.gdshader")
	mat.set_shader_parameter("noise", Kit.noise())
	scene.material = mat
	add_child(scene)
	ash = _make_ash()
	add_child(ash)
	show_chapter(Chapters.now())


## Called whenever a menu opens: the picture follows the story.
func show_chapter(id: String) -> void:
	if id == chapter:
		return
	chapter = id
	if film:
		film.queue_free()
		film = null
	var mat: ShaderMaterial = scene.material
	var path := Chapters.film(id)
	if path != "":
		film = VideoStreamPlayer.new()
		film.stream = load(path)
		film.loop = true
		film.volume_db = -80.0
		film.visible = false   # only its picture is used
		add_child(film)
		film.play()
	else:
		mat.set_shader_parameter("pic", Chapters.picture(id))
		mat.set_shader_parameter("depth", Chapters.depth(id))
	mat.set_shader_parameter("live", path != "")
	mat.set_shader_parameter("fog", FOG[id][0])
	mat.set_shader_parameter("fog_col", FOG[id][1])


func _make_ash() -> GPUParticles2D:
	var p = GPUParticles2D.new()
	p.amount = 150
	p.lifetime = 16.0
	p.preprocess = 16.0
	p.position = Vector2(960, 540)
	var m = ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(1100, 600, 0)
	m.direction = Vector3(0.6, 1, 0)
	m.spread = 14.0
	m.initial_velocity_min = 10.0
	m.initial_velocity_max = 34.0
	m.gravity = Vector3(3, 2, 0)
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 2.0
	m.turbulence_noise_scale = 6.0
	m.scale_min = 0.7
	m.scale_max = 2.2
	m.color = Color(0.8, 0.82, 0.85, 0.5)
	var ramp = Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0))
	ramp.add_point(0.1, Color(1, 1, 1, 1))
	ramp.add_point(0.85, Color(1, 1, 1, 0.8))
	ramp.set_color(ramp.get_point_count() - 1, Color(1, 1, 1, 0))
	var gt = GradientTexture1D.new()
	gt.gradient = ramp
	m.color_ramp = gt
	p.process_material = m
	p.texture = _dot_texture()
	p.visibility_rect = Rect2(-1300, -800, 2600, 1600)
	return p


static func _dot_texture() -> Texture2D:
	var img = Image.create(8, 8, false, Image.FORMAT_RGBA8)
	for y in 8:
		for x in 8:
			var d = Vector2(x - 3.5, y - 3.5).length() / 4.0
			img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d, 0, 1)))
	return ImageTexture.create_from_image(img)


func _process(_dt: float) -> void:
	var mat: ShaderMaterial = scene.material
	if film:
		film.paused = not is_visible_in_tree()
		mat.set_shader_parameter("pic", film.get_video_texture())
	mat.set_shader_parameter("par", par)
	mat.set_shader_parameter("push", push)
	mat.set_shader_parameter("dim", dim)
	ash.modulate = Color(dim, dim, dim)
	ash.position = Vector2(960 - par.x * 30, 540 - par.y * 16)
