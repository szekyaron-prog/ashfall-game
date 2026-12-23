extends WorldScreen
## Test stage. params: show = pose | demon | props | beast | land; cam = [x,y,z, tx,ty,tz] lists for land.

var cams := []
var cam_i := 0
var t0 := 0.0
var beast: Beast
var prof := false
var land_n: Wilds
var mood_n := {}
var offs := ["all", "nosea", "nowreck", "noforest", "noground", "novolumetric", "nossao", "noshadow", "noparticles"]
var acts := ["", "walk", "roar", "claw", "bite", "tail_hold", "rear", "mud", "gnaw", "die"]


func enter(p: Dictionary) -> void:
	build_view(0.85)
	fade_a = 0.0
	hero_c = p.get("character", {})
	var show: String = p.get("show", "pose")
	if show == "land":
		var w := Wilds.new()
		viewport.add_child(w)
		var a := Time.get_ticks_msec()
		w.build(not p.get("den", false))
		print("film build ms ", Time.get_ticks_msec() - a, " blocks ", w.blocks.size())
		prof = p.get("prof", false)
		land_n = w
		RenderingServer.viewport_set_measure_render_time(viewport.get_viewport_rid(), true)
		mood_n = Mood.make(viewport, WildScreen.air("lair" if p.get("den", false) else ("forest" if p.get("forest", false) else "beach")))
		camera.fov = 66
		for c in p["cams"]:
			var f := Vector3(c[0], w.height(c[0], c[1]) + 1.65, c[1])
			cams.append([f, f + Vector3(sin(deg_to_rad(c[2])), tan(deg_to_rad(c[3])), -cos(deg_to_rad(c[2])))])
		return
	Mood.make(viewport, {"ambient": 0.9, "fog_density": 0.0, "sun_energy": 1.6, "sun_dir": Vector3(0.4, 0.7, 0.8)})
	Kit.box(viewport, Vector3(60, 0.1, 60), Vector3(0, -0.05, 0), Kit.mat(Color(0.2, 0.2, 0.2)))
	camera.fov = 40
	camera.look_at_from_position(Vector3(0, 1.5, 7.5), Vector3(0, 1.1, 0))
	match show:
		"pose":
			var i := 0
			for cls in ["bard", "druid", "ranger", "rogue", "seraph", "sorcerer", "wizard", "guardian"]:
				var a := Actor.person("male", cls, [])
				viewport.add_child(a)
				a.snap(Vector3(-4.2 + i * 1.2, 0, 0), 0.0)
				a.pose(p.get("pose", "choke"), 0.0)
				i += 1
		"beast":
			beast = Beast.new()
			viewport.add_child(beast)
			beast.facing = -1.15
			beast.rotation.y = -1.15
			camera.look_at_from_position(Vector3(-1.5, 1.9, 7.0), Vector3(0.2, 1.2, 0))


func update(dt: float) -> void:
	t0 += dt
	if prof:
		var k := int(t0 / 1.6)
		if k != cam_i and k < offs.size() + 1:
			var id := viewport.get_viewport_rid()
			print("film PROF %s gpu=%.1f cpu=%.1f" % [offs[cam_i], RenderingServer.viewport_get_measured_render_time_gpu(id), RenderingServer.viewport_get_measured_render_time_cpu(id)])
			cam_i = k
			if k < offs.size():
				_only(offs[k])
		camera.look_at_from_position(cams[0][0], cams[0][1])
		return
	if not cams.is_empty():
		var i := int(t0 / 1.0) % cams.size()
		camera.look_at_from_position(cams[i][0], cams[i][1])
	if beast:
		var i := int(t0) % acts.size()
		if i != cam_i:
			cam_i = i
			var a: String = acts[i]
			beast.goal = null
			if a == "walk":
				beast.play("")
				beast.go(beast.flat() + Vector2(sin(beast.facing), cos(beast.facing)) * 1.6, 1.6)
			else:
				beast.play(a, 3.0 if a != "claw" and a != "bite" else 1.3)


func _only(what: String) -> void:
	var e: Environment = mood_n["env"]
	e.volumetric_fog_enabled = what != "novolumetric"
	e.ssao_enabled = what != "nossao"
	(mood_n["sun"] as DirectionalLight3D).shadow_enabled = what != "noshadow"
	for c in land_n.out.get_children():
		var hide := false
		if c is MeshInstance3D and (c as MeshInstance3D).material_override is ShaderMaterial:
			var sh := ((c as MeshInstance3D).material_override as ShaderMaterial).shader.resource_path
			hide = what == "nosea" and "sea" in sh or what == "noground" and "terrain" in sh
		if c is Ship:
			hide = what == "nowreck"
		if c is MultiMeshInstance3D:
			hide = what == "noforest"
		if c is GPUParticles3D:
			hide = what == "noparticles"
		c.visible = not hide