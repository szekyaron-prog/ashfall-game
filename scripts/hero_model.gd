class_name HeroModel
extends Node3D
## The real (Blender-made) hero: body type, swappable hair, face shape keys,
## skin and hair tint, and animations with the hair sway layered on top.
## Models live in res://assets/characters/ (see README there).

const DIR := "res://assets/characters"
## Clips that play once and then return to idle (the rest loop).
const ONE_SHOTS := ["Attack", "Cast", "Stretch_Yawn", "Shrug", "Get_Up", "Stagger"]
const ANIM_ALIASES := {
	"Idle": ["idle"], "Walk": ["walk"], "Run": ["run"],
	"Attack": ["melee", "attack", "slash", "swing"], "Cast": ["cast", "spell"],
}
const ANCESTRIES := ["clank", "drakona", "dwarf", "elf", "faerie", "faun", "firbolg", "fungril", "galapa",
	"giant", "goblin", "halfling", "human", "infernis", "katari", "orc", "ribbet", "simiah", "gnome", "aetheris", "earthkin", "emberkin", "skykin", "tidekin"]
const SEXES := ["female", "male"]
const NO_HAIR := ["clank", "drakona", "fungril", "galapa", "ribbet", "emberkin", "katari", "firbolg", "simiah"]  # their own heads have no separate hair
const DEFAULT_OUTFIT := "warrior"  # worn before a class is chosen

## Built once from the file names (see assets/characters/README.md):
## bodies "anc|sex", hair "sex" / "anc|sex" -> {style: path}, outfits "cls|sex" / "cls|anc|sex",
## weapons "id" (lower case), anims "sex".
static var _catalog := {}

var ancestry := ""
var body_type := ""
var body_path := ""
var cls := ""
var body: Node3D
var skeleton: Skeleton3D
var player: AnimationPlayer
var sway_player: AnimationPlayer
var hair_node: Node3D
var hair_name := ""
var outfit_node: Node3D
var outfit_path := ""
var weapon_node: Node3D
var neck_node: Node3D      # neck, shoulders and upper chest under the collar
var feet_node: Node3D      # bare feet, for clothes that come without boots
var weapon_key := ""
var face_meshes: Array[MeshInstance3D] = []
var skin_mats: Array[BaseMaterial3D] = []
var hair_mats: Array[BaseMaterial3D] = []
var skin_base: Array[Color] = []
var hair_base: Array[Color] = []
var current_anim := ""
var action_end := 0.0
var height := 1.8
var at_ease := false   # stands like anyone would, not in the class's fighting stance
var who := randf()     # everyone stands a little differently
var own_body := false  # true when the ancestry has its own model (no height scaling needed)


static func catalog() -> Dictionary:
	if not _catalog.is_empty():
		return _catalog
	_catalog = {"bodies": {}, "hair": {}, "outfits": {}, "weapons": {}, "anims": {}}
	if DirAccess.dir_exists_absolute(DIR) or ResourceLoader.exists(DIR):
		_scan(DIR)
	return _catalog


static func _scan(dir: String) -> void:
	for f in ResourceLoader.list_directory(dir):
		var path: String = dir.path_join(f)
		if f.ends_with("/"):
			_scan(path.trim_suffix("/"))
			continue
		if not f.get_extension().to_lower() in ["glb", "gltf"]:
			continue
		_add_file(f.get_basename(), path)


