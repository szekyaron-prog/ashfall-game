class_name HeroModel
extends Node3D
## One person: the pack's male or female body on the game's skeleton, built to an ancestry and to
## their own shape, with a face, hair, beard, skin and clothes. The models and their pictures are made
## by tools/characters/people (see assets/characters/README.md); People says what goes with what.

const DIR := "res://assets/characters"
## Clips that play once and then return to idle (the rest loop).
const ONE_SHOTS := ["Attack", "Cast", "Hit", "Hit_Head", "Death", "Interact", "Pick_Up", "Roll", "Jump", "Land", "Punch", "Jab"]
const ANIM_LABELS := ["Idle", "Walk", "Run", "Attack", "Cast"]
const ANCESTRIES := ["clank", "drakona", "dwarf", "elf", "faerie", "faun", "firbolg", "fungril", "galapa",
	"giant", "goblin", "halfling", "human", "infernis", "katari", "orc", "ribbet", "simiah", "gnome", "aetheris", "earthkin", "emberkin", "skykin", "tidekin"]
const SEXES := ["female", "male"]
const DEFAULT_OUTFIT := "ragged"  # worn before a class is chosen

static var _catalog := {}      # "hair|sex" and "beard|sex" -> {style: path}, "weapons" -> {id: path}
static var _moves := {}        # sex -> AnimationLibrary
static var _fits := {}         # sex -> ancestry -> how hair and beards sit on that head
static var _skins := {}        # a mesh's skin made to a build: "path|mesh|build" -> Skin
static var _mats := {}         # materials nobody changes

var ancestry := ""
var body_type := ""
var cls := ""
var build := {}                # this person's own proportions, on top of their ancestry's
var body: Node3D
var skeleton: Skeleton3D
var player: AnimationPlayer
var hair_node: Node3D
var hair_name := ""
var beard_node: Node3D
var beard_name := ""
var parts_node: Node3D         # horns, ears, wings, tails
var outfit_node: Node3D
var outfit_name := ""
var weapon_node: Node3D
var neck_node: Node3D          # the head and everything on it, for whoever looks out of its eyes
var weapon_key := ""
var hatted := false
var covered_head := false     # by a coif or a kerchief
var pieces := {}               # the body under the clothes: name -> MeshInstance3D
var face_meshes: Array[MeshInstance3D] = []
var skin_mats: Array[BaseMaterial3D] = []
var hair_mats: Array[BaseMaterial3D] = []
var eye_mat: StandardMaterial3D
var skin_base: Array[Color] = []
var hair_base: Array[Color] = []
var current_anim := ""
var action_end := 0.0
var height := 1.8
var home := "Idle"      # what an action ends in: standing, or standing ready in a fight
var _pace := 0.0      # how fast the clip of walking walks, 0 when standing
var _speed := 1.0
var _own_speed := 1.0
var _was_at := Vector3.ZERO
var who := randf()     # everyone stands a little differently
var stance := {}       # how this person stands, when their entry says so (Stances)
var armed: Array = []  # weapon ids, the right hand's first
var hold: PoseLayer    # what the arms do with a weapon while the clip moves the body
var _ways := []        # the ways this person stands about, and when the next one comes
var _way := 0
var _next_way := 0.0
var own_body := true   # every ancestry has a body of its own
var _bones := {}       # bone scales
var _skin_kind := "Human"
var _build_key := ""


static func catalog() -> Dictionary:
	if _catalog.is_empty():
		_catalog = {"weapons": {}}
		for f in ResourceLoader.list_directory(DIR):
			if not f.ends_with(".glb"):
				continue
			var t := f.get_basename().split("_", false)
			if t[0] in ["Hair", "Beard"]:
				var key := "%s|%s" % [t[0].to_lower(), t[1].to_lower()]
				if not _catalog.has(key):
					_catalog[key] = {}
				_catalog[key][" ".join(t.slice(2))] = DIR.path_join(f)
			elif t[0] == "Weapon":
				_catalog["weapons"]["".join(t.slice(1)).to_lower()] = DIR.path_join(f)
	return _catalog


static func available() -> bool:
	return ResourceLoader.exists(DIR + "/Body_Male.glb")


static func body_types(_anc: String = "") -> Array:
	return SEXES if available() else []


static func has_own_body(_anc: String, _sex: String) -> bool:
	return available()


static func hair_styles(anc: String, sex: String) -> Array:
	return (catalog().get("hair|" + sex, {}) as Dictionary).keys() if People.kind(anc, "hair", true) else []


static func beard_styles(anc: String, sex: String) -> Array:
	return (catalog().get("beard|" + sex, {}) as Dictionary).keys() if People.kind(anc, "hair", true) and People.kind(anc, "beard", true) else []


