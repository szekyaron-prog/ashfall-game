class_name Actor
extends Node3D
## Someone standing in the world: a HeroModel (the same models as character creation) with the
## procedural acting layer, simple movement and ready-made behaviours (jeering, choking, dying).

const CM = preload("res://scripts/character.gd")

var hero: HeroModel
var layer: PoseLayer
var facing := 0.0
var mode := ""
var mode_t := 0.0
var speed_mul := 1.0
var rnd := randf()
var face_goal := {}
var _walk_to = null
var _walk_speed := 1.4
var ground := Callable()  # func(x, z) -> y
var post := ""            # the pose of someone with a place of their own, and how they shout from it
var shout := ""
var sipping := false
var stance = "stand"      # the pose they were last put in, which a mood (acting.gd) goes back to
var acting := ""          # the mood they are in now
var _prop: Node3D
var _own_face := {}       # their face as it is when they feel nothing
var _cup: BoneAttachment3D
var busy_l := false       # the left hand is holding on to something
var fall_to = null        # where someone sitting or hanging ends up when their legs go


## c: the same dictionary character creation makes. weapons: ids, [] for empty hands, null for the class's own.
static func create(c: Dictionary, weapons = null) -> Actor:
	var a := Actor.new()
	a._c = c
	a._weapons = weapons
	return a


## A person who is not the player.
static func person(sex: String, cls: String, weapons: Array = [], look: Dictionary = {}) -> Actor:
	var c := {"ancestry": "human", "body": sex, "cls": cls, "skin": CM.SKIN_TONES["default"][1], "hair": CM.HAIR_COLORS[1], "hairStyle": "", "face": {}}
	c.merge(look, true)
	var a := create(c, weapons)
	a._at_ease = true
	return a


var _c := {}
var _weapons = null
var _at_ease := false


func _ready() -> void:
	hero = HeroModel.new()
	hero.at_ease = _at_ease
	hero.who = rnd
	add_child(hero)
	dress(_c, _weapons)


func dress(c: Dictionary, weapons = null) -> void:
	_c = c
	var k = Game.by_id(Game.data["CLASSES"], c["cls"]) if c.get("cls") else null
	hero.dress_as(c, weapons if weapons != null else (k["weapons"] if k else []), c.get("outfit", ""))
	if hero.skeleton == null:
		return
	layer = PoseLayer.new()
	hero.skeleton.add_child(layer)
	if hero.player:
		hero.player.seek(rnd * 2.0)
		hero.player.speed_scale = 0.9 + rnd * 0.2


func pose(p, time: float = 0.5) -> void:
	if layer:
		stance = p
		acting = ""
		sipping = p is String and p == "drink"
		_show_cup(sipping)
		layer.to("cup" if sipping else p, time)


## A wooden cup in the right hand, upright while they hold it before them.
func _show_cup(on: bool) -> void:
	if _cup == null:
		if not on or hero.skeleton == null:
			return
		_cup = BoneAttachment3D.new()
		hero.skeleton.add_child(_cup)
		_cup.bone_name = "mixamorig_RightHand"
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rim := [[0.0, 0.0], [0.031, 0.0], [0.035, 0.03], [0.038, 0.092], [0.033, 0.094], [0.029, 0.02], [0.0, 0.018]]   # radius, height
		for i in rim.size() - 1:
			for j in 14:
				var q := []
				for e in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
					var a: float = TAU * e[1] / 14.0
					q.append(Vector3(rim[e[0]][0] * cos(a), rim[e[0]][1], rim[e[0]][0] * sin(a)))
				for e in [0, 1, 2, 0, 2, 3]:
					st.add_vertex(q[e])
		st.generate_normals()
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.13, 0.085, 0.055)
		m.roughness = 0.85
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		st.set_material(m)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		_cup.add_child(mi)
		var c: Dictionary = PoseLayer.POSES["cup"]
		var y: Vector3 = (c["point_r"] as Vector3).normalized()
		var z: Vector3 = (c["palm_r"] as Vector3)
		z = (z - y * z.dot(y)).normalized()
		var up := Basis(y.cross(z), y, z).inverse() * Vector3.UP
		var side := up.cross(Vector3(0, 1, 0)).normalized()
		mi.basis = Basis(side, up, side.cross(up))
		mi.position = Vector3(0, 0.088, 0.047) - up * 0.045
	_cup.visible = on


## Every now and then the cup goes to the mouth.
func _sip(p: Dictionary, t: float) -> void:
	if not sipping:
		return
	var at := fmod(t + rnd * 11.0, 11.0 + rnd * 4.0)
	var w := smoothstep(0.0, 1.1, at) * (1.0 - smoothstep(2.6, 3.8, at))
	var d: Dictionary = PoseLayer.POSES["drink"]
	for key in ["head", "hand_r", "elbow_r", "point_r", "palm_r"]:
		p[key] = (p[key] as Vector3).lerp(d[key], w)


