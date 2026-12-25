class_name Wolf
extends Beast
## A wolf. It has the bones and the turns of the Damwright (beast.gd), on longer legs and in more of a hurry.
## Model: ours (tools/make_wolf.py).

const FUR := 11
const LOW := 0.42            # how far its body goes up and down, next to the Damwright's

var ground := Callable()     # func(x, z) -> y
var lie_to := 1.0            # which side it falls on


func _ready() -> void:
	var sc: Node3D = (load("res://assets/props/wolf.glb") as PackedScene).instantiate()
	add_child(sc)
	skel = HeroModel._find(sc, "Skeleton3D")
	for i in skel.get_bone_count():
		var n := skel.get_bone_name(i)
		_q[n] = i
		var par := skel.get_bone_parent(i)
		_gp[n] = skel.get_bone_global_rest(par).basis.orthonormalized() if par >= 0 else Basis.IDENTITY
		_rest[n] = skel.get_bone_rest(i)
	var shade := randf_range(0.62, 1.25)
	fur = _coat(0.0, shade)
	fur.set_shader_parameter("bare", 1.0 if Mood.plain() else 0.0)
	var last := fur
	if not Mood.plain():
		for i in FUR:
			var s := _coat(float(i + 1) / FUR, shade)
			last.next_pass = s
			last = s
			shells.append(s)
	var mats := {"fur": fur, "nose": _mat(Color(0.012, 0.01, 0.01), 0.25), "eye": _amber(), "tooth": _mat(Color(0.52, 0.45, 0.32), 0.35), "mouth": _mat(Color(0.2, 0.035, 0.035), 0.25), "claw": _mat(Color(0.05, 0.042, 0.035), 0.3)}
	for m in HeroModel._all(sc, "MeshInstance3D"):
		var mi := m as MeshInstance3D
		mi.extra_cull_margin = 1.5
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s)
			mi.set_surface_override_material(s, mats.get(src.resource_name if src else "", fur))
	lie_to = 1.0 if randf() < 0.5 else -1.0
	rage = true


static func _coat(sh: float, shade: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/wolf.gdshader")
	m.set_shader_parameter("noise", Kit.noise())
	m.set_shader_parameter("shell", sh)
	m.set_shader_parameter("shade", shade)
	return m


## Eyes that give the light back.
static func _amber() -> StandardMaterial3D:
	var m := Kit.mat(Color(0.16, 0.09, 0.015), 0.05)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.72, 0.25)
	m.emission_energy_multiplier = 0.55
	return m


func head_pos() -> Vector3:
	return skel.global_transform * (skel.get_bone_global_pose(_q["head"]) * Vector3(0, 0.1, 0))


## Dead for some time: for a save loaded afterwards.
func lie() -> void:
	dead = true
	goal = null
	speed = 0.0
	rotation.y = facing
	play("die", 0.0, 60.0)
	act_t = 9.0
	bleed(0.6)


func _process(dt: float) -> void:
	super(dt)
	gait += dt * speed * 0.55      # shorter legs than what that walk was made for
	if ground.is_valid():
		var y: float = ground.call(global_position.x, global_position.z)
		global_position.y = y if dead else lerpf(global_position.y, y, minf(1.0, dt * 12.0))


func _target() -> Dictionary:
	var p := super()
	var t := act_t
	p["y"] *= LOW
	p["z"] *= 0.62
	match act:
		"":      # head low, level with the back
			p["neck"].x += 17.0
			p["head"].x -= 9.0
			p["jaw"] = 5.0 + 4.0 * maxf(0.0, sin(clock * 5.0))
			p["tail"].x = -8.0
		"growl":
			p["neck"].x += 16.0
			p["y"] -= 0.05
			for s in ["L", "R"]:
				p["arm" + s] = Vector3(14, 0, 0)
				p["fore" + s] = -22.0
				p["thigh" + s] = -10.0
				p["shin" + s] = 14.0
		"howl":
			var e := smoothstep(0.0, 0.6, t) * (1.0 - smoothstep(act_len - 0.5, act_len, t))
			p["neck"] = Vector3(-34.0 * e, 0, 0)
			p["head"] = Vector3(-34.0 * e, 0, 2.0 * sin(t * 3.0))
			p["jaw"] = 4.0 + 17.0 * e
			p["tail"] = Vector3(-12.0 * e, 0, 0)
		"leap":  # off the ground, jaws first
			var up := smoothstep(0.0, 0.3, t) * (1.0 - smoothstep(0.34, 0.5, t))
			var hit := smoothstep(0.32, 0.46, t) * (1.0 - smoothstep(0.7, 1.05, t))
			p["y"] = -0.13 * up + 0.24 * hit
			p["z"] = -0.2 * up + 0.7 * hit
			p["hips"] = Vector3(8.0 * up - 30.0 * hit, 0, 0)
			p["neck"] = Vector3(-8.0 * up + 6.0 * hit, 0, 0)
			p["head"] = Vector3(4.0 * up + 12.0 * hit, 0, 18.0 * sin(t * 22.0) * hit)
			p["jaw"] = 30.0 * up + (40.0 if t < 0.46 else 6.0) * hit
			for s in ["L", "R"]:
				p["arm" + s] = Vector3(20.0 * up - 62.0 * hit, 0, 0)
				p["fore" + s] = -26.0 * up - 24.0 * hit
				p["thigh" + s] = -26.0 * up + 48.0 * hit
				p["shin" + s] = 34.0 * up
		"die":
			var e := smoothstep(0.0, 0.7, t)
			var e2 := smoothstep(0.35, 1.0, t)
			p["roll"] = 84.0 * e2 * lie_to
			p["y"] = -0.16 * e - 0.36 * e2
			p["neck"] = Vector3(-14.0 * sin(clampf(t, 0, 1) * PI) + 8.0 * e2, 0, 12.0 * e2 * lie_to)
			p["head"] = Vector3(0, 0, 8.0 * e2 * lie_to)
			p["jaw"] = 16.0 * e
	return p
