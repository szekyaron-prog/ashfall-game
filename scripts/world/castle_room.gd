class_name CastleRoom
extends Node3D
## The Hall of Embers: a castle hall for testing heroes in 3D.
## Stone hall 24 x 14 m, lancet windows on the north wall with the blood moon's red light
## pouring through, pillars, a throne dais, braziers, torches and a chandelier.
##
## Props: any res://assets/props/{id}.glb replaces the built-in placeholder of the same id
## (scaled to the placeholder's size), so downloaded models drop in without code changes.
## Walls between the camera and the hero turn into shadow-only cutaways, like a CRPG.

const W := 12.0      # half length (x)
const D := 7.0       # half depth (z)
const H := 9.0       # wall height
const T := 0.8       # wall thickness
const CELL := 0.2    # walk grid cell
const HERO_R := 0.35
const PROP_DIR := "res://assets/props"
const DAIS_X := 8.6  # the throne dais runs from here to the east wall
const DAIS_H := 0.36
const WINDOWS_X := [-8.0, -4.0, 0.0, 4.0, 8.0]

var stone_wall: ShaderMaterial
var stone_floor: ShaderMaterial
var stone_pillar: ShaderMaterial
var wood: StandardMaterial3D
var wood_dark: StandardMaterial3D
var iron: StandardMaterial3D
var cloth_red: StandardMaterial3D
var gold: StandardMaterial3D
var candle_wax: StandardMaterial3D

var walls := []       # [{node, n: Vector3, p: Vector3, hidden}]
var blockers := []    # Rect2 (xz) or [Vector2 centre, radius]
var occluders := []   # tall props that hide when they stand between camera and hero: {node, c, r, hidden}
var lights := []      # [{light, base, phase, speed}]
var grid: AStarGrid2D
var moon_light: DirectionalLight3D
var fire_tex: Texture2D


func _ready() -> void:
	_materials()
	_environment()
	_shell()
	_dressing()
	_build_grid()


# ---------------- materials ----------------
func _stone(mode: int, a: Color, b: Color, block: Vector2, bump: float = 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/castle_stone.gdshader")
	m.set_shader_parameter("mode", mode)
	m.set_shader_parameter("stone_a", a)
	m.set_shader_parameter("stone_b", b)
	m.set_shader_parameter("block", block)
	m.set_shader_parameter("bump", bump)
	return m


static func mat(c: Color, rough: float = 0.8, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


func _materials() -> void:
	stone_wall = _stone(0, Color(0.27, 0.245, 0.235), Color(0.13, 0.12, 0.12), Vector2(0.95, 0.48))
	stone_wall.set_shader_parameter("moss", 0.25)
	stone_floor = _stone(1, Color(0.26, 0.24, 0.225), Color(0.13, 0.12, 0.115), Vector2(1.3, 0.9), 0.35)
	stone_floor.set_shader_parameter("wet", 0.5)
	stone_floor.set_shader_parameter("mortar", 0.018)
	stone_pillar = _stone(0, Color(0.3, 0.27, 0.25), Color(0.16, 0.145, 0.14), Vector2(1.4, 0.6))
	wood = mat(Color(0.25, 0.15, 0.09), 0.75)
	wood_dark = mat(Color(0.11, 0.07, 0.05), 0.7)
	iron = mat(Color(0.12, 0.115, 0.11), 0.45, 0.85)
	cloth_red = mat(Color(0.32, 0.03, 0.03), 0.95)
	cloth_red.cull_mode = BaseMaterial3D.CULL_DISABLED
	gold = mat(Color(0.62, 0.45, 0.2), 0.35, 1.0)
	candle_wax = mat(Color(0.85, 0.78, 0.62), 0.6)
	candle_wax.emission_enabled = true
	candle_wax.emission = Color(1.0, 0.6, 0.3)
	candle_wax.emission_energy_multiplier = 0.4
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	gt.width = 64
	gt.height = 64
	fire_tex = gt


func _environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.01, 0.005, 0.006)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.3, 0.29, 0.34)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.15
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.1
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 2.5
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.0  # fog only inside the hall (FogVolume below), not in the moonlit night outside
	env.volumetric_fog_albedo = Color(0.9, 0.75, 0.72)
	env.volumetric_fog_anisotropy = 0.55
	env.volumetric_fog_length = 40.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.05
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var fog := FogVolume.new()
	fog.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fog.size = Vector3(W * 2, H, D * 2)
	fog.position = Vector3(0, H / 2, 0)
	var fm := FogMaterial.new()
	fm.density = 0.012
	fm.albedo = Color(0.85, 0.78, 0.75)
	fm.edge_fade = 0.05
	fog.material = fm
	add_child(fog)
	# the blood moon, low behind the north windows: its light only enters through them
	moon_light = DirectionalLight3D.new()
	moon_light.name = "MoonThroughWindows"
	moon_light.light_color = Color(1.0, 0.16, 0.08)
	moon_light.light_energy = 3.2
	moon_light.light_volumetric_fog_energy = 1.6
	moon_light.shadow_enabled = true
	moon_light.shadow_bias = 0.04
	moon_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	moon_light.directional_shadow_max_distance = 60.0
	add_child(moon_light)
	moon_light.look_at_from_position(Vector3(4, 10, -12), Vector3(1, 0, 2))