## Older saves name the beard together with the hair.
static func old_hair(style: String) -> Array:
	if style.ends_with(" Beard"):
		return [style.trim_suffix(" Beard"), "Full"]
	return [style, ""]


static func weapon_for(id: String) -> String:
	return catalog()["weapons"].get(id.to_lower(), "")


# ---------------- building ----------------
## Dressed as the dictionary character creation makes says (villagers use the same words).
## weapons: ids; outfit "" is the class's own.
func dress_as(c: Dictionary, weapons: Array = [], outfit: Variant = "") -> void:
	var anc: String = c.get("ancestry", "human")
	var sex: String = c.get("body", "female")
	if not sex in body_types(anc):
		sex = SEXES[0]
	stance = c.get("stance", {})
	set_body(anc, sex, c.get("build", People.figure(c.get("shape", {}))), c.get("complexion", ""))
	if skeleton == null:
		return
	var styles := hair_styles(anc, sex)
	var old := old_hair(c.get("hairStyle", ""))
	var style: String = old[0]
	if style != "none" and not style in styles:
		style = {"Ponytail": "Tied Back", "Tied": "Tied Back"}.get(style, "Rough")
		if not style in styles:
			style = ""
	set_hair("" if style == "none" else style)
	set_beard(c.get("beard", old[1]))
	var klass = c.get("cls")
	set_class(klass if klass else "", weapons, outfit)
	var eyes: String = c.get("eyes", "")
	set_eyes(eyes if eyes != "" else People.kind(anc, "eyes", "brown"))
	tint(Color.html(c.get("skin", "#d9a77f")), Color.html(c.get("hair", "#3a2418")))
	var face: Dictionary = c.get("face", {})
	for key in face_keys():
		set_face(key, float(face.get(key, 0.0)))
	Adorn.put(self, c.get("adorn", []))


## skin_kind: another painted skin than the ancestry's own ("Old", "Weathered").
func set_body(anc: String, sex: String, own: Dictionary = {}, skin_kind: String = "") -> void:
	if not available():
		return
	var key := "%s|%s|%s|%s" % [anc, sex, JSON.stringify(own), skin_kind]
	if key == _build_key and body:
		return
	_build_key = key
	ancestry = anc
	body_type = sex
	build = own
	if body:
		remove_child(body)
		body.queue_free()
	hold = null
	_ways = []
	hair_node = null
	hair_name = ""
	beard_node = null
	beard_name = ""
	outfit_node = null
	outfit_name = ""
	weapon_node = null
	weapon_key = ""
	parts_node = null
	pieces.clear()
	face_meshes.clear()
	skin_mats.clear()
	skin_base.clear()
	hair_mats.clear()
	hair_base.clear()
	body = (load("%s/Body_%s.glb" % [DIR, sex.capitalize()]) as PackedScene).instantiate()
	add_child(body)
	skeleton = _find(body, "Skeleton3D")
	_bones = People.bones(anc, sex, own)
	_shape_skeleton()
	var kind: String = People.kind(anc, "skin", "Human")
	if kind == "Human" and skin_kind != "":
		kind = skin_kind
	_skin_kind = kind
	var on_body := _skin_mat(kind, "body")
	for mi in _all(body, "MeshInstance3D"):
		var m := mi as MeshInstance3D
		pieces[String(m.name)] = m
		m.set_surface_override_material(0, on_body)
		_fit(m, "Body")
	# the head: every ancestry is a shape of the same head
	neck_node = _wear("Head", "Head", func(mat: String) -> Material:
		match mat:
			"SkinHead": return _skin_mat(kind, "head")
			"Skin": return on_body
			"Eyes": return _eye_mat(People.kind(anc, "eyes", "hazel"))
			"HairBrow": return _hair_mat("Brows", true)
		return null)
	for mi in _all(neck_node, "MeshInstance3D"):
		face_meshes.append(mi)
		if mi.name == "Brows":
			mi.visible = People.kind(anc, "brows", true)
	set_face("Race_" + anc.capitalize(), 1.0)
	var parts := "%s/Parts_%s_%s.glb" % [DIR, anc.capitalize(), sex.capitalize()]
	if ResourceLoader.exists(parts):
		parts_node = _wear("Parts_" + anc.capitalize(), "Parts", _part_mat)
	_make_player()
	height = maxf(0.3, skeleton.get_bone_global_rest(skeleton.find_bone(People.P + "Head")).origin.y + 0.21 * _bones[People.P + "Head"].y)
	play(current_anim if current_anim != "" else "Idle")


