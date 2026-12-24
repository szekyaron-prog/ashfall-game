extends Screen
## Character creation: steps on the left, choices in the middle-left,
## the rotating 3D hero on a pedestal, and a live character sheet on the right.

const STEPS := [["ancestry", "Ancestry", "Your blood and body"], ["community", "Community", "Where you were raised"],
	["class", "Class", "Your calling"], ["subclass", "Subclass", "Your specialty"], ["traits", "Traits", "Your strengths"],
	["align", "Alignment", "What you answer to"], ["look", "Appearance", "How the world sees you"], ["bio", "Biography", "Name and past"]]
const ROMAN := ["I", "II", "III", "IV", "V", "VI", "VII", "VIII"]
const DOMAIN_COL := {"arcana": Color8(185, 138, 224), "blade": Color8(224, 106, 90), "bone": Color8(216, 204, 180), "codex": Color8(122, 160, 224),
	"grace": Color8(224, 138, 192), "midnight": Color8(138, 138, 200), "sage": Color8(138, 192, 122), "splendor": Color8(232, 200, 106), "valor": Color8(224, 160, 90)}
const KIND_COL := {"Ancestry": Color8(138, 122, 90), "Community": Color8(74, 122, 138), "Hope Feature": UI.HOPE, "Class": UI.BLOOD_BRIGHT, "Subclass": Color8(138, 74, 192)}
const STAGE := Rect2(800, 132, 620, 840)
const P_BOTTOM := 972.0
const CM = preload("res://scripts/character.gd")

var d: Dictionary
var c = {}
var step = 0
var path = "Strenuous"
var yaw = 0.35
var yaw_vel = 0.0
var dragging = false
var dist = 5.0
var dist_target = 5.0
var target_y = 0.95
var pop = 1.0
var focus = -1
var mesh_key = ""
var mesh_cache = {}

var viewport: SubViewport
var camera: Camera3D
var hero: MeshInstance3D
var verdict := ""       # what The Voice saw, waiting for a yes or a no
var said := ""
var asked := -1  # the question The Voice last read out
var real: HeroModel  # Blender characters, when present
var align := {}       # assets/data/alignment.json
var look_tab := 0
var slider_drag := ""
var shape_shown := {}
var look_key := 0
var helm := false       # try on the class's helm or hood
var embers: GPUParticles2D


func _init() -> void:
	super()
	background = "stage"
	music = "music_vision"
	vignette = 0.6
	d = Game.data
	align = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/alignment.json"))
	c = new_character()
	_build_stage()


func _build_stage() -> void:
	var bg = ColorRect.new()
	bg.size = Vector2(1920, 1080)
	bg.show_behind_parent = true
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bm = ShaderMaterial.new()
	bm.shader = preload("res://shaders/stage_bg.gdshader")
	bg.material = bm
	add_child(bg)

	var box = SubViewportContainer.new()
	box.position = STAGE.position
	box.size = STAGE.size
	box.stretch = true
	box.show_behind_parent = true
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	viewport = SubViewport.new()
	viewport.size = Vector2i(STAGE.size)
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	box.add_child(viewport)
	camera = Camera3D.new()
	camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(15.0)) * STAGE.size.y / 1080.0))
	camera.near = 0.05
	camera.far = 50.0
	viewport.add_child(camera)
	var mat = ShaderMaterial.new()
	mat.shader = preload("res://shaders/character.gdshader")
	var ped = MeshInstance3D.new()
	ped.mesh = CM.pedestal()
	ped.material_override = mat
	viewport.add_child(ped)
	hero = MeshInstance3D.new()
	hero.material_override = mat
	viewport.add_child(hero)
	if HeroModel.available():
		real = HeroModel.new()
		viewport.add_child(real)
		hero.visible = false
		_add_lights()

	embers = GPUParticles2D.new()
	embers.amount = 160
	embers.lifetime = 9.0
	embers.preprocess = 9.0
	embers.position = Vector2(STAGE.get_center().x, 1100)
	embers.show_behind_parent = true
	var pm = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(330, 10, 0)
	pm.direction = Vector3(0, -1, 0)
	pm.spread = 10.0
	pm.initial_velocity_min = 40.0
	pm.initial_velocity_max = 120.0
	pm.gravity = Vector3(0, -6, 0)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 3.0
	pm.scale_min = 1.0
	pm.scale_max = 2.6
	pm.color = Color(1.0, 0.38, 0.16)
	var ramp = Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0))
	ramp.add_point(0.1, Color(1, 1, 1, 1))
	ramp.set_color(ramp.get_point_count() - 1, Color(1, 1, 1, 0))
	var gt = GradientTexture1D.new()
	gt.gradient = ramp
	pm.color_ramp = gt
	embers.process_material = pm
	embers.texture = preload("res://scripts/backdrop.gd")._dot_texture()
	var add = CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	embers.material = add
	embers.visibility_rect = Rect2(-400, -1200, 800, 1300)
	add_child(embers)


func _add_lights() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.34, 0.34)
	env.ambient_light_energy = 1.3
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = false
	var we := WorldEnvironment.new()
	we.environment = env
	viewport.add_child(we)
	var key := DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.88, 0.78)
	key.light_energy = 2.2
	key.shadow_enabled = true
	viewport.add_child(key)
	key.look_at_from_position(Vector3(2.5, 4.0, 3.0), Vector3.ZERO)
	for spec in [[Vector3(-2.0, 2.6, -2.4), Color(1.0, 0.16, 0.08), 4.0], [Vector3(2.4, 1.6, -2.2), Color(1.0, 0.28, 0.12), 3.5], [Vector3(-3.0, 1.6, 3.0), Color(0.6, 0.7, 0.72), 2.5], [Vector3(0.0, 1.7, 2.6), Color(1.0, 0.9, 0.82), 1.6]]:
		var o := OmniLight3D.new()
		o.position = spec[0]
		o.light_color = spec[1]
		o.light_energy = spec[2]
		o.omni_range = 8.0
		viewport.add_child(o)


func new_character() -> Dictionary:
	var traits = {}
	for t in d["TRAITS"]:
		traits[t["id"]] = null
	return {"name": "", "pronouns": "they/them", "ancestry": "human", "community": null, "cls": null, "subclass": null,
		"traits": traits, "skin": CM.SKIN_TONES["default"][1], "hair": CM.HAIR_COLORS[1], "hairStyle": "Rough", "beard": "", "eyes": "", "complexion": "", "shape": {}, "experiences": ["", ""], "body": "female", "face": {}, "alignment": null, "answers": []}


# ---------- rules ----------
func derive() -> Dictionary:
	return Game.derive(c)


func is_done(s: String) -> bool:
	match s:
		"ancestry": return c["ancestry"] != null
		"community": return c["community"] != null
		"class": return c["cls"] != null
		"subclass": return c["subclass"] != null
		"traits":
			for v in c["traits"].values():
				if v == null:
					return false
			return true
		"align": return c["alignment"] != null
		"look": return true
		"bio":
			if String(c["name"]).strip_edges() == "":
				return false
			for e in c["experiences"]:
				if String(e).strip_edges() == "":
					return false
			return true
	return false


func all_done() -> bool:
	for s in STEPS:
		if not is_done(s[0]):
			return false
	return true


