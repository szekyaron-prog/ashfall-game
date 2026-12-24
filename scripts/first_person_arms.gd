class_name FirstPersonArms
extends Node3D
## First-person view of the hero's own arms and weapon. Put it under the player's Camera3D
## (camera near plane about 0.03). It loads the real hero body, hides the head, and drives the
## arms with IK so the hands sit in front of the camera: ready stance, breathing, walk sway,
## and swings that either connect or miss.
##
##   var arms := FirstPersonArms.new()
##   camera.add_child(arms)
##   arms.setup("human", "male", "", ["longsword"], skin, hair)   # cls "" = ragged prisoner clothes
##   arms.move_speed = velocity.length() / walk_speed            # 0 still .. 1 walking .. 2 running
##   arms.attack(hit)  # await arms.contact for the moment the blow lands (or whiffs)

signal contact(hit: bool)   ## the blade reaches the target (hit) or passes it (miss)
signal finished              ## the swing is over and the arms are back at ready

const WEAPON_KIND := {
	"longsword": "blade", "rapier": "thrust", "dagger": "thrust", "smallDagger": "thrust", "grace": "thrust", "crook": "staff",
	"battleaxe": "heavy", "scythe": "reap", "hallowedAxe": "blade", "shortstaff": "staff", "dualstaff": "staff",
	"greatstaff": "staff", "shortbow": "bow", "roundShield": "shield",
}

var hero: HeroModel
var move_speed := 0.0
var kind := "fists"          # blade / thrust / heavy / staff / bow / fists
var offhand := ""            # shield / thrust / ""
var _ik: _ArmIK
var _t := 0.0
var _walk := 0.0
var _swing := -1.0           # swing time, <0 when idle
var _swing_hit := true
var _contact_sent := false
var right_target := Node3D.new()
var left_target := Node3D.new()


func setup(anc: String, sex: String, cls: String, weapons: Array, skin := Color(0.8, 0.62, 0.5), hair := Color("#3a2418")) -> void:
	if hero:
		hero.queue_free()
	hero = HeroModel.new()
	add_child(hero)
	hero.set_body(anc, sex)
	hero.set_hair("")
	if hero.neck_node:   # right under the camera
		hero.neck_node.visible = false
	# the player starts as a prisoner: class outfits are only for show in character creation
	hero.set_class(cls if cls != "" else "ragged", weapons)
	hero.tint(skin, hair)
	# fingers wrapped round the grip come from the class stance; the IK overrides the arms
	var pose := "Pose_" + (cls if cls != "" and cls != "ragged" else _pose_for(weapons)).capitalize()
	if hero.player and hero.player.has_animation(pose):
		hero.player.play(pose, 0.0)
	kind = WEAPON_KIND.get(String(weapons[0]) if not weapons.is_empty() else "", "fists")
	offhand = ""
	if weapons.size() > 1:
		offhand = "shield" if String(weapons[1]) == "roundShield" else "thrust"
	add_child(right_target)
	add_child(left_target)
	_ik = _ArmIK.new()
	_ik.arms = self
	hero.skeleton.add_child(_ik)
	_ik.prepare(hero)
	# body faces +Z in the model: turn it to face the camera's -Z and put its eyes on the camera
	hero.rotation = Vector3(0, PI, 0)
	var eye_h := HeroModel._local_to_root(hero.skeleton, hero) * _ik.eye_rest
	hero.position = -(hero.basis * eye_h) + Vector3(0, 0, 0.07)
	_update_targets(0.0)


static func _pose_for(weapons: Array) -> String:
	var w := String(weapons[0]) if not weapons.is_empty() else ""
	match w:
		"dagger", "smallDagger", "grace": return "rogue"
		"rapier": return "bard"
		"battleaxe", "scythe": return "guardian"
		"greatstaff", "crook": return "wizard"
		"shortbow": return "ranger"
	return "warrior"


