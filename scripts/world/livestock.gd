class_name Livestock
extends Node3D
## Animals that stand about a place, breathe and look at whoever comes near.
##   Livestock.add(parent, "horse" or "dog", pos, yaw)     yaw 0 looks along +Z
## The horse is "Horse running" by verena stabel (CC BY 4.0), set on its feet by tools/make_horse.py. The dog is ours (tools/make_dog.py).

const SHELLS := 9

var kind := ""
var skel: Skeleton3D
var clock := randf() * 20.0
var seen := 0.0
var turn := Vector2.ZERO
var _rest := {}


static func add(parent: Node3D, what: String, pos: Vector3, yaw: float) -> Livestock:
	var n := Livestock.new()
	n.kind = what
	n.position = pos
	n.rotation.y = yaw
	parent.add_child(n)
	return n


func _ready() -> void:
	var sc: Node3D = (load("res://assets/nature/horse.glb" if kind == "horse" else "res://assets/props/dog.glb") as PackedScene).instantiate()
	add_child(sc)
	skel = HeroModel._find(sc, "Skeleton3D")
	var mats := _coat()
	for m in HeroModel._all(sc, "MeshInstance3D"):
		var mi := m as MeshInstance3D
		mi.visibility_range_end = 70.0
		mi.extra_cull_margin = 0.5
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s)
			mi.set_surface_override_material(s, mats.get(src.resource_name if src else "", mats.values()[0]))
	if kind == "horse":
		sc.rotation.y = PI      # the model looks the other way
		var ap: AnimationPlayer = HeroModel._find(sc, "AnimationPlayer")
		if ap and not ap.get_animation_list().is_empty():
			var id := ap.get_animation_list()[0]
			ap.get_animation(id).loop_mode = Animation.LOOP_LINEAR
			ap.play(id)
			ap.seek(randf() * 6.0)
		set_process(false)
		return
	for b in ["neck", "head", "tail1", "tail2"]:
		var i := skel.find_bone(b)
		var par := skel.get_bone_parent(i)
		_rest[b] = [i, skel.get_bone_global_rest(par).basis.orthonormalized() if par >= 0 else Basis.IDENTITY, skel.get_bone_rest(i).basis]


func _coat() -> Dictionary:
	if kind == "horse":
		var hide := StandardMaterial3D.new()
		hide.albedo_texture = load("res://assets/nature/horse.png")
		hide.albedo_color = Color(0.36, 0.4, 0.42)
		hide.normal_enabled = true
		hide.normal_texture = load("res://assets/nature/horse_n.png")
		hide.roughness = 0.62
		hide.metallic_specular = 0.35
		return {"horse": hide, "horsehair": Kit.mat(Color(0.016, 0.013, 0.011), 0.6), "horseeye": Kit.mat(Color(0.012, 0.007, 0.004), 0.08)}
	var skin := _fur(0.0)
	var last := skin
	if not Mood.plain():
		for i in SHELLS:
			var s := _fur(float(i + 1) / SHELLS)
			last.next_pass = s
			last = s
	return {"fur": skin, "nose": Kit.mat(Color(0.012, 0.01, 0.01), 0.25), "eye": Kit.mat(Color(0.03, 0.012, 0.004), 0.05)}


static func _fur(sh: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/dogfur.gdshader")
	m.set_shader_parameter("noise", Kit.noise())
	m.set_shader_parameter("shell", sh)
	return m


func _process(dt: float) -> void:
	clock += dt
	var cam := get_viewport().get_camera_3d()
	var want := Vector2(0.25 * sin(clock * 0.31) * smoothstep(0.2, 0.6, sin(clock * 0.17)), 0.0)
	var near := 0.0
	if cam:
		var to := to_local(cam.global_position) - Vector3(0, 0.7, 0.3)
		if to.length() < 6.0 and to.z > -1.0:
			near = 1.0
			want = Vector2(clampf(atan2(to.x, to.z), -1.25, 1.25), clampf(-atan2(to.y, Vector2(to.x, to.z).length()), -0.6, 0.2))
	seen = move_toward(seen, near, dt * 0.8)
	turn = turn.lerp(want, 1.0 - exp(-3.0 * dt))
	var br := sin(clock * 2.4)
	_turn("neck", Vector3(turn.y * 0.4 + 0.015 * br, turn.x * 0.5, 0))
	_turn("head", Vector3(turn.y * 0.6 + 0.02 * br, turn.x * 0.5, 0.16 * seen * sin(clock * 0.6)))
	var wag := lerpf(0.06, 0.3, seen) * sin(clock * lerpf(1.1, 6.5, seen))
	_turn("tail1", Vector3(0.0, wag, 0))
	_turn("tail2", Vector3(0.0, wag * 0.8, 0))


## Turns a bone about the animal's own axes.
func _turn(b: String, r: Vector3) -> void:
	var o: Array = _rest[b]
	skel.set_bone_pose_rotation(o[0], ((o[1] as Basis).inverse() * Basis.from_euler(r) * o[1] * o[2]).get_rotation_quaternion())
