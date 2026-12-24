class_name Mood
## Light and air for the 3D scenes: near-black nights, wet fog, washed-out colour, warm fire.

## True when a slow software renderer draws the game (the automated build): skip costly effects.
static func plain() -> bool:
	return RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_CPU or RenderingServer.get_current_rendering_method() != "forward_plus"


## How much of the sun to keep: without volumetric fog nothing soaks it up, so the simple renderer gets less.
static func sun_k() -> float:
	return 0.2 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 1.0


## o: high, low, cloud, glow (colours), sun_dir, glow_power, cover, fog, fog_density, ambient,
## exposure, saturation, contrast, volumetric (density), sun, sun_energy.
static func make(parent: Node, o: Dictionary) -> Dictionary:
	var sky_m := ShaderMaterial.new()
	sky_m.shader = preload("res://shaders/storm_sky.gdshader")
	sky_m.set_shader_parameter("noise", Kit.noise())
	for k in ["high", "low", "cloud", "glow", "sun_dir", "glow_power", "cover", "speed"]:
		if o.has(k):
			sky_m.set_shader_parameter(k, o[k])
	var sky := Sky.new()
	sky.sky_material = sky_m
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = o.get("ambient_col", Color(0.42, 0.5, 0.58))
	e.ambient_light_energy = o.get("ambient", 0.3)
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = o.get("exposure", 1.0)
	e.tonemap_white = 4.0
	e.fog_enabled = true
	e.fog_light_color = o.get("fog", Color(0.1, 0.12, 0.13))
	e.fog_density = o.get("fog_density", 0.012)
	e.fog_sky_affect = o.get("fog_sky", 0.3)
	e.fog_sun_scatter = o.get("scatter", 0.1)
	e.adjustment_enabled = true
	e.adjustment_saturation = o.get("saturation", 0.72)
	e.adjustment_contrast = o.get("contrast", 1.1)
	e.glow_enabled = true
	e.glow_intensity = 0.55
	e.glow_bloom = 0.04
	e.glow_hdr_threshold = 1.1
	if not plain():
		e.ssao_enabled = true
		e.ssao_radius = 1.2
		e.ssao_intensity = 2.4
		if o.get("puddles", false):
			e.ssr_enabled = true
			e.ssr_max_steps = 48
			e.ssr_fade_in = 0.1
			e.ssr_fade_out = 1.5
		if o.get("volumetric", 0.0) > 0.0:
			e.volumetric_fog_enabled = true
			e.volumetric_fog_density = o["volumetric"]
			e.volumetric_fog_albedo = o.get("vol_col", Color(0.7, 0.78, 0.8))
			e.volumetric_fog_anisotropy = 0.55
			e.volumetric_fog_length = 70.0
			e.volumetric_fog_ambient_inject = 0.12
	var we := WorldEnvironment.new()
	we.environment = e
	parent.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = o.get("sun", Color(0.6, 0.7, 0.85))
	sun.light_energy = o.get("sun_energy", 0.5) * sun_k()
	sun.light_volumetric_fog_energy = o.get("shafts", 1.5)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = o.get("shadow", 45.0)
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_blur = 1.4
	parent.add_child(sun)
	var d: Vector3 = o.get("sun_dir", Vector3(0.3, 0.6, -0.5))
	sun.look_at_from_position(d.normalized() * 10.0, Vector3.ZERO)
	return {"env": e, "sky": sky_m, "sun": sun, "node": we}


