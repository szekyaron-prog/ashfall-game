class_name DiceStage
extends Node
## The little 3D scene behind the roll screen: a leather table in candlelight and the dice.
## Drawn into `texture()`. Nothing moves by itself; DiceTable calls step().

const VIEW := Vector2(776, 424)    # size on the 1920 x 1080 canvas
const SHARP := 1.5
const EYE := Vector3(0, 7.4, 5.0)
const LOOK := Vector3(0, 0.25, 0.1)
const REACH := 0.62                # seconds for the dice to rise and show their numbers

var viewport: SubViewport
var camera: Camera3D
var tray: ShaderMaterial
var key: SpotLight3D
var glow: OmniLight3D
var embers: CPUParticles3D
var dice: Array[MeshInstance3D] = []   # Hope, Fear and the d6 of an advantage
var shapes: Array = []
var fly: DiceThrow
var numbered: Array[Basis] = []
var values: Array = []
var hover := 0.0
var time := 0.0
var _heard := 0


func _init() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(VIEW * SHARP)
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.positional_shadow_atlas_size = 2048
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(viewport)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/dice_sky.gdshader")
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.01, 0.007, 0.01)
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.8
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_white = 4.0
	e.glow_enabled = true
	e.glow_intensity = 0.55
	e.glow_bloom = 0.02
	e.glow_hdr_threshold = 1.1
	we.environment = e
	viewport.add_child(we)

	camera = Camera3D.new()
	camera.fov = 29.0
	camera.near = 0.3
	camera.far = 40.0
	viewport.add_child(camera)
	camera.look_at_from_position(EYE, LOOK)

	key = _spot(Vector3(-4.6, 7.0, 3.4), Color(1.0, 0.80, 0.56), 26.0, true)
	# the cold light from behind catches only the dice, not the table
	_spot(Vector3(4.2, 4.6, -5.0), Color(0.60, 0.72, 1.0), 9.0, false).light_cull_mask = 2
	glow = OmniLight3D.new()
	glow.omni_range = 6.0
	glow.light_energy = 0.0
	glow.position = Vector3(0, 0.9, 1.0)
	viewport.add_child(glow)

	var table := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(16, 14)
	table.mesh = pm
	tray = ShaderMaterial.new()
	tray.shader = preload("res://shaders/dice_tray.gdshader")
	tray.set_shader_parameter("relief", load("res://assets/dice/tray.png"))
	table.material_override = tray
	viewport.add_child(table)

	embers = CPUParticles3D.new()
	embers.emitting = false
	embers.one_shot = true
	embers.explosiveness = 0.85
	embers.amount = 60
	embers.lifetime = 1.7
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	embers.emission_sphere_radius = 0.8
	embers.direction = Vector3(0, 0.5, -1)
	embers.spread = 70.0
	embers.gravity = Vector3(0, 0.6, -1.4)
	embers.initial_velocity_min = 0.6
	embers.initial_velocity_max = 2.6
	embers.damping_min = 0.8
	embers.damping_max = 1.6
	embers.scale_amount_min = 0.3
	embers.scale_amount_max = 1.0
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(1, 0))
	embers.scale_amount_curve = shrink
	var bit := SphereMesh.new()
	bit.radius = 0.022
	bit.height = 0.044
	bit.radial_segments = 6
	bit.rings = 3
	embers.mesh = bit
	viewport.add_child(embers)


func _spot(from: Vector3, c: Color, energy: float, shadow: bool) -> SpotLight3D:
	var l := SpotLight3D.new()
	l.light_color = c
	l.light_energy = energy
	l.spot_range = 20.0
	l.spot_angle = 34.0
	l.spot_angle_attenuation = 0.7
	l.spot_attenuation = 0.8
	l.shadow_enabled = shadow
	l.shadow_blur = 1.6
	l.light_specular = 0.3
	l.shadow_bias = 0.08
	l.shadow_normal_bias = 2.5
	l.light_size = 0.35 if shadow else 0.0
	viewport.add_child(l)
	l.look_at_from_position(from, Vector3.ZERO)
	return l


func texture() -> Texture2D:
	return viewport.get_texture()


func live(on: bool) -> void:
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED


## Lays out Hope, Fear and, when it helps or hurts, a d6.
func set_dice(extra: bool) -> void:
	for d in dice:
		d.queue_free()
	dice.clear()
	shapes = [DieShape.of(12), DieShape.of(12)]
	if extra:
		shapes.append(DieShape.of(6))
	for s in shapes:
		var m := MeshInstance3D.new()
		m.mesh = s.mesh
		m.layers = 3
		viewport.add_child(m)
		dice.append(m)
	fly = null
	dress()
	reset()


func dress() -> void:
	for i in dice.size():
		var fear := i == 1
		# the d6 wears Hope's colours when it helps; DiceTable says when it hurts
		dice[i].material_override = DiceStyles.material(DiceStyles.chosen(fear), DiceStyles.FEAR_GLOW if fear else DiceStyles.HOPE_GLOW)


func dress_extra(fear: bool) -> void:
	if dice.size() > 2:
		dice[2].material_override = DiceStyles.material(DiceStyles.chosen(fear), DiceStyles.FEAR_GLOW if fear else DiceStyles.HOPE_GLOW)


func reset() -> void:
	glow.light_energy = 0.0
	tray.set_shader_parameter("hope", 0.0)
	tray.set_shader_parameter("fear", 0.0)
	for d in dice:
		_mat(d).set_shader_parameter("lit", 0.0)
	fly = null


func _mat(d: MeshInstance3D) -> ShaderMaterial:
	return d.material_override as ShaderMaterial


