class_name Kit
## Shared building blocks for the 3D scenes: noise textures, materials, simple shapes,
## and props that swap to a real model as soon as assets/props/{id}.glb exists.

const PROP_DIR := "res://assets/props"
static var _tex := {}


static func noise(kind: String = "soft") -> Texture2D:
	if _tex.has(kind):
		return _tex[kind]
	var n := FastNoiseLite.new()
	n.seed = 7 + kind.length()
	n.fractal_octaves = 5
	var size := 512
	var normal := false
	match kind:
		"soft":
			n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
			n.frequency = 0.012
		"ripple":
			n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
			n.frequency = 0.02
			n.domain_warp_enabled = true
			n.domain_warp_amplitude = 22.0
			normal = true
		"rock_n":
			n.noise_type = FastNoiseLite.TYPE_CELLULAR
			n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
			n.frequency = 0.012
			n.domain_warp_enabled = true
			n.domain_warp_amplitude = 35.0
			normal = true
		"grain_n":
			n.noise_type = FastNoiseLite.TYPE_SIMPLEX
			n.frequency = 0.06
			normal = true
	var img := n.get_seamless_image(size, size)
	if normal:
		img.bump_map_to_normal_map(9.0 if kind != "grain_n" else 5.0)
	img.generate_mipmaps(normal)
	_tex[kind] = ImageTexture.create_from_image(img)
	return _tex[kind]


