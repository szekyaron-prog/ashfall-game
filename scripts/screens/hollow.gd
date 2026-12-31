extends WildScreen
## The Hollow Wood and the burrow in it: a voice, the thing it comes out of, and what was in its
## belly. Everything said is in assets/data/hollow.json. zone "hollow" is the wood, "burrow" the den.

const Hollow = preload("res://scripts/world/hollow.gd")
const MAN := "A man's voice"
var stag: Stag
var fallen: Actor               # the one who sat down in the burrow
var remains: Actor              # the man who was inside
var gone_t := 0.0


static func night(zone_name: String) -> Dictionary:
	if zone_name == "burrow":
		return {"high": Color(0, 0, 0), "low": Color(0, 0, 0), "cloud": Color(0, 0, 0), "sun_energy": 0.0, "ambient": 4.0, "ambient_col": Color(0.36, 0.43, 0.46),
			"fog": Color(0.016, 0.02, 0.022), "fog_density": 0.02, "volumetric": 0.022, "exposure": 1.5, "saturation": 0.7}
	var o := {"high": Color(0.012, 0.017, 0.024), "low": Color(0.05, 0.066, 0.074), "cloud": Color(0.012, 0.016, 0.02), "glow": Color(0.36, 0.44, 0.46), "glow_power": 0.2, "cover": 0.7,
		"sun_dir": Vector3(-0.35, 0.55, -0.75), "sun": Color(0.55, 0.7, 0.82), "sun_energy": 2.6, "ambient": 6.5, "ambient_col": Color(0.27, 0.37, 0.42),
		"fog": Color(0.036, 0.051, 0.058), "fog_density": 0.024, "fog_sky": 0.97, "scatter": 0.2, "volumetric": 0.009, "shafts": 0.6, "exposure": 1.4, "saturation": 0.64}
	if Mood.plain():
		o["ambient"] *= 2.2
		o["sun_energy"] *= 6.0
		o["fog_density"] = 0.024
	return o


func enter(p: Dictionary) -> void:
	var st: Dictionary = p.get("state", {})
	if not st.get("zone", "") in ["hollow", "burrow"]:
		st["zone"] = "hollow"
		st["pos"] = [Hollow.X, 7.4]
		st["yaw"] = PI
	p["state"] = st
	super(p)
	if not flag("hollow_in"):
		mark("hollow_in")
		_auto("The Hollow Wood")
		await wait(2.0)
		narrate(line("h_enter"), true)


