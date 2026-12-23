class_name Beast
extends Node3D
## The Damwright: half bear, half beaver, all temper. Animated entirely by code: every pose is a
## set of bone turns that the body eases into, over a walk cycle that follows its real speed.

const SCALE := 1.28
const SHELLS := 13
const ZERO := {"y": 0.0, "z": 0.0, "roll": 0.0, "hips": Vector3.ZERO, "spine": Vector3.ZERO, "chest": Vector3.ZERO, "neck": Vector3.ZERO, "head": Vector3.ZERO, "jaw": 4.0,
	"tail": Vector3.ZERO, "tail2": Vector3.ZERO, "armL": Vector3.ZERO, "armR": Vector3.ZERO, "foreL": 0.0, "foreR": 0.0, "pawL": 0.0, "pawR": 0.0,
	"thighL": 0.0, "thighR": 0.0, "shinL": 0.0, "shinR": 0.0, "footL": 0.0, "footR": 0.0}

var skel: Skeleton3D
var fur: ShaderMaterial
var shells: Array[ShaderMaterial] = []
var cur := ZERO.duplicate()
var act := "sleep"
var act_t := 0.0
var act_len := 0.0
var rate := 3.0
var facing := 0.0
var speed := 0.0
var gait := 0.0
var goal = null                # Vector2 in world x, z
var goal_speed := 1.6
var look_at_p = null           # Vector3 the head follows
var dead := false
var rage := false
var clock := randf() * 10.0
var _q := {}
var _gp := {}
var _rest := {}
var _step_n := 0
var steps := true


func _ready() -> void:
	var sc: Node3D = (load("res://assets/props/beast.glb") as PackedScene).instantiate()
	sc.scale = Vector3.ONE * SCALE
	add_child(sc)
	skel = HeroModel._find(sc, "Skeleton3D")
	for i in skel.get_bone_count():
		var n := skel.get_bone_name(i)
		_q[n] = i
		var par := skel.get_bone_parent(i)
		_gp[n] = skel.get_bone_global_rest(par).basis.orthonormalized() if par >= 0 else Basis.IDENTITY
		_rest[n] = skel.get_bone_rest(i)
	fur = _fur(0.0)
	var last := fur
	if not Mood.plain():
		for i in SHELLS:
			var s := _fur(float(i + 1) / SHELLS)
			last.next_pass = s
			last = s
			shells.append(s)
	var mats := {
		"fur": fur,
		"tail": _hide(Color(0.055, 0.04, 0.034), 0.45, 2.2),
		"incisor": _mat(Color(0.52, 0.27, 0.09), 0.35),
		"tooth": _mat(Color(0.5, 0.42, 0.28), 0.4),
		"mouth": _mat(Color(0.2, 0.035, 0.035), 0.25),
		"nose": _mat(Color(0.012, 0.01, 0.01), 0.2),
		"claw": _mat(Color(0.05, 0.042, 0.035), 0.3),
		"eye": _eye(),
	}
	for m in HeroModel._all(sc, "MeshInstance3D"):
		var mi := m as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s)
			var nm := src.resource_name if src else ""
			mi.set_surface_override_material(s, mats.get(nm, fur))
		mi.extra_cull_margin = 3.0


static func _mat(c: Color, r: float) -> StandardMaterial3D:
	return Kit.mat(c, r)


static func _hide(c: Color, r: float, sc: float) -> StandardMaterial3D:
	var m := Kit.mat(c, r)
	m.normal_enabled = true
	m.normal_texture = Kit.noise("rock_n")
	m.uv1_scale = Vector3.ONE * sc * 0.4
	m.normal_scale = 1.4
	return m


static func _eye() -> StandardMaterial3D:
	var m := Kit.mat(Color(0.03, 0.012, 0.004), 0.05)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.45, 0.1)
	m.emission_energy_multiplier = 0.5
	return m


