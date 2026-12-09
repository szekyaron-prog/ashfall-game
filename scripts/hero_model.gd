class_name HeroModel
extends Node3D
## The real (Blender-made) hero: body type, swappable hair, face shape keys,
## skin and hair tint, and animations with the hair sway layered on top.
## Models live in res://assets/characters/ (see README there).

const DIR := "res://assets/characters"
const ANIM_ALIASES := {
	"Idle": ["idle"], "Walk": ["walk"], "Run": ["run"],
	"Attack": ["melee", "attack", "slash", "swing"], "Cast": ["cast", "spell"],
}

static var _catalog := {}  # built once: {"bodies": {"female": path, "male": path}, "hair": {"female": {name: path}, "male": {...}}}

var body_type := ""
var body: Node3D
var skeleton: Skeleton3D
var player: AnimationPlayer
var tree: AnimationTree
var hair_node: Node3D
var hair_name := ""
var face_meshes: Array[MeshInstance3D] = []
var skin_mats: Array[StandardMaterial3D] = []
var hair_mats: Array[StandardMaterial3D] = []
var skin_base: Array[Color] = []
var hair_base: Array[Color] = []
var current_anim := ""
var action_end := 0.0
var height := 1.8


static func catalog() -> Dictionary:
	if not _catalog.is_empty():
		return _catalog
	var bodies := {}
	var hair := {"female": {}, "male": {}, "any": {}}
	if DirAccess.dir_exists_absolute(DIR) or ResourceLoader.exists(DIR):
		_scan(DIR, bodies, hair)
	_catalog = {"bodies": bodies, "hair": hair}
	return _catalog


static func _scan(dir: String, bodies: Dictionary, hair: Dictionary) -> void:
	for f in ResourceLoader.list_directory(dir):
		var path: String = dir.path_join(f)
		if f.ends_with("/"):
			_scan(path.trim_suffix("/"), bodies, hair)
			continue
		if not f.get_extension().to_lower() in ["glb", "gltf"]:
			continue
		var low: String = f.get_basename().to_lower()
		var sex := "female" if "female" in low or "woman" in low else ("male" if "male" in low or "man" in low else "any")
		if "hair" in low:
			var nm: String = f.get_basename()
			for cut in ["Hair_", "hair_", "Female_", "Male_", "female_", "male_", "_Female", "_Male", "_female", "_male"]:
				nm = nm.replace(cut, "")
			nm = nm.replace("_", " ").strip_edges().capitalize()
			hair[sex][nm] = path
		elif sex != "any":
			bodies[sex] = path


static func available() -> bool:
	return not catalog()["bodies"].is_empty()


static func body_types() -> Array:
	var b: Array = catalog()["bodies"].keys()
	b.sort()
	return b


static func hair_styles(sex: String) -> Array:
	var c: Dictionary = catalog()["hair"]
	var out: Array = c.get(sex, {}).keys() + c["any"].keys()
	return out


# ---------------- building ----------------
func set_body(sex: String) -> void:
	if sex == body_type and body:
		return
	if body:
		body.queue_free()
		body = null
	hair_node = null
	hair_name = ""
	body_type = sex
	var path: String = catalog()["bodies"].get(sex, "")
	if path == "":
		return
	body = (load(path) as PackedScene).instantiate()
	add_child(body)
	skeleton = _find(body, "Skeleton3D")
	player = _find(body, "AnimationPlayer")
	face_meshes.clear()
	skin_mats.clear()
	skin_base.clear()
	_collect_body(body)
	var aabb := _aabb(body)
	height = maxf(0.5, aabb.end.y)
	_setup_tree()
	play(current_anim if current_anim != "" else "Idle")