static func _add_file(base: String, path: String) -> void:
	var raw := base.split("_", false)
	var t: Array = []
	for x in raw:
		t.append(x.to_lower())
	if t.is_empty():
		return
	var sex := "any"
	for x in t:
		if x in ["female", "woman", "feminine"]:
			sex = "female"
		elif x in ["male", "man", "masculine"] and sex == "any":
			sex = "male"
	var anc := ""
	for x in t.slice(1):
		if x in ANCESTRIES:
			anc = x
			break
	var kind: String = t[0]
	var cat := _catalog
	if kind == "body" and anc != "" and sex != "any":
		cat["bodies"]["%s|%s" % [anc, sex]] = path
	elif kind == "character" and sex != "any":
		if not cat["bodies"].has("human|" + sex):
			cat["bodies"]["human|" + sex] = path
	elif "hair" in kind:
		var parts: Array = []
		for i in raw.size():
			if i == 0 or t[i] == sex or t[i] == anc or t[i] in ["female", "male", "woman", "man"]:
				continue
			parts.append(raw[i])
		var nm: String = " ".join(parts).capitalize() if not parts.is_empty() else "Default"
		var key: String = ("%s|%s" % [anc, sex]) if anc != "" else sex
		if not cat["hair"].has(key):
			cat["hair"][key] = {}
		cat["hair"][key][nm] = path
	elif kind == "outfit" and t.size() >= 2:
		var key: String = ("%s|%s|%s" % [t[1], anc, sex]) if anc != "" else ("%s|%s" % [t[1], sex])
		cat["outfits"][key] = path
	elif kind == "weapon" and t.size() >= 2:
		cat["weapons"]["".join(t.slice(1))] = path
	elif kind in ["anims", "anim", "poses"]:
		cat["anims"][sex] = path
	elif sex != "any" and not "hair" in base.to_lower():
		# older exports: any file naming a sex is a human body
		if not cat["bodies"].has("human|" + sex):
			cat["bodies"]["human|" + sex] = path


static func available() -> bool:
	return not catalog()["bodies"].is_empty()


static func body_types(anc: String = "") -> Array:
	var out := []
	for s in SEXES:
		if _body_for(anc, s) != "":
			out.append(s)
	return out


static func _body_for(anc: String, sex: String) -> String:
	var b: Dictionary = catalog()["bodies"]
	if b.has("%s|%s" % [anc, sex]):
		return b["%s|%s" % [anc, sex]]
	if b.has("human|" + sex):
		return b["human|" + sex]
	for k in b:
		if String(k).ends_with("|" + sex):
			return b[k]
	return ""


static func has_own_body(anc: String, sex: String) -> bool:
	return catalog()["bodies"].has("%s|%s" % [anc, sex])


static func hair_styles(anc: String, sex: String) -> Array:
	var h: Dictionary = catalog()["hair"]
	var own: Dictionary = h.get("%s|%s" % [anc, sex], {})
	if not own.is_empty():
		return own.keys()
	if anc in NO_HAIR and has_own_body(anc, sex):
		return []
	return h.get(sex, {}).keys() + h.get("any", {}).keys()


static func _hair_path(anc: String, sex: String, style: String) -> String:
	var h: Dictionary = catalog()["hair"]
	for key in ["%s|%s" % [anc, sex], sex, "any"]:
		if h.get(key, {}).has(style):
			return h[key][style]
	return ""


static func outfit_for(klass: String, anc: String, sex: String) -> String:
	var o: Dictionary = catalog()["outfits"]
	return o.get("%s|%s|%s" % [klass, anc, sex], o.get("%s|%s" % [klass, sex], o.get("%s|any" % klass, "")))


static func weapon_for(id: String) -> String:
	return catalog()["weapons"].get(id.to_lower(), "")


# ---------------- building ----------------
func set_body(anc: String, sex: String) -> void:
	var path := _body_for(anc, sex)
	ancestry = anc
	if path == body_path and body:
		body_type = sex
		return
	if body:
		body.queue_free()
		body = null
	hair_node = null
	hair_name = ""
	outfit_node = null
	outfit_path = ""
	weapon_node = null
	weapon_key = ""
	neck_node = null
	feet_node = null
	body_type = sex
	body_path = path
	own_body = has_own_body(anc, sex)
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
	_fix_bounds(body)
	_merge_shared_anims()
	_settle_shoulders()
	neck_node = _bare_skin("Neck")
	var aabb := _aabb(body, self)
	height = maxf(0.3, aabb.end.y)
	_setup_tree()
	play(current_anim if current_anim != "" else "Idle")


func set_hair(style: String) -> void:
	if style == hair_name and (hair_node or style == ""):
		return
	if hair_node:
		hair_node.queue_free()
		hair_node = null
	hair_mats.clear()
	hair_base.clear()
	hair_name = style
	var path := _hair_path(ancestry, body_type, style)
	if path == "" or skeleton == null:
		return
	hair_node = _attach(path, "Hair")
	for mi in _all(hair_node, "MeshInstance3D"):
		var copy := mi as MeshInstance3D
		for s in (copy.mesh.get_surface_count() if copy.mesh else 0):
			var src := copy.get_active_material(s)
			if src == null or not "hair" in src.resource_name.to_lower():
				continue
			var mat := _tintable(copy, s)
			if mat:
				_strand_look(mat)
				hair_mats.append(mat)
				hair_base.append(mat.albedo_color)
	_setup_tree()