## Longer legs, wider shoulders, a bigger head: every bone's length and the flesh round it are scaled,
## the turning of the joints stays, so all clips and poses still fit.
func _shape_skeleton() -> void:
	var foot := skeleton.find_bone(People.P + "LeftFoot")
	var hips := skeleton.find_bone(People.P + "Hips")
	var before := skeleton.get_bone_global_rest(hips).origin.y
	var sole := skeleton.get_bone_global_rest(foot).origin.y
	for i in skeleton.get_bone_count():
		var par := skeleton.get_bone_parent(i)
		if par < 0:
			continue
		var r := skeleton.get_bone_rest(i)
		r.origin *= _bones.get(skeleton.get_bone_name(par), Vector3.ONE)
		skeleton.set_bone_rest(i, r)
	var r := skeleton.get_bone_rest(hips)
	r.origin.y += sole * _bones[People.P + "LeftFoot"].y - skeleton.get_bone_global_rest(foot).origin.y
	skeleton.set_bone_rest(hips, r)
	skeleton.motion_scale = skeleton.get_bone_global_rest(hips).origin.y / before
	skeleton.reset_bone_poses()


## Fits a mesh made for the plain body to this one: the same mesh, another skin.
func _fit(m: MeshInstance3D, file: String, on: String = "") -> void:
	m.custom_aabb = BOUNDS
	if m.skin == null:
		return
	m.mesh = Figure.of(m.mesh, People.curves(ancestry, body_type, build), file.begins_with("Parts"))
	var key := "%s|%s|%s|%s" % [file, body_type, m.name, on + _build_key]
	if not _skins.has(key):
		var s := m.skin.duplicate() as Skin
		var moved := _fit_of(on)
		for i in s.get_bind_count():
			var n := String(s.get_bind_name(i))
			if n == "" and s.get_bind_bone(i) >= 0:
				n = skeleton.get_bone_name(s.get_bind_bone(i))
			var k: Vector3 = _bones.get(n, Vector3.ONE * _bones[People.P + "Hips"].y)
			s.set_bind_pose(i, Transform3D(Basis.from_scale(k), Vector3.ZERO) * s.get_bind_pose(i) * moved)
		_skins[key] = s
	m.skin = _skins[key]


## Where hair (on "hair") or a beard ("beard") made on the plain head sits on this ancestry's.
func _fit_of(on: String) -> Transform3D:
	if on == "":
		return Transform3D.IDENTITY
	if _fits.is_empty():
		_fits = JSON.parse_string(FileAccess.get_file_as_string(DIR + "/head_fits.json"))
	var f = (_fits.get(body_type.capitalize(), {}) as Dictionary).get(ancestry.capitalize())
	if f == null:
		return Transform3D.IDENTITY
	var a: Array = f[on]
	return Transform3D(Basis(Vector3(a[0][0], a[1][0], a[2][0]), Vector3(a[0][1], a[1][1], a[2][1]), Vector3(a[0][2], a[1][2], a[2][2])), Vector3(a[0][3], a[1][3], a[2][3]))


## Takes the meshes of one file onto the skeleton. choose: material name -> Material.
func _wear(file: String, label: String, choose: Callable, only: String = "", holder: Node3D = null, on: String = "") -> Node3D:
	if holder == null:
		holder = Node3D.new()
		holder.name = label
		skeleton.add_child(holder)
	var path := "%s/%s.glb" % [DIR, file]
	if not ResourceLoader.exists(path):
		path = "%s/%s_%s.glb" % [DIR, file, body_type.capitalize()]
	if not ResourceLoader.exists(path):
		push_warning("no model: " + path)
		return holder
	var scene: Node3D = (load(path) as PackedScene).instantiate()
	for mi in _all(scene, "MeshInstance3D"):
		if only != "" and String(mi.name) != only and String(mi.name) != only + "_Skin":
			continue
		var m := (mi as MeshInstance3D).duplicate() as MeshInstance3D
		m.transform = Transform3D.IDENTITY
		holder.add_child(m)
		m.skeleton = m.get_path_to(skeleton)
		for s in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(s)
			var mat: Material = choose.call(src.resource_name if src else "")
			if mat:
				m.set_surface_override_material(s, mat)
		_fit(m, file, on)
		if file.begins_with("Hair") or file.begins_with("Beard"):   # strands are the first to thin out with distance
			m.lod_bias = 0.45
	scene.free()
	return holder


func set_hair(style: String) -> void:
	if style == hair_name and (hair_node or style == ""):
		return
	if hair_node:
		hair_node.queue_free()
		hair_node = null
	hair_name = style
	if skeleton == null or not (catalog().get("hair|" + body_type, {}) as Dictionary).has(style):
		return
	hair_node = _wear("Hair_%s_%s" % [body_type.capitalize(), style.replace(" ", "_")], "Hair", _strands, "", null, "hair")
	_flatten_hair()


