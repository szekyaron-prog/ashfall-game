extends Node2D
## Menu backdrop: shader sky with the blood moon, four parallax rock and
## castle layers (drawn once, then only moved), and drifting ash.

const LayerDraw := preload("res://scripts/layer_draw.gd")

var sky: ColorRect
var layers = []  # [Node2D, depth]
var ash: GPUParticles2D
var par = Vector2.ZERO
var push = 0.0
var dim = 1.0


func _ready() -> void:
	sky = ColorRect.new()
	sky.size = Vector2(1920, 1080)
	var mat = ShaderMaterial.new()
	mat.shader = preload("res://shaders/sky.gdshader")
	sky.material = mat
	add_child(sky)
	for l in Art.menu_layers():
		var n = LayerDraw.new()
		n.ops = l[0]
		add_child(n)
		layers.append([n, l[1]])
	ash = _make_ash()
	add_child(ash)


func _make_ash() -> GPUParticles2D:
	var p = GPUParticles2D.new()
	p.amount = 420
	p.lifetime = 14.0
	p.preprocess = 14.0
	p.position = Vector2(960, 540)
	var m = ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(1100, 600, 0)
	m.direction = Vector3(0.25, 1, 0)
	m.spread = 12.0
	m.initial_velocity_min = 18.0
	m.initial_velocity_max = 52.0
	m.gravity = Vector3(4, 4, 0)
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 2.0
	m.turbulence_noise_scale = 6.0
	m.scale_min = 1.0
	m.scale_max = 3.2
	m.color = Color(0.85, 0.8, 0.78, 0.8)
	var ramp = Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0))
	ramp.add_point(0.08, Color(1, 1, 1, 1))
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
	var mat: ShaderMaterial = sky.material
	mat.set_shader_parameter("par", Vector2(par.x * 2, -par.y * 2))
	mat.set_shader_parameter("dim", dim)
	for l in layers:
		var n: Node2D = l[0]
		var depth: float = l[1]
		var zoom = 1.0 + push * depth * 0.08
		var w = (1920 + Art.MARGIN) * zoom
		n.scale = Vector2(zoom, zoom)
		n.position = Vector2(960 - w / 2 - par.x * 2 * depth * 0.05 * 960, 1080 - 1080 * zoom + par.y * 2 * depth * 0.03 * 540 + push * depth * 0.05 * 540)
		n.modulate = Color(dim, dim, dim)
	ash.modulate = Color(dim, dim, dim)
	ash.position = Vector2(960 - par.x * 30, 540 - par.y * 16)