# ---------- lifecycle ----------
func enter(p: Dictionary) -> void:
	if p.has("path"):
		path = p["path"]
	if p.get("fresh", true):
		c = new_character()
		step = 0
	look_tab = int(p.get("tab", 0))
	helm = p.get("helm", false)
	c.merge(p.get("look", {}), true)
	if p.has("step"):
		step = int(p["step"])
		for i in p.get("answers", []):
			answer(int(i))
	if p.get("name", "") != "":
		c["name"] = p["name"]
	focus = -1


func update(dt: float) -> void:
	if not dragging:
		yaw_vel *= 0.94
		yaw += yaw_vel + (dt * 0.25 if absf(yaw_vel) < 0.002 else 0.0)
	dist += (dist_target - dist) * minf(1.0, dt * 3)
	if real:
		_update_real()
	var key = "%s|%s|%s|%s|%s" % [c["ancestry"], c["cls"] if c["cls"] else "none", c["skin"], c["hair"], c["hairStyle"]]
	if real:
		key = "real|%s|%s" % [c["ancestry"], c["body"]]
	if key != mesh_key and real:
		mesh_key = key
		var hs: float = _real_scale()
		target_y = maxf(0.75, 0.52 * real.height * hs)
		dist_target = maxf(4.3, 1.0 + 2.7 * real.height * hs)
		pop = 0.0
	elif key != mesh_key:
		mesh_key = key
		if not mesh_cache.has(key):
			if mesh_cache.size() > 24:
				mesh_cache.clear()
			mesh_cache[key] = CM.build(c["ancestry"], c["cls"] if c["cls"] else "none", c["skin"], c["hair"], c["hairStyle"])
		hero.mesh = mesh_cache[key]
		var h = CM.model_height(c["ancestry"])
		target_y = 0.88 * h
		dist_target = 3.3 + 2.6 * h
		pop = 0.0
	pop = minf(1.0, pop + dt * 3)
	var e = 1.0 - pow(1.0 - pop, 3)
	var sc = 0.92 + 0.08 * e
	hero.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc, sc)), Vector3.ZERO)
	if real:
		var hs: float = _real_scale() * sc
		real.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(hs, hs, hs)), Vector3.ZERO)
	camera.look_at_from_position(Vector3(0, target_y + 0.35, dist), Vector3(0, target_y, 0))
	if focus >= 0:
		queue_redraw()


func _real_scale() -> float:
	# an ancestry with its own model is already at true size; the shared human one is scaled
	return 1.0 if real and real.own_body else CM.model_height(c["ancestry"])


func _update_real() -> void:
	var types := HeroModel.body_types(c["ancestry"])
	if types.is_empty():
		return
	if not c["body"] in types:
		c["body"] = types[0]
	var styles := HeroModel.hair_styles(c["ancestry"], c["body"])
	if styles.is_empty():
		c["hairStyle"] = ""
	elif not c["hairStyle"] in styles:
		c["hairStyle"] = "Rough"
	if not c["beard"] in HeroModel.beard_styles(c["ancestry"], c["body"]):
		c["beard"] = ""
	var cls = Game.by_id(d["CLASSES"], c["cls"]) if c["cls"] else null
	if not slider_drag in SHAPE.keys():      # a new build is a new body: not while the slider is still moving
		shape_shown = c["shape"].duplicate()
	var now := c.duplicate()
	now["shape"] = shape_shown
	now["helm"] = helm
	var key := now.hash()
	if key != look_key:
		look_key = key
		real.dress_as(now, cls["weapons"] if cls else [], c["cls"] + "+helm" if helm and cls else "")
		queue_redraw()      # the face sliders on offer depend on the head


func play_anim(label: String) -> void:
	if real:
		real.play(label)


# ---------- input ----------
func mouse_down(pos: Vector2, button: int) -> void:
	if button == MOUSE_BUTTON_LEFT and STAGE.has_point(pos):
		var on_btn = false
		for b in buttons:
			if (b[0] as Rect2).has_point(pos):
				on_btn = true
		if not on_btn:
			dragging = true
			return
	focus = -1
	super(pos, button)


func mouse_up(_pos: Vector2, _button: int) -> void:
	dragging = false
	slider_drag = ""


func mouse_move(pos: Vector2, rel: Vector2) -> void:
	if slider_drag != "":
		set_slider(slider_drag, pos.x)
	if dragging:
		yaw += rel.x * 0.01
		yaw_vel = rel.x * 0.01


func wheel(dy: float) -> void:
	if STAGE.has_point(mouse):
		dist_target = clampf(dist_target - dy * 0.3, 2.2, 9.0)


func key(e: InputEventKey) -> void:
	if focus >= 0:
		match e.keycode:
			KEY_BACKSPACE:
				set_field(field().left(-1) if field().length() > 0 else "")
			KEY_ENTER, KEY_KP_ENTER, KEY_TAB:
				focus = focus + 1 if focus < 2 else -1
			KEY_ESCAPE:
				focus = -1
		return
	match e.keycode:
		KEY_ESCAPE:
			back()
		KEY_ENTER, KEY_KP_ENTER:
			next()


func text_input(s: String) -> void:
	if focus >= 0:
		var lim = 28 if focus == 0 else 32
		set_field((field() + s).left(lim))


func field() -> String:
	return c["name"] if focus == 0 else c["experiences"][focus - 1]


func set_field(v: String) -> void:
	if focus == 0:
		c["name"] = v
	else:
		c["experiences"][focus - 1] = v


# ---------- actions ----------
func back() -> void:
	if step > 0:
		step -= 1
	else:
		Game.go("path")


func next() -> void:
	if step < STEPS.size() - 1:
		if STEPS[step + 1][0] == "subclass" and c["cls"] == null:
			return
		step += 1
		return
	if all_done():
		var hero_c = c.duplicate(true)
		var run := "%d-%d" % [int(Time.get_unix_time_from_system()), randi() % 10000]
		Game.store_save({"name": "The Contrition", "path": path, "progress": 1, "kind": "Auto Save", "tint": "crimson",
			"hero": c["name"], "character": hero_c, "run": run, "state": {"zone": "ship"}})
		Game.go("intro", {"character": hero_c, "path": path, "run": run})


func randomize_all() -> void:
	var a: Dictionary = d["ANCESTRIES"].pick_random()
	var k: Dictionary = d["CLASSES"].pick_random()
	c["ancestry"] = a["id"]
	c["community"] = d["COMMUNITIES"].pick_random()["id"]
	c["cls"] = k["id"]
	c["subclass"] = k["subclasses"].pick_random()["id"]
	var vals = [2, 1, 1, 0, 0, -1]
	vals.shuffle()
	var i = 0
	for t in d["TRAITS"]:
		c["traits"][t["id"]] = vals[i]
		i += 1
	c["answers"] = []
	for q in align["questions"]:
		c["answers"].append(randi() % q["a"].size())
	c["alignment"] = judge()
	c["skin"] = CM.skin_tones(a["id"]).pick_random()
	c["hair"] = CM.HAIR_COLORS.pick_random()
	c["hairStyle"] = CM.HAIR_STYLES.pick_random()
	if real:
		c["body"] = HeroModel.body_types(c["ancestry"]).pick_random()
		var styles := HeroModel.hair_styles(c["ancestry"], c["body"])
		if not styles.is_empty():
			c["hairStyle"] = styles.pick_random()
		var beards := HeroModel.beard_styles(c["ancestry"], c["body"])
		c["beard"] = beards.pick_random() if not beards.is_empty() and randf() < 0.6 else ""
		c["eyes"] = "" if randf() < 0.5 else People.EYES.pick_random()
		c["complexion"] = ["", "", "Weathered", "Old"].pick_random()
		if c["complexion"] == "Old":
			c["hair"] = ["#8a8478", "#e6e1d6", "#4a4038"].pick_random()
		c["shape"] = {}
		for part in SHAPE:
			c["shape"][part] = snappedf(randf_range(0.2, 0.8), 0.01)
		c["face"] = {}
		var keys := real.face_keys()
		keys.shuffle()
		for key in keys.slice(0, 6):
			c["face"][key] = snappedf(randf_range(0.2, 0.8), 0.01)