func set_beard(style: String) -> void:
	if style == beard_name and (beard_node or style == ""):
		return
	if beard_node:
		beard_node.queue_free()
		beard_node = null
	beard_name = style
	if skeleton == null or not style in beard_styles(ancestry, body_type):
		return
	beard_node = _wear("Beard_Male_" + style.replace(" ", "_"), "Beard", _strands, "", null, "beard")


func _strands(mat: String) -> Material:
	return _hair_mat("Roots" if mat == "HairCap" else "Strands", true)


## Class look: outfit, the starting weapons in hand, and the class stance as idle.
func set_class(klass: String, weapons: Array, outfit: Variant = "") -> void:
	var changed := klass != cls
	var was_key := weapon_key
	cls = klass
	if outfit is Array or outfit != "":
		set_outfit(outfit)
	else:
		set_outfit(klass if People.OUTFITS.has(klass) else DEFAULT_OUTFIT)
	var wkey := "%s|%s" % [_build_key, ",".join(weapons)]
	if wkey != weapon_key or (weapon_node == null and not weapons.is_empty() and skeleton):
		if weapon_node:
			weapon_node.queue_free()
			weapon_node = null
		weapon_key = wkey
		armed = weapons.duplicate()
		if skeleton:
			weapon_node = Node3D.new()
			weapon_node.name = "Weapons"
			skeleton.add_child(weapon_node)
			for i in weapons.size():
				var wp := weapon_for(String(weapons[i]))
				if wp != "":
					_attach(wp, "Weapon_%d" % i, weapon_node, "R" if i == 0 else "L")
	if (changed or was_key != weapon_key) and current_anim in ["Idle", "Ready", "Walk", "Run"]:
		_ways = []
		play(current_anim)


## what: a name from People.OUTFITS, or a list of [garment, look, dye].
func set_outfit(what: Variant) -> void:
	var nm := String(what) if what is String or what is StringName else JSON.stringify(what)
	if nm == outfit_name and outfit_node:
		return
	hide_outfit()
	outfit_name = nm
	if skeleton == null:
		return
	outfit_node = Node3D.new()
	outfit_node.name = "Outfit"
	skeleton.add_child(outfit_node)
	var covered := []
	var hat := false
	var worn: Array = People.fitted(what if what is Array else People.OUTFITS[nm], ancestry)
	for g in worn:
		var at: PackedStringArray = String(g[0]).split("/")
		hat = hat or g[0] in People.HATS
		var dye := Color.html(g[2]) if g.size() > 2 else Color.WHITE
		_wear("Wear_" + at[0], "Outfit", func(mat: String) -> Material:
			return _skin_mat(_skin_kind, "body") if mat == "Skin" else _cloth(mat, int(g[1]) if g.size() > 1 else 1, dye), at[1], outfit_node, "hair" if at[1] in ON_SKULL else "")
		covered += People.COVERS.get(g[0], [])
	for p in pieces:
		pieces[p].visible = not p in covered
	hatted = hat
	covered_head = false
	for n in ["Coif", "Kerchief", "DeepHood", "RagHood", "Mask", "GoatSkull", "GoatSkullOld", "HelmHorned", "HelmCrown", "HelmBarbute", "HelmGilt"]:
		covered_head = covered_head or outfit_node.find_child(n, false, false) != null
	_flatten_hair()
	if "Foot" in covered:   # bare shins go into the boots
		for mi in _all(outfit_node, "MeshInstance3D"):
			if String(mi.name).begins_with("Legs_Skin"):
				mi.visible = false


## An outfit with nobody in it, for pictures of things.
static func garment(what: Variant, sex: String = "male") -> Node3D:
	var n := Node3D.new()
	for g in (People.OUTFITS[what] if what is String else what):
		var at: PackedStringArray = String(g[0]).split("/")
		var scene: Node3D = (load("%s/Wear_%s_%s.glb" % [DIR, at[0], sex.capitalize()]) as PackedScene).instantiate()
		for mi in _all(scene, "MeshInstance3D"):
			if String(mi.name) == at[1]:
				var m := MeshInstance3D.new()
				m.mesh = mi.mesh
				for s in m.mesh.get_surface_count():
					var of := m.mesh.surface_get_material(s)
					m.set_surface_override_material(s, _cloth(of.resource_name if of else at[0], int(g[1]), Color.html(g[2])))
				n.add_child(m)
		scene.free()
	return n


## Hats and hoods are made on the plain head and follow the skull like hair does.
const ON_SKULL := ["HatKettle", "HatBrim", "HatStraw", "HatFelt", "Kerchief", "Coif", "Bandage", "Eyepatch", "Hood", "Mask", "HelmHorned", "HelmCrown", "HelmBarbute", "HelmGilt", "GoatSkull", "GoatSkullOld"]

