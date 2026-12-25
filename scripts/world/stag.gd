class_name Stag
extends Beast
## The Hollow Stag: a deer's head on something with hands, and a belly that is not empty.
## Like the Damwright it is moved by code alone, but its hands and feet are set down on the ground
## and stay there: the body goes where it likes above them.
## Model: "The Human Deer" by ceeleste (CC Attribution), made ready by tools/make_stag.py.

const REST := {"y": 0.0, "z": 0.0, "roll": 0.0, "hips": Vector3.ZERO, "spine": Vector3.ZERO, "chest": Vector3.ZERO, "neck": Vector3.ZERO, "head": Vector3.ZERO, "jaw": 0.0, "tail": Vector3.ZERO,
	"handL": Vector3.ZERO, "handR": Vector3.ZERO, "footL": Vector3.ZERO, "footR": Vector3.ZERO, "palmL": Vector3.ZERO, "palmR": Vector3.ZERO, "curlL": 0.0, "curlR": 0.0, "heelL": 0.0, "heelR": 0.0,
	"free": 0.0, "limp": 0.0, "swell": 0.0, "stir": 0.3}
const SAME := {"gnaw": "belly", "bite": "gore"}     # what the turns of fight.gd call them
const FINGERS := ["thumb", "index", "middle", "ring", "pinkie"]
const BELLY := Vector3(0, 1.71, -0.065)      # its middle, in the pose the model was made in

var hide: Array[ShaderMaterial] = []
var inside: MeshInstance3D
var ground := Callable()                     # func(x, z) -> y
var size := 1.0                              # a young one is smaller: set it before it enters the tree
var fall := 1.0                              # which way it falls: 1 on its right side, the belly to its left
var burst := 0.0
var _gr := {}                                # bones as they stand at rest, in the skeleton's space
var _limb := {}


func _ready() -> void:
	var sc: Node3D = (load("res://assets/props/stag.glb") as PackedScene).instantiate()
	add_child(sc)
	scale = Vector3.ONE * size
	skel = HeroModel._find(sc, "Skeleton3D")
	for i in skel.get_bone_count():
		var n := skel.get_bone_name(i)
		_q[n] = i
		var par := skel.get_bone_parent(i)
		_gp[n] = skel.get_bone_global_rest(par).basis.orthonormalized() if par >= 0 else Basis.IDENTITY
		_rest[n] = skel.get_bone_rest(i)
		_gr[n] = skel.get_bone_global_rest(i)
	for s in ["L", "R"]:
		_limb["arm" + s] = _measure("arm" + s, "fore" + s, "wrist" + s)
		_limb["thigh" + s] = _measure("thigh" + s, "shin" + s, "hock" + s)
	cur = REST.duplicate()
	var body_m := _skin("body")
	var head_m := _skin("head")
	head_m.set_shader_parameter("eyes", 0.5)
	hide = [body_m, head_m]
	var gore := {"cavity": _meat(Color(0.12, 0.008, 0.007), 0.16, 1.4), "gut": _meat(Color(0.26, 0.055, 0.05), 0.14, 2.2), "rib": Kit.mat(Color(0.4, 0.3, 0.2), 0.42, 0.0, "grain_n", 3.0)}
	var mats := {"stag_body": body_m, "stag_head": head_m, "stag_hair": _hair("stag_hair"), "stag_strands": _hair("stag_strands")}
	mats.merge(gore)
	for m in HeroModel._all(sc, "MeshInstance3D"):
		var mi := m as MeshInstance3D
		mi.extra_cull_margin = 3.0
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s)
			var nm := src.resource_name if src else ""
			mi.set_surface_override_material(s, mats.get(nm, body_m))
			if gore.has(nm):
				inside = mi
	inside.visible = false