## The alignment the five answers add up to.
## Four or more of the five the same way (a sum of 3 or 5) set a side.
func judge() -> String:
	var law := 0
	var good := 0
	for i in c["answers"].size():
		var a: Array = align["questions"][i]["a"][c["answers"][i]]
		law += int(a[1])
		good += int(a[2])
	var l := "lawful" if law >= 3 else ("chaotic" if law <= -3 else "neutral")
	var g := "good" if good >= 3 else ("evil" if good <= -3 else "neutral")
	return "true neutral" if l == "neutral" and g == "neutral" else "%s %s" % [l, g]


func leave() -> void:
	Sfx.hush()


func answer(i: int) -> void:
	if c["answers"].size() >= align["questions"].size():
		return
	Sfx.hush()
	c["answers"].append(i)
	if c["answers"].size() >= align["questions"].size():
		c["alignment"] = judge()
		verdict = String(align["verdict"]).replace("{a}", c["alignment"])
		said = ""
		Sfx.speak("The Voice", verdict)


## The player accepts what The Voice saw, or refuses it and chooses.
func reply(yes: bool) -> void:
	said = align["yes" if yes else "no"][1]
	verdict = ""
	Sfx.speak("The Voice", said)


func ask_again() -> void:
	verdict = ""
	said = ""
	asked = -1
	c["answers"] = []
	c["alignment"] = null


func pick(f: String, v) -> void:
	if f == "ancestry":
		c["ancestry"] = v
		var tones = CM.skin_tones(v)
		if not c["skin"] in tones:
			c["skin"] = tones[1]
	elif f == "cls":
		if c["cls"] != v:
			c["subclass"] = null
		c["cls"] = v
	else:
		c[f] = v


func set_trait(tid: String, v: int) -> void:
	c["traits"][tid] = null if c["traits"][tid] == v else v


func suggest() -> void:
	var k = Game.by_id(d["CLASSES"], c["cls"])
	var i = 0
	for t in d["TRAITS"]:
		c["traits"][t["id"]] = int(k["suggested"][i])
		i += 1


func clear_traits() -> void:
	for t in d["TRAITS"]:
		c["traits"][t["id"]] = null


func use_idea(idea: String) -> void:
	var ex: Array = c["experiences"]
	for j in ex.size():
		if String(ex[j]).strip_edges() == "":
			ex[j] = idea
			return
	ex[1] = idea


func cycle_pronouns() -> void:
	var opts = ["they/them", "she/her", "he/him", "it/its"]
	c["pronouns"] = opts[(opts.find(c["pronouns"]) + 1) % 4]


func set_step(i: int) -> void:
	step = i
	Sfx.hush()
	asked = -1


func set_focus(i: int) -> void:
	focus = i


# ---------- drawing ----------
func draw_screen() -> void:
	UI.title_bar(self, "Forge your Hero", 20, 70)
	var r = UI.text(self, path, "fell_i", 26, UI.BONE_DIM, Vector2(1880, 44), "mr")
	UI.tex(self, UI.ornament("sigil", 40, 16, "#a39a8d"), Vector2(r.position.x - 48, r.get_center().y - 8))
	tip(r.grow_individual(60, 5, 0, 5), "Path: " + path, "Your chosen difficulty. Go back to change it.", "", "Path")
	draw_steps()
	draw_choice()
	draw_sheet()
	draw_anim_buttons()
	UI.text(self, "DRAG TO TURN · SCROLL TO ZOOM", "serif", 16, UI.BONE_FAINT, Vector2(STAGE.get_center().x, STAGE.position.y + 6), "tc", 3)
	var a = Game.by_id(d["ANCESTRIES"], c["ancestry"])
	var k = Game.by_id(d["CLASSES"], c["cls"])
	UI.text(self, c["name"] if c["name"] != "" else a["name"], "black", 56, UI.BONE, Vector2(STAGE.get_center().x, STAGE.end.y - 70), "bc", 0, true)
	UI.text(self, (a["name"] + " " + (k["name"] if k else "")).strip_edges(), "fell_i", 24, UI.BONE_DIM, Vector2(STAGE.get_center().x, STAGE.end.y - 38), "bc")
	var fb = Rect2(30, 1000, 130, 56)
	UI.button(self, fb, "Back", btn(fb, back))
	var rb = Rect2(180, 1000, 240, 56)
	UI.button(self, rb, "Let Fate Decide", btn(rb, randomize_all))
	tip(rb, "Let Fate Decide", "Roll for a random ancestry, community, class, traits and look. You can change anything afterwards.", "", "Action")
	var last = step == STEPS.size() - 1
	var done = all_done()
	var nw = 290.0 if last else 130.0
	var nb = Rect2(1890 - nw, 1000, nw, 56)
	var ok = not last or done
	UI.button(self, nb, "Begin your Journey" if last else "Next", btn(nb, next, ok), ok, last and done)
	if last and not done:
		var missing = []
		for s in STEPS:
			if not is_done(s[0]):
				missing.append(s[1])
		tip(nb, "Not ready", "Missing: " + ", ".join(missing))


func draw_steps() -> void:
	for i in STEPS.size():
		var sid: String = STEPS[i][0]
		var r = Rect2(30, 140 + i * 86, 250, 76)
		var disabled = sid == "subclass" and c["cls"] == null
		var hov = btn(r, set_step.bind(i), not disabled)
		var act = i == step
		if act:
			UI.frame(self, r, true, UI.rgba(18, 13, 14, 235), 0)
		var dc = Vector2(r.position.x + 34, r.get_center().y)
		if act:
			UI.diamond(self, dc, 22, UI.BLOOD)
		var done = is_done(sid)
		UI.diamond(self, dc, 22, UI.BONE if act else (UI.BLOOD_BRIGHT if done else Color8(90, 84, 78)), true)
		var col = UI.BONE if act or hov else (UI.BONE_FAINT if disabled else UI.BONE_DIM)
		UI.text(self, ROMAN[i], "serif_b", 16, col, dc, "c")
		UI.text(self, STEPS[i][1], "fell", 26, col, Vector2(r.position.x + 70, r.position.y + 10))
		UI.text(self, STEPS[i][2], "serif_i", 17, UI.BONE_FAINT, Vector2(r.position.x + 70, r.position.y + 44))
		if done:
			UI.diamond(self, Vector2(r.end.x - 18, r.get_center().y), 6, UI.BLOOD_BRIGHT)