## Class look: outfit, the starting weapons in hand, and the class stance as idle.
func set_class(klass: String, weapons: Array) -> void:
	var changed := klass != cls
	cls = klass
	var path: String = outfit_for(klass if klass != "" else DEFAULT_OUTFIT, ancestry, body_type)
	if path != outfit_path or (path != "" and outfit_node == null):
		if outfit_node:
			outfit_node.queue_free()
			outfit_node = null
		outfit_path = path
		if path != "" and skeleton:
			outfit_node = _attach(path, "Outfit")
			_skin_on(outfit_node)
		_show_body_clothes(outfit_node == null)
		_show_feet()
	var wkey := "%s|%s" % [body_path, ",".join(weapons)]
	if wkey != weapon_key or (weapon_node == null and not weapons.is_empty() and skeleton):
		if weapon_node:
			weapon_node.queue_free()
			weapon_node = null
		weapon_key = wkey
		if skeleton:
			weapon_node = Node3D.new()
			weapon_node.name = "Weapons"
			skeleton.add_child(weapon_node)
			for i in weapons.size():
				var wp := weapon_for(String(weapons[i]))
				if wp != "":
					_attach(wp, "Weapon_%d" % i, weapon_node, "R" if i == 0 else "L")
	if changed and current_anim == "Idle":
		play("Idle")


## Instances a glb and moves its meshes onto the body skeleton: skinned meshes bind by bone name,
## unskinned ones are pinned to the head bone (hair) or a hand bone (weapons).
func _attach(path: String, label: String, parent: Node = null, hand: String = "") -> Node3D:
	var scene: Node3D = (load(path) as PackedScene).instantiate()
	var holder := Node3D.new()
	holder.name = label
	(parent if parent else skeleton).add_child(holder)
	for mi in _all(scene, "MeshInstance3D"):
		var m := mi as MeshInstance3D
		var copy := m.duplicate() as MeshInstance3D
		copy.transform = Transform3D.IDENTITY
		holder.add_child(copy)
		if m.skin:
			copy.skeleton = copy.get_path_to(skeleton)
			copy.custom_aabb = BOUNDS
		else:
			var att := BoneAttachment3D.new()
			holder.add_child(att)
			att.bone_name = _hand_bone(hand) if hand != "" else _head_bone()
			copy.reparent(att, false)
			copy.transform = _local_to_root(m, scene)
	scene.queue_free()
	return holder


static func _local_to_root(n: Node3D, root: Node3D) -> Transform3D:
	var t := n.transform
	var p := n.get_parent()
	while p and p != root and p is Node3D:
		t = (p as Node3D).transform * t
		p = p.get_parent()
	return t


## Skinned meshes were exported with their bind-pose bounds off to one side (the rig sat at x=1.2
## in Blender), which made the engine cull them while they were on screen. Use body-sized bounds.
const BOUNDS := AABB(Vector3(-1.3, -0.3, -1.3), Vector3(2.6, 2.9, 2.6))

func _fix_bounds(n: Node) -> void:
	for mi in _all(n, "MeshInstance3D"):
		if (mi as MeshInstance3D).skin:
			(mi as MeshInstance3D).custom_aabb = BOUNDS


## Drop the class outfit and show the body's own plain clothes (the ragged start of the game).
func hide_outfit() -> void:
	if outfit_node:
		outfit_node.queue_free()
		outfit_node = null
	outfit_path = ""
	_show_body_clothes(true)
	_show_feet()


## Skin the body models don't have (tools/characters/underbody.py), in the body's own skin material.
func _bare_skin(part: String) -> Node3D:
	var path := "%s/Skin_%s_%s.glb" % [DIR, part, body_type.capitalize()]
	if skeleton == null or skin_mats.is_empty() or not ResourceLoader.exists(path):
		return null
	var n := _attach(path, "Skin_" + part)
	for mi in _all(n, "MeshInstance3D"):
		(mi as MeshInstance3D).material_override = skin_mats[0]
	return n


## Bare arms that belong to an outfit are real skin: the body's own material, whatever its colour.
func _skin_on(outfit: Node3D) -> void:
	if skin_mats.is_empty():
		return
	for n in _all(outfit, "MeshInstance3D"):
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			if is_skin(mi, i):
				mi.set_surface_override_material(i, skin_mats[0])