func set_hair(style: String) -> void:
	if style == hair_name and hair_node:
		return
	if hair_node:
		hair_node.queue_free()
		hair_node = null
	hair_mats.clear()
	hair_base.clear()
	hair_name = style
	var c: Dictionary = catalog()["hair"]
	var path: String = c.get(body_type, {}).get(style, c["any"].get(style, ""))
	if path == "" or skeleton == null:
		return
	var scene: Node3D = (load(path) as PackedScene).instantiate()
	# move the hair meshes onto the character's skeleton so they follow the head and the sway bones
	hair_node = Node3D.new()
	hair_node.name = "Hair"
	skeleton.add_child(hair_node)
	for mi in _all(scene, "MeshInstance3D"):
		var m := mi as MeshInstance3D
		var copy := m.duplicate() as MeshInstance3D
		copy.transform = Transform3D.IDENTITY
		hair_node.add_child(copy)
		if m.skin:
			copy.skeleton = copy.get_path_to(skeleton)
		else:
			# unskinned hair: pin it to the head bone
			var att := BoneAttachment3D.new()
			skeleton.add_child(att)
			att.bone_name = _head_bone()
			copy.reparent(att, false)
			copy.global_transform = m.global_transform
		for s in (copy.mesh.get_surface_count() if copy.mesh else 0):
			var src := copy.get_active_material(s)
			if src == null or not "hair" in src.resource_name.to_lower():
				continue
			var mat := _tintable(copy, s)
			if mat:
				hair_mats.append(mat)
				hair_base.append(mat.albedo_color)
	scene.queue_free()
	_setup_tree()


func tint(skin: Color, hair: Color) -> void:
	for i in skin_mats.size():
		skin_mats[i].albedo_color = skin_base[i] * _tone(skin)
	for i in hair_mats.size():
		hair_mats[i].albedo_color = hair_base[i] * Color(hair.r * 2.4, hair.g * 2.4, hair.b * 2.4).clamp(Color(0.04, 0.04, 0.04), Color(2.2, 2.2, 2.2))


static func _tone(c: Color) -> Color:
	# normalize so a mid tone keeps the painted texture as is
	var ref := Color(0.85, 0.655, 0.498)  # the default skin swatch keeps the painted texture as is
	return Color(c.r / ref.r, c.g / ref.g, c.b / ref.b).clamp(Color(0.05, 0.05, 0.05), Color(1.6, 1.6, 1.6))


# ---------------- face ----------------
func face_keys() -> Array:
	var names := []
	for mi in face_meshes:
		var am := mi.mesh as ArrayMesh
		if am == null:
			continue
		for i in am.get_blend_shape_count():
			var n := am.get_blend_shape_name(i)
			if not n in names and n.to_lower() != "basis":
				names.append(n)
	return names


func set_face(key: String, v: float) -> void:
	for mi in face_meshes:
		var i := mi.find_blend_shape_by_name(key)
		if i >= 0:
			mi.set_blend_shape_value(i, v)


# ---------------- animation ----------------
func anim_list() -> Array:
	var out := []
	if player == null:
		return out
	for label in ANIM_ALIASES:
		if _resolve(label) != "":
			out.append(label)
	return out


func _resolve(label: String) -> String:
	if player == null:
		return ""
	for a in player.get_animation_list():
		var low := String(a).to_lower()
		if "sway" in low:
			continue
		for alias in ANIM_ALIASES.get(label, [label.to_lower()]):
			if alias in low:
				return a
	return ""


func _sway_name() -> String:
	if player == null:
		return ""
	for a in player.get_animation_list():
		if "sway" in String(a).to_lower():
			return a
	return ""


func play(label: String) -> void:
	current_anim = label
	var a := _resolve(label)
	if a == "" or player == null:
		return
	var anim := player.get_animation(a)
	anim.loop_mode = Animation.LOOP_LINEAR if label in ["Idle", "Walk", "Run"] else Animation.LOOP_NONE
	action_end = Time.get_ticks_msec() / 1000.0 + anim.length - 0.05
	if tree:
		var bt := tree.tree_root as AnimationNodeBlendTree
		(bt.get_node("action") as AnimationNodeAnimation).animation = a
		tree.set("parameters/seek/seek_request", 0.0)
	else:
		player.play(a, 0.2)


func _process(_dt: float) -> void:
	# one-shot actions return to idle
	if current_anim in ["Attack", "Cast"] and Time.get_ticks_msec() / 1000.0 >= action_end:
		play("Idle")