func tile_grid(items: Array, x: float, y: float, cols: int, w: float, h: float, selected, on: Callable, tipf: Callable = Callable(), sub: Callable = Callable()) -> float:
	var gap = 8.0
	var cw = floorf((w - gap * (cols - 1)) / cols)
	for i in items.size():
		var it = items[i]
		var r = Rect2(x + (i % cols) * (cw + gap), y + (i / cols) * (h + gap), cw, h)
		var hov = btn(r, on.bind(it))
		var is_dict: bool = it is Dictionary
		var sel: bool = (it["id"] == selected) if is_dict else (it == selected)
		draw_rect(r, UI.rgba(110, 22, 20, 150) if sel else UI.rgba(0, 0, 0, 100))
		UI.rect(self, UI.BLOOD_BRIGHT if sel else (UI.rgba(236, 228, 214, 140) if hov else UI.rgba(236, 228, 214, 36)), r, true)
		var nm: String = it["name"] if is_dict else str(it)
		var col = UI.BONE if sel or hov else UI.BONE_DIM
		if sub.is_valid():
			UI.text(self, nm, "fell", 22, col, r.get_center() - Vector2(0, 9), "c")
			UI.text(self, sub.call(it), "serif_i", 15, UI.BONE_FAINT, r.get_center() + Vector2(0, 15), "c")
		else:
			UI.text(self, nm, "fell", 22 if nm.length() * 9.6 < cw - 12 else 18, col, r.get_center(), "c")
		if tipf.is_valid():
			var tp: Array = tipf.call(it)
			tip(r, tp[0], tp[1], tp[2], tp[3])
	var rows = (items.size() + cols - 1) / cols
	return y + rows * (h + gap)


func features(feats: Array, x: float, y: float, w: float, kind: String, col: Color = UI.BLOOD) -> float:
	for f in feats:
		var n: String = f[0]
		var body: String = f[1]
		var lines = UI.wrap_text("%s. %s" % [n, body], "serif", 21, w - 28)
		var h = lines.size() * 26 + 14
		var r = Rect2(x, y, w, h)
		draw_rect(r, UI.rgba(0, 0, 0, 90))
		draw_rect(Rect2(x, y, 3, h), col)
		var yy = y + 7
		for j in lines.size():
			var line: String = lines[j]
			if j == 0 and line.begins_with(n + "."):
				var rr = UI.text(self, n + ".", "fell", 21, UI.BONE, Vector2(x + 14, yy))
				UI.text(self, line.substr(n.length() + 1), "serif", 21, UI.BODY, Vector2(rr.end.x, yy))
			else:
				UI.text(self, line, "serif", 21, UI.BODY, Vector2(x + 14, yy))
			yy += 26
		tip(r, n, body, "", kind)
		y += h + 8
	return y


func detail(title: String, desc: String, x: float, y: float, w: float) -> float:
	UI.hline(self, x, x + w, y, UI.rgba(236, 228, 214, 60))
	UI.text(self, title, "fell", 34, UI.BONE, Vector2(x, y + 10))
	return UI.para(self, desc, "serif_i", 21, UI.BONE_DIM, Vector2(x, y + 54), w, 26) + 10


func domain_chip(dm: String, x: float, y: float) -> float:
	var info: Dictionary = d["DOMAINS"][dm]
	var col: Color = DOMAIN_COL[dm]
	var tw = UI.text_width(info["name"], "fell", 20)
	var r = Rect2(x, y, tw + 24, 32)
	UI.rect(self, CM.dim(col, 0.55), r, true)
	UI.text(self, info["name"], "fell", 20, col, r.get_center(), "c")
	tip(r, info["name"] + " Domain", info["desc"], "Domain cards come with leveling", "Domain")
	return r.end.x


func swatches(label: String, cols: Array, f: String, x: float, y: float) -> float:
	UI.text(self, label, "fell", 23, UI.BONE_DIM, Vector2(x, y))
	y += 38
	for i in cols.size():
		var hexc: String = cols[i]
		var cc = Vector2(x + 24 + i * 52, y + 22)
		btn(Rect2(cc.x - 22, cc.y - 22, 44, 44), pick.bind(f, hexc))
		UI.diamond(self, cc, 20, Color.html(hexc))
		var on: bool = c[f] == hexc
		UI.diamond(self, cc, 20, UI.BONE if on else Color8(80, 74, 70), true, 2.0 if on else 1.0)
	return y + 64


func text_field(idx: int, label: String, val: String, ph: String, x: float, y: float, w: float) -> float:
	UI.text(self, label, "serif", 18, UI.BONE_FAINT, Vector2(x, y))
	var r = Rect2(x, y + 24, w, 44)
	btn(r, set_focus.bind(idx))
	draw_rect(r, UI.rgba(0, 0, 0, 120))
	var focused = focus == idx
	UI.hline(self, r.position.x, r.end.x, r.end.y - 1, UI.BLOOD_BRIGHT if focused else UI.rgba(236, 228, 214, 140))
	var cx = r.position.x + 8
	if val != "":
		cx = UI.text(self, val, "fell", 24, UI.BONE, Vector2(r.position.x + 8, r.get_center().y), "ml").end.x + 3
	else:
		UI.text(self, ph, "fell_i", 22, UI.BONE_FAINT, Vector2(r.position.x + 8, r.get_center().y), "ml")
	if focused and int(Time.get_ticks_msec() / 500) % 2 == 0:
		draw_line(Vector2(cx, r.position.y + 9), Vector2(cx, r.end.y - 9), UI.BONE, 2.0)
	return y + 82