static func is_skin(mi: MeshInstance3D, surface: int) -> bool:
	var m := mi.mesh.surface_get_material(surface)
	return m != null and "bare_skin" in m.resource_name.to_lower()


func _show_feet() -> void:
	var bare := outfit_node == null or "ragged" in outfit_path.to_lower()
	if bare and feet_node == null:
		feet_node = _bare_skin("Feet")
	if feet_node:
		feet_node.visible = bare


func _show_body_clothes(on: bool) -> void:
	if body == null:
		return
	for mi in _all(body, "MeshInstance3D"):
		# Attached class outfits and weapons live under the skeleton too: leave them alone.
		if (outfit_node and outfit_node.is_ancestor_of(mi)) or (weapon_node and weapon_node.is_ancestor_of(mi)):
			continue
		var low := String((mi as Node).name).to_lower()
		if low.begins_with("outfit") or low.begins_with("clothes") or low.begins_with("weapon"):
			(mi as MeshInstance3D).visible = on


## Class poses can ship in one shared Anims_{Sex}.glb: copy them into the body's player,
## pointing the tracks at this body's skeleton. Only rotations travel (proportions differ).
func _merge_shared_anims() -> void:
	var path: String = catalog()["anims"].get(body_type, catalog()["anims"].get("any", ""))
	if path == "" or player == null or skeleton == null:
		return
	var scene: Node = (load(path) as PackedScene).instantiate()
	var src := _find(scene, "AnimationPlayer") as AnimationPlayer
	if src:
		var root := player.get_node(player.root_node)
		var skel_path := String(root.get_path_to(skeleton))
		var lib := AnimationLibrary.new()
		for a in src.get_animation_list():
			if player.has_animation(a):
				continue
			var anim := src.get_animation(a).duplicate() as Animation
			for i in range(anim.get_track_count() - 1, -1, -1):
				var tp := String(anim.track_get_path(i))
				var bone := tp.get_slice(":", 1)
				var keep := anim.track_get_type(i) == Animation.TYPE_ROTATION_3D
				if anim.track_get_type(i) == Animation.TYPE_POSITION_3D and _is_root_bone(bone):
					keep = true
				if not keep or skeleton.find_bone(bone) < 0:
					anim.remove_track(i)
				else:
					anim.track_set_path(i, NodePath(skel_path + ":" + bone))
			lib.add_animation(String(a).get_file(), anim)
		if not lib.get_animation_list().is_empty():
			player.add_animation_library("shared", lib)
	scene.free()


func _is_root_bone(b: String) -> bool:
	var low := b.to_lower()
	return "hip" in low or "pelvis" in low or low == "root"


## ref: the swatch that keeps the painted skin texture as is (the ancestry's default tone).
func tint(skin: Color, hair: Color, ref: Color = Color(0.85, 0.655, 0.498)) -> void:
	for i in skin_mats.size():
		skin_mats[i].albedo_color = skin_base[i] * _tone(skin, ref)
	for i in hair_mats.size():
		hair_mats[i].albedo_color = hair_base[i] * Color(hair.r * 1.9, hair.g * 1.9, hair.b * 1.9).clamp(Color(0.04, 0.04, 0.04), Color(2.2, 2.2, 2.2))


static func _tone(c: Color, ref: Color) -> Color:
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
	if label == "Idle":
		if cls != "" and not at_ease:
			for a in player.get_animation_list():
				var low := String(a).to_lower()
				if "pose" in low and cls in low:
					return a
		if _stand():
			return "own/Stand"
	# exact names first ("Idle" must not pick "shared/Idle_Old"), then shared clips, then aliases
	for nm in [label, "shared/" + label]:
		if player.has_animation(nm):
			return nm
	for a in player.get_animation_list():
		var low := String(a).to_lower()
		if "sway" in low:
			continue
		for alias in ANIM_ALIASES.get(label, [label.to_lower()]):
			if alias in low:
				return a
	return ""


## The standing clip is made for this body the first time it is needed.
func _stand() -> bool:
	if player.has_animation("own/Stand"):
		return true
	var root := player.get_node(player.root_node)
	var clip := StandClip.build(skeleton, String(root.get_path_to(skeleton)), who)
	if clip == null:
		return false
	var lib := AnimationLibrary.new()
	lib.add_animation("Stand", clip)
	player.add_animation_library("own", lib)
	return true