func anim(label: String) -> void:
	if hero.current_anim != label or label in ["Attack", "Cast"]:
		hero.play(label)


func expression(goal: Dictionary) -> void:
	face_goal = goal


## What the face shows: joy, sadness, anger, fear, surprise, disgust, contempt, flirty, brave,
## smirk or calm, from 0 to 1.
## Heads with shapes called Mood_Joy, Mood_Anger and so on use those; the others move what they have.
func feel(emotion: String, k: float = 1.0) -> void:
	var head := meta_head()
	if head:
		head.call("feel", emotion if k > 0.0 else "", k)
		return
	var goal := {}
	for e in Acting.FACE:
		goal["Mood_" + e.capitalize()] = k if e == emotion else 0.0
	goal["Mood_Calm"] = 1.0 if emotion == "calm" else 0.0
	if not hero.face_meshes.any(func(m): return m.find_blend_shape_by_name("Mood_Joy") >= 0):
		goal.clear()
		for e in Acting.FACE:
			for key in Acting.FACE[e]:
				if not _own_face.has(key):
					_own_face[key] = _shape(key)
				goal[key] = _own_face[key]
		for key in Acting.FACE.get(emotion, {}):
			goal[key] = clampf(_own_face[key] + Acting.FACE[emotion][key] * k, -1.0, 1.4)
	expression(goal)


## The MetaHuman face, if this body wears one. It moves lips, eyes and brows by itself and is only told
## what the person feels and what they look at.
func meta_head() -> Node:
	return hero.find_child("MetaHead", true, false) if hero else null


func _shape(key: String) -> float:
	for m in hero.face_meshes:
		var i: int = m.find_blend_shape_by_name(key)
		if i >= 0:
			return m.get_blend_shape_value(i)
	return 0.0


## Something small in the right hand: "bread", "bowl", "stone", or "" to put it away.
func hold(what: String) -> void:
	if is_instance_valid(_prop):
		_prop.queue_free()
	_prop = null
	if what == "" or hero.skeleton == null:
		return
	var at := BoneAttachment3D.new()
	hero.skeleton.add_child(at)
	at.bone_name = "mixamorig_RightHand"
	var mi := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.05
	ball.height = 0.1
	ball.radial_segments = 18
	ball.rings = 9
	var m := StandardMaterial3D.new()
	m.roughness = 0.95
	match what:
		"bread":
			m.albedo_color = Color(0.3, 0.185, 0.09)
			mi.scale = Vector3(0.85, 1.25, 0.6)
		"stone":
			m.albedo_color = Color(0.17, 0.165, 0.16)
			mi.scale = Vector3(0.9, 1.15, 0.8)
		"bowl":
			ball.is_hemisphere = true
			ball.radius = 0.075
			ball.height = 0.07
			m.albedo_color = Color(0.14, 0.09, 0.055)
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.mesh = ball
	mi.material_override = m
	mi.position = Vector3(0, 0.088, 0.047)
	at.add_child(mi)
	_prop = at


func set_weapons(ids: Array) -> void:
	hero.set_class(hero.cls, ids)


## Head position in world space (for cameras and eye lines).
func head() -> Vector3:
	if hero == null or hero.skeleton == null:
		return global_position + Vector3(0, 1.6, 0)
	var i := hero.skeleton.find_bone("mixamorig_Head")
	return hero.skeleton.global_transform * (hero.skeleton.get_bone_global_pose(i) * Vector3(0, 0.08, 0))


func bone_point(n: String) -> Vector3:
	var i := hero.skeleton.find_bone("mixamorig_" + n)
	return hero.skeleton.global_transform * hero.skeleton.get_bone_global_pose(i).origin


func look(at: Vector3) -> void:
	facing = atan2(at.x - global_position.x, at.z - global_position.z)


func snap(pos: Vector3, yaw: float) -> void:
	position = pos
	facing = yaw
	rotation.y = yaw


func walk_to(p: Vector3, speed: float = 1.4) -> void:
	_walk_to = p
	_walk_speed = speed


func walking() -> bool:
	return _walk_to != null