## Swing at whatever is in front of the camera. `hit` comes from the hidden dice roll.
func attack(hit: bool) -> void:
	_swing = 0.0
	_swing_hit = hit
	_contact_sent = false


func is_attacking() -> bool:
	return _swing >= 0.0


func _process(dt: float) -> void:
	if hero == null:
		return
	_t += dt
	_walk += dt * (1.6 + 0.9 * clampf(move_speed - 1.0, 0.0, 1.0)) * TAU * minf(move_speed, 1.0) if move_speed > 0.05 else 0.0
	if _swing >= 0.0:
		_swing += dt
	_update_targets(dt)


# ---------------------------------------------------------------- hand placement (camera space)
## In a fight: right hand position, weapon direction, palm-side direction. Everything stays in the
## lower right of the view, the fist in sight and the middle of the screen free.
const READY := {
	"blade": [Vector3(0.225, -0.185, -0.44), Vector3(0.10, 0.62, -0.78), Vector3(-1, 0, 0)],
	"thrust": [Vector3(0.19, -0.165, -0.40), Vector3(-0.04, 0.42, -1.0), Vector3(-1, 0, 0)],
	"heavy": [Vector3(0.20, -0.25, -0.38), Vector3(0.02, 0.78, -0.6), Vector3(-1, 0, 0)],
	"reap": [Vector3(0.25, -0.27, -0.42), Vector3(0.22, 0.85, -0.42), Vector3(-1, 0, 0)],
	"staff": [Vector3(0.25, -0.24, -0.42), Vector3(0.06, 1.0, -0.25), Vector3(-1, 0, 0)],
	"bow": [Vector3(-0.16, -0.19, -0.45), Vector3(-0.25, 1.0, 0.0), Vector3(1, 0, 0)],
	"fists": [Vector3(0.16, -0.18, -0.32), Vector3(0, 0.2, -1.0), Vector3(-1, 0, 0)],
}
## Walking about: lower still, the point ahead and out to the side.
const CARRY := {
	"blade": [Vector3(0.245, -0.21, -0.45), Vector3(0.20, 0.13, -1.0)],
	"thrust": [Vector3(0.215, -0.195, -0.42), Vector3(0.10, 0.12, -1.0)],
	"heavy": [Vector3(0.21, -0.29, -0.40), Vector3(-0.35, 0.42, -0.9)],
	"reap": [Vector3(0.24, -0.31, -0.42), Vector3(0.05, 0.62, -0.75)],
	"staff": [Vector3(0.27, -0.28, -0.42), Vector3(0.12, 1.0, -0.35)],
	"bow": [Vector3(-0.20, -0.26, -0.44), Vector3(-0.7, 0.75, -0.2)],
	"fists": [Vector3(0.18, -0.26, -0.34), Vector3(0, 0.1, -1.0)],
}
var guard := 1.0             # 0 carried low .. 1 ready to fight

func _update_targets(_dt: float) -> void:
	var r: Array = READY.get(kind, READY["fists"])
	var c: Array = CARRY.get(kind, CARRY["fists"])
	var pos: Vector3 = (c[0] as Vector3).lerp(r[0], guard)
	var wdir: Vector3 = (c[1] as Vector3).normalized().slerp((r[1] as Vector3).normalized(), guard)
	var side: Vector3 = r[2]
	# breathing and walk sway: the point of a carried weapon lags behind the hand
	var breathe := sin(_t * 1.6) * 0.006
	var ms := clampf(move_speed, 0.0, 2.0)
	var sway := Vector3(sin(_walk) * 0.018, -absf(cos(_walk)) * 0.016 + breathe, 0.0) * minf(ms, 1.4)
	pos += sway + Vector3(0, -0.03 * clampf(ms - 1.0, 0.0, 1.0), 0)
	wdir = (wdir + Vector3(-sway.x * 1.5, breathe * 2.0 - sway.y * 0.8, 0)).normalized()
	# swing curve
	if _swing >= 0.0:
		var out := _swing_pose(_swing, pos, wdir)
		pos = out[0]
		wdir = out[1]
	right_target.transform = Transform3D(_frame(wdir, side), pos)
	# off hand: guard up on the left, or on the haft for two-handed grips
	var lp := Vector3(-0.17, -0.21, -0.34) + Vector3(-sway.x, sway.y, 0)
	var lw := Vector3(0.1, 0.3, -1.0).normalized()
	var ls := Vector3(1, 0, 0)
	if kind in ["heavy", "reap"]:
		lp = pos + wdir * 0.22
		lw = wdir
		ls = side
	elif offhand == "shield":
		lp = Vector3(-0.19, -0.17, -0.38) + Vector3(-sway.x, sway.y, 0)
		lw = Vector3(0, 1, -0.2).normalized()
	elif offhand == "thrust":
		lp = Vector3(-0.16, -0.16, -0.34) + Vector3(-sway.x, sway.y, 0)
		lw = Vector3(0.2, 0.55, -1.0).normalized()
	left_target.transform = Transform3D(_frame(lw, ls), lp)


