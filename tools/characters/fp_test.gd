extends SceneTree
var arms; var cam; var t := 0; var jobs := []; var cur := -1; var tick := 0
func _init():
	var root := Node3D.new(); get_root().add_child(root)
	var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.02, 0.018, 0.02)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.35, 0.33, 0.38); e.ambient_light_energy = 0.35
	e.tonemap_mode = Environment.TONE_MAPPER_AGX; e.ssao_enabled = true; e.glow_enabled = true
	var we := WorldEnvironment.new(); we.environment = e; root.add_child(we)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(12, 12); fl.mesh = pm
	var sm := StandardMaterial3D.new(); sm.albedo_color = Color(0.25, 0.23, 0.22); sm.roughness = 0.95; fl.material_override = sm; root.add_child(fl)
	var wall := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(12, 4, 0.3); wall.mesh = bm; wall.position = Vector3(0, 2, -3.5); wall.material_override = sm; root.add_child(wall)
	var dummy := MeshInstance3D.new(); var cm := CapsuleMesh.new(); cm.radius = 0.25; cm.height = 1.8; dummy.mesh = cm; dummy.position = Vector3(0, 0.9, -1.4)
	var dm := StandardMaterial3D.new(); dm.albedo_color = Color(0.35, 0.25, 0.15); dummy.material_override = dm; root.add_child(dummy)
	var torch := OmniLight3D.new(); torch.light_color = Color(1.0, 0.55, 0.25); torch.light_energy = 3.0; torch.omni_range = 7; torch.position = Vector3(1.4, 2.0, -0.6); torch.shadow_enabled = true; root.add_child(torch)
	var moon := DirectionalLight3D.new(); moon.light_color = Color(0.5, 0.55, 0.8); moon.light_energy = 0.4; root.add_child(moon); moon.look_at_from_position(Vector3(-2, 3, 2), Vector3.ZERO)
	cam = Camera3D.new(); cam.fov = 75; cam.near = 0.03; cam.position = Vector3(0, 1.62, 0); root.add_child(cam); cam.current = true
	var a := OS.get_cmdline_user_args()
	for spec in a: jobs.append(spec.split(":"))  # anc:sex:cls:weapons(comma)
func _process(dt):
	tick += 1
	var i := int(tick / 90)
	if i >= jobs.size(): quit(); return false
	var k := tick % 90
	var j = jobs[i]
	if arms and k > 1: arms._process(0.025)
	if k == 1:
		if arms: arms.queue_free()
		arms = FirstPersonArms.new(); cam.add_child(arms)
		var w = Array(j[3].split(",")) if j[3] != "" else []
		arms.setup(j[0], j[1], j[2], w)
		arms.move_speed = 0.0; arms.set_process(false)
	if k == 25: _shot(j, "idle")
	if k == 26: arms.move_speed = 1.0
	if k == 40: _shot(j, "walk")
	if k == 41: arms.move_speed = 0.0; arms.attack(true)
	if k > 41 and k < 86 and (k - 42) % 4 == 0: _shot(j, "swing%02d" % (k - 42))
	return false
func _shot(j, tag):
	get_root().get_texture().get_image().save_png("/tmp/fp/%s_%s_%s.png" % [j[0] + j[1], j[2] if j[2] != "" else "ragged", tag])