## Behaviours: "" idle, "jeer", "talk", "choke", "tremble", "breathe".
func behave(m: String) -> void:
	mode = m
	mode_t = 0.0
	if layer == null:
		return
	match m:
		"jeer":
			pose(shout if shout != "" else ("jeer_two" if rnd > 0.7 else "jeer"), 0.5)
			layer.overlay = func(p, t):
				var beat: float = t * (5.0 + rnd * 2.4) + rnd * 9.0
				p["hand_r"] = p["hand_r"] + Vector3(0.05 * sin(beat * 0.5), 0.13 * sin(beat), 0.06 * cos(beat))
				if not busy_l:
					p["hand_l"] = p["hand_l"] + Vector3(0, 0.12 * sin(beat + 0.6), 0.05 * cos(beat))
				p["spine"] = p["spine"] + Vector3(5.0 * sin(beat), 5.0 * sin(beat * 0.5), 0)
				p["head"] = p["head"] + Vector3(-7.0 * sin(beat), 9.0 * sin(beat * 0.37), 0)
		"talk":
			layer.overlay = func(p, t):
				p["head"] = p["head"] + Vector3(3.0 * sin(t * 2.7), 5.0 * sin(t * 1.3), 2.0 * sin(t * 1.9))
				p["hand_r"] = p["hand_r"] + Vector3(0.03 * sin(t * 1.7), 0.05 * sin(t * 2.3), 0.04 * sin(t * 1.1))
				p["hand_l"] = p["hand_l"] + Vector3(0.03 * sin(t * 1.5 + 1), 0.04 * sin(t * 2.0 + 2), 0.03 * sin(t * 1.2))
		"haul":
			layer.overlay = func(p, t):
				var pull: float = smoothstep(-0.4, 0.9, sin(t * 1.9 + rnd * 6.0))
				p["rot"] = p["rot"] + Vector3(-7.0 * pull, 0, 0)
				p["hips"] = p["hips"] + Vector3(0, -0.05 * pull, -0.05 * pull)
				p["hand_l"] = p["hand_l"] + Vector3(0, 0.1 - 0.2 * pull, 0.05 - 0.12 * pull)
				p["hand_r"] = p["hand_r"] + Vector3(0, 0.1 - 0.2 * pull, 0.05 - 0.12 * pull)
		"choke":
			layer.overlay = func(p, t):
				var j: float = sin(t * 9.0 + rnd * 9.0)
				var heave: float = maxf(0.0, sin(t * 4.1 + rnd * 5.0)) ** 3
				p["spine"] = p["spine"] + Vector3(11.0 * heave, 9.0 * sin(t * 3.3 + rnd), 6.0 * j)
				p["head"] = p["head"] + Vector3(-14.0 * heave, 17.0 * sin(t * 5.2 + rnd * 4.0), 8.0 * j)
				p["hips"] = p["hips"] + Vector3(0.03 * j, -0.04 * heave, 0.03 * sin(t * 3.0))
				p["hand_l"] = p["hand_l"] + Vector3(0.02 * j, 0.03 * sin(t * 13.0), 0.02 * heave)
				p["hand_r"] = p["hand_r"] + Vector3(0.02 * sin(t * 12.0), 0.03 * j, 0.02 * heave)
		"tremble":
			layer.overlay = func(p, t):
				var br: float = sin(t * 3.4)
				p["shake"] = maxf(p["shake"], 0.55)
				p["spine"] = p["spine"] + Vector3(3.5 * br, 0, 0)
				p["head"] = p["head"] + Vector3(-5.0 * br, 15.0 * sin(t * 0.9) * sin(t * 0.37), 0)
		"breathe":
			layer.overlay = func(p, t):
				var br: float = sin(t * 1.6 + rnd * 6.0)
				p["spine"] = p["spine"] + Vector3(1.0 * br, 0, 0)
				p["head"] = p["head"] + Vector3(-0.8 * br, 0, 0)
				_sip(p, t)
		_:
			layer.overlay = Callable()


## Collapse: clutching the throat, to the knees, onto the side, still.
func choke_out(delay: float) -> void:
	await _wait(delay)
	expression({"Eyes_Large": 1.0, "Mouth_Wide": 0.8})
	behave("choke")
	pose("choke", 0.35)
	if fall_to != null:
		_drop_to(fall_to)
	Sfx.play_at("choke%d" % (1 + int(rnd * 2.99)), self, 0.0, 0.85 + rnd * 0.3)
	await _wait(2.6 + rnd * 1.2)
	pose("choke_kneel", 0.55)
	Sfx.play_at("body_fall", self, -9.0, 1.2)
	await _wait(1.9 + rnd * 1.4)
	pose("dead_side", 0.75)
	await _wait(0.55)
	Sfx.play_at("body_fall", self, -3.0, 0.9 + rnd * 0.2)
	behave("")
	expression({"Eyes_Large": 0.4})
	if hero.player:
		hero.player.speed_scale = 0.0