## Nothing on at all.
func hide_outfit() -> void:
	if outfit_node:
		outfit_node.queue_free()
		outfit_node = null
	outfit_name = ""
	hatted = false
	_flatten_hair()
	for p in pieces:
		pieces[p].visible = true


## Under a hat hair lies close: it is drawn in to the skull, and only what hangs below still shows.
func _flatten_hair() -> void:
	if hair_node:
		hair_node.visible = not outfit_node or outfit_node.find_child("DeepHood", false, false) == null and outfit_node.find_child("RagHood", false, false) == null and (not hatted or hair_name in ["Long", "Braid", "Tied Back", "Short", "Shaved"] or not covered_head)
		for m in hair_mats:
			if m.resource_name == "Strands":
				m.grow = hatted
				m.grow_amount = -0.012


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
		copy.skeleton = NodePath()
		holder.add_child(copy)
		if m.skin:
			copy.custom_aabb = BOUNDS
			_fit_weapon(copy, path)
			copy.skeleton = copy.get_path_to(skeleton)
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


## The weapons were made for other hands: how far each has to move, in the hand's own space, to lie in this fist.
const GRIP := {
	"male": {"longsword": Vector3(-0.036, 0.018, 0.014), "battleaxe": Vector3(-0.040, 0.010, 0.019), "scythe": Vector3(-0.040, 0.010, 0.019), "crook": Vector3(-0.040, 0.010, 0.019), "dagger": Vector3(-0.036, 0.022, 0.014), "grace": Vector3(-0.036, 0.022, 0.014), "greatstaff": Vector3(-0.031, 0.030, 0.010),
		"rapier": Vector3(-0.037, 0.016, 0.016), "shortstaff": Vector3(-0.054, 0.009, 0.026), "hallowedAxe": Vector3(-0.037, 0.017, 0.015), "dualstaff": Vector3(-0.031, 0.023, 0.012), "shortbow": Vector3(0.031, 0.025, 0.017)},
	"female": {"longsword": Vector3(-0.034, 0.0, 0.017), "battleaxe": Vector3(-0.034, -0.030, 0.023), "scythe": Vector3(-0.034, -0.030, 0.023), "crook": Vector3(-0.034, -0.030, 0.023), "dagger": Vector3(-0.038, 0.005, 0.018), "grace": Vector3(-0.038, 0.005, 0.018), "greatstaff": Vector3(-0.031, 0.008, 0.014),
		"rapier": Vector3(-0.039, -0.004, 0.020), "shortstaff": Vector3(-0.054, -0.018, 0.030), "hallowedAxe": Vector3(-0.038, -0.005, 0.020), "dualstaff": Vector3(-0.035, 0.006, 0.016), "shortbow": Vector3(0.030, 0.015, 0.020)},
}


## A weapon keeps its size: only the hand that holds it has moved, and a small hand has a small one.
func _fit_weapon(m: MeshInstance3D, path: String) -> void:
	var k := clampf(_bones[People.P + "Hips"].y, 0.72, 1.12)
	var s := m.skin.duplicate() as Skin
	var into: Vector3 = GRIP[body_type].get(path.get_file().get_basename().trim_prefix("Weapon_"), Vector3.ZERO) * _bones[People.P + "RightHand"].y
	for i in s.get_bind_count():
		if s.get_bind_name(i) != "" and skeleton.find_bone(s.get_bind_name(i)) < 0:   # made on a skeleton with hair bones
			s.set_bind_name(i, People.P + "Hips")
		s.set_bind_pose(i, Transform3D(Basis.from_scale(Vector3.ONE * k), into if String(s.get_bind_name(i)).ends_with("Hand") else Vector3.ZERO) * s.get_bind_pose(i))
	m.skin = s
	for i in m.mesh.get_surface_count():      # the ones painted point by point, without a picture
		if m.mesh.surface_get_format(i) & Mesh.ARRAY_FORMAT_COLOR and m.mesh.surface_get_material(i) is BaseMaterial3D:
			(m.mesh.surface_get_material(i) as BaseMaterial3D).vertex_color_use_as_albedo = true


## Bounds big enough for any pose of any build.
const BOUNDS := AABB(Vector3(-1.6, -0.4, -1.6), Vector3(3.2, 3.6, 3.2))



# ---------------- what things are made of ----------------
static func _tex(n: String) -> Texture2D:
	var p := "%s/tex/%s.webp" % [DIR, n]
	return load(p) if ResourceLoader.exists(p) else null