func _skin(part: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/stag.gdshader")
	for k in ["c", "n", "r"]:
		m.set_shader_parameter("skin_" + k, load("res://assets/props/stag_%s_%s.webp" % [part, k]))
	m.set_shader_parameter("noise", Kit.noise())
	return m


static func _hair(id: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/strands.gdshader")
	m.set_shader_parameter("card", load("res://assets/props/%s.webp" % id))
	return m


static func _meat(c: Color, rough: float, sc: float) -> StandardMaterial3D:
	var m := Kit.mat(c, rough)
	m.normal_enabled = true
	m.normal_texture = Kit.noise("rock_n")
	m.normal_scale = 1.1
	m.uv1_scale = Vector3.ONE * sc
	m.metallic_specular = 0.6
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func bleed(v: float) -> void:
	for m in hide:
		m.set_shader_parameter("blood", v)


func eyes(v: float) -> void:
	hide[1].set_shader_parameter("eyes", v)


## The belly opens. at_once: for a save loaded afterwards.
func tear(at_once: bool = false) -> void:
	inside.visible = true
	var set_it := func(v: float):
		burst = v
		for m in hide:
			m.set_shader_parameter("torn", v)
	if at_once:
		set_it.call(1.0)
	else:
		create_tween().tween_method(set_it, 0.25, 1.0, 0.22).set_ease(Tween.EASE_OUT)


## Turns so that it falls with its belly to someone.
func fall_towards(p: Vector2) -> void:
	var d := (p - flat()).normalized()
	var a := atan2(-d.y, d.x)
	fall = 1.0
	if absf(angle_difference(facing, a)) > PI / 2.0:
		a += PI
		fall = -1.0
	facing = a


## Dead for some time: for a save loaded afterwards.
func lie() -> void:
	dead = true
	goal = null
	speed = 0.0
	rotation.y = facing
	play("die", 0.0, 60.0)
	act_t = 9.0
	tear(true)
	bleed(0.45)
	eyes(0.0)
	cur = _pose(0.0)


func head_pos() -> Vector3:
	return skel.global_transform * (skel.get_bone_global_pose(_q["skull"]) * Vector3(0, 0.1, 0))


func tail_pos() -> Vector3:
	return skel.global_transform * skel.get_bone_global_pose(_q["bone1"]).origin


func belly_pos() -> Vector3:
	return skel.global_transform * (skel.get_bone_global_pose(_q["spine"]) * (_gr["spine"] as Transform3D).affine_inverse() * BELLY)


func chest_pos() -> Vector3:
	return skel.global_transform * skel.get_bone_global_pose(_q["chest2"]).origin


func hand_pos(s: String) -> Vector3:
	return skel.global_transform * skel.get_bone_global_pose(_q["paw" + s]).origin


# ---------------- motion ----------------
func _process(dt: float) -> void:
	clock += dt
	act_t += dt
	if act_len > 0.0 and act_t > act_len and not dead:
		play("", 0.0, 6.0)
	var want := 0.0
	var was := rotation.y
	if goal != null and not dead:
		var d: Vector2 = goal - flat()
		if d.length() < 0.35:
			goal = null
		else:
			var a := atan2(d.x, d.y)
			facing = rotate_toward(facing, a, dt * (1.3 + goal_speed * 0.5))
			want = goal_speed * clampf(cos(angle_difference(facing, a)) * 1.3, 0.12, 1.0)
	speed = move_toward(speed, want, dt * (4.0 if goal_speed < 4.0 else 14.0))
	global_position += Vector3(sin(facing), 0, cos(facing)) * speed * dt
	if ground.is_valid():
		global_position.y = lerpf(global_position.y, ground.call(global_position.x, global_position.z), minf(1.0, dt * 8.0))
	rotation.y = lerp_angle(rotation.y, facing, 1.0 - exp(-dt * (5.0 if not dead else 2.6)))
	var turning := absf(angle_difference(was, rotation.y)) / maxf(dt, 0.001)
	var pace := maxf(speed, minf(0.7, turning * 0.45))
	gait += dt * pace / size / _cycle()
	if steps and pace > 0.3 and int(gait * 4.0) != _step_n:
		_step_n = int(gait * 4.0)
		Sfx.play_at("step_leaf%d" % (1 + randi() % 3), self, -6.0 + minf(8.0, speed * 1.4), randf_range(0.55, 0.72), 30.0)
	var p := _pose(pace)
	var k := 1.0 - exp(-rate * dt)
	for key in REST:
		cur[key] = lerp(cur[key], p[key], k)
	_stand(cur, pace)


## How far a foot reaches and how long a whole round of steps is, so that no foot slides.
func _reach_of(v: float) -> float:
	return 0.55 + 0.17 * v


func _cycle() -> float:
	return _reach_of(speed / size) / 0.62


func _pose(pace: float) -> Dictionary:
	var p := REST.duplicate()
	var t := act_t
	var br := sin(clock * (2.4 if rage else 1.3))
	var tw := maxf(0.0, sin(clock * 0.83) * sin(clock * 2.17) - 0.72) * 3.5     # now and then the head jerks, like a bird's
	p["chest"] = Vector3(1.5 * br, 0, 0)
	p["y"] = 0.02 * br
	p["neck"] = Vector3(3.0 * sin(clock * 0.6), 7.0 * sin(clock * 0.31), 0)
	p["head"] = Vector3(2.0 * br, 6.0 * sin(clock * 0.47), 5.0 * sin(clock * 0.29) + 26.0 * tw)
	p["jaw"] = 2.0 + 3.0 * maxf(0.0, br) + (7.0 if rage else 0.0)
	p["tail"] = Vector3(4.0 * sin(clock * 0.8), 12.0 * sin(clock * 0.55), 0)
	p["swell"] = 0.012 * br
	p["stir"] = 0.25 + 0.75 * maxf(0.0, sin(clock * 0.7)) * (1.6 if rage else 1.0)
	var w := clampf(pace / 1.2, 0.0, 1.0)
	p["neck"] += Vector3(5.0 * sin(gait * TAU * 2.0), 0, 0) * w
	p["chest"] += Vector3(0, 6.0 * sin(gait * TAU + 1.2), 4.0 * sin(gait * TAU)) * w
	p["hips"] += Vector3(0, -5.0 * sin(gait * TAU + 1.2), 4.0 * sin(gait * TAU + 0.9)) * w
	p["y"] += (0.035 * sin(gait * TAU * 2.0) - 0.08) * w
	if look_at_p != null and act in ["", "growl", "listen"]:
		var to: Vector3 = global_transform.affine_inverse() * (look_at_p as Vector3)
		var yaw := clampf(rad_to_deg(atan2(to.x, to.z)), -80.0, 80.0)
		p["neck"].y += yaw * 0.5
		p["head"].y += yaw * 0.45
		p["spine"].y += yaw * 0.08
	match SAME.get(act, act):
		"tree":      # upright and still, arms hanging: one more dead trunk with branches
			_upright(p, 1.0)
			p["head"] = Vector3(4, 0, 9)
			p["neck"] = Vector3(56, 0, 0)
			p["stir"] = 0.0
			p["jaw"] = 0.0
		"tree_turn", "tree_speak":      # only the head: round, and over on its side
			var e := smoothstep(0.0, 1.8, t) if act == "tree_turn" else 1.0
			_upright(p, 1.0)
			var to := 0.0
			if look_at_p != null:
				var l: Vector3 = global_transform.affine_inverse() * (look_at_p as Vector3)
				to = clampf(rad_to_deg(atan2(l.x, l.z)), -70.0, 70.0)
			p["neck"] = Vector3(56, 0, to * 0.4 * e)
			p["head"] = Vector3(4, to * 0.5 * e, 9.0 + 44.0 * e)
			p["jaw"] = 0.0 if act == "tree_turn" else 30.0 * smoothstep(0.0, 0.4, t)
			p["stir"] = 0.0 if act == "tree_turn" else 2.0
		"rear":      # up on its hind legs, both hands over you
			var e := smoothstep(0.0, 0.7, t)
			_upright(p, e)
			p["handL"] = p["handL"].lerp(Vector3(0.35, 2.1 + 0.05 * sin(clock * 5.0), 0.1), e)
			p["handR"] = p["handR"].lerp(Vector3(-0.35, 2.25 + 0.05 * sin(clock * 4.3), 0.1), e)
			p["palmL"] = Vector3(-70, 0, 0) * e
			p["palmR"] = Vector3(-70, 0, 0) * e
			p["curlL"] = 30.0 * e
			p["curlR"] = 30.0 * e
			p["neck"] = Vector3(52, 0, 0) * e
			p["head"] = Vector3(14, 0, 14.0 * sin(clock * 1.1)) * e
			p["jaw"] = 8.0 + 22.0 * e
		"slam":      # and down
			var dn := smoothstep(0.0, 0.2, t)
			var up := smoothstep(0.75, 1.5, t)
			_upright(p, 1.0 - dn)
			p["z"] += 0.55 * dn * (1.0 - up)
			p["hips"] += Vector3(14, 0, 0) * dn * (1.0 - up)
			p["y"] -= 0.42 * dn * (1.0 - up)
			p["handL"] = Vector3(0.35, 2.1, 0.1).lerp(Vector3(0.1, 0, 0.95), dn) * (1.0 - up)
			p["handR"] = Vector3(-0.35, 2.25, 0.1).lerp(Vector3(-0.1, 0, 0.95), dn) * (1.0 - up)
			p["jaw"] = 30.0 * (1.0 - up)
			p["neck"] = Vector3(-14, 0, 0) * dn * (1.0 - up)
		"growl":
			p["y"] -= 0.22
			p["neck"] += Vector3(16, 0, 0)
			p["head"] += Vector3(-16, 0, 0)
			p["jaw"] = 12.0 + 3.0 * sin(clock * 23.0)
		"listen":    # the head goes right over on one side
			var e := smoothstep(0.0, 0.8, t)
			p["head"] += Vector3(0, 0, 62.0 * e)
			p["neck"] += Vector3(-6.0 * e, 0, 14.0 * e)
			p["jaw"] = 0.0
		"roar", "speak":
			var e := smoothstep(0.0, 0.35, t) * (1.0 - smoothstep(act_len - 0.35, act_len, t))
			p["neck"] = Vector3(-26.0 * e, 0, 0)
			p["chest"] += Vector3(-8.0 * e, 0, 0)
			if act == "roar":
				p["head"] = Vector3(-10.0 * e, 12.0 * sin(t * 5.0) * e, 3.0 * sin(clock * 21.0) * e)
				p["jaw"] = 4.0 + 34.0 * e
				p["swell"] = 0.05 * e
			else:    # the mouth stays open and does not move with the words
				p["head"] = Vector3(6, 0, 34.0 * e)
				p["jaw"] = 30.0 * e
			p["stir"] = 1.8 * e
		"claw":
			var up := smoothstep(0.0, 0.42, t) * (1.0 - smoothstep(0.46, 0.6, t))
			var hit := smoothstep(0.46, 0.6, t) * (1.0 - smoothstep(0.85, 1.25, t))
			p["z"] = -0.15 * up + 0.5 * hit
			p["hips"] = Vector3(-12 * up + 4 * hit, 0, 0)
			p["chest"] = Vector3(-10 * up, -26 * up + 34 * hit, 0)
			p["handR"] = Vector3(-0.65, 1.75, 0.35) * up + Vector3(0.75, 0.62, 1.25) * hit
			p["palmR"] = Vector3(-75, 0, -30) * up + Vector3(-50, 40, 0) * hit
			p["curlR"] = -20.0 * up + 45.0 * hit
			p["neck"] = Vector3(-8 * up + 10 * hit, 16 * up - 12 * hit, 0)
			p["jaw"] = 8.0 + 20.0 * (up + hit)
		"gore":      # the antlers, low and from underneath
			var up := smoothstep(0.0, 0.38, t) * (1.0 - smoothstep(0.42, 0.54, t))
			var hit := smoothstep(0.42, 0.54, t) * (1.0 - smoothstep(0.8, 1.2, t))
			p["z"] = -0.45 * up + 0.95 * hit
			p["y"] = -0.45 * up - 0.2 * hit
			p["neck"] = Vector3(44 * up - 6 * hit, 0, 0)
			p["head"] = Vector3(44 * up + 30 * hit, 0, 16 * sin(t * 15.0) * hit)
			p["chest"] = Vector3(10 * up - 8 * hit, 0, 0)
			p["jaw"] = 0.0
		"flinch":
			var e := sin(clampf(t / 0.55, 0.0, 1.0) * PI)
			p["neck"] = Vector3(-14 * e, 40 * e, 0)
			p["head"] = Vector3(0, 24 * e, 26 * e)
			p["chest"] += Vector3(0, 10 * e, 8 * e)
			p["z"] = -0.35 * e
			p["y"] = -0.15 * e
			p["jaw"] = 32.0 * e
			p["stir"] = 1.0 + 1.5 * e
		"dodge":
			var e := sin(clampf(t / 0.6, 0.0, 1.0) * PI)
			p["z"] = -0.7 * e
			p["y"] = -0.4 * e
			p["neck"] = Vector3(-10 * e, -30 * e, 0)
			p["chest"] += Vector3(0, -8 * e, 12 * e)
		"retch":     # something comes up
			var e := smoothstep(0.0, 0.5, t) * (1.0 - smoothstep(act_len - 0.4, act_len, t))
			var g := maxf(0.0, sin(t * 7.0)) * e
			p["y"] = -0.2 * e
			p["chest"] += Vector3(-10.0 * g, 0, 0)
			p["neck"] = Vector3(-20.0 * e + 34.0 * g, 0, 0)
			p["head"] = Vector3(12.0 * e, 0, 0)
			p["jaw"] = 36.0 * e
			p["swell"] = 0.07 * g
			p["stir"] = 2.0 * e
		"scratch":   # one hand rakes the ground, slowly
			var s := sin(t * 2.6)
			p["y"] = -0.14
			p["handL"] = Vector3(0, maxf(0.0, cos(t * 2.6)) * 0.16, 0.3 * s)
			p["curlL"] = 28.0 - 22.0 * s
			p["neck"] += Vector3(10, 0, 0)
		"sniff":
			p["y"] = -0.35
			p["neck"] = Vector3(34, 22 * sin(t * 1.1), 0)
			p["head"] = Vector3(18 + 3.0 * sin(t * 13.0), 12 * sin(t * 1.1 + 0.5), 0)
		"belly":     # it looks round at itself
			var e := smoothstep(0.0, 0.5, t) * (1.0 - smoothstep(act_len - 0.5, act_len, t))
			p["neck"] = Vector3(24 * e, 74 * e, 0)
			p["head"] = Vector3(20 * e, 52 * e, 0)
			p["chest"].y += 14.0 * e
			p["swell"] = 0.05 * e * maxf(0.0, sin(t * 8.0))
			p["stir"] = 2.4 * e
		"shake":
			var s := sin(t * 24.0) * (1.0 - smoothstep(0.8, 1.2, t))
			p["chest"] += Vector3(0, 0, 8 * s)
			p["neck"] += Vector3(8, 0, -14 * s)
			p["head"] += Vector3(0, 0, 24 * s)
		"die":
			var reel := smoothstep(0.0, 0.4, t) * (1.0 - smoothstep(1.2, 1.7, t))
			var dn := smoothstep(0.9, 1.75, t)
			dn = dn * dn
			p["y"] = -0.16 * reel - 1.34 * dn
			p["roll"] = 86.0 * dn * fall + 9.0 * sin(t * 5.0) * reel
			p["hips"] = Vector3(6.0 * dn, 0, 0)
			p["neck"] = Vector3(-24 * reel + 6 * dn, 30.0 * sin(t * 6.0) * reel - 14.0 * dn * fall, 0)
			p["head"] = Vector3(-10 * reel, -10.0 * dn * fall, 26.0 * sin(t * 4.0) * reel)
			p["jaw"] = 30.0 * reel + 16.0 * dn
			p["limp"] = dn
			p["free"] = dn
			p["curlL"] = 34.0 * dn
			p["curlR"] = 40.0 * dn
			var late := smoothstep(2.0, 4.4, t) * (1.0 - burst)      # it goes on swelling
			p["swell"] = 0.13 * late + 0.02 * late * sin(t * 13.0) - 0.05 * burst
			p["stir"] = (0.4 + 2.6 * late) * (1.0 - burst)
			p["tail"] = Vector3(-8, 20, 0) * dn
	return p


## Standing like a man, as far as e: the arms hang.
func _upright(p: Dictionary, e: float) -> void:
	p["hips"] = p["hips"] * (1.0 - e) + Vector3(-66.0 + 1.5 * sin(clock * 0.9), 0, 2.0 * sin(clock * 0.5)) * e
	p["y"] += 0.2 * e
	p["z"] += 0.1 * e
	p["handL"] += Vector3(0.02, 0.62, -1.0) * e
	p["handR"] += Vector3(-0.02, 0.68, -1.0) * e
	p["palmL"] += Vector3(62, 0, 0) * e
	p["palmR"] += Vector3(62, 0, 0) * e


## Hands the pose to the bones: the body first, then each limb to where its hand or foot stands.
func _stand(p: Dictionary, pace: float) -> void:
	_turn("hips", p["hips"] + Vector3(0, 0, p["roll"]), Vector3(0, p["y"], p["z"]))
	for b in [["spine", "spine", 0.5], ["spine2", "spine", 0.5], ["chest", "chest", 0.5], ["chest2", "chest", 0.5], ["neck", "neck", 1.0], ["head", "head", 1.0]]:
		_turn(b[0], p[b[1]] * b[2])
	_turn("jaw", Vector3(p["jaw"], 0, 0))
	for i in 3:
		_turn("tail%d" % (i + 1), p["tail"] * 0.5)
	for i in 14:     # the bones at the end of it follow one another, like a slow whip
		_turn("bone%d" % (i + 1), Vector3(2.0 * sin(clock * 1.3 - i * 0.35), 4.5 * sin(clock * 0.9 - i * 0.4), 0))
	for i in 6:
		_turn("tongue%d" % (i + 1), Vector3(3.0 * sin(clock * 2.0 - i * 0.7) + p["jaw"] * 0.12, 6.0 * sin(clock * 1.4 - i * 0.8), 0))
	var run := clampf((speed - 2.5) / 3.0, 0.0, 1.0)
	var w := clampf(pace / 0.9, 0.0, 1.0)
	var off := {"thighL": 0.0, "armL": lerpf(0.25, 0.45, run), "thighR": lerpf(0.5, 0.1, run), "armR": lerpf(0.75, 0.57, run)}
	var hips := skel.get_bone_global_pose(_q["hips"])
	var chest := skel.get_bone_global_pose(_q["chest2"])
	var by_hips: Transform3D = hips * (_gr["hips"] as Transform3D).affine_inverse()
	var by_chest: Transform3D = chest * (_gr["chest2"] as Transform3D).affine_inverse()
	for s in ["L", "R"]:
		for limb in ["arm", "thigh"]:
			var ph := fposmod(gait + float(off[limb + s]), 1.0)
			var on := ph < 0.62
			var sweep := lerpf(0.5, -0.5, ph / 0.62) if on else lerpf(-0.5, 0.5, smoothstep(0.0, 1.0, (ph - 0.62) / 0.38))
			var lift := sin((ph - 0.62) / 0.38 * PI) if not on else 0.0
			var stride := Vector3(0, lift * (0.2 + 0.05 * speed), sweep * _reach_of(speed / size)) * w
			if limb == "arm":
				var tip: Vector3 = _gr["wrist" + s].origin
				var free: float = maxf(p["free"], p["limp"])
				var at := _grounded(tip + stride + p["hand" + s])
				var loose := by_chest * (tip + Vector3(0, 0.35, -0.75 if s == "L" else -0.4))
				loose.y = maxf(loose.y, 0.1)
				at = at.lerp(loose, free)
				var q := _bend(limb + s, chest, at, by_chest.basis)
				var palm := Basis.from_euler((p["palm" + s] + Vector3(55.0 * lift * w, 0, 0)) * PI / 180.0)
				var flat_b: Basis = palm * _gr["wrist" + s].basis
				_set_global("wrist" + s, q, Basis(flat_b.get_rotation_quaternion().slerp((by_chest.basis * _gr["wrist" + s].basis).get_rotation_quaternion(), free)))
				for i in 5:
					# drumming: one finger after another
					var drum := maxf(0.0, sin(clock * 5.0 - i * 0.9)) * 14.0 * maxf(0.0, sin(clock * 0.37)) * (1.0 - w) * (1.0 - free)
					var c: float = p["curl" + s] + 22.0 * lift * w
					for k in 3:
						_turn("%s_%s_0%d_J" % [s, FINGERS[i], k + 1], Vector3((c * (0.6 if i == 0 else 1.0)) - (drum if k == 0 else 0.0), 0, 0))
			else:
				var heel: Vector3 = _gr["foot" + s].origin
				var limp: float = p["limp"]
				var pitch := deg_to_rad(34.0 * lift * w + p["heel" + s])
				var at := _grounded(heel + stride + p["foot" + s])
				var loose := by_hips * (heel + Vector3(0, 0.32, 0.25 if s == "L" else -0.15))
				loose.y = maxf(loose.y, 0.1)
				at = at.lerp(loose, limp)
				var tilt := Basis(Basis(Vector3.RIGHT, pitch).get_rotation_quaternion().slerp(by_hips.basis.get_rotation_quaternion(), limp))
				var hock: Vector3 = at + tilt * (_gr["hock" + s].origin - heel)
				hock.y = maxf(hock.y, 0.08)
				var q := _bend(limb + s, hips, hock, by_hips.basis)
				var h := _set_global("hock" + s, q, tilt * _gr["hock" + s].basis)
				_set_global("foot" + s, h, Basis(Quaternion.IDENTITY.slerp(by_hips.basis.get_rotation_quaternion(), limp)) * Basis(Vector3.RIGHT, pitch * 0.5) * _gr["foot" + s].basis)
	for m in hide:
		m.set_shader_parameter("swell", p["swell"])
		m.set_shader_parameter("stir", p["stir"])


## On sloping ground every hand and foot finds its own height.
func _grounded(p: Vector3) -> Vector3:
	if ground.is_valid():
		var g := global_transform * p
		p.y += clampf(ground.call(g.x, g.z) - global_position.y, -0.5, 0.5) / size
	return p


# ---------------- two bones and a point to reach ----------------
func _measure(a: String, b: String, c: String) -> Dictionary:
	var pa: Vector3 = _gr[a].origin
	var pb: Vector3 = _gr[b].origin
	var pc: Vector3 = _gr[c].origin
	var line := (pc - pa).normalized()
	var pole := (pb - pa) - line * (pb - pa).dot(line)
	var side := line.cross(pole).normalized()
	return {"a": a, "b": b, "l1": pa.distance_to(pb), "l2": pb.distance_to(pc), "pole": pole.normalized(), "f1": _facing((pb - pa).normalized(), side), "f2": _facing((pc - pb).normalized(), side)}


static func _facing(d: Vector3, side: Vector3) -> Basis:
	var z := d.cross(side).normalized()
	return Basis(d, z.cross(d).normalized(), z)


## Bends a limb so that its end is at a point. Returns how its lower bone then stands.
func _bend(id: String, parent: Transform3D, at: Vector3, turned: Basis) -> Basis:
	var o: Dictionary = _limb[id]
	var root: Vector3 = parent * (_rest[o["a"]] as Transform3D).origin
	var d := at - root
	var far := clampf(d.length(), absf(o["l1"] - o["l2"]) + 0.02, (o["l1"] + o["l2"]) * 0.999)
	var line := d.normalized()
	var pole: Vector3 = turned * o["pole"]
	pole = (pole - line * pole.dot(line)).normalized()
	var x: float = (o["l1"] * o["l1"] - o["l2"] * o["l2"] + far * far) / (2.0 * far)
	var knee := root + line * x + pole * sqrt(maxf(0.0, o["l1"] * o["l1"] - x * x))
	var side := line.cross(pole).normalized()
	var up: Basis = _facing((knee - root).normalized(), side) * (o["f1"] as Basis).inverse() * _gr[o["a"]].basis
	var lo: Basis = _facing((root + line * far - knee).normalized(), side) * (o["f2"] as Basis).inverse() * _gr[o["b"]].basis
	_set_global(o["a"], parent.basis, up)
	return _set_global(o["b"], up, lo)


func _set_global(n: String, parent: Basis, want: Basis) -> Basis:
	skel.set_bone_pose_rotation(_q[n], (parent.inverse() * want).orthonormalized().get_rotation_quaternion())
	return want