## Action animation with the hair sway layered on the hair bones only.
func _setup_tree() -> void:
	if tree:
		tree.queue_free()
		tree = null
	if player == null or player.get_animation_list().is_empty():
		return
	var bt := AnimationNodeBlendTree.new()
	var act := AnimationNodeAnimation.new()
	act.animation = _resolve(current_anim if current_anim != "" else "Idle")
	var seek := AnimationNodeTimeSeek.new()
	bt.add_node("action", act, Vector2(0, 0))
	bt.add_node("seek", seek, Vector2(200, 0))
	bt.connect_node("seek", 0, "action")
	var sway := _sway_name()
	if sway != "":
		var sw := AnimationNodeAnimation.new()
		sw.animation = sway
		var blend := AnimationNodeBlend2.new()
		blend.filter_enabled = true
		var sanim := player.get_animation(sway)
		sanim.loop_mode = Animation.LOOP_LINEAR
		for i in sanim.get_track_count():
			blend.set_filter_path(sanim.track_get_path(i), true)
		bt.add_node("sway", sw, Vector2(0, 200))
		bt.add_node("blend", blend, Vector2(400, 100))
		bt.connect_node("blend", 0, "seek")
		bt.connect_node("blend", 1, "sway")
		bt.connect_node("output", 0, "blend")
	else:
		bt.connect_node("output", 0, "seek")
	tree = AnimationTree.new()
	tree.tree_root = bt
	body.add_child(tree)
	tree.anim_player = tree.get_path_to(player)
	# keep walk and run in place on the pedestal
	var hips := _hips_track()
	if hips != NodePath():
		tree.root_motion_track = hips
	if sway != "":
		tree.set("parameters/blend/blend_amount", 1.0)
	tree.active = true


func _hips_track() -> NodePath:
	for a in player.get_animation_list():
		var anim := player.get_animation(a)
		for i in anim.get_track_count():
			if anim.track_get_type(i) == Animation.TYPE_POSITION_3D and String(anim.track_get_path(i)).to_lower().ends_with("hips"):
				return anim.track_get_path(i)
	return NodePath()


# ---------------- helpers ----------------
func _collect_body(n: Node) -> void:
	for mi in _all(n, "MeshInstance3D"):
		var m := mi as MeshInstance3D
		if "hair" in String(m.name).to_lower():
			m.visible = false  # the chosen hairstyle is attached separately
			continue
		if m.mesh and m.get_blend_shape_count() > 0:
			face_meshes.append(m)
		for s in m.mesh.get_surface_count() if m.mesh else 0:
			var mat := m.get_active_material(s)
			if mat and _is_skin(mat.resource_name):
				var t := _tintable(m, s)
				if t:
					skin_mats.append(t)
					skin_base.append(t.albedo_color)


static func _is_skin(n: String) -> bool:
	var low := n.to_lower()
	return "skin" in low or "body" in low


static func _tintable(m: MeshInstance3D, s: int) -> StandardMaterial3D:
	var mat := m.get_active_material(s)
	if mat is StandardMaterial3D:
		var dup := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
		m.set_surface_override_material(s, dup)
		return dup
	return null


func _head_bone() -> String:
	for i in skeleton.get_bone_count():
		if skeleton.get_bone_name(i).to_lower().ends_with("head"):
			return skeleton.get_bone_name(i)
	return skeleton.get_bone_name(skeleton.get_bone_count() - 1)


static func _find(n: Node, cls: String) -> Node:
	if n.is_class(cls):
		return n
	for ch in n.get_children():
		var r := _find(ch, cls)
		if r:
			return r
	return null


static func _all(n: Node, cls: String, out: Array = []) -> Array:
	if n.is_class(cls):
		out.append(n)
	for ch in n.get_children():
		_all(ch, cls, out)
	return out


static func _aabb(n: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mi in _all(n, "MeshInstance3D"):
		var m := mi as MeshInstance3D
		var b := m.global_transform * m.get_aabb() if m.is_inside_tree() else m.transform * m.get_aabb()
		if first:
			box = b
			first = false
		else:
			box = box.merge(b)
	return box