## Skin belongs to one person: its colour is theirs.
func _skin_mat(kind: String, part: String) -> StandardMaterial3D:
	for m in skin_mats:
		if m.resource_name == "Skin_" + part:
			return m
	var m := StandardMaterial3D.new()
	m.resource_name = "Skin_" + part
	var base := "Skin_%s_%s_%s" % [kind, body_type.capitalize(), part]
	if _tex(base) == null:
		base = "Skin_Human_%s_%s" % [body_type.capitalize(), part]
	m.albedo_texture = _tex(base)
	m.normal_enabled = true
	m.normal_texture = _tex(base + "_normal")
	m.roughness_texture = _tex(base + "_rough")
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.roughness = 1.0
	m.metallic_specular = 0.42
	if not kind in ["Clank", "Stone"]:
		m.subsurf_scatter_enabled = true
		m.subsurf_scatter_strength = 0.3
		m.subsurf_scatter_skin_mode = true
	if kind == "Clank":
		m.metallic = 0.75
	var glow := _tex(base + "_glow")
	if glow:
		m.emission_enabled = true
		m.emission_texture = glow
		m.emission_energy_multiplier = 2.2
	if part == "body" and kind in People.BARE_SKIN:
		_put_muscle(m)
	skin_mats.append(m)
	skin_base.append(Color.WHITE)
	return m


## A strong build shows on the skin too: relief and shadows of the muscles, laid over it as far as they go.
func _put_muscle(m: StandardMaterial3D) -> void:
	var much := clampf(float(build.get("muscle", 0.0)), 0.0, 1.0)
	if much <= 0.0:
		return
	var how_much := Image.create(4, 4, false, Image.FORMAT_L8)
	how_much.fill(Color(much, much, much))
	m.detail_enabled = true
	m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	m.detail_mask = ImageTexture.create_from_image(how_much)
	m.detail_albedo = _tex("Muscle_%s_shade" % body_type.capitalize())
	m.detail_normal = _tex("Muscle_%s_normal" % body_type.capitalize())


## Fur and hide have the colour of the skin, horn and iron their own.
const LIKE_SKIN := ["Fur", "Hide", "ScaleTile", "RockTile", "Fin", "Cap", "Whisker"]

func _part_mat(mat: String) -> Material:
	if not mat in LIKE_SKIN:
		return _stuff(mat)
	for m in skin_mats:
		if m.resource_name == mat:
			return m
	var m: StandardMaterial3D
	if mat == "Fur":
		m = _hair_mat("Strands", false)
	else:
		m = _stuff(mat).duplicate()
		if mat == "Fin":
			m.backlight_enabled = true
			m.backlight = Color(0.25, 0.3, 0.3)
	m.resource_name = mat
	skin_mats.append(m)
	skin_base.append(Color(0.62, 0.62, 0.62) if mat == "Fur" else Color.WHITE)
	return m


func _eye_mat(kind: String) -> StandardMaterial3D:
	eye_mat = StandardMaterial3D.new()
	eye_mat.resource_name = "Eyes"
	eye_mat.albedo_texture = _tex("Eye_" + kind)
	eye_mat.roughness = 0.07
	eye_mat.metallic_specular = 0.6
	return eye_mat


func set_eyes(kind: String) -> void:
	if eye_mat and _tex("Eye_" + kind):
		eye_mat.albedo_texture = _tex("Eye_" + kind)
		eye_mat.emission_enabled = kind.begins_with("infernal")   # black, so only the iris glows
		eye_mat.emission_texture = eye_mat.albedo_texture if eye_mat.emission_enabled else null
		eye_mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		eye_mat.emission = Color.WHITE
		eye_mat.emission_energy_multiplier = 1.6


## Strand cards: soft alpha-to-coverage edges, a broad faint sheen along the strands, light
## wrapping round them. Matte like unwashed hair.
func _hair_mat(tex: String, tinted: bool) -> StandardMaterial3D:
	for i in hair_mats.size() if tinted else 0:
		if hair_mats[i].resource_name == tex:
			return hair_mats[i]
	var m := StandardMaterial3D.new()
	m.resource_name = tex
	m.albedo_texture = _tex("Strands" if tex == "Brows" else tex)
	m.vertex_color_use_as_albedo = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if tex != "Strands":
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	else:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.55   # high, because the engine thickens what is far away
		m.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE_AND_TO_ONE
		m.alpha_antialiasing_edge = 0.3
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.68 if tex == "Strands" else 0.8
	m.metallic_specular = 0.22
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	if tex == "Strands":
		m.anisotropy_enabled = true
		m.anisotropy = 0.3
		m.backlight_enabled = true
		m.backlight = Color(0.16, 0.10, 0.07)
	if tinted:
		hair_mats.append(m)
		hair_base.append(Color.WHITE)
	return m