func _swing_pose(t: float, ready_pos: Vector3, ready_dir: Vector3) -> Array:
	# windup 0..0.28, strike 0.28..0.44, then stop (hit) or follow through (miss), recover by 0.95
	var wind_p := ready_pos + Vector3(0.08, 0.11, -0.03)
	var wind_d := Vector3(0.45, 0.8, 0.3).normalized()
	var strike_p := Vector3(-0.02, -0.12, -0.58)
	var strike_d := Vector3(-0.75, 0.15, -0.65).normalized()
	var miss_p := Vector3(-0.28, -0.34, -0.42)
	var miss_d := Vector3(-0.85, -0.45, 0.1).normalized()
	if kind == "thrust" or kind == "fists":
		wind_p = ready_pos + Vector3(0.03, 0.02, 0.10)
		wind_d = ready_dir
		strike_p = Vector3(0.04, -0.12, -0.68)
		strike_d = Vector3(-0.05, 0.05, -1.0).normalized()
		miss_p = Vector3(-0.06, -0.16, -0.74)
		miss_d = Vector3(-0.2, -0.05, -1.0).normalized()
	elif kind == "staff":
		wind_p = ready_pos + Vector3(0.0, 0.05, 0.08)
		strike_p = Vector3(0.06, -0.08, -0.62)
		strike_d = Vector3(-0.05, 0.85, -0.5).normalized()
		miss_p = strike_p
		miss_d = strike_d
	var ease := func(x: float) -> float: return x * x * (3.0 - 2.0 * x)
	if t < 0.28:
		var k: float = ease.call(t / 0.28)
		return [ready_pos.lerp(wind_p, k), ready_dir.slerp(wind_d, k)]
	if t < 0.44:
		var k: float = ease.call((t - 0.28) / 0.16)
		var arc := Vector3(0, sin(k * PI) * 0.06, 0)
		if k > 0.85 and not _contact_sent:
			_contact_sent = true
			contact.emit(_swing_hit)
		return [wind_p.lerp(strike_p, k) + arc, wind_d.slerp(strike_d, k)]
	var end_p := strike_p
	var end_d := strike_d
	var t2 := t
	if not _swing_hit:
		if t < 0.56:
			var k: float = ease.call((t - 0.44) / 0.12)
			return [strike_p.lerp(miss_p, k), strike_d.slerp(miss_d, k)]
		end_p = miss_p
		end_d = miss_d
		t2 = t - 0.12
	else:
		# the blow lands: a short jolt back
		if t < 0.52:
			var k := (t - 0.44) / 0.08
			return [strike_p + Vector3(0.02, 0.01, 0.03) * sin(k * PI), strike_d]
		t2 = t - 0.08
	var k: float = ease.call(clampf((t2 - 0.44) / 0.45, 0.0, 1.0))
	if k >= 1.0:
		_swing = -1.0
		finished.emit()
	return [end_p.lerp(ready_pos, k), end_d.slerp(ready_dir, k)]