func draw_choice() -> void:
	var P = Rect2(300, 132, 480, 840)
	UI.frame(self, P, true, UI.rgba(14, 10, 11, 225), 30)
	var x = P.position.x + 24
	var w = P.size.x - 48
	var sid: String = STEPS[step][0]
	var dc = Vector2(x + 22, P.position.y + 50)
	UI.diamond(self, dc, 20, UI.BONE_DIM, true)
	UI.text(self, ROMAN[step], "serif_b", 15, UI.BONE_DIM, dc, "c")
	UI.text(self, STEPS[step][1], "black", 46, UI.BONE, Vector2(x + 56, dc.y), "ml")
	var y = P.position.y + 96
	match sid:
		"ancestry":
			y = tile_grid(d["ANCESTRIES"], x, y, 4, w, 42, c["ancestry"], func(it): pick("ancestry", it["id"]),
				func(it): return [it["name"], it["desc"], " · ".join(it["features"].map(func(f): return f[0])), "Ancestry"])
			var a = Game.by_id(d["ANCESTRIES"], c["ancestry"])
			y = detail(a["name"], a["desc"], x, y + 8, w)
			features(a["features"], x, y, w, "Ancestry Feature")
		"community":
			y = tile_grid(d["COMMUNITIES"], x, y, 3, w, 46, c["community"], func(it): pick("community", it["id"]),
				func(it): return [it["name"], it["desc"], it["feature"][0], "Community"])
			var m = Game.by_id(d["COMMUNITIES"], c["community"])
			if m:
				y = detail(m["name"], m["desc"], x, y + 8, w)
				features([m["feature"]], x, y, w, "Community Feature")
			else:
				UI.para(self, "Choose the people who raised you. Your community grants one feature and colors how others see you.", "serif_i", 22, UI.BONE_DIM, Vector2(x, y + 16), w)
		"class":
			y = tile_grid(d["CLASSES"], x, y, 3, w, 58, c["cls"], func(it): pick("cls", it["id"]),
				func(it): return [it["name"], it["desc"], "HP %d · Evasion %d" % [it["hp"], it["evasion"]], "Class"],
				func(it): return " & ".join(it["domains"].map(func(x_): return d["DOMAINS"][x_]["name"])))
			var k = Game.by_id(d["CLASSES"], c["cls"])
			if k:
				y = detail(k["name"], k["desc"], x, y + 8, w)
				var xx = x
				for st in [["Hit Points", k["hp"], "hp"], ["Evasion", k["evasion"], "evasion"]]:
					var rr = UI.text(self, st[0], "serif", 20, UI.BONE_DIM, Vector2(xx, y + 4))
					var r2 = UI.text(self, str(int(st[1])), "serif_b", 24, UI.BONE, Vector2(rr.end.x + 6, y))
					gloss(rr.merge(r2), st[2])
					xx = r2.end.x + 20
				for dm in k["domains"]:
					xx = domain_chip(dm, xx, y) + 8
				y += 40
				y = features([k["hope"]], x, y, w, "Hope Feature · 3 Hope", UI.HOPE)
				features(k["features"], x, y, w, "Class Feature")
			else:
				UI.para(self, "Your class decides your domains of power, your health and how you fight.", "serif_i", 22, UI.BONE_DIM, Vector2(x, y + 16), w)
		"subclass":
			var k = Game.by_id(d["CLASSES"], c["cls"])
			for sc in k["subclasses"]:
				var lines_h = 0
				for f in sc["features"]:
					lines_h += UI.wrap_text("%s. %s" % [f[0], f[1]], "serif", 21, w - 60).size() * 26 + 22
				var h = 120 + lines_h
				var r = Rect2(x, y, w, h)
				var hov = btn(r, pick.bind("subclass", sc["id"]))
				var sel: bool = sc["id"] == c["subclass"]
				draw_rect(r, UI.rgba(90, 18, 16, 120) if sel else UI.rgba(0, 0, 0, 100))
				UI.rect(self, UI.BLOOD_BRIGHT if sel else (UI.rgba(236, 228, 214, 140) if hov else UI.rgba(236, 228, 214, 36)), r, true)
				UI.text(self, sc["name"], "fell", 32, UI.BONE, Vector2(x + 16, y + 10))
				UI.text(self, sc["desc"], "serif_i", 21, UI.BONE_DIM, Vector2(x + 16, y + 50))
				var sp: String = ("Spellcast: %s" % sc["spell"]) if sc["spell"] else "No spellcasting trait"
				var rr = UI.text(self, sp, "serif", 20, UI.GOLD, Vector2(x + 16, y + 80))
				gloss(rr, "spellcast")
				features(sc["features"], x + 16, y + 110, w - 32, "Foundation Feature")
				y += h + 14
		"traits":
			draw_traits(x, y, w)
		"align":
			draw_align(x, y, w)
		"look" when real != null:
			draw_look_real(x, y, w)
		"look":
			var tones = CM.skin_tones(c["ancestry"])
			var coat: String = {"firbolg": "Fur", "katari": "Fur", "simiah": "Fur", "clank": "Plating", "drakona": "Scales", "fungril": "Flesh", "earthkin": "Stone"}.get(c["ancestry"], "Skin")
			y = swatches(coat + " tone", tones, "skin", x, y)
			y = swatches("Cap color" if c["ancestry"] == "fungril" else "Hair color", CM.HAIR_COLORS, "hair", x, y)
			UI.text(self, "Hair style", "fell", 23, UI.BONE_DIM, Vector2(x, y))
			y += 36
			y = tile_grid(CM.HAIR_STYLES, x, y, 3, w, 44, c["hairStyle"], func(it): pick("hairStyle", it))
			UI.para(self, "Placeholder model. Faces, body types, tattoos and scars come with the real character models.", "serif_i", 19, UI.BONE_FAINT, Vector2(x, y + 16), w)
		"bio":
			draw_bio(x, y, w)


## The body sliders; the middle is how the ancestry is built.
const SHAPE := {"height": "Height", "shoulders": "Shoulders", "weight": "Weight", "muscle": "Muscle"}
const SLIDER_X0 := 470.0
const SLIDER_W := 270.0


func set_look_tab(i: int) -> void:
	look_tab = i


func start_slider(k: String) -> void:
	slider_drag = k
	set_slider(k, mouse.x)


func set_slider(k: String, mx: float) -> void:
	c["shape" if k in SHAPE else "face"][k] = clampf((mx - SLIDER_X0) / SLIDER_W, 0.0, 1.0)


func reset_face() -> void:
	c["face"] = {}


func draw_look_real(x: float, y: float, w: float) -> void:
	var tabs := ["Body", "Hair", "Face"]
	var tw := (w - 16) / 3
	for i in 3:
		var r := Rect2(x + i * (tw + 8), y, tw, 40)
		var hov := btn(r, set_look_tab.bind(i))
		var on := look_tab == i
		draw_rect(r, UI.rgba(110, 22, 20, 150) if on else UI.rgba(0, 0, 0, 100))
		UI.rect(self, UI.BLOOD_BRIGHT if on else (UI.rgba(236, 228, 214, 140) if hov else UI.rgba(236, 228, 214, 36)), r, true)
		UI.text(self, tabs[i], "fell", 22, UI.BONE if on or hov else UI.BONE_DIM, r.get_center(), "c")
	y += 56
	if look_tab == 0:
		draw_look_body(x, y, w)
	elif look_tab == 1:
		draw_look_hair(x, y, w)
	else:
		var keys := real.face_keys()
		var face: Dictionary = c["face"]
		var row_h := minf(34.0, (P_BOTTOM - 60 - y) / keys.size())
		for k in keys:
			slider(k, String(k).replace("_", " ").capitalize(), float(face.get(k, 0.0)), x, y, row_h)
			y += row_h
		var rb := Rect2(x, y + 8, 150, 40)
		UI.button(self, rb, "Reset face", btn(rb, reset_face), true, false, 19)


func slider(k: String, label: String, v: float, x: float, y: float, row_h: float, middle := false) -> void:
	UI.text(self, label, "serif", 18, UI.BONE_DIM, Vector2(x, y + row_h / 2), "ml")
	var bar := Rect2(SLIDER_X0, y + row_h / 2 - 3, SLIDER_W, 6)
	btn(Rect2(SLIDER_X0 - 8, y, SLIDER_W + 16, row_h), start_slider.bind(k))
	draw_rect(bar, UI.rgba(236, 228, 214, 40))
	var from := 0.5 if middle else 0.0
	draw_rect(Rect2(bar.position + Vector2(SLIDER_W * minf(from, v), 0), Vector2(SLIDER_W * absf(v - from), 6)), UI.BLOOD)
	UI.diamond(self, Vector2(SLIDER_X0 + SLIDER_W * v, bar.get_center().y), 8, UI.BONE)