## Cloth, leather and metal of the clothes. look: which of the three painted versions; dye: over it.
static func _cloth(mat: String, look: int, dye: Color) -> Material:
	var key := "%s|%d|%s" % [mat, look, dye.to_html()]
	if _mats.has(key):
		return _mats[key]
	if not mat in ["Peasant", "Ranger"]:
		return _stuff(mat, dye)
	var m := StandardMaterial3D.new()
	m.resource_name = "Cloth_" + mat
	m.albedo_texture = _tex("%s_%d" % [mat, look])
	m.albedo_color = Color(dye.r * 1.5, dye.g * 1.5, dye.b * 1.5)
	m.normal_enabled = true
	m.normal_texture = _tex(mat + "_normal")
	var orm := _tex(mat + "_orm")
	m.ao_enabled = true
	m.ao_texture = orm
	m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.roughness_texture = orm
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.roughness = 1.0
	m.metallic_texture = orm
	m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	m.metallic = 1.0
	m.metallic_specular = 0.35
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats[key] = m
	return m


## Everything else (horn, plate, wool...): tiling pictures by name, see People.STUFF.
static func _stuff(mat: String, dye: Color = Color.WHITE) -> Material:
	if not mat in ["Wool", "Leather", "Fur", "Hide", "Plate", "Mail", "Straw", "Feather"]:
		dye = Color.WHITE
	var key := "stuff|%s|%s" % [mat, dye.to_html()]
	if mat == "Fur" and not _mats.has(key):
		_mats[key] = HeroModel.new()._hair_mat("Strands", false)
		_mats[key].albedo_color = Color(dye.r * 1.3, dye.g * 1.3, dye.b * 1.3)
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.resource_name = mat
		m.albedo_texture = _tex("M_" + mat)
		m.albedo_color = Color(dye.r * 1.6, dye.g * 1.6, dye.b * 1.6) if mat in ["Wool", "Leather"] else dye
		m.normal_enabled = true
		m.normal_texture = _tex("M_%s_normal" % mat)
		m.roughness_texture = _tex("M_%s_orm" % mat)
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.metallic_texture = m.roughness_texture
		m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		m.metallic = 1.0
		m.metallic_specular = 0.35
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.vertex_color_use_as_albedo = true
		match mat:
			"Gossamer":
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				m.backlight_enabled = true
				m.backlight = Color(0.3, 0.32, 0.22)
			"Halo", "Coal":
				m.emission_enabled = true
				m.emission_texture = m.albedo_texture
				m.emission_energy_multiplier = 1.4 if mat == "Halo" else 2.5
		_mats[key] = m
	return _mats[key]


## skin and hair: swatches. Every skin is painted for one swatch of its own.
func tint(skin: Color, hair: Color, _ref: Color = Color.WHITE) -> void:
	var ref: Color = People.PAINT[People.kind(ancestry, "skin", "Human")]
	for i in skin_mats.size():
		if skin_mats[i].resource_name == "Fur":   # strands are painted white
			skin_mats[i].albedo_color = Color(skin.r * 1.15, skin.g * 1.15, skin.b * 1.15)
		else:
			skin_mats[i].albedo_color = skin_base[i] * _tone(skin, TAIL if skin_mats[i].resource_name == "Hide" and ancestry == "infernis" else ref)
	for i in hair_mats.size():
		var k := 1.7 if hair_mats[i].resource_name == "Strands" else 0.9
		hair_mats[i].albedo_color = hair_base[i] * Color(hair.r * k, hair.g * k, hair.b * k).clamp(Color(0.03, 0.028, 0.026), Color(2.2, 2.2, 2.2))


## The tail of an infernis is brown hide, not their red painted skin.
const TAIL := Color(0.78, 0.68, 0.6)


## Nothing in this world is bright: the further a tone is from the painted skin, the more it is greyed.
static func _tone(c: Color, ref: Color) -> Color:
	var t := Color(c.r / ref.r, c.g / ref.g, c.b / ref.b).clamp(Color(0.05, 0.05, 0.05), Color(1.8, 1.8, 1.8))
	if ref.g > ref.r:   # greens come out loud
		t.g *= 0.86
	var g := t.get_luminance()
	return t.lerp(Color(g, g, g), clampf(0.08 + 0.75 * t.s, 0.0, 0.68))


# ---------------- face ----------------
func face_keys() -> Array:
	var names := []
	for mi in face_meshes:
		var am := mi.mesh as ArrayMesh
		if am == null:
			continue
		for i in am.get_blend_shape_count():
			var n := am.get_blend_shape_name(i)
			if not n in names and not n.begins_with("Race_"):
				names.append(n)
	return names


func set_face(key: String, v: float) -> void:
	for mi in face_meshes:
		var i := mi.find_blend_shape_by_name(key)
		if i >= 0:
			mi.set_blend_shape_value(i, v)


# ---------------- animation ----------------
func anim_list() -> Array:
	return ANIM_LABELS if player else []