func _fur(sh: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/fur.gdshader")
	m.set_shader_parameter("noise", Kit.noise())
	m.set_shader_parameter("shell", sh)
	return m


func bleed(v: float) -> void:
	for m in [fur] + shells:
		(m as ShaderMaterial).set_shader_parameter("blood", v)


# ---------------- orders ----------------
func play(a: String, secs: float = 0.0, blend: float = 9.0) -> void:
	act = a
	act_t = 0.0
	act_len = secs
	rate = blend


func go(p: Vector2, s: float = 1.6) -> void:
	goal = p
	goal_speed = s


func stop() -> void:
	goal = null


func flat() -> Vector2:
	return Vector2(global_position.x, global_position.z)


func face(p: Vector2) -> void:
	facing = atan2(p.x - global_position.x, p.y - global_position.z)


func head_pos() -> Vector3:
	return skel.global_transform * (skel.get_bone_global_pose(_q["head"]) * Vector3(0, 0.3, 0))


func chest_pos() -> Vector3:
	return skel.global_transform * skel.get_bone_global_pose(_q["chest"]).origin


func tail_pos() -> Vector3:
	return skel.global_transform * skel.get_bone_global_pose(_q["tail3"]).origin


# ---------------- motion ----------------
func _process(dt: float) -> void:
	clock += dt
	act_t += dt
	if act_len > 0.0 and act_t > act_len and not dead:
		play("", 0.0, 6.0)
	var want := 0.0
	if goal != null and not dead:
		var d: Vector2 = goal - flat()
		if d.length() < 0.35:
			goal = null
		else:
			var a := atan2(d.x, d.y)
			facing = rotate_toward(facing, a, dt * (1.5 + goal_speed * 0.5))
			want = goal_speed * clampf(cos(angle_difference(facing, a)) * 1.3, 0.12, 1.0)
	speed = move_toward(speed, want, dt * (5.0 if goal_speed < 4.0 else 14.0))
	var fwd := Vector3(sin(facing), 0, cos(facing))
	global_position += fwd * speed * dt
	rotation.y = lerp_angle(rotation.y, facing, minf(1.0, dt * 6.0))
	gait += dt * speed * 1.05 / SCALE
	if steps and speed > 0.3 and int(gait * 4.0) != _step_n:
		_step_n = int(gait * 4.0)
		Sfx.play_at("body_fall", self, -15.0 + minf(9.0, speed * 1.6), randf_range(0.62, 0.78), 34.0)
	var p := _target()
	var k := 1.0 - exp(-rate * dt)
	for key in ZERO:
		cur[key] = lerp(cur[key], p[key], k)
	_apply(cur)


func _target() -> Dictionary:
	var p := ZERO.duplicate()
	var t := act_t
	var br := sin(clock * (2.6 if rage else 1.7))
	# breathing and restless weight
	p["chest"] = Vector3(1.4 * br, 0, 0)
	p["neck"] = Vector3(4.0 + 2.0 * sin(clock * 0.7), 5.0 * sin(clock * 0.43), 0)
	p["head"] = Vector3(2.0 + 2.0 * br, 4.0 * sin(clock * 0.61), 3.0 * sin(clock * 0.37))
	p["jaw"] = 6.0 + 4.0 * maxf(0.0, br) + (6.0 if rage else 0.0)
	p["tail"] = Vector3(-4.0, 9.0 * sin(clock * 0.9), 0)
	p["tail2"] = Vector3(-3.0, 9.0 * sin(clock * 0.9 - 0.8), 0)
	# walk
	var w := clampf(speed / 1.4, 0.0, 1.0)
	if w > 0.02:
		var run := clampf((speed - 2.5) / 3.0, 0.0, 1.0)
		var amp := lerpf(21.0, 36.0, run) * w
		var off := {"thighL": 0.0, "armL": lerpf(0.27, 0.42, run), "thighR": lerpf(0.5, 0.12, run), "armR": lerpf(0.77, 0.55, run)}
		for leg in off:
			var ph: float = fposmod(gait + off[leg], 1.0)
			# 0..0.62 on the ground sweeping back, then a quick lift forward
			var sweep := lerpf(1.0, -1.0, ph / 0.62) if ph < 0.62 else lerpf(-1.0, 1.0, smoothstep(0.0, 1.0, (ph - 0.62) / 0.38))
			var lift := sin((ph - 0.62) / 0.38 * PI) if ph > 0.62 else 0.0
			var side: String = String(leg).right(1)
			if String(leg).begins_with("thigh"):
				p["thigh" + side] = -sweep * amp - lift * 14.0 * w
				p["shin" + side] = lift * 38.0 * w
				p["foot" + side] = -lift * 20.0 * w + maxf(0.0, -sweep) * 14.0 * w
			else:
				p["arm" + side] = Vector3(-sweep * amp - lift * 18.0 * w, 0, 0)
				p["fore" + side] = -lift * 52.0 * w
				p["paw" + side] = lift * 44.0 * w
		p["y"] += (0.03 * sin(gait * TAU * 2.0) - 0.03) * w
		p["hips"] += Vector3(3.0 * sin(gait * TAU * 2.0) * (0.4 + run), 4.0 * sin(gait * TAU), 4.0 * sin(gait * TAU)) * w
		p["chest"] += Vector3(-3.0 * sin(gait * TAU * 2.0 + 0.6) * (0.4 + run), -5.0 * sin(gait * TAU), -5.0 * sin(gait * TAU + 0.7)) * w
		p["neck"] += Vector3(4.0 * sin(gait * TAU * 2.0 + 1.2) + 8.0 * run, 4.0 * sin(gait * TAU), 0) * w
	# the head follows what it hates
	if look_at_p != null and act in ["", "tail_hold", "growl"]:
		var to: Vector3 = global_transform.affine_inverse() * (look_at_p as Vector3)
		var yaw := clampf(rad_to_deg(atan2(to.x, to.z)), -65.0, 65.0)
		p["neck"].y += yaw * 0.5
		p["head"].y += yaw * 0.35
		p["spine"].y += yaw * 0.12
	match act:
		"sleep":
			p["y"] = -0.62 + 0.02 * br
			p["thighL"] = -58.0
			p["thighR"] = -58.0
			p["shinL"] = 72.0
			p["shinR"] = 72.0
			p["footL"] = -20.0
			p["footR"] = -20.0
			p["armL"] = Vector3(-62, 0, 14)
			p["armR"] = Vector3(-62, 0, -14)
			p["foreL"] = -20.0
			p["foreR"] = -20.0
			p["neck"] = Vector3(26, 24, 0)
			p["head"] = Vector3(-6, 14, 8)
			p["jaw"] = 3.0 + 3.0 * maxf(0.0, br)
			p["tail"] = Vector3(-2, 26, 0)
			p["tail2"] = Vector3(4, 22, 0)
		"growl":
			p["neck"] += Vector3(10, 0, 0)
			p["head"] += Vector3(-12, 0, 0)
			p["jaw"] = 16.0 + 3.0 * sin(clock * 27.0)
			p["y"] -= 0.06
		"roar":
			var e := smoothstep(0.0, 0.35, t) * (1.0 - smoothstep(act_len - 0.35, act_len, t))
			var sh := sin(clock * 21.0) * 2.5 * e
			p["neck"] = Vector3(lerpf(18.0, -30.0, e), sh * 2.0, 0)
			p["head"] = Vector3(lerpf(6.0, -14.0, e), 14.0 * sin(t * 5.0) * e, sh)
			p["jaw"] = 8.0 + 36.0 * e
			p["chest"] += Vector3(-9.0 * e, 0, 0)
			p["armL"] = Vector3(-12, 0, 8) * e
			p["armR"] = Vector3(-12, 0, -8) * e
		"rear", "scratch":
			var e := smoothstep(0.0, 0.6, t) * (1.0 - smoothstep(act_len - 0.5, act_len, t))
			p["hips"] = Vector3(-52.0 * e, 0, 0)
			p["y"] = 0.02 * e
			p["z"] = -0.25 * e
			p["thighL"] = 40.0 * e
			p["thighR"] = 36.0 * e
			p["shinL"] = 14.0 * e
			p["shinR"] = 18.0 * e
			p["tail"] = Vector3(46.0 * e, 0, 0)
			p["neck"] = Vector3(26.0 * e, 0, 0)
			p["head"] = Vector3(20.0 * e, 0, 4.0 * sin(clock * 9.0))
			if act == "rear":
				p["armL"] = Vector3(-34 * e, 0, 28 * e)
				p["armR"] = Vector3(-34 * e, 0, -28 * e)
				p["foreL"] = -40.0 * e
				p["foreR"] = -40.0 * e
				p["jaw"] = 8.0 + 34.0 * e
			else:
				var s := sin(t * 7.0)
				p["armL"] = Vector3(-48 * e + 26.0 * s * e, 0, 8)
				p["armR"] = Vector3(-48 * e - 26.0 * s * e, 0, -8)
				p["foreL"] = -26.0 * e
				p["foreR"] = -26.0 * e
		"claw":
			var up := smoothstep(0.0, 0.42, t) * (1.0 - smoothstep(0.48, 0.62, t))
			var hit := smoothstep(0.48, 0.62, t) * (1.0 - smoothstep(0.8, 1.2, t))
			p["z"] = 0.45 * hit - 0.15 * up
			p["hips"] = Vector3(-15 * up - 4 * hit, 0, 0)
			p["chest"] = Vector3(-10 * up, 30 * up - 34 * hit, 12 * up - 16 * hit)
			p["armR"] = Vector3(-72 * up - 58 * hit, 0, -54 * up + 34 * hit)
			p["foreR"] = -54.0 * up - 8.0 * hit
			p["pawR"] = -20.0 * up + 30.0 * hit
			p["neck"] = Vector3(-6 * up + 8 * hit, -18 * up + 14 * hit, 0)
			p["jaw"] = 10.0 + 22.0 * (up + hit)
		"bite":
			var up := smoothstep(0.0, 0.35, t) * (1.0 - smoothstep(0.38, 0.5, t))
			var hit := smoothstep(0.38, 0.5, t) * (1.0 - smoothstep(0.75, 1.1, t))
			p["z"] = -0.3 * up + 0.8 * hit
			p["neck"] = Vector3(-26 * up + 14 * hit, 0, 0)
			p["head"] = Vector3(10 * up - 14 * hit, 0, 16 * sin(t * 24.0) * hit)
			p["jaw"] = 42.0 * up + (40.0 if t < 0.52 else 4.0) * hit
			p["y"] = -0.1 * hit
		"tail_hold":
			p["hips"] += Vector3(9, 0, 0)
			p["tail"] = Vector3(52.0 + 3.0 * sin(clock * 5.0), 6.0 * sin(clock * 3.0), 0)
			p["tail2"] = Vector3(24, 0, 0)
			p["y"] -= 0.05
			p["jaw"] = 14.0 + 3.0 * sin(clock * 23.0)
		"slam":
			var dn := smoothstep(0.1, 0.24, t)
			p["hips"] += Vector3(9.0 * (1.0 - dn) - 7.0 * dn, 0, 0)
			p["tail"] = Vector3(lerpf(66.0, -16.0, dn), 0, 0)
			p["tail2"] = Vector3(lerpf(30.0, -10.0, dn), 0, 0)
		"flinch":
			var e := sin(clampf(t / 0.55, 0.0, 1.0) * PI)
			p["neck"] = Vector3(-10 * e, 34 * e, 0)
			p["head"] = Vector3(0, 22 * e, 18 * e)
			p["chest"] += Vector3(0, 10 * e, 10 * e)
			p["z"] = -0.3 * e
			p["y"] = -0.09 * e
			p["jaw"] = 30.0 * e
		"dodge":
			var e := sin(clampf(t / 0.6, 0.0, 1.0) * PI)
			p["z"] = -0.6 * e
			p["hips"] = Vector3(8 * e, 0, 0)
			p["y"] = -0.16 * e
			p["neck"] = Vector3(-18 * e, -26 * e, 0)
			p["armL"] = Vector3(-26, 0, 0) * e
			p["armR"] = Vector3(-26, 0, 0) * e
		"mud":
			var s := sin(t * 11.0)
			p["y"] = -0.07
			p["neck"] = Vector3(24, 0, 0)
			p["armR"] = Vector3(-26 + 32 * s, 0, 0)
			p["foreR"] = -18.0 - 18.0 * s
			p["chest"] += Vector3(5, 5 * s, 0)
			p["jaw"] = 12.0
		"gnaw":
			p["y"] = -0.1
			p["neck"] = Vector3(34, 10 * sin(t * 1.4), 0)
			p["head"] = Vector3(8, 0, 22 + 6.0 * sin(t * 3.0))
			p["jaw"] = 12.0 + 12.0 * sin(t * 17.0)
			p["armL"] = Vector3(-16, 0, 0)
		"sniff":
			p["neck"] = Vector3(32, 26 * sin(t * 1.3), 0)
			p["head"] = Vector3(4 + 3.0 * sin(t * 13.0), 14 * sin(t * 1.3 + 0.5), 0)
		"shake":
			var s := sin(t * 24.0) * (1.0 - smoothstep(0.8, 1.2, t))
			p["chest"] += Vector3(0, 0, 9 * s)
			p["neck"] += Vector3(8, 0, -13 * s)
			p["head"] += Vector3(0, 0, 18 * s)
			p["hips"] += Vector3(0, 0, -6 * s)
		"drag":
			p["neck"] = Vector3(30, 0, 0)
			p["head"] = Vector3(-6, 0, 10 * sin(t * 6.0))
			p["jaw"] = 26.0
			p["y"] = -0.08
		"die":
			var e := smoothstep(0.0, 1.5, t)
			var e2 := smoothstep(0.7, 2.0, t)
			p["y"] = -0.2 * e - 0.42 * e2
			p["roll"] = 78.0 * e2
			p["neck"] = Vector3(-18 * sin(clampf(t, 0, 1) * PI) + 10 * e2, 0, 18 * e2)
			p["head"] = Vector3(6 * e2, 0, 10 * e2)
			p["jaw"] = 26.0 * e
			p["armL"] = Vector3(-34 * e, 0, 12 * e2)
			p["armR"] = Vector3(-20 * e, 0, 10 * e2)
			p["foreL"] = -34.0 * e
			p["foreR"] = -44.0 * e
			p["thighL"] = -28.0 * e
			p["thighR"] = -12.0 * e
			p["shinL"] = 36.0 * e
			p["shinR"] = 26.0 * e
			p["tail"] = Vector3(-6, 16 * e2, 0)
	return p


func _apply(p: Dictionary) -> void:
	var root: Node3D = skel.get_parent()
	root.position = Vector3(0, 0, 0)
	_turn("hips", p["hips"] + Vector3(0, 0, p["roll"]), Vector3(0, p["y"], p["z"]))
	_turn("spine", p["spine"])
	_turn("chest", p["chest"])
	_turn("neck", p["neck"])
	_turn("head", p["head"])
	_turn("jaw", Vector3(p["jaw"], 0, 0))
	_turn("tail1", p["tail"] * 0.55)
	_turn("tail2", p["tail"] * 0.45 + p["tail2"] * 0.4)
	_turn("tail3", p["tail2"] * 0.6)
	for s in ["L", "R"]:
		_turn("arm" + s, p["arm" + s])
		_turn("fore" + s, Vector3(p["fore" + s], 0, 0))
		_turn("paw" + s, Vector3(p["paw" + s], 0, 0))
		_turn("thigh" + s, Vector3(p["thigh" + s], 0, 0))
		_turn("shin" + s, Vector3(p["shin" + s], 0, 0))
		_turn("foot" + s, Vector3(p["foot" + s], 0, 0))


## Turns a bone about the body's own axes (degrees), whatever way the bone itself points.
func _turn(n: String, deg: Vector3, move := Vector3.ZERO) -> void:
	if not _q.has(n):
		return
	var r := Basis.from_euler(Vector3(deg_to_rad(deg.x), deg_to_rad(deg.y), deg_to_rad(deg.z)))
	var gp: Basis = _gp[n]
	var rest: Transform3D = _rest[n]
	skel.set_bone_pose_rotation(_q[n], (gp.inverse() * r * gp * rest.basis).get_rotation_quaternion())
	if move != Vector3.ZERO or n == "hips":
		skel.set_bone_pose_position(_q[n], rest.origin + gp.inverse() * move)