## Down off a crate or out of the rigging, onto the deck.
func _drop_to(p: Vector3) -> void:
	var from := position
	var secs := 0.3 + 0.35 * sqrt(maxf(0.0, from.y - p.y))
	var t := 0.0
	while t < secs:
		await ticked
		t += get_process_delta_time()
		var e := minf(1.0, t / secs)
		position = Vector3(lerpf(from.x, p.x, e), lerpf(from.y, p.y, e * e), lerpf(from.z, p.z, e))
	if from.y - p.y > 0.4:
		Sfx.play_at("body_fall", self, -2.0, 0.8)
		pose("choke_kneel", 0.12)


## Lets go of the weapon: it falls beside them and stays there. parent: what the deck is built on.
func let_go(parent: Node3D, floor_y: float = 0.0) -> void:
	if hero == null or hero.weapon_node == null or layer == null or not layer.hand_xf.has("Right"):
		return
	var hand: Transform3D = parent.global_transform.affine_inverse() * hero.skeleton.global_transform * (layer.hand_xf["Right"] as Transform3D)
	var bone := hero.skeleton.find_bone("mixamorig_RightHand")
	for m in HeroModel._all(hero.weapon_node, "MeshInstance3D"):
		var mi := m as MeshInstance3D
		var bind := hero.skeleton.get_bone_global_rest(bone).affine_inverse()
		if mi.skin:
			for i in mi.skin.get_bind_count():
				if String(mi.skin.get_bind_name(i)).ends_with("RightHand"):
					bind = mi.skin.get_bind_pose(i)
		var one := MeshInstance3D.new()
		one.mesh = mi.mesh
		one.material_override = mi.material_override
		for i in mi.mesh.get_surface_count():
			one.set_surface_override_material(i, mi.get_surface_override_material(i))
		one.transform = bind
		var holder := Node3D.new()   # its origin is the grip, its axes those of the hand
		holder.add_child(one)
		parent.add_child(holder)
		holder.transform = hand.orthonormalized() if hero.scale.x < 1.01 else hand
		_fall(holder, floor_y + 0.035)
	set_weapons([])


func _fall(n: Node3D, y: float) -> void:
	var from := n.transform
	var sc := from.basis.get_scale()
	var axis := (from.basis * PoseLayer.HAFT_DIR).normalized()
	var flat := Vector3(axis.x, 0, axis.z)
	flat = flat.normalized() if flat.length() > 0.2 else Vector3(cos(rnd * TAU), 0, sin(rnd * TAU))
	var side := Vector3.UP.cross(flat)
	# lie flat: the handle along the deck, the edge sideways
	var lx := (Vector3.UP - PoseLayer.HAFT_DIR.normalized() * PoseLayer.HAFT_DIR.normalized().y).normalized()
	var la := PoseLayer.HAFT_DIR.normalized()
	var goal := Basis(side, flat, side.cross(flat)) * Basis(lx, la, lx.cross(la)).inverse()
	var at := Vector3(from.origin.x + side.x * 0.25, y, from.origin.z + side.z * 0.25) - goal * (PoseLayer.HAFT_AT * sc)
	at.y = y - (goal * (PoseLayer.HAFT_AT * sc)).y
	var secs := sqrt(maxf(0.05, 2.0 * (from.origin.y - y) / 9.8))
	var q0 := from.basis.get_rotation_quaternion()
	var t := 0.0
	while t < secs:
		await ticked
		t += get_process_delta_time()
		var e := minf(1.0, t / secs)
		n.transform = Transform3D(Basis(q0.slerp(goal.get_rotation_quaternion(), e)).scaled(sc), Vector3(lerpf(from.origin.x, at.x, e), lerpf(from.origin.y, at.y, e * e), lerpf(from.origin.z, at.z, e)))
	Sfx.play_at("chain", n, -7.0, 1.1 + rnd * 0.4)


signal ticked


func _wait(t: float) -> void:
	var left := t
	while left > 0.0:
		await ticked
		left -= get_process_delta_time()


func _process(dt: float) -> void:
	ticked.emit()
	mode_t += dt
	if _walk_to != null:
		var g: Vector3 = _walk_to
		var flat := Vector3(g.x - position.x, 0, g.z - position.z)
		if flat.length() < _walk_speed * dt + 0.03:
			_walk_to = null
			anim("Idle")
		else:
			var d := flat.normalized()
			facing = atan2(d.x, d.z)
			position += d * _walk_speed * dt
			if ground.is_valid():
				position.y = ground.call(position.x, position.z)
			anim("Run" if _walk_speed > 2.6 else "Walk")
	rotation.y = lerp_angle(rotation.y, facing, minf(1.0, dt * 9.0))
	for key in face_goal:
		for mi in hero.face_meshes:
			var i: int = mi.find_blend_shape_by_name(key)
			if i >= 0:
				mi.set_blend_shape_value(i, lerpf(mi.get_blend_shape_value(i), face_goal[key], minf(1.0, dt * 5.0)))