## The clips are shared by everyone of a sex: only rotations and the hips' place travel, so they fit any build.
func _make_player() -> void:
	if not _moves.has(body_type):
		var scene: Node = (load("%s/Moves_%s.glb" % [DIR, body_type.capitalize()]) as PackedScene).instantiate()
		var lib := (_find(scene, "AnimationPlayer") as AnimationPlayer).get_animation_library("").duplicate() as AnimationLibrary
		scene.free()
		_settle_shoulders(lib)
		var more: Node = (load("%s/Stands_%s.glb" % [DIR, body_type.capitalize()]) as PackedScene).instantiate()
		var stands := (_find(more, "AnimationPlayer") as AnimationPlayer).get_animation_library("")
		for id in stands.get_animation_list():
			lib.add_animation(id, stands.get_animation(id))
		more.free()
		_moves[body_type] = lib
	player = AnimationPlayer.new()
	body.add_child(player)
	player.root_node = player.get_path_to(body)
	player.add_animation_library("", _moves[body_type])


func _resolve(label: String) -> String:
	if player == null:
		return ""
	var way := ["", ""]
	match label:
		"Idle":
			if _ways.is_empty():
				_ways = Stances.rest(armed, who, stance)
				_way = 0
			way = _ways[_way]
			_next_way = Time.get_ticks_msec() / 1000.0 + (26.0 if _way == 0 else 11.0) * (0.7 + 0.6 * randf())
		"Ready":
			way = Stances.ready(armed, stance)
		"Walk", "Run":
			way = [Stances.walk(who, stance) if label == "Walk" else Stances.run(who, stance), Stances.walking(armed)]
	_hold(way[1], 0.4)
	if way[0] != "":
		return way[0] if player.has_animation(way[0]) else ""
	return label if player.has_animation(label) else ""


# The mocap clips lift the collarbones, which hunches the back and pushes the shoulders up
# under clothes.  Hold each collarbone at rest and fold its motion into the upper arm, so the
# arms end up exactly where the clip puts them.
func _settle_shoulders(lib: AnimationLibrary) -> void:
	for an in lib.get_animation_list():
		if not ("_Old" in an or an.begins_with("Pose_") or an == "Swing"):
			continue
		var anim := lib.get_animation(an)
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
	if label in ["Idle", "Ready"]:
		home = label
	var a := _resolve(label)
	if a == "" or player == null:
		return
	var strides := label in ["Walk", "Run"]
	if strides and _pace == 0.0:
		_own_speed = player.speed_scale
		_was_at = global_position if is_inside_tree() else Vector3.ZERO
	elif not strides and _pace > 0.0:
		player.speed_scale = _own_speed
	_pace = Stances.PACE.get(a, 1.4) if strides else 0.0
	var anim := player.get_animation(a)
	var once := label in ONE_SHOTS
	anim.loop_mode = Animation.LOOP_NONE if once else Animation.LOOP_LINEAR
	action_end = Time.get_ticks_msec() / 1000.0 + anim.length - 0.1
	player.play(a, 0.2 if once else 0.4)
	if a.begins_with("Stand_") or a.begins_with("Guard_"):      # two people never move together
		player.seek(fmod(who * 37.0 + _way * 0.37, 1.0) * anim.length)


## What the arms do with the weapon, over the clip: nothing where the clip itself uses it.
func _hold(way: String, time: float) -> void:
	if hold == null:
		if way == "":
			return
		_make_hold()
		time = 0.0
	hold.to(Stances.HOLDS[way], time)


func _make_hold() -> void:
	hold = PoseLayer.new()
	hold.name = "Hold"
	skeleton.add_child(hold)
	skeleton.move_child(hold, 0)      # before the acting, which has the last word


## In a talk nobody looks about: the head keeps to where the body is turned, and gazes start from there.
func attend(on: bool) -> void:
	if skeleton == null or (hold == null and not on):
		return
	if hold == null:
		_make_hold()
	hold.attend_to = 1.0 if on else 0.0


func _process(dt: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if _pace > 0.0 and player:      # the feet go as fast as the ground does
		var way := (global_position - _was_at) * Vector3(1, 0, 1)
		_was_at = global_position
		_speed = lerpf(_speed, way.length() / maxf(dt, 0.001), minf(1.0, dt * 6.0))
		player.speed_scale = clampf(_speed / (_pace * maxf(height, 0.6) / 1.75), 0.65, 1.6) if _speed > 0.15 else 1.0
	# one-shot actions return to idle
	if current_anim in ONE_SHOTS and now >= action_end:
		play(home)
	elif current_anim == "Idle" and _ways.size() > 1 and now > _next_way:      # nobody stands one way for ever
		_way = (_way + 1) % _ways.size()
		play("Idle")



# ---------------- helpers ----------------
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