# ---------------- the places ----------------
func load_zone(z: String) -> void:
	zone = z
	state["zone"] = z
	if land:
		viewport.remove_child(body)
		land.queue_free()
		(mood["node"] as Node).queue_free()
		(mood["sun"] as Node).queue_free()
	else:
		lines = lines.merged(JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/hollow.json"))["narration"], true)
	things.clear()
	floats.clear()
	stag = null
	remains = null
	fight = null
	land = Hollow.new()
	viewport.add_child(land)
	land.build(z != "burrow")
	mood = Mood.make(viewport, night(z))
	land.mirror(night(z))
	viewport.add_child(body)
	body.hero.visible = true
	_first_person_body()
	pos = Vector2(state["pos"][0], state["pos"][1])
	vel = Vector2.ZERO
	yaw_t = state["yaw"]
	cam_yaw = yaw_t
	pitch_t = 0.0
	ground_y = land.height(pos.x, pos.y)
	arm(state["weapon"])
	if z == "burrow":
		_dress_burrow()
	else:
		_dress_hollow()
	_sounds()


func _sounds() -> void:
	if fight and fight.on:
		return
	if zone == "burrow":
		Sfx.scene({"amb_cave": -11.0, "heartbeat": -24.0}, 2.0)
		Music.play("music_den", 5.0)
		return
	Sfx.scene({"village_wind": -15.0, "amb_forest": -22.0}, 2.0)
	Music.play("music_night", 6.0)


func among_trees() -> float:
	return 1.0 if zone != "burrow" else 0.0


func _dress_hollow() -> void:
	thing("back", "Go back down to the village", Vector2(Hollow.X, 9.6), 1.2, _to_village, Callable(), false, 3.0)
	thing("bivouac", "Search the camp", Hollow.BIVOUAC, 0.4, _bivouac, Callable(), true, 2.8)
	thing("rubbed", "Look at the bark", Hollow.RUBBED + Vector2(-0.4, -0.4), 1.7, func(): await _read_once("h_rubbed", "h_rubbed"), Callable(), true, 2.8)
	thing("boots", "Look at the boots", Vector2(Hollow.X + 3.4, -72.6), 0.2, func(): await _read_once("h_boots", "h_boots"), func(): return flag("stag_dead"), true, 2.8)
	thing("mouth", "Crawl in under the roots", Hollow.MOUTH + Vector2(0, 0.6), 0.9, _crawl_in, func(): return flag("stag_dead"), true, 2.9)
	stag = Stag.new()
	land.add_child(stag)
	stag.ground = land.height
	if flag("stag_dead"):
		var at: Array = state.get("stag_at", [Hollow.X, -62.0, 0.0, 1.0])
		stag.global_position = land.at3(Vector2(at[0], at[1]))
		stag.facing = at[2]
		stag.fall = at[3]
		stag.lie()
		_spill(true)
		return
	fight = DeerFight.new()
	fight.setup(self)
	stag.global_position = land.at3(Hollow.STANDS)
	stag.facing = 0.62
	stag.rotation.y = 0.62
	stag.eyes(0.0)
	stag.play("tree", 0.0, 60.0)
	stag.visible = not flag("stag_seen")


func _to_village() -> void:
	busy = true
	play = false
	await fade_wait(1.0, 1.4)
	Game.go("village", {"character": hero_c, "path": path_name, "run": run_id, "state": state})


func _bivouac() -> void:
	await _reach_out(true)
	narrate(line("h_camp"), true)
	narrate(line("h_pot"))
	mark("stag_names")


## Quests ask for the voice before the stag, so it is heard on the way in.
func _voice(key: String, then: String) -> void:
	mark(key)
	Sfx.play("choke2", -13.0, 0.7)
	await say(MAN, line(key), 1.6)
	narrate(line(then))


# ---------------- one of the trees ----------------
func _reveal() -> void:
	busy = true
	vel = Vector2.ZERO
	Music.stop(0.6)
	Sfx.scene({"heartbeat": -12.0}, 0.4)
	_watch(stag, 9.5)
	await wait(0.8)
	stag.look_at_p = cam_p
	stag.play("tree_turn", 0.0, 2.2)
	stag.eyes(3.5)
	Sfx.play_at("hit_wood", stag, -4.0, 0.5)
	narrate(line("h_tree"), true)
	await wait(3.0)
	stag.play("tree_speak", 2.8, 5.0)
	Sfx.play_at("choke2", stag, 3.0, 0.7)
	await say(MAN, line("h_voice_1"), 1.8)
	narrate(line("h_mouth_open"), true)
	await wait(1.2)
	stag.play("", 0.0, 3.0)
	await wait(0.9)
	stag.go(Vector2(Hollow.X - 19.0, -57.0), 3.4)
	gone_t = 5.0
	await wait(1.8)
	mark("stag_seen")
	busy = false
	Sfx.scene({"village_wind": -15.0, "amb_forest": -22.0}, 4.0)
	Music.play("music_night", 8.0)
	refresh_objective()
	_auto("The Hollow Wood")


## Keeps the eyes on something for a while.
func _watch(who: Stag, secs: float) -> void:
	var t := 0.0
	while t < secs and is_instance_valid(who) and busy:
		await tick
		var dt := get_process_delta_time() * Game.story_speed
		t += dt
		var g := aim_at(cam_p, who.head_pos().lerp(who.chest_pos(), 0.3))
		yaw_t = lerp_angle(yaw_t, g.x, 1.0 - exp(-dt * 2.6))
		pitch_t = lerpf(pitch_t, clampf(g.y, -0.5, 0.6), 1.0 - exp(-dt * 2.6))


# ---------------- what was in its belly ----------------
func burst() -> void:
	state["stag_at"] = [snappedf(stag.global_position.x, 0.01), snappedf(stag.global_position.z, 0.01), snappedf(stag.facing, 0.01), stag.fall]
	stag.tear()
	Sfx.play_at("hit_flesh", stag, 6.0, 0.45)
	Sfx.play_at("splash", stag, 4.0, 0.6)
	Sfx.play_at("crash", stag, -8.0, 0.55)
	shake = 1.5
	var gore := int(Game.settings["goreLevel"])
	var at := stag.belly_pos()
	var out := (Vector3(pos.x, at.y, pos.y) - at).normalized()
	if gore > 0:
		blur = 0.35
		ease_blur(0.0, 1.4)
		for l in [[34, 0.34, 7.5, 0.95, Color(0.14, 0.005, 0.004, 0.95)], [16, 1.1, 3.6, 1.3, Color(0.1, 0.012, 0.01, 0.5)]]:
			var p := Mood.smoke(land, at + out * 0.4, l[0] * gore, l[1], Vector3(0.35, 0.3, 0.35), l[4], l[2], l[3])
			var m := p.process_material as ParticleProcessMaterial
			m.direction = out + Vector3(0, 0.45, 0)
			m.spread = 52.0
			m.gravity = Vector3(0, -9.0, 0)
			p.one_shot = true
			p.explosiveness = 0.97
		_chunks(at, out, 7 * gore)
	else:
		Mood.smoke(land, at + out * 0.4, 30, 1.2, Vector3(0.5, 0.4, 0.5), Color(0.2, 0.2, 0.18, 0.4), 2.4, 1.6).one_shot = true
	_spill(false)
	await wait(1.4)


## Pieces that fly, fall and stay.
func _chunks(from: Vector3, out: Vector3, n: int) -> void:
	var meat := Stag._meat(Color(0.17, 0.02, 0.016), 0.2, 3.0)
	for i in n:
		var c := Kit.shape(land, Kit.rock_mesh(1 + i % 6, 0.5, 10), from, meat)
		c.scale = Vector3(randf_range(0.5, 1.6), randf_range(0.4, 0.8), 1.0) * randf_range(0.025, 0.075)
		var side := out.rotated(Vector3.UP, randf_range(-1.1, 1.1)) * randf_range(0.8, 4.2)
		var to := from + side
		to.y = land.height(to.x, to.z) + 0.015
		var tw := create_tween()
		var secs := randf_range(0.45, 0.85)
		var top := from.y + randf_range(0.2, 1.3)
		tw.tween_method(func(t: float):
			c.position = from.lerp(to, t)
			c.position.y = lerpf(from.y, to.y, t * t) + (top - from.y) * 4.0 * t * (1.0 - t)
			c.rotation = Vector3(t * 9.0, t * 6.0, 0), 0.0, 1.0, secs)


## The man, his scythe and his armour. at_once: they have been lying there for a while.
func _spill(at_once: bool) -> void:
	var a: Array = state.get("stag_at", [Hollow.X, -62.0, 0.0, 1.0])
	var yaw: float = a[2]
	var out := Vector2(cos(yaw), -sin(yaw)) * float(a[3])            # the side its belly is on
	var along := Vector2(sin(yaw), cos(yaw))
	var from: Vector2 = Vector2(a[0], a[1]) + out * 0.55
	var to: Vector2 = Vector2(a[0], a[1]) + out * 1.95 + along * 0.1
	land.block(Vector2(a[0], a[1]), 0.85)
	land.block(Vector2(a[0], a[1]) + along * 1.0, 0.6)
	land.block(Vector2(a[0], a[1]) - along * 1.0, 0.6)
	remains = Actor.person("male", "", [], Cast.HOB)
	land.add_child(remains)
	_rot(remains.hero)
	remains.snap(land.at3(to, -0.02) if at_once else land.at3(from, 0.05), atan2(out.x, out.y) + 0.7)
	remains.pose("dead_side", 0.0)
	for m in HeroModel._all(remains, "MeshInstance3D") + HeroModel._all(stag, "MeshInstance3D"):
		(m as MeshInstance3D).layers = 2      # the blood lies under him, not on him
	if remains.hero.player:
		remains.hero.player.speed_scale = 0.0
	var gear := Node3D.new()
	gear.name = "Gear"
	land.add_child(gear)
	gear.position = land.at3(to)
	var tool_at := out * 0.75 - along * 0.15
	_lay("scythe", gear, Vector3(tool_at.x, 0.09, tool_at.y), atan2(along.x, along.y) + 0.35).name = "scythe"
	_drop("vigil_helm", gear, along * 0.85 + out * 0.35, Vector3(-70, 40, 20))
	_drop("vigil_gauntlets", gear, along * 0.7 - out * 0.35, Vector3(90, 20, 0))
	_drop("vigil_greaves", gear, -along * 1.05 + out * 0.1, Vector3(88, 75, 0))
	_stripped("deer_belly")
	for i in (20 if int(Game.settings["goreLevel"]) > 0 else 0):     # what it all lies in
		var q := to + Vector2(randfn(0, 0.55), randfn(0, 0.55)) - out * 0.4
		var d := Decal.new()
		d.cull_mask = 1
		d.texture_albedo = Mood.puff()
		d.modulate = Color(0.13, 0.006, 0.005)
		d.albedo_mix = 0.9
		var r := randf_range(0.7, 1.9)
		d.size = Vector3(r, 0.6, r)
		land.add_child(d)
		d.position = land.at3(q)
	if not at_once:
		var tw := create_tween()
		tw.tween_property(remains, "global_position", land.at3(to, -0.02), 0.75).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		gear.visible = false
		tw.tween_callback(func(): gear.visible = true; Sfx.play("chain", -8.0, 0.8))
	lootable("deer_belly", to + out * 0.35, 0.35, Callable(), 2.7)


## Weeks in there: no colour left, and wet through.
static func _rot(h: HeroModel) -> void:
	var n := FastNoiseLite.new()
	n.seed = 7
	n.frequency = 0.016
	n.fractal_octaves = 5
	var rot := Image.create(256, 256, true, Image.FORMAT_RGB8)
	var mask := Image.create(256, 256, true, Image.FORMAT_RGB8)
	for y in 256:
		for x in 256:
			var k := clampf(0.5 + n.get_noise_2d(x, y) * 1.4, 0.0, 1.0)
			rot.set_pixel(x, y, Color(0.045, 0.06, 0.03).lerp(Color(0.24, 0.03, 0.02), k))
			var v := smoothstep(0.42, 0.62, 0.5 + n.get_noise_2d(x + 700, y) * 1.3)
			mask.set_pixel(x, y, Color(v, v, v))
	rot.generate_mipmaps()
	mask.generate_mipmaps()
	for m in h.skin_mats:
		m.albedo_color = Color(0.6, 0.6, 0.46)
		m.detail_enabled = true
		m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MIX
		m.detail_mask = ImageTexture.create_from_image(mask)
		m.detail_albedo = ImageTexture.create_from_image(rot)
		m.roughness_texture = null
		m.roughness = 0.42
		m.subsurf_scatter_enabled = false
		m.metallic_specular = 0.45
	for m in h.hair_mats:
		m.albedo_color = m.albedo_color * Color(0.3, 0.2, 0.16)
	if h.outfit_node:
		for mi in HeroModel._all(h.outfit_node, "MeshInstance3D"):
			for i in (mi as MeshInstance3D).mesh.get_surface_count():
				var m := (mi as MeshInstance3D).get_active_material(i) as BaseMaterial3D
				if m and not m in h.skin_mats:
					m = m.duplicate()
					m.albedo_color = m.albedo_color * Color(0.75, 0.4, 0.3)
					m.roughness_texture = null
					m.roughness = 0.6
					m.metallic_texture = null
					m.metallic = 0.0
					m.metallic_specular = 0.6
					(mi as MeshInstance3D).set_surface_override_material(i, m)


## A weapon lying flat on the ground, its haft along yaw.
func _lay(id: String, parent: Node3D, at: Vector3, yaw: float) -> Node3D:
	var hold := Node3D.new()
	parent.add_child(hold)
	hold.position = at
	hold.rotation.y = yaw
	var sc: Node3D = (load(HeroModel.weapon_for(id)) as PackedScene).instantiate()
	for m in HeroModel._all(sc, "MeshInstance3D"):
		var src := m as MeshInstance3D
		if src.skin == null:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = src.mesh
		for i in src.mesh.get_surface_count():
			mi.set_surface_override_material(i, src.get_active_material(i))
		# its longest side along Z, its thinnest one up
		var pts: PackedVector3Array = src.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var mid := Vector3.ZERO
		for q in pts:
			mid += q / pts.size()
		var far := Vector3.ZERO
		for q in pts:
			if (q - mid).length() > far.length():
				far = q - mid
		var z := far.normalized()
		var x := Vector3.ZERO
		for q in pts:
			var d := (q - mid) - z * (q - mid).dot(z)
			if d.length() > x.length():
				x = d
		x = x.normalized()
		mi.transform = Transform3D(Basis(x, z.cross(x), z), mid).affine_inverse()
		hold.add_child(mi)
	sc.free()
	return hold


## A piece of the harness, lying about.
func _drop(id: String, parent: Node3D, at: Vector2, tip: Vector3) -> void:
	var h := Node3D.new()
	h.name = id
	parent.add_child(h)
	h.rotation_degrees = tip
	var o := Items.info(id)
	for g in o.get("pic", o["wear"]):
		var at_: PackedStringArray = String(g[0]).split("/")
		var scene: Node3D = (load("%s/Wear_%s_Male.glb" % [HeroModel.DIR, at_[0]]) as PackedScene).instantiate()
		for mi in HeroModel._all(scene, "MeshInstance3D"):
			if String(mi.name) == at_[1]:
				var m := MeshInstance3D.new()
				m.mesh = mi.mesh
				for i in m.mesh.get_surface_count():
					m.set_surface_override_material(i, HeroModel._cloth(String(m.mesh.surface_get_material(i).resource_name), int(g[1]), Color.html(g[2])))
				h.add_child(m)
		scene.free()
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for m in HeroModel._all(h, "MeshInstance3D"):
		var b: AABB = parent.global_transform.affine_inverse() * (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()
		lo = lo.min(b.position)
		hi = hi.max(b.end)
	var c := (lo + hi) / 2.0
	h.position += Vector3(at.x - c.x, 0.015 - lo.y, at.y - c.z)


## What has been taken is gone from the bodies too.
func loot(id: String) -> Dictionary:
	var took: Dictionary = await super(id)
	if id in ["deer_belly", "felled_soldier"] and is_inside_tree():
		_stripped(id)
		if not took.is_empty():
			_auto("The Hollow Wood" if id == "deer_belly" else "The Stag's Burrow")
	return took


func _still(id: String, piece: String) -> bool:
	return not Loot.opened(state, id) or (state["loot"][id] as Dictionary).has(piece)


func _stripped(id: String) -> void:
	if id == "deer_belly":
		for n in land.get_node("Gear").get_children():
			n.visible = _still(id, n.name)
		return
	var on: Array = Cast.ANSEL["outfit"].duplicate()
	for p in ["vigil_plate", "vigil_pauldrons", "vigil_cuisses"]:
		if _still(id, p):
			on += Items.info(p)["wear"].filter(func(g): return not String(g[0]).begins_with("Ranger") and g[0] != "Gear/Mail")
	fallen.hero.set_outfit(on)


# ---------------- the burrow ----------------
func _crawl_in() -> void:
	play = false
	busy = true
	narrate(line("h_mouth"), true)
	await fade_wait(1.0, 1.5)
	state["pos"] = [Hollow.HOLE.x, Hollow.HOLE.y - 0.9]
	state["yaw"] = PI
	load_zone("burrow")
	play = true
	busy = false
	mark("burrow_in")
	refresh_objective()
	_auto("The Stag's Burrow")
	await wait(0.4)
	fade_to(0.0, 2.5)


func _crawl_out() -> void:
	play = false
	busy = true
	await fade_wait(1.0, 1.2)
	state["pos"] = [Hollow.MOUTH.x, Hollow.MOUTH.y + 2.2]
	state["yaw"] = 0.0
	load_zone("hollow")
	play = true
	busy = false
	refresh_objective()
	_auto("The Hollow Wood")
	await wait(0.4)
	fade_to(0.0, 2.0)


func _dress_burrow() -> void:
	thing("out", "Crawl back out", Hollow.HOLE + Vector2(0, 0.9), 1.0, _crawl_out, Callable(), false, 2.2)
	thing("nest", "Look into the nest", Hollow.NEST, 0.3, func(): await _read_once("h_nest", "h_nest"), Callable(), true, 2.7)
	thing("letters", "Read the wall", Vector2(Hollow.X - 3.5, -429.0), 1.4, func(): await _read_once("h_letters", "h_letters"), Callable(), true, 2.7)
	thing("wall", "Look at the scratches beside him", Hollow.SOLDIER + Vector2(-0.95, -0.35), 1.1, func(): await _read_once("h_answer", "h_answer"), Callable(), true, 2.3)
	var s := Actor.person("male", "", [], Cast.ANSEL)
	land.add_child(s)
	_dusk(s)
	s.snap(Vector3(Hollow.SOLDIER.x, land.height(Hollow.SOLDIER.x, Hollow.SOLDIER.y), Hollow.SOLDIER.y), -0.5)
	s.pose("dead_sit", 0.0)
	if s.hero.player:
		s.hero.player.speed_scale = 0.0
	land.block(Hollow.SOLDIER, 0.45)
	var gear := Node3D.new()
	gear.name = "Gear"
	land.add_child(gear)
	gear.position = Vector3(Hollow.SOLDIER.x, 0, Hollow.SOLDIER.y)
	_lay("longsword", gear, Vector3(-0.75, 0.05, 0.55), 2.2)
	fallen = s
	_stripped("felled_soldier")
	lootable("felled_soldier", Hollow.SOLDIER, 0.35, Callable(), 2.7)


# ---------------- guidance and every frame ----------------
func _triggers() -> void:
	if zone == "burrow":
		if not flag("den_soldier") and pos.distance_to(Hollow.SOLDIER) < 4.6:
			mark("den_soldier")
			narrate(line("h_soldier"), true)
			refresh_objective()
		return
	if flag("stag_dead"):
		return
	if not flag("h_voice") and pos.y < -8.0:
		_voice("h_voice", "h_voice_after")
	elif not flag("stag_seen") and pos.y < -30.0 and pos.distance_to(Hollow.STANDS) < 6.4:
		_reveal()
	elif not fight.on and pos.distance_to(Hollow.GLADE) < Hollow.GLADE_R - 1.6:
		mark("stag_seen")
		book.close()
		draw_blade()
		fight.begin()


func _nudge() -> void:
	var key := "h_nudge_in"
	if zone == "burrow":
		key = "h_nudge_burrow"
	elif flag("stag_dead"):
		key = "h_nudge_after"
	narrate(line(key))
	nudge_n += 1


func _weather(dt: float) -> void:
	if gone_t > 0.0 and stag and not fight.on:
		gone_t -= dt
		if gone_t <= 0.0 or stag.goal == null and gone_t < 3.0:
			gone_t = 0.0
			stag.visible = false


func is_night() -> bool:
	return true


func _spent(id: String) -> bool:
	match id:
		"rubbed", "boots": return flag("h_" + id)
		"nest", "letters": return flag("h_" + id)
		"wall": return flag("h_answer")
		"bivouac": return flag("stag_names")
	return false


# ---------------- saving ----------------
func save_now(kind: String) -> bool:
	if not can_save() and kind != "Auto Save":
		return false
	return _store("The Stag's Burrow" if zone == "burrow" else "The Hollow Wood", kind)


func can_skip() -> bool:
	return false