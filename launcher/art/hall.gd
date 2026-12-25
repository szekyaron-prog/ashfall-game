extends Node2D
## Launcher background: the hall shader plus rising embers.

var sky: ColorRect
var embers: GPUParticles2D
var par = Vector2.ZERO
var style = 0


func _ready() -> void:
	sky = ColorRect.new()
	sky.size = Vector2(1920, 1080)
	var mat = ShaderMaterial.new()
	mat.shader = preload("res://art/hall.gdshader")
	mat.set_shader_parameter("style", style)
	sky.material = mat
	add_child(sky)
	embers = _make_embers()
	add_child(embers)


func _make_embers() -> GPUParticles2D:
	var p = GPUParticles2D.new()
	p.amount = 160
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.position = Vector2(960, 1100)
	var m = ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(1000, 20, 0)
	m.direction = Vector3(0, -1, 0)
	m.spread = 18.0
	m.initial_velocity_min = 60.0
	m.initial_velocity_max = 150.0
	m.gravity = Vector3(0, -6, 0)
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 3.0
	m.turbulence_noise_scale = 4.0
	m.scale_min = 1.0
	m.scale_max = 2.6
	var ramp = Gradient.new()
	ramp.set_color(0, Color(1.0, 0.75, 0.35, 0))
	ramp.add_point(0.1, Color(1.0, 0.6, 0.25, 1))
	ramp.add_point(0.6, Color(0.95, 0.25, 0.08, 0.8))
	ramp.set_color(ramp.get_point_count() - 1, Color(0.6, 0.08, 0.04, 0))
	var gt = GradientTexture1D.new()
	gt.gradient = ramp
	m.color_ramp = gt
	p.process_material = m
	p.texture = _dot()
	var add = CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = add
	p.visibility_rect = Rect2(-1100, -1300, 2200, 1400)
	return p


static func _dot() -> Texture2D:
	var img = Image.create(8, 8, false, Image.FORMAT_RGBA8)
	for y in 8:
		for x in 8:
			var d = Vector2(x - 3.5, y - 3.5).length() / 4.0
			img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d, 0, 1)))
	return ImageTexture.create_from_image(img)


func set_resting(r: bool) -> void:
	embers.emitting = not r
	embers.speed_scale = 0.0 if r else 1.0
	set_process(not r)
	sky.visible = not r


func _process(_dt: float) -> void:
	(sky.material as ShaderMaterial).set_shader_parameter("par", par)
