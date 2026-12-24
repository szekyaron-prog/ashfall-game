class_name DiceShelf
extends Node
## Every dice style side by side, each a real die turning in the light. For the style picker.

const COLS := 6
const VIEW := Vector2(660, 200)
const CELL := 2.7

var viewport: SubViewport
var dice: Array[MeshInstance3D] = []
var time := 0.0


func _init() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(VIEW * 1.5)
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	add_child(viewport)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/dice_sky.gdshader")
	sky.sky_material = sm
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 2.0
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_white = 4.0
	we.environment = e
	viewport.add_child(we)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = CELL * COLS * VIEW.y / VIEW.x
	cam.position = Vector3(0, 0, 12)
	viewport.add_child(cam)
	for l in [[Vector3(-0.7, -0.8, -0.8), Color(1.0, 0.86, 0.68), 5.0], [Vector3(0.8, -0.5, 0.5), Color(0.6, 0.72, 1.0), 1.6]]:
		var d := DirectionalLight3D.new()
		d.light_color = l[1]
		d.light_energy = l[2]
		viewport.add_child(d)
		d.look_at_from_position(Vector3.ZERO, l[0])
	for i in DiceStyles.ALL.size():
		var m := MeshInstance3D.new()
		m.mesh = DieShape.of(12).mesh
		m.material_override = DiceStyles.material(i)
		var c := cell(i).get_center() / VIEW - Vector2(0.5, 0.5)
		m.position = Vector3(c.x * CELL * COLS, -c.y * cam.size, 0)
		viewport.add_child(m)
		dice.append(m)


## Where style i sits inside VIEW.
static func cell(i: int) -> Rect2:
	var s := Vector2(VIEW.x / COLS, VIEW.y / ceilf(DiceStyles.ALL.size() / float(COLS)))
	return Rect2(Vector2(i % COLS, i / COLS) * s, s)


func texture() -> Texture2D:
	return viewport.get_texture()


func step(dt: float, hot: int) -> void:
	time += dt
	var face := DieShape.of(12).frames[11].transposed()
	for i in dice.size():
		var on := i == hot
		var a := time * 0.5 + i * 0.7
		dice[i].basis = Basis.from_euler(Vector3(0.28 * sin(a), 0.45 * cos(a * 0.8), 0)) * face
		dice[i].scale = dice[i].scale.lerp(Vector3.ONE * (1.13 if on else 0.96), minf(1.0, dt * 10.0))
		(dice[i].material_override as ShaderMaterial).set_shader_parameter("hover", 1.0 if on else 0.0)