func draw_look_body(x: float, y: float, w: float) -> void:
	UI.text(self, "Body type", "fell", 23, UI.BONE_DIM, Vector2(x, y))
	y += 36
	var bodies := HeroModel.body_types(c["ancestry"]).map(func(b): return {"id": b, "name": "Feminine" if b == "female" else "Masculine"})
	y = tile_grid(bodies, x, y, 2, w, 44, c["body"], func(it): pick("body", it["id"]))
	var coat: String = {"firbolg": "Fur", "katari": "Fur", "simiah": "Fur", "clank": "Plating", "drakona": "Scales", "galapa": "Scales", "fungril": "Flesh", "earthkin": "Stone"}.get(c["ancestry"], "Skin")
	y = swatches(coat + " tone", CM.skin_tones(c["ancestry"]), "skin", x, y + 6)
	if People.kind(c["ancestry"], "skin", "Human") == "Human":
		UI.text(self, "Complexion", "fell", 23, UI.BONE_DIM, Vector2(x, y))
		y = tile_grid(People.COMPLEXIONS, x, y + 36, 3, w, 44, c["complexion"], func(it): pick("complexion", it["id"])) + 6
	UI.text(self, "Eyes", "fell", 23, UI.BONE_DIM, Vector2(x, y))
	y += 38
	var own: String = People.kind(c["ancestry"], "eyes", "brown")
	var eyes: Array = [own] + People.EYES.filter(func(e): return e != own)
	for i in eyes.size():
		var at := Vector2(x + 24 + i * 52, y + 22)
		btn(Rect2(at.x - 22, at.y - 22, 44, 44), pick.bind("eyes", eyes[i]))
		UI.diamond(self, at, 20, Color.html(People.EYE_COLORS[eyes[i]]))
		var on: bool = eyes[i] == (c["eyes"] if c["eyes"] != "" else own)
		UI.diamond(self, at, 20, UI.BONE if on else Color8(80, 74, 70), true, 2.0 if on else 1.0)
	y += 64
	UI.text(self, "Build", "fell", 23, UI.BONE_DIM, Vector2(x, y))
	y += 32
	for k in SHAPE:
		slider(k, SHAPE[k], float(c["shape"].get(k, 0.5)), x, y, 34, true)
		y += 34


func draw_look_hair(x: float, y: float, w: float) -> void:
	var styles := HeroModel.hair_styles(c["ancestry"], c["body"])
	if styles.is_empty():
		UI.text(self, "No hair grows on this ancestry", "serif_i", 20, UI.BONE_FAINT, Vector2(x, y))
		return
	y = swatches("Hair color", CM.HAIR_COLORS, "hair", x, y)
	UI.text(self, "Hairstyle", "fell", 23, UI.BONE_DIM, Vector2(x, y))
	y = tile_grid(styles, x, y + 36, 3, w, 44, c["hairStyle"], func(it): pick("hairStyle", it)) + 12
	var beards := HeroModel.beard_styles(c["ancestry"], c["body"])
	if not beards.is_empty():
		UI.text(self, "Beard", "fell", 23, UI.BONE_DIM, Vector2(x, y))
		var all: Array = [{"id": "", "name": "None"}] + beards.map(func(b): return {"id": b, "name": b})
		tile_grid(all, x, y + 36, 3, w, 44, c["beard"], func(it): pick("beard", it["id"]))


func draw_anim_buttons() -> void:
	if real == null:
		return
	var labels := real.anim_list()
	if labels.is_empty():
		return
	var bw := 96.0
	var x0 := STAGE.get_center().x - (labels.size() * (bw + 6) - 6) / 2
	for i in labels.size():
		var r := Rect2(x0 + i * (bw + 6), STAGE.position.y + 34, bw, 34)
		var on: bool = real.current_anim == labels[i]
		var hov := btn(r, play_anim.bind(labels[i]))
		UI.button(self, r, labels[i], hov, true, on, 18)
	if c["cls"] and People.HELMS.has(c["cls"]):
		var r := Rect2(STAGE.get_center().x - 60, STAGE.position.y + 76, 120, 34)
		var hov := btn(r, func(): helm = not helm; queue_redraw())
		UI.button(self, r, "Headgear", hov, true, helm, 18)


func draw_traits(x: float, y: float, w: float) -> void:
	UI.para(self, "Assign +2, +1, +1, +0, +0, −1 across your six traits. Every roll adds the trait to your Duality Dice.", "serif_i", 21, UI.BONE_DIM, Vector2(x, y), w)
	y += 62
	var left = [2, 1, 1, 0, 0, -1]
	for v in c["traits"].values():
		if v != null:
			left.erase(int(v))
	var rr = UI.text(self, "Remaining:", "serif", 21, UI.BONE_DIM, Vector2(x, y))
	var xx = rr.end.x + 10
	for v in left:
		var tw = UI.text_width(UI.fmt(v), "serif_b", 20)
		var br = Rect2(xx, y, tw + 16, 28)
		UI.rect(self, UI.GOLD, br, true)
		UI.text(self, UI.fmt(v), "serif_b", 20, UI.GOLD, br.get_center(), "c")
		xx = br.end.x + 6
	if left.is_empty():
		UI.text(self, "all assigned", "serif_i", 21, UI.BONE_DIM, Vector2(xx, y))
	y += 44
	for tr in d["TRAITS"]:
		var r = Rect2(x, y, w, 70)
		draw_rect(r, UI.rgba(0, 0, 0, 90))
		tip(r, tr["name"], tr["desc"], tr["verbs"], "Trait")
		UI.text(self, tr["name"], "fell", 26, UI.BONE, Vector2(x + 12, y + 8))
		UI.text(self, tr["verbs"], "serif_i", 16, UI.BONE_FAINT, Vector2(x + 12, y + 42))
		var j = 0
		for v in [2, 1, 0, -1]:
			var br = Rect2(r.end.x - 4 * 54 - 6 + j * 54, y + 15, 48, 40)
			var cur = c["traits"][tr["id"]]
			var on: bool = cur != null and int(cur) == v
			var avail: bool = on or v in left
			var hov = btn(br, set_trait.bind(tr["id"], v), avail)
			if on:
				draw_rect(br, UI.BLOOD)
			UI.rect(self, UI.BLOOD_BRIGHT if on else (UI.rgba(236, 228, 214, 200) if hov else UI.rgba(236, 228, 214, 70 if avail else 25)), br, true)
			UI.text(self, UI.fmt(v), "serif_b", 20, UI.BONE if on or hov else (UI.BONE_DIM if avail else Color8(70, 64, 60)), br.get_center(), "c")
			j += 1
		y += 78
	var k = Game.by_id(d["CLASSES"], c["cls"])
	y += 8
	if k:
		var b1 = Rect2(x, y, 280, 46)
		UI.button(self, b1, "Use %s suggestion" % k["name"], btn(b1, suggest), true, false, 20)
	var b2 = Rect2(x + (296 if k else 0), y, 110, 46)
	UI.button(self, b2, "Clear", btn(b2, clear_traits), true, false, 20)