static func _frame(w: Vector3, side: Vector3) -> Basis:
	var y := w.normalized()
	var x := (side - y * side.dot(y)).normalized()
	if x.length() < 0.1:
		x = Vector3(1, 0, 0)
	return Basis(x, y, x.cross(y))


# ---------------------------------------------------------------- arm IK on the hero skeleton
class _ArmIK extends SkeletonModifier3D:
	var arms: FirstPersonArms
	var eye_rest := Vector3(0, 1.65, 0.1)
	var b := {}
	var len_up := {}
	var len_lo := {}
	var grip := {}      # per side: [weapon axis in hand space, side axis in hand space]
	var fingers := []   # [right finger bone, matching left finger bone]

	func prepare(h: HeroModel) -> void:
		var s := h.skeleton
		for side in ["Right", "Left"]:
			for part in ["Shoulder", "Arm", "ForeArm", "Hand"]:
				b[side + part] = _find(s, side + part)
			b[side + "Mid"] = _find(s, side + "HandMiddle1")
			b[side + "Index"] = _find(s, side + "HandIndex1")
			b[side + "Pinky"] = _find(s, side + "HandPinky1")
		for i in s.get_bone_count():
			var n := s.get_bone_name(i)
			if "RightHand" in n and n != s.get_bone_name(b["RightHand"]):
				var l := s.find_bone(n.replace("RightHand", "LeftHand"))
				if l >= 0:
					fingers.append([i, l])
		for k in ["Head", "Neck", "Spine", "Spine1", "Spine2", "Hips"]:
			b[k] = _find(s, k)
		for side in ["Right", "Left"]:
			var a := s.get_bone_global_rest(b[side + "Arm"]).origin
			var f := s.get_bone_global_rest(b[side + "ForeArm"]).origin
			var hnd := s.get_bone_global_rest(b[side + "Hand"]).origin
			len_up[side] = a.distance_to(f)
			len_lo[side] = f.distance_to(hnd)
			grip[side] = _grip_axes(h, s, side)
		# eyes: centre of the eye meshes in the bind pose (falls back to above the head bone)
		var head := s.get_bone_global_rest(b["Head"]).origin
		eye_rest = head + Vector3(0, 0.095, 0.115) * clampf(head.y / 1.6, 0.4, 1.8)

	static func _find(s: Skeleton3D, suffix: String) -> int:
		for i in s.get_bone_count():
			var n := s.get_bone_name(i)
			if n == suffix or n.ends_with(":" + suffix) or n.ends_with("_" + suffix):
				return i
		return -1

	## Weapon axis (grip -> tip) and the hand's side axis, both in hand-bone space, so a target
	## frame "weapon direction + palm side" maps straight onto the hand.
	func _grip_axes(h: HeroModel, s: Skeleton3D, side: String) -> Array:
		var hand := s.get_bone_global_rest(b[side + "Hand"])
		var inv := hand.affine_inverse()
		var fingers: Vector3 = s.get_bone_global_rest(b[side + "Mid"]).origin - hand.origin if b[side + "Mid"] >= 0 else hand.basis.y
		var across: Vector3 = (s.get_bone_global_rest(b[side + "Index"]).origin - s.get_bone_global_rest(b[side + "Pinky"]).origin) if b[side + "Index"] >= 0 and b[side + "Pinky"] >= 0 else hand.basis.x
		# no weapon: the "weapon" is the line of the fist, i.e. the fingers
		var axis := fingers
		var best := 0.0
		if h.weapon_node:
			for holder in h.weapon_node.get_children():
				var mine := (side == "Right") == (holder.name == "Weapon_0")
				if not mine:
					continue
				for mi in holder.find_children("*", "MeshInstance3D", true, false):
					var m := (mi as MeshInstance3D).mesh
					if m == null:
						continue
					var verts: PackedVector3Array = m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
					for i in range(0, verts.size(), 7):
						var d: Vector3 = verts[i] - hand.origin
						if d.length() > best:
							best = d.length()
							axis = d
		return [(inv.basis * axis).normalized(), (inv.basis * across).normalized(), best > 0.0]

	func _process_modification_with_delta(_delta: float) -> void:
		var s := get_skeleton()
		if s == null or arms == null:
			return
		# hide the head (and the hair/beard bound to it) from the inside view
		if b["Head"] >= 0:
			s.set_bone_pose_scale(b["Head"], Vector3.ONE * 0.001)
		for k in ["Hips", "Spine", "Spine1", "Spine2", "Neck"]:
			if b[k] >= 0:
				s.set_bone_pose_rotation(b[k], s.get_bone_rest(b[k]).basis.get_rotation_quaternion())
		if b["Hips"] >= 0:
			s.set_bone_pose_position(b["Hips"], s.get_bone_rest(b["Hips"]).origin)
		if arms.kind in ["heavy", "reap"]:
			for pair in fingers:
				var q := s.get_bone_pose_rotation(pair[0])
				s.set_bone_pose_rotation(pair[1], Quaternion(q.x, -q.y, -q.z, q.w))
		var to_skel := s.global_transform.affine_inverse()
		_solve(s, "Right", to_skel * arms.right_target.global_transform)
		_solve(s, "Left", to_skel * arms.left_target.global_transform)

	func _solve(s: Skeleton3D, side: String, target: Transform3D) -> void:
		var up: int = b[side + "Arm"]
		var lo: int = b[side + "ForeArm"]
		var hd: int = b[side + "Hand"]
		if up < 0 or lo < 0 or hd < 0:
			return
		var a: float = len_up[side]
		var c: float = len_lo[side]
		var gs := s.get_bone_global_pose(up)
		var sh := gs.origin
		# the target frame says where the grip goes; the wrist sits a little behind it
		var g: Array = grip[side]
		var hand_basis := target.basis * Basis(_hand_frame(g[0], g[1])).inverse()
		var wrist := target.origin - hand_basis * (Vector3(0, 0.07, 0) if g[2] else Vector3.ZERO)
		var to_t := wrist - sh
		var dist := clampf(to_t.length(), 0.05, (a + c) * 0.999)
		var dir := to_t.normalized()
		# elbow: down and out
		var out := -1.0 if side == "Left" else 1.0
		var pole := Vector3(0.9 * out * -1.0, -1.0, -0.4).normalized()  # model space faces +Z, so its right is -X
		var cos_a := clampf((a * a + dist * dist - c * c) / (2.0 * a * dist), -1.0, 1.0)
		var bend := pole - dir * pole.dot(dir)
		if bend.length() < 0.001:
			bend = Vector3(0, -1, 0)
		bend = bend.normalized()
		var elbow := sh + dir * (a * cos_a) + bend * (a * sqrt(1.0 - cos_a * cos_a))
		_aim(s, up, lo, elbow)
		_aim(s, lo, hd, sh + dir * dist)
		var gh := s.get_bone_global_pose(hd)
		s.set_bone_global_pose(hd, Transform3D(hand_basis.orthonormalized(), gh.origin))

	static func _hand_frame(w: Vector3, side: Vector3) -> Basis:
		return FirstPersonArms._frame(w, side)

	## rotate bone `i` (global) so its child `ci` lands on `goal`
	static func _aim(s: Skeleton3D, i: int, ci: int, goal: Vector3) -> void:
		var gp := s.get_bone_global_pose(i)
		var cur := (s.get_bone_global_pose(ci).origin - gp.origin).normalized()
		var want := (goal - gp.origin).normalized()
		if cur.dot(want) > 0.99999:
			return
		var q := Quaternion(cur, want)
		s.set_bone_global_pose(i, Transform3D(Basis(q) * gp.basis, gp.origin))