func _sway_name() -> String:
	if player == null:
		return ""
	for a in player.get_animation_list():
		if "sway" in String(a).to_lower():
			return a
	return ""


# The mocap clips lift the collarbones, which hunches the back and pushes the shoulders up
# under clothes.  Hold each collarbone at rest and fold its motion into the upper arm, so the
# arms end up exactly where the clip puts them.
func _settle_shoulders() -> void:
	if player == null or skeleton == null:
		return
	for ln in player.get_animation_library_list():
		var lib := player.get_animation_library(ln)
		for an in lib.get_animation_list():
			var anim := lib.get_animation(an)
			if anim.has_meta("shoulders_settled"):
				continue
			anim.set_meta("shoulders_settled", true)
			for side in ["Left", "Right"]:
				var st := -1
				var at := -1
				for i in anim.get_track_count():
					if anim.track_get_type(i) != Animation.TYPE_ROTATION_3D:
						continue
					var bone := String(anim.track_get_path(i)).get_slice(":", 1)
					if bone.ends_with(side + "Shoulder"):
						st = i
					elif bone.ends_with(side + "Arm") and not bone.ends_with("ForeArm"):
						at = i
				if st < 0 or at < 0:
					continue
				var b := skeleton.find_bone(String(anim.track_get_path(st)).get_slice(":", 1))
				if b < 0:
					continue
				var rest := skeleton.get_bone_rest(b).basis.get_rotation_quaternion()
				var lifted := false
				for k in anim.track_get_key_count(st):
					if rest.angle_to(anim.track_get_key_value(st, k)) > deg_to_rad(6.0):
						lifted = true
						break
				if not lifted:
					continue
				for k in anim.track_get_key_count(at):
					var t := anim.track_get_key_time(at, k)
					var sq: Quaternion = anim.rotation_track_interpolate(st, t)
					var aq: Quaternion = anim.track_get_key_value(at, k)
					anim.track_set_key_value(at, k, (rest.inverse() * sq * aq).normalized())
				for k in anim.track_get_key_count(st):
					anim.track_set_key_value(st, k, rest)


func play(label: String) -> void:
	current_anim = label
	var a := _resolve(label)
	if a == "" or player == null:
		return
	var anim := player.get_animation(a)
	var once := label in ONE_SHOTS
	anim.loop_mode = Animation.LOOP_NONE if once else Animation.LOOP_LINEAR
	action_end = Time.get_ticks_msec() / 1000.0 + anim.length - 0.1
	player.play(a, 0.25)


func _process(_dt: float) -> void:
	# one-shot actions return to idle
	if current_anim in ONE_SHOTS and Time.get_ticks_msec() / 1000.0 >= action_end:
		play("Idle")


## Hair sway runs on its own player: it only has hair-bone tracks, so it layers over any action.
func _setup_tree() -> void:
	if sway_player:
		sway_player.queue_free()
		sway_player = null
	var sway := _sway_name()
	if player == null or sway == "":
		return
	var anim := player.get_animation(sway).duplicate() as Animation
	anim.loop_mode = Animation.LOOP_LINEAR
	# the export keys every bone; keep only the hair and tail bones so the body animation shows through
	for i in range(anim.get_track_count() - 1, -1, -1):
		var tp := String(anim.track_get_path(i)).to_lower()
		if not ("hair" in tp or ":tail" in tp):
			anim.remove_track(i)
	var lib := AnimationLibrary.new()
	lib.add_animation("sway", anim)
	sway_player = AnimationPlayer.new()
	player.get_parent().add_child(sway_player)
	sway_player.root_node = sway_player.get_path_to(player.get_node(player.root_node))
	sway_player.add_animation_library("", lib)
	sway_player.play("sway")
	print("hero anims: ", player.get_animation_list(), " sway on ", anim.get_track_count(), " tracks, skin mats ", skin_mats.size(), ", hair mats ", hair_mats.size())