## Where a die floats while it waits and when it shows its number.
func _seat(i: int, shown: bool) -> Vector3:
	var x := -1.42 if i == 0 else 1.42
	if dice.size() > 2:
		x = [-2.05, 0.0, 1.95][i] if not shown else [-2.05, 0.05, 2.0][i]
	return Vector3(x, 1.35, 0.28)


func step(dt: float) -> void:
	time += dt
	var f := 0.93 + 0.07 * sin(time * 7.3) * sin(time * 3.1 + 1.0) + 0.03 * sin(time * 17.0)
	key.light_energy = 26.0 * f


## Slowly turning in the air, waiting to be thrown.
func idle(dt: float, hot: bool) -> void:
	hover = move_toward(hover, 1.0 if hot else 0.0, dt * 5.0)
	for i in dice.size():
		dice[i].transform = _idle_pose(i)
		_mat(dice[i]).set_shader_parameter("hover", hover)


func _idle_pose(i: int) -> Transform3D:
	var t := time * (0.42 + hover * 0.25) + i * 2.1
	var side := -1.0 if i == 1 else 1.0
	var b := Basis.from_euler(Vector3(0.55 + 0.2 * sin(t * 0.8), t * side, 0.25 * sin(t * 0.6 + i)))
	return Transform3D(b, _seat(i, false) + Vector3(0, 0.07 * sin(time * 1.6 + i * 1.7) + hover * 0.12, 0))


## Works out a throw that ends on these values. Do it while the dice wait: it takes a moment.
func plan(vals: Array) -> void:
	values = vals
	var from := []
	for i in dice.size():
		from.append(Vector3([-1.5, 1.5, 0.0][i] + randf_range(-0.2, 0.2), [2.6, 2.9, 3.6][i], [4.6, 5.2, 6.2][i]))
	fly = DiceThrow.make(shapes, from)
	numbered.clear()
	_heard = 0
	for i in dice.size():
		var s: DieShape = shapes[i]
		var end: Basis = (fly.frames[i][-1] as Transform3D).basis
		var up := s.facing(end, Vector3.UP)
		var want: int = vals[i] - 1
		# of the ways the die can be numbered, the one whose digit lands most upright
		var best := Basis.IDENTITY
		var most := -9.0
		for k in s.gon():
			var r := s.renumber(want, up, k)
			var u := (end * r * s.frames[want].y).dot(Vector3.FORWARD)
			if u > most:
				most = u
				best = r
		numbered.append(best)
		_mat(dice[i]).set_shader_parameter("lit_cell", float(want if s.sides == 12 else 12 + want))


func throw_time() -> float:
	return 0.16 + fly.length + 0.14


## The throw at t seconds: a short draw back, the fall, a breath, then the dice rise to be read.
func play(t: float) -> void:
	hover = 0.0
	var rise := clampf((t - throw_time()) / REACH, 0.0, 1.0)
	rise = 1.0 - pow(1.0 - rise, 3.0)
	for i in dice.size():
		var s: DieShape = shapes[i]
		var x: Transform3D
		var free := fly.pose(i, maxf(0.0, t - 0.16))
		free.basis = free.basis * numbered[i]
		if t < 0.16:
			x = _idle_pose(i).interpolate_with(free, smoothstep(0.0, 1.0, t / 0.16))
		else:
			x = free
		if rise > 0.0:
			x = free.interpolate_with(_shown_pose(i, s), rise)
		dice[i].transform = x
		_mat(dice[i]).set_shader_parameter("hover", 0.0)


func _shown_pose(i: int, s: DieShape) -> Transform3D:
	var at := _seat(i, true)
	var z := (camera.position - at).normalized()
	var x := Vector3.UP.cross(z).normalized()
	var face := Basis(x, z.cross(x), z)
	# a little askew, so it still reads as a solid thing
	var lean := Basis.from_euler(Vector3(-0.13 + 0.025 * sin(time * 1.3 + i), (0.15 if i == 0 else -0.15) + 0.03 * sin(time * 0.9 + i * 2.0), 0.0))
	return Transform3D(face * lean * s.frames[values[i] - 1].transposed(), at + Vector3(0, 0.03 * sin(time * 1.4 + i), 0))


## Knocks that fall between the last call and time t.
func knocks(t: float) -> Array:
	var out := []
	while fly and _heard < fly.hits.size() and fly.hits[_heard][0] + 0.16 <= t:
		out.append(fly.hits[_heard][1])
		_heard += 1
	return out


## a: 0 to 1, how far the winning die has flared up.
func flare(a: float, hope: bool, crit: bool) -> void:
	for i in dice.size():
		var wins: bool = crit or i == (0 if hope else 1)
		_mat(dice[i]).set_shader_parameter("lit", a * (1.0 if wins and i < 2 else 0.14))
	glow.light_color = DiceStyles.HOPE_GLOW if hope or crit else DiceStyles.FEAR_GLOW
	glow.position.x = 0.0 if crit else _seat(0 if hope else 1, true).x * 0.9
	glow.light_energy = a * (3.4 if crit else 2.2)
	tray.set_shader_parameter("hope", a * (1.3 if hope or crit else 0.0))
	tray.set_shader_parameter("fear", a * (1.6 if not hope or crit else 0.0))


func burst(hope: bool, crit: bool) -> void:
	var c := DiceStyles.HOPE_GLOW if hope or crit else DiceStyles.FEAR_GLOW
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(c.r * 2.4, c.g * 2.4, c.b * 2.4)
	embers.material_override = m
	embers.amount = 150 if crit else 60
	embers.position = Vector3(0.0 if crit else _seat(0 if hope else 1, true).x, 1.3, 0.2)
	embers.emission_sphere_radius = 2.0 if crit else 0.8
	embers.restart()
	embers.emitting = true