# ---------------- hall shell ----------------
func _box(size: Vector3, pos: Vector3, m: Material, parent: Node = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	(parent if parent else self).add_child(mi)
	return mi


func _cyl(r_top: float, r_bot: float, h: float, pos: Vector3, m: Material, parent: Node = null, seg: int = 16) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = seg
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = m
	mi.position = pos
	(parent if parent else self).add_child(mi)
	return mi


func _wall_group(nm: String, n: Vector3, p: Vector3) -> Node3D:
	var g := Node3D.new()
	g.name = nm
	add_child(g)
	walls.append({"node": g, "n": n, "p": p, "hidden": false})
	return g


## Pointed (lancet) arch outline in the XY plane: width w, springing at y0, apex at y1.
static func lancet(w: float, sill: float, y0: float, y1: float, steps: int = 10) -> PackedVector2Array:
	var pts := PackedVector2Array([Vector2(-w / 2, sill), Vector2(w / 2, sill), Vector2(w / 2, y0)])
	# each side is a circle arc centred on the opposite springing point (equilateral-ish arch)
	var r := w
	var right := []
	for i in range(1, steps):
		var t := float(i) / steps
		var a := lerpf(0.0, acos(0.5), t)
		var p := Vector2(-w / 2 + r * cos(a), y0 + r * sin(a) * (y1 - y0) / (r * sin(acos(0.5))))
		right.append(p)
	for p in right:
		pts.append(p)
	pts.append(Vector2(0, y1))
	for i in range(right.size() - 1, -1, -1):
		pts.append(Vector2(-right[i].x, right[i].y))
	pts.append(Vector2(-w / 2, y0))
	return pts


func _shell() -> void:
	# floor and its dais
	var fl := _box(Vector3(W * 2 + 2 * T, 0.4, D * 2 + 2 * T), Vector3(0, -0.2, 0), stone_floor)
	fl.name = "Floor"
	_box(Vector3(W - DAIS_X, DAIS_H, 7.0), Vector3((W + DAIS_X) / 2, DAIS_H / 2, 0), stone_floor).name = "Dais"
	_box(Vector3(0.4, DAIS_H / 2, 7.0), Vector3(DAIS_X - 0.2, DAIS_H / 4, 0), stone_floor).name = "DaisStep"
	# ceiling: never seen from the CRPG camera, but it keeps the moonlight out except through the windows
	var ceil := _box(Vector3(W * 2 + 2 * T, 0.4, D * 2 + 2 * T), Vector3(0, H + 0.2, 0), stone_wall)
	ceil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY

	# north wall with the lancet windows
	var north := _wall_group("NorthWall", Vector3(0, 0, 1), Vector3(0, 0, -D))
	var comb := CSGCombiner3D.new()
	north.add_child(comb)
	var slab := CSGBox3D.new()
	slab.size = Vector3(W * 2 + 2 * T, H, T)
	slab.position = Vector3(0, H / 2, -D - T / 2)
	slab.material = stone_wall
	comb.add_child(slab)
	var outline := lancet(1.9, 2.3, 5.6, 7.4)
	for x in WINDOWS_X:
		var hole := CSGPolygon3D.new()
		hole.polygon = outline
		hole.depth = T + 1.0
		hole.operation = CSGShape3D.OPERATION_SUBTRACTION
		hole.position = Vector3(x, 0, -D + 0.5)
		hole.material = stone_pillar
		comb.add_child(hole)
		# mullion and transoms (they throw the window's shadow pattern on the floor)
		_box(Vector3(0.12, 5.1, 0.16), Vector3(x, 4.85, -D - T / 2), stone_pillar, north)
		for ty in [3.9, 5.6]:
			_box(Vector3(1.9, 0.1, 0.12), Vector3(x, ty, -D - T / 2), iron, north)
		var sill := _box(Vector3(2.3, 0.18, 0.5), Vector3(x, 2.28, -D + 0.1), stone_pillar, north)
		sill.name = "Sill"
		var glass := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(1.95, 5.2)
		glass.mesh = q
		var gm := ShaderMaterial.new()
		gm.shader = preload("res://shaders/stained_glass.gdshader")
		glass.material_override = gm
		glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		glass.position = Vector3(x, 2.3 + 2.6, -D - T + 0.1)
		glass.set_meta("no_shadow", true)
		north.add_child(glass)
		# a faint red glow pooling under each window, so the light reads even where the shaft is thin
		var spot := SpotLight3D.new()
		spot.light_color = Color(1.0, 0.18, 0.1)
		spot.light_energy = 2.5
		spot.spot_range = 9.0
		spot.spot_angle = 28.0
		spot.spot_attenuation = 0.8
		spot.light_volumetric_fog_energy = 0.4
		spot.shadow_enabled = false
		north.add_child(spot)
		spot.look_at_from_position(Vector3(x, 6.0, -D - 0.6), Vector3(x + 0.8, 0, -D + 5.0))
	# the night outside
	var sky := MeshInstance3D.new()
	var sq := QuadMesh.new()
	sq.size = Vector2(70, 26)
	sky.mesh = sq
	var skm := ShaderMaterial.new()
	skm.shader = preload("res://shaders/blood_sky_3d.gdshader")
	sky.material_override = skm
	sky.position = Vector3(0, 6, -D - 9)
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sky.set_meta("no_shadow", true)
	north.add_child(sky)
	# corbel band along the top
	_box(Vector3(W * 2, 0.35, 0.3), Vector3(0, 8.0, -D + 0.12), stone_pillar, north)

	# south wall (usually cut away: the camera looks in from this side)
	var south := _wall_group("SouthWall", Vector3(0, 0, -1), Vector3(0, 0, D))
	_box(Vector3(W * 2 + 2 * T, H, T), Vector3(0, H / 2, D + T / 2), stone_wall, south)
	# west wall with the great door
	var west := _wall_group("WestWall", Vector3(1, 0, 0), Vector3(-W, 0, 0))
	var wc := CSGCombiner3D.new()
	west.add_child(wc)
	var ws := CSGBox3D.new()
	ws.size = Vector3(T, H, D * 2)
	ws.position = Vector3(-W - T / 2, H / 2, 0)
	ws.material = stone_wall
	wc.add_child(ws)
	var door_hole := CSGPolygon3D.new()
	door_hole.polygon = lancet(2.6, 0.0, 2.8, 4.4)
	door_hole.depth = 0.5
	door_hole.operation = CSGShape3D.OPERATION_SUBTRACTION
	door_hole.material = stone_pillar
	door_hole.rotation = Vector3(0, PI / 2, 0)
	door_hole.position = Vector3(-W + 0.05, 0, 0)
	wc.add_child(door_hole)
	var door := _box(Vector3(0.12, 4.4, 2.7), Vector3(-W - 0.4, 2.2, 0), wood_dark, west)
	door.name = "GreatDoor"
	for dy in [0.9, 2.2, 3.5]:
		_box(Vector3(0.06, 0.12, 2.6), Vector3(-W - 0.32, dy, 0), iron, west)
	_box(Vector3(W * 0 + 0.3, 0.35, D * 2), Vector3(-W + 0.12, 8.0, 0), stone_pillar, west)
	# east wall behind the throne
	var east := _wall_group("EastWall", Vector3(-1, 0, 0), Vector3(W, 0, 0))
	_box(Vector3(T, H, D * 2 + 2 * T), Vector3(W + T / 2, H / 2, 0), stone_wall, east)
	_box(Vector3(0.3, 0.35, D * 2), Vector3(W - 0.12, 8.0, 0), stone_pillar, east)
	for z in [-2.0, 2.0]:
		_banner(Vector3(W - 0.1, 0, z), -PI / 2, 6.0, east)
	for z in [-4.5, 4.5]:
		_torch(Vector3(W - 0.15, 2.9, z), -PI / 2, east)
	for z in [-4.5, 4.5]:
		_torch(Vector3(-W + 0.15, 2.9, z), PI / 2, west)
	for x in [-6.0, -2.0, 2.0, 6.0]:
		_torch(Vector3(x, 3.1, -D + 0.15), 0.0, north)


# ---------------- dressing (props) ----------------
func _dressing() -> void:
	# two rows of pillars
	for x in [-6.0, -2.0, 2.0, 6.0]:
		for z in [-3.3, 3.3]:
			_prop("pillar", Vector3(x, 0, z), 0.0, _pillar, [Vector2(x, z), 0.75])
	_prop("carpet", Vector3(-0.3, 0, 0), 0.0, _carpet, null)
	_prop("throne", Vector3(10.7, DAIS_H, 0), -PI / 2, _throne, Rect2(10.0, -0.8, 1.6, 1.6))
	for z in [-2.1, 2.1]:
		_prop("brazier", Vector3(DAIS_X - 1.2, 0, z), 0.0, _brazier, [Vector2(DAIS_X - 1.2, z), 0.5])
	_prop("chandelier", Vector3(0, 6.2, 0), 0.0, _chandelier, null)
	_prop("table", Vector3(-8.0, 0, -5.0), 0.0, _table, Rect2(-10.0, -5.6, 4.0, 1.2))
	_prop("bench", Vector3(-8.0, 0, -4.05), 0.0, _bench, Rect2(-9.8, -4.3, 3.6, 0.5))
	_prop("barrels", Vector3(-10.6, 0, 5.6), 0.0, _barrels, Rect2(-11.8, 4.6, 2.4, 2.4))
	_prop("crates", Vector3(-8.6, 0, 6.1), 0.3, _crates, Rect2(-9.4, 5.4, 1.6, 1.6))
	_prop("weapon_rack", Vector3(3.0, 0, 6.6), PI, _weapon_rack, Rect2(1.9, 6.2, 2.2, 0.8))
	_prop("bookshelf", Vector3(-3.0, 0, 6.65), PI, _bookshelf, Rect2(-4.1, 6.2, 2.2, 0.8))
	_prop("candelabrum", Vector3(10.6, DAIS_H, -2.6), 0.0, _candelabrum, [Vector2(10.6, -2.6), 0.4])
	_prop("candelabrum", Vector3(10.6, DAIS_H, 2.6), 0.0, _candelabrum, [Vector2(10.6, 2.6), 0.4])
	_prop("training_dummy", Vector3(5.5, 0, -5.4), 0.4, _dummy, [Vector2(5.5, -5.4), 0.5])
	_prop("chest", Vector3(9.6, DAIS_H, 4.8), -PI / 2, _chest, Rect2(9.1, 4.3, 1.0, 1.0))
	_prop("bones", Vector3(-4.6, 0, -5.9), 0.0, _rubble, null)


## Places a model from assets/props/{id}.glb when present, else the built-in placeholder.
## block: Rect2 (xz) or [centre, radius] the hero cannot walk through.
func _prop(id: String, pos: Vector3, rot: float, fallback: Callable, block) -> Node3D:
	var holder := Node3D.new()
	holder.name = id.to_pascal_case()
	holder.position = pos
	holder.rotation.y = rot
	add_child(holder)
	fallback.call(holder)
	var path := "%s/%s.glb" % [PROP_DIR, id]
	if ResourceLoader.exists(path):
		var size := _local_aabb(holder)
		for ch in holder.get_children():
			ch.queue_free()
		var scene: Node3D = (load(path) as PackedScene).instantiate()
		holder.add_child(scene)
		_fit(scene, size)
	if block != null:
		blockers.append(block)
	if id in ["pillar", "throne", "chandelier", "candelabrum", "weapon_rack", "bookshelf", "training_dummy"]:
		occluders.append({"node": holder, "c": Vector2(pos.x, pos.z), "r": 0.9 if id != "chandelier" else 2.2, "hidden": false})
	return holder


func _fit(scene: Node3D, target: AABB) -> void:
	var box := _local_aabb(scene)
	if box.size.y <= 0.001 or target.size.y <= 0.001:
		return
	var s := target.size.y / box.size.y
	scene.scale = Vector3(s, s, s)
	# stand it on the holder's origin, centred like the placeholder
	var c := box.get_center() * s
	scene.position = Vector3(target.get_center().x - c.x, target.position.y - box.position.y * s, target.get_center().z - c.z)


static func _local_aabb(root: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mi in _meshes(root):
		var m := mi as MeshInstance3D
		var xf := Transform3D.IDENTITY
		var n: Node = m
		while n and n != root:
			if n is Node3D:
				xf = (n as Node3D).transform * xf
			n = n.get_parent()
		var b := xf * m.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


static func _meshes(n: Node, out: Array = []) -> Array:
	if n is MeshInstance3D:
		out.append(n)
	for ch in n.get_children():
		_meshes(ch, out)
	return out


func _pillar(p: Node3D) -> void:
	_box(Vector3(1.3, 0.5, 1.3), Vector3(0, 0.25, 0), stone_pillar, p)
	_cyl(0.55, 0.62, 0.3, Vector3(0, 0.65, 0), stone_pillar, p, 8)
	_cyl(0.46, 0.5, H - 1.6, Vector3(0, 0.8 + (H - 1.6) / 2, 0), stone_pillar, p, 8)
	_cyl(0.7, 0.48, 0.6, Vector3(0, H - 0.5, 0), stone_pillar, p, 8)


func _carpet(p: Node3D) -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(DAIS_X + 9.0, 2.3)
	mi.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/carpet.gdshader")
	mi.material_override = m
	mi.position = Vector3((DAIS_X - 9.0) / 2 + 0.3, 0.012, 0)
	p.add_child(mi)


func _throne(p: Node3D) -> void:
	_box(Vector3(1.2, 0.5, 1.0), Vector3(0, 0.25, 0), wood_dark, p)
	_box(Vector3(1.0, 0.12, 0.85), Vector3(0, 0.56, 0.03), cloth_red, p)
	_box(Vector3(1.3, 2.9, 0.18), Vector3(0, 1.45, -0.5), wood_dark, p)
	for sx in [-0.62, 0.62]:
		_box(Vector3(0.14, 0.45, 0.95), Vector3(sx, 0.72, 0), wood_dark, p)
		_cyl(0.0, 0.1, 0.5, Vector3(sx, 3.1, -0.5), gold, p, 6)
	_cyl(0.0, 0.14, 0.7, Vector3(0, 3.25, -0.5), gold, p, 6)
	_box(Vector3(0.9, 1.9, 0.04), Vector3(0, 1.6, -0.4), cloth_red, p)


func _brazier(p: Node3D) -> void:
	for i in 3:
		var a := TAU * i / 3.0
		var leg := _box(Vector3(0.06, 1.0, 0.06), Vector3(cos(a) * 0.25, 0.5, sin(a) * 0.25), iron, p)
		leg.rotation = Vector3(sin(a) * 0.25, 0, -cos(a) * 0.25)
	_cyl(0.48, 0.25, 0.3, Vector3(0, 1.1, 0), iron, p, 12)
	var coals := _cyl(0.42, 0.42, 0.05, Vector3(0, 1.22, 0), mat(Color(0.05, 0.02, 0.01)), p, 12)
	var cm := coals.material_override as StandardMaterial3D
	cm.emission_enabled = true
	cm.emission = Color(1.0, 0.3, 0.05)
	cm.emission_energy_multiplier = 2.5
	_fire(p, Vector3(0, 1.25, 0), 0.8, 36)
	_flame_light(p, Vector3(0, 1.9, 0), Color(1.0, 0.45, 0.16), 5.0, 9.0, true)


func _torch(pos: Vector3, rot: float, parent: Node3D) -> void:
	var t := Node3D.new()
	t.position = pos
	t.rotation.y = rot
	parent.add_child(t)
	_box(Vector3(0.18, 0.3, 0.06), Vector3(0, -0.1, 0.03), iron, t)
	var stick := _cyl(0.045, 0.03, 0.6, Vector3(0, 0.1, 0.22), wood_dark, t, 8)
	stick.rotation.x = 0.45
	_cyl(0.08, 0.06, 0.14, Vector3(0, 0.38, 0.34), iron, t, 8)
	_fire(t, Vector3(0, 0.45, 0.34), 0.4, 18)
	_flame_light(t, Vector3(0, 0.7, 0.6), Color(1.0, 0.52, 0.22), 3.6, 8.0, false)


func _chandelier(p: Node3D) -> void:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.25
	tm.outer_radius = 1.35
	ring.mesh = tm
	ring.material_override = iron
	p.add_child(ring)
	for i in 4:
		var a := TAU * i / 4.0 + PI / 4
		var ch := _box(Vector3(0.03, 3.4, 0.03), Vector3(cos(a) * 0.65, 1.6, sin(a) * 0.65), iron, p)
		ch.rotation = Vector3(sin(a) * 0.38, 0, -cos(a) * 0.38)
	for i in 10:
		var a := TAU * i / 10.0
		var cp := Vector3(cos(a) * 1.3, 0.12, sin(a) * 1.3)
		_cyl(0.035, 0.04, 0.22, cp, candle_wax, p, 6)
		_fire(p, cp + Vector3(0, 0.15, 0), 0.12, 6)
	_flame_light(p, Vector3(0, 0.3, 0), Color(1.0, 0.62, 0.32), 2.2, 11.0, false)


func _candelabrum(p: Node3D) -> void:
	_cyl(0.05, 0.2, 0.1, Vector3(0, 0.05, 0), iron, p, 8)
	_cyl(0.03, 0.03, 1.5, Vector3(0, 0.8, 0), iron, p, 6)
	_box(Vector3(0.7, 0.03, 0.03), Vector3(0, 1.45, 0), iron, p)
	for x in [-0.35, 0.0, 0.35]:
		_cyl(0.03, 0.035, 0.2, Vector3(x, 1.58, 0), candle_wax, p, 6)
		_fire(p, Vector3(x, 1.72, 0), 0.1, 5)
	_flame_light(p, Vector3(0, 1.9, 0), Color(1.0, 0.62, 0.32), 1.2, 4.5, false)


func _banner(pos: Vector3, rot: float, h: float, parent: Node3D) -> void:
	var b := Node3D.new()
	b.position = pos
	b.rotation.y = rot
	parent.add_child(b)
	var top := 7.6
	_cyl(0.035, 0.035, 1.7, Vector3(0, top, 0.05), iron, b, 6).rotation.z = PI / 2
	_box(Vector3(1.4, h, 0.02), Vector3(0, top - h / 2, 0.08), cloth_red, b)
	_box(Vector3(1.4, 0.08, 0.025), Vector3(0, top - 0.25, 0.09), gold, b)
	_box(Vector3(0.08, h - 0.6, 0.025), Vector3(-0.6, top - h / 2 - 0.1, 0.09), gold, b)
	_box(Vector3(0.08, h - 0.6, 0.025), Vector3(0.6, top - h / 2 - 0.1, 0.09), gold, b)
	# a plain sigil: a crowned diamond
	var dm := _box(Vector3(0.5, 0.5, 0.03), Vector3(0, top - 2.0, 0.1), gold, b)
	dm.rotation.z = PI / 4


func _table(p: Node3D) -> void:
	_box(Vector3(3.6, 0.1, 1.0), Vector3(0, 0.82, 0), wood, p)
	for sx in [-1.6, 1.6]:
		_box(Vector3(0.12, 0.78, 0.8), Vector3(sx, 0.39, 0), wood_dark, p)
	_box(Vector3(3.2, 0.08, 0.08), Vector3(0, 0.3, 0), wood_dark, p)
	# clutter: tankards, a candle, a book
	for i in 4:
		_cyl(0.05, 0.05, 0.14, Vector3(-1.2 + i * 0.7, 0.94, 0.15 * (i % 2)), iron, p, 8)
	_cyl(0.04, 0.04, 0.2, Vector3(0.3, 0.97, -0.2), candle_wax, p, 6)
	_fire(p, Vector3(0.3, 1.1, -0.2), 0.1, 5)
	_box(Vector3(0.35, 0.06, 0.26), Vector3(-0.6, 0.9, -0.2), cloth_red, p)


func _bench(p: Node3D) -> void:
	_box(Vector3(3.4, 0.08, 0.36), Vector3(0, 0.46, 0), wood, p)
	for sx in [-1.5, 1.5]:
		_box(Vector3(0.08, 0.44, 0.3), Vector3(sx, 0.22, 0), wood_dark, p)


func _barrels(p: Node3D) -> void:
	for spec in [[Vector3(0, 0, 0), 0.0], [Vector3(-0.8, 0, 0.3), 0.0], [Vector3(-0.1, 0, -0.85), 0.0]]:
		_barrel(p, spec[0])
	var lying := Node3D.new()
	lying.position = Vector3(0.5, 0.36, 0.7)
	lying.rotation = Vector3(0, 0.5, PI / 2)
	p.add_child(lying)
	_barrel(lying, Vector3(0, -0.5, 0))


func _barrel(p: Node3D, at: Vector3) -> void:
	_cyl(0.33, 0.33, 0.12, at + Vector3(0, 0.06, 0), wood, p, 14)
	_cyl(0.4, 0.33, 0.45, at + Vector3(0, 0.33, 0), wood, p, 14)
	_cyl(0.33, 0.4, 0.45, at + Vector3(0, 0.78, 0), wood, p, 14)
	for y in [0.15, 0.55, 0.95]:
		_cyl(0.39 if y == 0.55 else 0.35, 0.39 if y == 0.55 else 0.35, 0.05, at + Vector3(0, y, 0), iron, p, 14)


func _crates(p: Node3D) -> void:
	_crate(p, Vector3(0, 0.35, 0), 0.7, 0.0)
	_crate(p, Vector3(0.1, 1.0, 0.05), 0.6, 0.4)
	_crate(p, Vector3(-0.75, 0.3, 0.2), 0.6, 0.2)


func _crate(p: Node3D, at: Vector3, s: float, r: float) -> void:
	var c := _box(Vector3(s, s, s), at, wood, p)
	c.rotation.y = r
	for d in [Vector3(1, 0, 0), Vector3(0, 0, 1)]:
		var band := _box(Vector3(s + 0.02, 0.07, s + 0.02), Vector3.ZERO, wood_dark, c)
		band.position.y = s * 0.3
		var band2 := _box(Vector3(s + 0.02, 0.07, s + 0.02), Vector3.ZERO, wood_dark, c)
		band2.position.y = -s * 0.3


func _weapon_rack(p: Node3D) -> void:
	for sx in [-1.0, 1.0]:
		_box(Vector3(0.1, 1.6, 0.1), Vector3(sx, 0.8, 0), wood_dark, p)
	for y in [0.25, 1.35]:
		_box(Vector3(2.1, 0.08, 0.14), Vector3(0, y, 0), wood_dark, p)
	for i in 5:
		var x := -0.75 + i * 0.37
		var spear := _cyl(0.02, 0.02, 2.0, Vector3(x, 1.05, 0.1), wood, p, 6)
		spear.rotation.x = -0.12
		_cyl(0.0, 0.045, 0.25, Vector3(x, 2.15, 0.23), iron, p, 4)
	var shield := _cyl(0.38, 0.38, 0.05, Vector3(0, 0.8, 0.2), wood, p, 16)
	shield.rotation.x = PI / 2
	_cyl(0.1, 0.1, 0.08, Vector3(0, 0.8, 0.24), iron, p, 10).rotation.x = PI / 2


func _bookshelf(p: Node3D) -> void:
	_box(Vector3(2.0, 2.4, 0.06), Vector3(0, 1.2, -0.22), wood_dark, p)
	for sx in [-0.98, 0.98]:
		_box(Vector3(0.06, 2.4, 0.5), Vector3(sx, 1.2, 0), wood_dark, p)
	var cols := [Color(0.3, 0.06, 0.05), Color(0.12, 0.1, 0.07), Color(0.2, 0.15, 0.08), Color(0.08, 0.1, 0.12)]
	for row in 4:
		var y := 0.1 + row * 0.58
		_box(Vector3(1.9, 0.05, 0.48), Vector3(0, y, 0), wood, p)
		var x := -0.9
		var k := row * 7
		while x < 0.85:
			var w := 0.05 + 0.04 * ((k * 37) % 5) / 4.0
			var h := 0.3 + 0.12 * ((k * 53) % 7) / 6.0
			_box(Vector3(w, h, 0.3), Vector3(x + w / 2, y + 0.025 + h / 2, 0.02), mat(cols[k % cols.size()], 0.8), p)
			x += w + 0.008
			k += 1


func _dummy(p: Node3D) -> void:
	_box(Vector3(0.6, 0.1, 0.6), Vector3(0, 0.05, 0), wood_dark, p)
	_cyl(0.05, 0.05, 1.8, Vector3(0, 0.9, 0), wood, p, 8)
	_box(Vector3(1.1, 0.08, 0.08), Vector3(0, 1.4, 0), wood, p)
	var straw := mat(Color(0.45, 0.36, 0.18), 1.0)
	_cyl(0.2, 0.24, 0.7, Vector3(0, 1.25, 0), straw, p, 10)
	var head := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.32
	head.mesh = sm
	head.material_override = straw
	head.position = Vector3(0, 1.8, 0)
	p.add_child(head)


func _chest(p: Node3D) -> void:
	_box(Vector3(1.0, 0.5, 0.6), Vector3(0, 0.25, 0), wood_dark, p)
	var lid := _cyl(0.3, 0.3, 1.0, Vector3(0, 0.5, 0), wood_dark, p, 10)
	lid.rotation.z = PI / 2
	lid.scale = Vector3(1, 1, 1)
	for x in [-0.35, 0.35]:
		_box(Vector3(0.06, 0.82, 0.64), Vector3(x, 0.4, 0), iron, p)
	_box(Vector3(0.12, 0.14, 0.04), Vector3(0, 0.45, 0.32), gold, p)


func _rubble(p: Node3D) -> void:
	var bone := mat(Color(0.62, 0.57, 0.48), 0.7)
	for i in 7:
		var r := _cyl(0.025, 0.03, 0.35 + 0.05 * (i % 3), Vector3(-0.5 + i * 0.16, 0.03, 0.1 * sin(i * 2.3)), bone, p, 6)
		r.rotation = Vector3(PI / 2, i * 0.9, 0)
	var skull := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.11
	sm.height = 0.2
	skull.mesh = sm
	skull.material_override = bone
	skull.position = Vector3(0.6, 0.09, 0.0)
	p.add_child(skull)


# ---------------- fire and light ----------------
func _fire(p: Node3D, at: Vector3, size: float, amount: int) -> void:
	var fp := GPUParticles3D.new()
	fp.amount = amount
	fp.lifetime = 0.8
	fp.position = at
	fp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fp.set_meta("no_shadow", true)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = size * 0.22
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 12.0
	pm.initial_velocity_min = size * 0.6
	pm.initial_velocity_max = size * 1.2
	pm.gravity = Vector3(0, size * 0.8, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.1
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.6))
	sc.add_point(Vector2(0.3, 1.0))
	sc.add_point(Vector2(1, 0.0))
	var sct := CurveTexture.new()
	sct.curve = sc
	pm.scale_curve = sct
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.85, 0.45, 1.0))
	ramp.add_point(0.35, Color(1.0, 0.45, 0.1, 0.9))
	ramp.set_color(ramp.get_point_count() - 1, Color(0.6, 0.05, 0.02, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = ramp
	pm.color_ramp = gt
	fp.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(size * 0.5, size * 0.6)
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	fm.vertex_color_use_as_albedo = true
	fm.albedo_texture = fire_tex
	fm.albedo_color = Color(1.25, 0.85, 0.6, 0.7)
	q.material = fm
	fp.draw_pass_1 = q
	p.add_child(fp)


func _flame_light(p: Node3D, at: Vector3, col: Color, energy: float, rng: float, shadow: bool) -> void:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = 1.4
	l.shadow_enabled = shadow
	l.light_volumetric_fog_energy = 0.25
	p.add_child(l)
	lights.append({"light": l, "base": energy, "phase": randf() * 10.0, "speed": randf_range(7.0, 11.0)})


func _process(_dt: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for f in lights:
		var ph: float = f["phase"]
		var sp: float = f["speed"]
		var n := sin(t * sp + ph) * 0.5 + sin(t * sp * 2.3 + ph * 1.7) * 0.3 + sin(t * sp * 0.37 + ph) * 0.2
		(f["light"] as OmniLight3D).light_energy = float(f["base"]) * (0.88 + 0.12 * n)


## Walls standing between the camera and the room become shadow-only, so the hall stays lit right.
## Pillars and other tall props between the camera and the hero (focus) do the same.
func update_cutaway(cam: Vector3, focus: Vector3 = Vector3.INF) -> void:
	if focus != Vector3.INF:
		var a := Vector2(cam.x, cam.z)
		var b := Vector2(focus.x, focus.z)
		var ab := b - a
		var l2 := maxf(ab.length_squared(), 0.0001)
		for o in occluders:
			var c: Vector2 = o["c"]
			var t := clampf((c - a).dot(ab) / l2, 0.0, 1.0)
			var hide: bool = (t > 0.05 and t < 1.0 and c.distance_to(a + ab * t) < float(o["r"]) and c.distance_to(b) > 0.4) or c.distance_to(a) < float(o["r"]) * 2.0
			if hide != o["hidden"]:
				o["hidden"] = hide
				_set_cut(o["node"], hide)
	for w in walls:
		var outside: bool = (cam - (w["p"] as Vector3)).dot(w["n"]) < 0.0
		if outside == w["hidden"]:
			continue
		w["hidden"] = outside
		_set_cut(w["node"], outside)


func _set_cut(n: Node, cut: bool) -> void:
	if n is GeometryInstance3D:
		var g := n as GeometryInstance3D
		if g.has_meta("no_shadow"):
			g.visible = not cut
		else:
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if cut else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for ch in n.get_children():
		_set_cut(ch, cut)


# ---------------- walking ----------------
func floor_height(x: float, _z: float) -> float:
	if x >= DAIS_X:
		return DAIS_H
	if x >= DAIS_X - 0.4:
		return DAIS_H / 2
	return 0.0


func _build_grid() -> void:
	grid = AStarGrid2D.new()
	var lo := Vector2(-W + HERO_R, -D + HERO_R)
	var hi := Vector2(W - HERO_R, D - HERO_R)
	grid.region = Rect2i(0, 0, int((hi.x - lo.x) / CELL) + 1, int((hi.y - lo.y) / CELL) + 1)
	grid.cell_size = Vector2(CELL, CELL)
	grid.offset = lo
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	for x in grid.region.size.x:
		for y in grid.region.size.y:
			var p := grid.get_point_position(Vector2i(x, y))
			if _blocked(p):
				grid.set_point_solid(Vector2i(x, y), true)


func _blocked(p: Vector2) -> bool:
	for b in blockers:
		if b is Rect2:
			if (b as Rect2).grow(HERO_R).has_point(p):
				return true
		elif p.distance_to(b[0]) < float(b[1]) + HERO_R:
			return true
	return false


func cell_of(pos: Vector3) -> Vector2i:
	var c := Vector2i(roundi((pos.x - grid.offset.x) / CELL), roundi((pos.z - grid.offset.y) / CELL))
	return c.clamp(Vector2i.ZERO, grid.region.size - Vector2i.ONE)


func walkable(c: Vector2i) -> bool:
	return grid.is_in_boundsv(c) and not grid.is_point_solid(c)


## The nearest walkable cell to a point (spiral search).
func nearest_walkable(pos: Vector3) -> Vector2i:
	var c := cell_of(pos)
	if walkable(c):
		return c
	for r in range(1, 30):
		var best := Vector2i(-1, -1)
		var bd := INF
		for dx in range(-r, r + 1):
			for dy in [-r, r]:
				for q in [Vector2i(c.x + dx, c.y + dy), Vector2i(c.x + dy, c.y + dx)]:
					if walkable(q):
						var d := Vector2(q - c).length()
						if d < bd:
							bd = d
							best = q
		if best.x >= 0:
			return best
	return c


func to_world(c: Vector2i) -> Vector3:
	var p := grid.get_point_position(c)
	return Vector3(p.x, floor_height(p.x, p.y), p.y)


## A smoothed walking path (string-pulled over the grid).
func find_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var a := nearest_walkable(from)
	var b := nearest_walkable(to)
	var cells := grid.get_id_path(a, b)
	var out := PackedVector3Array()
	if cells.is_empty():
		return out
	var anchor := 0
	var keep := [cells[0]]
	for i in range(2, cells.size()):
		if not _clear(cells[anchor], cells[i]):
			keep.append(cells[i - 1])
			anchor = i - 1
	keep.append(cells[cells.size() - 1])
	for c in keep.slice(1):
		out.append(to_world(c))
	if out.size() > 0 and b == cell_of(to) and walkable(cell_of(to)):
		out[out.size() - 1] = Vector3(to.x, floor_height(to.x, to.z), to.z)
	return out


func _clear(a: Vector2i, b: Vector2i) -> bool:
	var n := maxi(absi(b.x - a.x), absi(b.y - a.y)) * 2
	for i in range(n + 1):
		var t := float(i) / maxf(1.0, n)
		var p := Vector2(a).lerp(Vector2(b), t)
		# check the cells around the sample so the hero never clips a corner
		for q in [Vector2i(floori(p.x), floori(p.y)), Vector2i(ceili(p.x), ceili(p.y)), Vector2i(floori(p.x), ceili(p.y)), Vector2i(ceili(p.x), floori(p.y))]:
			if not walkable(q):
				return false
	return true