# ---------------- helpers ----------------
func _collect_body(n: Node) -> void:
	for mi in _all(n, "MeshInstance3D"):
		var m := mi as MeshInstance3D
		if "hair" in String(m.name).to_lower() and not hair_styles(ancestry, body_type).is_empty():
			m.visible = false  # the chosen hairstyle is attached separately
			continue
		if m.mesh and m.get_blend_shape_count() > 0:
			face_meshes.append(m)
		for s in m.mesh.get_surface_count() if m.mesh else 0:
			var mat := m.get_active_material(s)
			if mat is BaseMaterial3D and "Horn" in mat.resource_name and mat.albedo_color == Color.WHITE:   # its colour was painted in Blender and is not in the file
				var horn := _tintable(m, s)
				horn.albedo_color = Color(0.5, 0.42, 0.31) if "Ivory" in mat.resource_name else Color(0.17, 0.115, 0.075)
				horn.roughness = 0.65
			elif mat and _is_skin(mat.resource_name):
				var t := _tintable(m, s)
				if t:
					_skin_look(t)
					skin_mats.append(t)
					skin_base.append(t.albedo_color)


## Skin: opaque (so it gets shadows, ambient occlusion and depth of field), light scattering
## under the surface, and fine pores so it isn't plastic.
static var _pores: NoiseTexture2D

static func _skin_look(mat: BaseMaterial3D) -> void:
	if mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.alpha_scissor_threshold = 0.5
	mat.subsurf_scatter_enabled = true
	mat.subsurf_scatter_strength = 0.35
	mat.subsurf_scatter_skin_mode = true
	mat.metallic_specular = 0.42
	if mat.roughness_texture != null:
		# baked high-detail skin (tools/characters/skin_hd.py): pores and shine are in the maps
		mat.roughness = 1.0
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		return
	mat.roughness = 0.6
	if _pores == null:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_CELLULAR
		n.frequency = 0.08
		n.fractal_type = FastNoiseLite.FRACTAL_FBM
		n.fractal_octaves = 2
		_pores = NoiseTexture2D.new()
		_pores.width = 256
		_pores.height = 256
		_pores.seamless = true
		_pores.as_normal_map = true
		_pores.bump_strength = 2.0
		_pores.noise = n
	mat.detail_enabled = true
	mat.detail_normal = _pores
	mat.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
	mat.uv2_triplanar = true
	mat.uv2_scale = Vector3(60, 60, 60)
	mat.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL


static func _is_skin(n: String) -> bool:
	var low := n.to_lower()
	return "skin" in low or "body" in low


## Strand-card hair: soft alpha-to-coverage edges instead of hard cut-outs, and a
## stretched highlight along the strands.
static func _strand_look(mat: BaseMaterial3D) -> void:
	if mat.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
		return
	mat.alpha_scissor_threshold = 0.35
	mat.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE_AND_TO_ONE
	mat.alpha_antialiasing_edge = 0.3
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	# matte and soft, like unwashed hair: a faint broad sheen, light wrapping round the strands
	mat.roughness = 0.66
	mat.metallic_specular = 0.36
	mat.anisotropy_enabled = true
	mat.anisotropy = 0.2
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	mat.backlight_enabled = true
	mat.backlight = Color(0.22, 0.14, 0.09)
	mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX


static func _tintable(m: MeshInstance3D, s: int) -> BaseMaterial3D:
	var mat := m.get_active_material(s)
	if mat is BaseMaterial3D:
		var dup := (mat as BaseMaterial3D).duplicate() as BaseMaterial3D
		m.set_surface_override_material(s, dup)
		return dup
	return null


func _hand_bone(side: String) -> String:
	var best := ""
	for i in skeleton.get_bone_count():
		var n := skeleton.get_bone_name(i)
		var low := n.to_lower()
		if not "hand" in low or "thumb" in low or "index" in low:
			continue
		var right := low.ends_with("r") or ".r" in low or "_r" in low or "right" in low
		var left := low.ends_with("l") or ".l" in low or "_l" in low or "left" in low
		if (side == "R" and right and not left) or (side == "L" and left and not right):
			return n
		if best == "":
			best = n
	return best if best != "" else _head_bone()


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


static func _aabb(n: Node3D, rel: Node3D = null) -> AABB:
	var box := AABB()
	var first := true
	for mi in _all(n, "MeshInstance3D"):
		var m := mi as MeshInstance3D
		var xf := m.global_transform if m.is_inside_tree() else m.transform
		if rel and rel.is_inside_tree() and m.is_inside_tree():
			xf = rel.global_transform.affine_inverse() * m.global_transform
		var b := xf * m.get_aabb()
		if first:
			box = b
			first = false
		else:
			box = box.merge(b)
	return box