static func planks(axis: int = 2, a := Color(0.2, 0.12, 0.07), b := Color(0.08, 0.05, 0.033), board: float = 0.24, wet: float = 0.4, moss: float = 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/planks.gdshader")
	m.set_shader_parameter("noise", noise())
	m.set_shader_parameter("axis", axis)
	m.set_shader_parameter("wood_a", a)
	m.set_shader_parameter("wood_b", b)
	m.set_shader_parameter("board", board)
	m.set_shader_parameter("wet", wet)
	m.set_shader_parameter("moss", moss)
	return m


static func mat(c: Color, rough: float = 0.8, metal: float = 0.0, bump: String = "", scale: float = 0.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if bump != "":
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * scale
		m.normal_enabled = true
		m.normal_texture = noise(bump)
		m.normal_scale = 1.2
	return m


## Triplanar ground or stone from assets/textures/{id}_*.png. wet lowers the roughness.
static func surface(id: String, scale: float = 0.3, tint := Color.WHITE, wet: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var d := "res://assets/textures/%s_" % id
	m.albedo_texture = load(d + "albedo.png")
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = load(d + "normal.png")
	m.normal_scale = 1.3
	m.roughness_texture = load(d + "orm.png")
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.roughness = 1.0 - wet
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	return m


static func glow(c: Color, energy: float = 3.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	return m


static func box(parent: Node, size: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	return shape(parent, bm, pos, m, rot)


static func cyl(parent: Node, r_top: float, r_bot: float, h: float, pos: Vector3, m: Material, rot := Vector3.ZERO, seg: int = 14) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = seg
	cm.rings = 1
	return shape(parent, cm, pos, m, rot)


static func ball(parent: Node, r: float, pos: Vector3, m: Material, scale := Vector3.ONE) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 20
	sm.rings = 12
	var mi := shape(parent, sm, pos, m)
	mi.scale = scale
	return mi


static func shape(parent: Node, mesh: Mesh, pos: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi


## A straight beam or rope between two points.
static func beam(parent: Node, a: Vector3, b: Vector3, r: float, m: Material, seg: int = 6) -> MeshInstance3D:
	var mi := cyl(parent, r, r, a.distance_to(b), (a + b) / 2.0, m, Vector3.ZERO, seg)
	var d := (b - a).normalized()
	mi.basis = Basis(Quaternion(Vector3.UP, d)) if absf(d.y) < 0.9999 else Basis.IDENTITY
	return mi


static func lamp(parent: Node, pos: Vector3, c := Color(1.0, 0.6, 0.28), energy: float = 2.0, reach: float = 8.0, shadow: bool = false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = c
	l.light_energy = energy
	l.omni_range = reach
	l.omni_attenuation = 1.4
	l.shadow_enabled = shadow
	parent.add_child(l)
	return l


static func has_prop(id: String) -> bool:
	return ResourceLoader.exists("%s/%s.glb" % [PROP_DIR, id])


## The real model for id, resting on the ground at pos, scaled so its largest side is `size` metres.
static func prop(parent: Node, id: String, pos: Vector3, size: float, yaw: float = 0.0) -> Node3D:
	if not has_prop(id):
		return null
	var n: Node3D = (load("%s/%s.glb" % [PROP_DIR, id]) as PackedScene).instantiate()
	var holder := Node3D.new()
	parent.add_child(holder)
	holder.add_child(n)
	var box := bounds(n)
	var big := maxf(box.size.x, maxf(box.size.y, box.size.z))
	var k := size / maxf(0.001, big)
	n.transform = Transform3D(Basis().scaled(Vector3.ONE * k), -Vector3(box.get_center().x, box.position.y, box.get_center().z) * k) * n.transform
	holder.position = pos
	holder.rotation.y = yaw
	return holder


## Bounds of all meshes under n, in n's parent space (works before entering the tree).
static func bounds(n: Node3D) -> AABB:
	var out := [AABB(), true]
	_grow(n, Transform3D.IDENTITY, out)
	return out[0]


static func _grow(n: Node, xf: Transform3D, out: Array) -> void:
	var t := xf
	if n is Node3D:
		t = xf * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var b: AABB = t * (n as MeshInstance3D).mesh.get_aabb()
		out[0] = b if out[1] else (out[0] as AABB).merge(b)
		out[1] = false
	for ch in n.get_children():
		_grow(ch, t, out)


static func particles(parent: Node, pos: Vector3, amount: int, life: float, m: ParticleProcessMaterial, size: Vector2, tex: Texture2D = null, additive: bool = false, col := Color.WHITE) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.process_material = m
	p.position = pos
	var q := QuadMesh.new()
	q.size = size
	var qm := StandardMaterial3D.new()
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qm.vertex_color_use_as_albedo = true
	qm.albedo_color = col
	qm.albedo_texture = tex if tex else dot()
	if additive:
		qm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	q.material = qm
	p.draw_pass_1 = q
	parent.add_child(p)
	return p


static func dot() -> Texture2D:
	if _tex.has("dot"):
		return _tex["dot"]
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	_tex["dot"] = gt
	return gt


static func sea(parent: Node, size: Vector2, pos: Vector3, cells: float = 1.0) -> MeshInstance3D:
	var pm := PlaneMesh.new()
	pm.size = size
	pm.subdivide_width = int(size.x / cells)
	pm.subdivide_depth = int(size.y / cells)
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/sea.gdshader")
	m.set_shader_parameter("noise", noise())
	m.set_shader_parameter("ripple", noise("ripple"))
	var mi := shape(parent, pm, pos, m)
	mi.extra_cull_margin = 4.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Joins a node's own meshes into one, a surface for each material: far fewer things to draw.
static func bake(n: Node3D) -> MeshInstance3D:
	var sets := {}
	for c in n.get_children():
		var mi := c as MeshInstance3D
		if mi == null or mi.material_override == null or mi.get_child_count() > 0:
			continue
		if not sets.has(mi.material_override):
			sets[mi.material_override] = SurfaceTool.new()
		(sets[mi.material_override] as SurfaceTool).append_from(mi.mesh, 0, mi.transform)
		n.remove_child(mi)
		mi.queue_free()
	var out := ArrayMesh.new()
	for m in sets:
		(sets[m] as SurfaceTool).commit(out)
		out.surface_set_material(out.get_surface_count() - 1, m)
	var one := MeshInstance3D.new()
	one.mesh = out
	n.add_child(one)
	return one


## A lumpy boulder: a sphere pushed in and out by noise.
static func rock_mesh(seed_n: int, rough: float = 0.45, seg: int = 28) -> ArrayMesh:
	var key := "rock%d_%.2f_%d" % [seed_n, rough, seg]
	if _tex.has(key):
		return _tex[key]
	var n := FastNoiseLite.new()
	n.seed = seed_n
	n.frequency = 0.9
	n.fractal_octaves = 4
	n.noise_type = FastNoiseLite.TYPE_CELLULAR
	n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	var n2 := FastNoiseLite.new()
	n2.seed = seed_n + 9
	n2.frequency = 0.7
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := seg / 2
	for r in rings + 1:
		for s in seg + 1:
			var th := PI * r / rings
			var ph := TAU * (s % seg) / seg
			var v := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
			var d := 1.0 + n2.get_noise_3dv(v) * rough * 1.1 + (n.get_noise_3dv(v * 1.6) + 0.5) * rough * 0.9
			st.set_uv(Vector2(float(s) / seg, float(r) / rings))
			st.add_vertex(v * d)
	for r in rings:
		for s in seg:
			var i := r * (seg + 1) + s
			for q in [i, i + 1, i + seg + 1, i + 1, i + seg + 2, i + seg + 1]:
				st.add_index(q)
	st.generate_normals()
	st.generate_tangents()
	_tex[key] = st.commit()
	return _tex[key]