func draw_align(x: float, y: float, w: float) -> void:
	var qs: Array = align["questions"]
	var n: int = c["answers"].size()
	if n < qs.size() and c["alignment"] == null:
		if asked != n:
			asked = n
			if n == 0:
				Sfx.speak_all("The Voice", [align["prelude"], qs[0]["q"]])
			else:
				Sfx.speak("The Voice", qs[n]["q"])
		if n == 0:
			y = UI.para(self, align["prelude"], "serif_i", 21, UI.BONE_DIM, Vector2(x, y), w, 27) + 12
		for i in qs.size():
			UI.diamond(self, Vector2(x + 10 + i * 30, y + 12), 9, UI.BLOOD if i < n else UI.BONE_FAINT, i > n)
		y = UI.para(self, qs[n]["q"], "fell_i", 27, UI.BONE, Vector2(x, y + 44), w, 35) + 18
		for i in qs[n]["a"].size():
			var ls := UI.wrap_text(qs[n]["a"][i][0], "serif", 23, w - 36)
			var r := Rect2(x, y, w, ls.size() * 28 + 26)
			var hov := btn(r, answer.bind(i))
			draw_rect(r, UI.rgba(110, 22, 20, 110) if hov else UI.rgba(0, 0, 0, 100))
			UI.rect(self, UI.rgba(236, 228, 214, 160 if hov else 40), r, true)
			for j in ls.size():
				UI.text(self, ls[j], "serif", 23, UI.BONE if hov else UI.BODY, Vector2(x + 18, y + 12 + j * 28))
			y += r.size.y + 10
		return
	if verdict != "":
		y = UI.para(self, verdict, "fell_i", 34, UI.BONE, Vector2(x, y + 30), w, 42) + 10
		y = UI.para(self, align["alignments"][c["alignment"]][1], "serif", 22, UI.BONE_DIM, Vector2(x, y), w) + 26
		for i in 2:
			var vb := Rect2(x, y, w, 56)
			UI.button(self, vb, align["yes" if i == 0 else "no"][0], btn(vb, reply.bind(i == 0)), true, i == 0, 24)
			y += 70
		return
	UI.para(self, said if said != "" else "If this is the wrong shape, choose your own.", "serif_i", 22, UI.BONE_DIM, Vector2(x, y), w)
	y += 66
	var items := []
	for g in ["good", "neutral", "evil"]:
		for l in ["lawful", "neutral", "chaotic"]:
			var id: String = "true neutral" if l == "neutral" and g == "neutral" else "%s %s" % [l, g]
			items.append({"id": id, "name": align["alignments"][id][0]})
	y = tile_grid(items, x, y, 3, w, 62, c["alignment"], func(it): pick("alignment", it["id"]),
		func(it): return [it["name"], align["alignments"][it["id"]][1], "", "Alignment"])
	var a: Array = align["alignments"][c["alignment"]]
	y = detail(a[0], a[1], x, y + 12, w)
	var rb := Rect2(x, y + 14, 230, 46)
	UI.button(self, rb, "Answer again", btn(rb, ask_again), true, false, 21)


func draw_bio(x: float, y: float, w: float) -> void:
	y = text_field(0, "Name", c["name"], "What do they call you?", x, y, w)
	UI.text(self, "Pronouns", "serif", 18, UI.BONE_FAINT, Vector2(x, y))
	y += 24
	var pr = Rect2(x, y, w, 44)
	var hov = btn(pr, cycle_pronouns)
	draw_rect(pr, UI.rgba(0, 0, 0, 120))
	UI.hline(self, pr.position.x, pr.end.x, pr.end.y - 1, UI.rgba(236, 228, 214, 140))
	UI.text(self, c["pronouns"], "fell", 24, UI.BONE, Vector2(pr.position.x + 8, pr.get_center().y), "ml")
	UI.arrow(self, Vector2(pr.end.x - 26, pr.get_center().y), 1, UI.BONE if hov else UI.BONE_DIM, 12)
	y += 62
	var rr = UI.text(self, "Experiences", "fell", 25, UI.BONE_DIM, Vector2(x, y))
	UI.text(self, "(+2 each)", "serif", 19, UI.BONE_FAINT, Vector2(rr.end.x + 8, y + 4))
	gloss(rr, "experience")
	y += 40
	for i in 2:
		y = text_field(i + 1, "Experience %d" % (i + 1), c["experiences"][i], "e.g. " + d["EXPERIENCE_IDEAS"][i * 3], x, y, w)
	var xx = x
	var yy = y
	for idea in d["EXPERIENCE_IDEAS"]:
		var tw = UI.text_width(idea, "serif_i", 17)
		var br = Rect2(xx, yy, tw + 18, 30)
		if br.end.x > x + w:
			xx = x
			yy += 38
			br = Rect2(xx, yy, tw + 18, 30)
		var h = btn(br, use_idea.bind(idea))
		UI.rect(self, UI.rgba(236, 228, 214, 200 if h else 50), br, true)
		UI.text(self, idea, "serif_i", 17, UI.BONE if h else UI.BONE_DIM, Vector2(br.position.x + 9, br.position.y + 4))
		xx = br.end.x + 8


