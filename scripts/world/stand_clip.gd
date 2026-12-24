class_name StandClip
extends RefCounted
## A person at rest: upright on straight legs, the weight on one of them, arms hanging, breathing.
## Built from the body's own rest pose, so it fits every rig, and a little different for everyone.

const LENGTH := 9.0
const KEYS := 18
const P := "mixamorig_"


## path: the skeleton as the animation player sees it. who: 0..1, how this person stands.
static func build(s: Skeleton3D, path: String, who: float) -> Animation:
	var b := {}
	for n in ["Hips", "Spine", "Spine1", "Spine2", "Neck", "Head", "LeftArm", "LeftForeArm", "LeftHand", "RightArm", "RightForeArm", "RightHand",
			"LeftUpLeg", "LeftLeg", "LeftFoot", "RightUpLeg", "RightLeg", "RightFoot"]:
		b[n] = s.find_bone(P + n)
		if b[n] < 0:
			return null
	var before: Array[Transform3D] = []
	for i in s.get_bone_count():
		before.append(s.get_bone_pose(i))
	var used := b.values()
	for side in ["Left", "Right"]:
		used.append(s.find_bone(P + side + "Shoulder"))
		used.append(s.find_bone(P + side + "ToeBase"))
		for f in ["Thumb", "Index", "Middle", "Ring", "Pinky"]:
			for j in 3:
				used.append(s.find_bone("%s%sHand%s%d" % [P, side, f, j + 1]))
	used = used.filter(func(i): return i >= 0)
	var a := Animation.new()
	a.length = LENGTH
	a.loop_mode = Animation.LOOP_LINEAR
	var tracks := {}
	for i in used:
		tracks[i] = a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(tracks[i], NodePath("%s:%s" % [path, s.get_bone_name(i)]))
	var hip_t := a.add_track(Animation.TYPE_POSITION_3D)
	a.track_set_path(hip_t, NodePath("%s:%s" % [path, s.get_bone_name(b["Hips"])]))
	for key in KEYS + 1:
		var t := LENGTH * key / KEYS
		s.reset_bone_poses()
		_pose(s, b, TAU * key / KEYS, who)
		for i in used:
			a.rotation_track_insert_key(tracks[i], t, s.get_bone_pose_rotation(i))
		a.position_track_insert_key(hip_t, t, s.get_bone_pose_position(b["Hips"]) / s.motion_scale)
	for i in before.size():
		s.set_bone_pose(i, before[i])
	return a


static func _pose(s: Skeleton3D, b: Dictionary, u: float, who: float) -> void:
	var k := s.get_bone_global_rest(b["Hips"]).origin.y / 1.027
	var lean := 1.0 if fmod(who * 7.3, 1.0) > 0.5 else -1.0   # +1: the weight is on the left leg
	var vary := fmod(who * 13.7, 1.0)
	var breath := sin(u * 3.0)
	var sway := sin(u) * 0.7 + sin(u * 2.0 + who * 9.0) * 0.3
	var spots := {}
	for side in ["Left", "Right"]:
		spots[side] = s.get_bone_global_rest(b[side + "Foot"])
	# hips over the standing leg, the free side a little lower
	var g := s.get_bone_global_pose(b["Hips"])
	g.origin += Vector3(lean * (0.022 + 0.012 * vary) + 0.006 * sway, -0.002, 0.004 * sin(u + 1.0)) * k
	g.basis = Basis.from_euler(Vector3(0, deg_to_rad(-lean * 2.5), deg_to_rad(lean * (2.2 + vary)))) * g.basis
	s.set_bone_global_pose(b["Hips"], g)
	# the back straightens it out again and breathes
	for n in ["Spine", "Spine1", "Spine2"]:
		PoseLayer._turn(s, b[n], Vector3(-0.35 * breath, lean * 0.9 + 0.3 * sway, -lean * (0.95 + 0.4 * vary)), Basis.IDENTITY)
	PoseLayer._turn(s, b["Neck"], Vector3(0.5 * breath, 0.8 * sway, lean * 0.5), Basis.IDENTITY)
	PoseLayer._turn(s, b["Head"], Vector3(1.0 + 0.8 * vary, 2.0 * sway, lean * 0.6), Basis.IDENTITY)
	for side in ["Left", "Right"]:
		var m := 1.0 if side == "Left" else -1.0
		var free := m != lean
		# feet flat, where they stand in the rest pose but closer together, the free one a little forward
		var foot: Transform3D = spots[side]
		foot.origin.x *= 0.78
		if free:
			foot.origin += Vector3(m * 0.02, 0, 0.05 + 0.03 * vary) * k
		PoseLayer._ik(s, b[side + "UpLeg"], b[side + "Leg"], b[side + "Foot"], foot.origin, Vector3(m * 0.2, 0, 1), 1.0)
		foot.basis = Basis(Vector3.UP, deg_to_rad(m * (9.0 if free else 3.0))) * foot.basis
		s.set_bone_global_pose(b[side + "Foot"], foot)
		# arms hang, elbows soft
		var out := deg_to_rad(15.0 + 3.0 * vary + 0.5 * breath)
		var up := s.get_bone_global_pose(b[side + "Arm"]).origin
		var lo := s.get_bone_global_pose(b[side + "ForeArm"]).origin
		PoseLayer._aim(s, b[side + "Arm"], lo - up, Vector3(m * sin(out), -cos(out), -0.05 + 0.02 * sway))
		lo = s.get_bone_global_pose(b[side + "ForeArm"]).origin
		var hand := s.get_bone_global_pose(b[side + "Hand"]).origin
		PoseLayer._aim(s, b[side + "ForeArm"], hand - lo, Vector3(m * 0.06, -0.96, 0.24 + (0.06 if free else 0.0) + 0.015 * sway))
		var h := s.get_bone_global_pose(b[side + "Hand"])
		PoseLayer._aim(s, b[side + "Hand"], h.basis.y, Vector3(m * 0.02, -0.98, 0.2))
		var fingers := {"Index": 0.22, "Middle": 0.32, "Ring": 0.4, "Pinky": 0.46, "Thumb": 0.12}
		for f in fingers:
			for j in 3:
				var i := s.find_bone("%s%sHand%s%d" % [P, side, f, j + 1])
				if i >= 0:
					s.set_bone_pose_rotation(i, s.get_bone_rest(i).basis.get_rotation_quaternion() * Quaternion(Vector3.RIGHT, float(fingers[f]) * [1.0, 1.25, 0.8][j]))