## Slanting rain that follows a node.
static func rain(parent: Node, amount: int = 2600) -> GPUParticles3D:
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(13, 0.5, 13)
	m.direction = Vector3(0.18, -1, 0.1)
	m.spread = 2.0
	m.initial_velocity_min = 15.0
	m.initial_velocity_max = 19.0
	m.gravity = Vector3.ZERO
	var p := GPUParticles3D.new()
	p.amount = amount if not plain() else amount / 6
	p.lifetime = 0.75
	p.preprocess = 0.7
	p.process_material = m
	p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Y_TO_VELOCITY
	var q := QuadMesh.new()
	q.size = Vector2(0.009, 0.5)
	var qm := StandardMaterial3D.new()
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.albedo_color = Color(0.6, 0.68, 0.75, 0.16)
	qm.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = qm
	p.draw_pass_1 = q
	p.visibility_aabb = AABB(Vector3(-16, -16, -16), Vector3(32, 32, 32))
	parent.add_child(p)
	return p


## Dark smoke rolling off a figure.
static func smoke(parent: Node, pos: Vector3, amount: int, size: float, spread: Vector3, col := Color(0.01, 0.008, 0.01, 0.5), rise: float = 0.5, life: float = 3.0) -> GPUParticles3D:
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = spread
	m.direction = Vector3(0, 1, 0)
	m.spread = 40.0
	m.initial_velocity_min = rise * 0.4
	m.initial_velocity_max = rise
	m.gravity = Vector3.ZERO
	m.scale_min = 0.6
	m.scale_max = 1.5
	m.angle_min = 0.0
	m.angle_max = 360.0
	m.angular_velocity_min = -14.0
	m.angular_velocity_max = 14.0
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0))
	g.add_point(0.25, Color(1, 1, 1, 1))
	g.set_color(g.get_point_count() - 1, Color(1, 1, 1, 0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	m.color_ramp = gt
	var p := Kit.particles(parent, pos, amount, life, m, Vector2(size, size), puff(), false, col)
	p.visibility_aabb = AABB(-spread - Vector3.ONE * size * 2.0, spread * 2.0 + Vector3.ONE * size * 4.0)
	return p


## A soft uneven cloud sprite.
static func puff() -> Texture2D:
	if Kit._tex.has("puff"):
		return Kit._tex["puff"]
	var n := FastNoiseLite.new()
	n.seed = 21
	n.frequency = 0.028
	n.fractal_octaves = 4
	var img := Image.create(128, 128, true, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var r := Vector2(x - 63.5, y - 63.5).length() / 63.5
			var a := clampf(1.0 - r, 0.0, 1.0)
			a = a * a * (3.0 - 2.0 * a) * clampf(0.75 + n.get_noise_2d(x, y) * 1.3, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	img.generate_mipmaps()
	Kit._tex["puff"] = ImageTexture.create_from_image(img)
	return Kit._tex["puff"]


## A flame: glowing core, licking particles, sparks and a flickering lamp.
static func fire(parent: Node, pos: Vector3, size: float = 1.0, energy: float = 3.0, reach: float = 10.0) -> OmniLight3D:
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 0.06 * size
	m.direction = Vector3(0, 1, 0)
	m.spread = 12.0
	m.initial_velocity_min = 0.5 * size
	m.initial_velocity_max = 1.0 * size
	m.gravity = Vector3.ZERO
	m.scale_min = 0.5
	m.scale_max = 1.2
	var sc := CurveTexture.new()
	var cu := Curve.new()
	cu.add_point(Vector2(0, 0.6))
	cu.add_point(Vector2(0.25, 1.0))
	cu.add_point(Vector2(1, 0.0))
	sc.curve = cu
	m.scale_curve = sc
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.75, 0.35, 0.9))
	g.add_point(0.45, Color(1.0, 0.35, 0.08, 0.7))
	g.set_color(g.get_point_count() - 1, Color(0.35, 0.05, 0.02, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	m.color_ramp = gt
	Kit.particles(parent, pos, 26, 0.55, m, Vector2(0.26, 0.34) * size, puff(), true, Color(1.6, 1.3, 1.0))
	var l := Kit.lamp(parent, pos + Vector3(0, 0.25 * size, 0), Color(1.0, 0.52, 0.2), energy, reach, true)
	l.set_script(preload("res://scripts/world/flicker.gd"))
	l.set("base", energy)
	return l