# ---------- the sheet ----------
func draw_sheet() -> void:
	var P = Rect2(1440, 132, 450, 840)
	UI.frame(self, P, true, UI.rgba(20, 15, 14, 232), 30)
	var st = derive()
	var a = Game.by_id(d["ANCESTRIES"], c["ancestry"])
	var m = Game.by_id(d["COMMUNITIES"], c["community"])
	var x = P.position.x + 22
	var w = P.size.x - 44
	var cx = P.get_center().x
	if c["name"] != "":
		UI.text(self, c["name"], "black", 44, UI.BONE, Vector2(cx, P.position.y + 18), "tc")
	else:
		UI.text(self, "Unnamed", "black", 44, UI.BONE_FAINT, Vector2(cx, P.position.y + 18), "tc")
	var parts = ["Level 1", a["name"]]
	if m:
		parts.append(m["name"])
	if st["cls"]:
		parts.append(st["cls"]["name"])
	if c["alignment"] != null:
		parts[0] = align["alignments"][c["alignment"]][0]
	var line = " · ".join(parts)
	if st["sub"]:
		line += " (%s)" % st["sub"]["name"]
	UI.text(self, line, "serif", 19, UI.BONE_DIM, Vector2(cx, P.position.y + 72), "tc")
	UI.hline(self, x, x + w, P.position.y + 104, UI.rgba(236, 228, 214, 60))
	# traits as shields
	var y = P.position.y + 118
	var sw = floorf((w - 5 * 6) / 6)
	var i = 0
	for tr in d["TRAITS"]:
		var r = Rect2(x + i * (sw + 6), y, sw, 74)
		var pts = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.position.y + 52), Vector2(r.get_center().x, r.end.y), Vector2(r.position.x, r.position.y + 52)])
		draw_colored_polygon(pts, Color8(30, 22, 23))
		UI.poly_outline(self, pts, Color8(160, 150, 138))
		var v = c["traits"][tr["id"]]
		UI.text(self, "·" if v == null else UI.fmt(int(v)), "serif_b", 28, UI.BONE, Vector2(r.get_center().x, r.position.y + 22), "c")
		UI.text(self, String(tr["name"]).left(3).to_upper(), "serif", 14, UI.BONE_DIM, Vector2(r.get_center().x, r.position.y + 48), "c", 1)
		tip(r, tr["name"], tr["desc"], tr["verbs"], "Trait")
		i += 1
	y += 90
	# defense
	var j = 0
	for df in [["EVASION", st["evasion"], "evasion"], ["ARMOR", st["score"], "armor"]]:
		var r = Rect2(x + j * 92, y, 84, 82)
		draw_rect(r, UI.rgba(0, 0, 0, 90))
		UI.rect(self, UI.rgba(236, 228, 214, 60), r, true)
		UI.text(self, df[0], "serif", 14, UI.BONE_DIM, Vector2(r.get_center().x, r.position.y + 8), "tc", 1)
		UI.text(self, str(df[1]) if st["cls"] else "—", "serif_b", 36, UI.BONE, Vector2(r.get_center().x, r.position.y + 30), "tc")
		gloss(r, df[2], "Defense")
		j += 1
	var tr_r = Rect2(x + 184, y, w - 184, 82)
	draw_rect(tr_r, UI.rgba(0, 0, 0, 90))
	UI.rect(self, UI.rgba(236, 228, 214, 60), tr_r, true)
	UI.text(self, "DAMAGE THRESHOLDS", "serif", 14, UI.BONE_DIM, Vector2(tr_r.get_center().x, tr_r.position.y + 8), "tc", 1)
	var xx = tr_r.position.x + 6
	for part in ["Minor", 0, "Major", 1, "Severe"]:
		if part is String:
			xx = UI.text(self, part, "serif", 15, UI.BONE_DIM, Vector2(xx, tr_r.position.y + 50), "ml").end.x + 4
		else:
			var br = Rect2(xx, tr_r.position.y + 34, 34, 32)
			UI.rect(self, UI.rgba(236, 228, 214, 140), br, true)
			UI.text(self, str(st["thr"][part]) if st["thr"] else "·", "serif_b", 22, UI.BONE, br.get_center(), "c")
			xx = br.end.x + 4
	gloss(tr_r, "thresholds", "Defense")
	y += 96
	# tracks
	for tk in [["HIT POINTS", st["hp"], "box", 0, "hp"], ["STRESS", st["stress"], "circle", 0, "stress"],
			["HOPE", 6, "diamond", 2, "hope"], ["PROFICIENCY", 6, "dot", 1, "proficiency"]]:
		var r = Rect2(x, y, w, 26)
		UI.text(self, tk[0], "serif", 14, UI.BONE_DIM, Vector2(x, y + 13), "ml", 1)
		var n: int = tk[1]
		for k in n:
			var p = Vector2(x + w - (n - k) * 24 + 10, y + 13)
			match tk[2]:
				"box":
					UI.rect(self, Color8(192, 72, 58), Rect2(p.x - 9, p.y - 9, 18, 18), true)
				"circle":
					draw_arc(p, 9, 0, TAU, 24, UI.BONE_DIM, 1.0, true)
				"diamond":
					if k < tk[3]:
						UI.diamond(self, p, 10, UI.HOPE)
					UI.diamond(self, p, 10, UI.HOPE, true)
				_:
					if k < tk[3]:
						draw_circle(p, 6, UI.BONE)
					else:
						draw_arc(p, 6, 0, TAU, 20, UI.BONE_DIM, 1.0, true)
		if tk[2] == "box" and not st["cls"]:
			UI.text(self, "—", "serif", 18, UI.BONE_FAINT, Vector2(x + w, y + 13), "mr")
		gloss(r, tk[4], "Resource")
		y += 30
	y += 6
	y = section("Equipment", x, y, w)
	if st["cls"]:
		var wi = 0
		for wid in st["cls"]["weapons"]:
			var wp: Dictionary = d["WEAPONS"][wid]
			var r = Rect2(x, y, w, 26)
			UI.text(self, wp["name"], "fell", 20, UI.BONE, Vector2(x, y))
			var meta = "%s · %s · %s" % [wp["trait"], wp["range"], wp["damage"]]
			UI.text(self, meta, "serif", 17, UI.BONE_DIM, Vector2(x + w, y + 3), "tr")
			tip(r, wp["name"], wp["feature"] if wp["feature"] else "No special feature.", meta + " · " + wp["burden"], "Primary Weapon" if wi == 0 else "Secondary Weapon")
			y += 28
			wi += 1
		var ar: Dictionary = st["armor"]
		var r = Rect2(x, y, w, 26)
		UI.text(self, ar["name"], "fell", 20, UI.BONE, Vector2(x, y))
		UI.text(self, "Score %d" % ar["score"], "serif", 17, UI.BONE_DIM, Vector2(x + w, y + 3), "tr")
		tip(r, ar["name"], ar["feature"] if ar["feature"] else "No special feature.", "Thresholds %d/%d · Score %d" % [ar["thresholds"][0], ar["thresholds"][1], ar["score"]], "Armor")
		y += 28
		UI.text(self, "For show: you begin in rags, with nothing.", "serif_i", 17, UI.BONE_FAINT, Vector2(x, y))
		y += 32
	else:
		UI.text(self, "Choose a class", "serif_i", 19, UI.BONE_FAINT, Vector2(x, y))
		y += 34
	y = section("Experiences", x, y, w, "experience")
	for e in c["experiences"]:
		if String(e).strip_edges() != "":
			var rr = UI.text(self, e, "serif", 19, UI.BONE, Vector2(x, y))
			UI.text(self, "+2", "serif_b", 17, UI.GOLD, Vector2(rr.end.x + 8, y + 2))
		else:
			UI.text(self, "—", "serif", 19, UI.BONE_FAINT, Vector2(x, y))
		y += 26
	y += 6
	y = section("Domains", x, y, w)
	if st["cls"]:
		var dx = x
		for dm in st["cls"]["domains"]:
			dx = domain_chip(dm, dx, y) + 8
	else:
		UI.text(self, "—", "serif", 19, UI.BONE_FAINT, Vector2(x, y))
	y += 44
	y = section("Features", x, y, w)
	var feats = []
	for f in a["features"]:
		feats.append([f[0], f[1], "Ancestry", a["name"]])
	if m:
		feats.append([m["feature"][0], m["feature"][1], "Community", m["name"]])
	if st["cls"]:
		feats.append([st["cls"]["hope"][0], st["cls"]["hope"][1], "Hope Feature", "3 Hope"])
		for f in st["cls"]["features"]:
			feats.append([f[0], f[1], "Class", st["cls"]["name"]])
	if st["sub"]:
		for f in st["sub"]["features"]:
			feats.append([f[0], f[1], "Subclass", st["sub"]["name"]])
	var fx = x
	for f in feats:
		var tw = UI.text_width(f[0], "serif", 17)
		var r = Rect2(fx, y, tw + 22, 30)
		if r.end.x > x + w:
			fx = x
			y += 36
			r = Rect2(fx, y, tw + 22, 30)
		if r.end.y > P.end.y - 12:
			break
		draw_rect(r, UI.rgba(0, 0, 0, 110))
		UI.rect(self, UI.rgba(236, 228, 214, 160 if r.has_point(mouse) else 50), r, true)
		draw_rect(Rect2(r.position.x, r.position.y, 3, r.size.y), KIND_COL[f[2]])
		UI.text(self, f[0], "serif", 17, UI.BONE, Vector2(r.position.x + 12, r.position.y + 5))
		tip(r, f[0], f[1], f[3], f[2])
		fx = r.end.x + 6


func section(title: String, x: float, y: float, w: float, gkey: String = "") -> float:
	UI.hline(self, x, x + w, y, UI.rgba(236, 228, 214, 60))
	var rr = UI.text(self, title, "fell", 22, UI.BONE_DIM, Vector2(x, y + 6))
	if gkey != "":
		gloss(rr, gkey)
	return y + 38
