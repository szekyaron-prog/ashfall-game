extends WorldScreen
## The Contrition. Stage "before": the cell, the deck, the captain's judgement and the axe, in
## first person, then the vision that asks for a name. Stage "after" (hero created): the demon,
## the choking crew and the wreck.

const KNEEL := Vector3(0, 0, -0.4)
const FLOOR := -2.6

var stage := "before"
var run_id := ""
var ship: Ship
var hold_set: Node3D
var sea: MeshInstance3D
var mood := {}
var rain: GPUParticles3D
var captain: Actor
var headsman: Actor
var gaoler: Actor
var guard: Actor
var crew: Array[Actor] = []
var hero: Actor
var demon: Actor
var demon_bits := []
var rocks: Node3D
var lamp: Node3D          # the lantern the gaoler carries on deck
var line_bits := []       # the rope one of the crew is hauling on

# camera rig: local to the ship (so the horizon tilts) or to the world
var on_ship := true
var free_look := Vector2.ZERO
var bob := 0.0
var bob_amt := 0.0
var breath := 1.0
var steady := false       # the mouse does not move the view: someone else's shot, or an answer to pick

var rock_amt := 1.0       # how hard the ship rolls
var flash := 0.0
var calm := 0.0
var vision := false
var asking := false
var typed := ""
var card := ""


func can_skip() -> bool:
	return not asking


func skip() -> void:
	if stage == "after":
		Game.go("wild", {"character": hero_c, "path": path_name, "run": run_id})
	else:
		Game.go("intro", {"stage": "vision", "path": path_name})


func enter(p: Dictionary) -> void:
	hero_c = p.get("character", {})
	path_name = p.get("path", "Strenuous")
	run_id = p.get("run", "")
	stage = p.get("stage", "after" if not hero_c.is_empty() else "before")
	build_view(1.0 if stage == "vision" else 0.85)
	cutscene = true
	want_capture = true
	camera.fov = 68.0
	if stage != "vision":
		_build()
	match stage:
		"before": _before()
		"vision": _vision()
		"after": _after()


func leave() -> void:
	super()
	Sfx.scene({}, 1.2)


# ---------------- set ----------------
func _build() -> void:
	mood = Mood.make(viewport, {"high": Color(0.012, 0.016, 0.024), "low": Color(0.045, 0.055, 0.065), "cloud": Color(0.006, 0.008, 0.012),
		"cover": 0.62, "speed": 3.0, "ambient": 0.2, "ambient_col": Color(0.38, 0.48, 0.6), "fog": Color(0.035, 0.045, 0.055), "fog_density": 0.012, "volumetric": 0.012,
		"sun_dir": Vector3(0.5, 0.75, 0.35), "sun": Color(0.55, 0.68, 0.9), "sun_energy": 0.4, "exposure": 1.15, "saturation": 0.7})
	ship = Ship.make()
	viewport.add_child(ship)
	sea = Kit.sea(viewport, Vector2(240, 240), Vector3(0, -2.0, 0), 1.6)
	_sea("swell", 1.5)
	_sea("hole", 1.0)
	rain = Mood.rain(viewport)
	var dark := {"skin": "#b07a52"}
	captain = _person("male", "sorcerer", [], {"hair": "#141010", "hairStyle": "Tied"}, Vector3(0, 0, -3.7), 0.0)
	headsman = _person("male", "guardian", ["battleaxe"], {"hairStyle": "none", "skin": "#7d5136"}, Vector3(1.35, 0, -0.5), -PI / 2)
	headsman.hero.scale *= 1.1
	crew.append(_person("male", "warrior", ["longsword"], {"hair": "#3a2418"}, Vector3(-1.7, 0, -3.0), 0.35))
	crew.append(_person("female", "warrior", ["longsword"], {"hair": "#6b3e22"}, Vector3(1.8, 0, -3.1), -0.4))
	crew.append(_person("male", "rogue", [], {"hair": "#a0662f", "hairStyle": "Swept"}, Vector3(-2.68, 0, -1.5), 1.25))
	crew.append(_person("male", "ranger", [], dark, Vector3(-3.3, 1.12, 0.5), 1.85))
	crew.append(_person("female", "rogue", [], {"hair": "#141010"}, Vector3(2.75, 0, -1.75), -0.95))
	guard = _person("male", "guardian", ["longsword"], {"hair": "#141010", "hairStyle": "Swept"}, Vector3(1.6, 0, 1.0), PI)
	gaoler = _person("male", "druid", [], {"hair": "#e6e1d6", "skin": "#d9a77f"}, Vector3(-1.5, 0, 1.0), PI)
	# everyone has a place and a way of waiting
	_place(crew[0], "sword_plant")
	_place(crew[1], "sword_shoulder")
	_place(crew[2], "sit", "sit_shout", Vector3(-1.95, 0, -1.3))
	_place(crew[3], "shroud", "shroud_shout", Vector3(-2.2, 0, 0.45))
	crew[3].busy_l = true
	_place(crew[4], "haul")
	crew[4].behave("haul")
	for i in 3:
		line_bits.append(Kit.cyl(ship, 0.014, 0.014, 1.0, Vector3.ZERO, ship.rope_m, Vector3.ZERO, 6))
	lamp = Node3D.new()
	ship.add_child(lamp)
	ship._lantern(lamp, Vector3(0, -0.24, 0), true)
	ship.lanterns[-1]["e"] = 1.7
	lamp.visible = false


func _person(sex: String, cls: String, weapons: Array, look: Dictionary, pos: Vector3, yaw: float) -> Actor:
	var a := Actor.person(sex, cls, weapons, look)
	ship.add_child(a)
	a.snap(pos, yaw)
	return a


## Gives someone their own way of waiting, of shouting, and a spot on the deck to fall to.
func _place(a: Actor, post: String, shout: String = "", fall_to = null) -> void:
	a.post = post
	a.shout = shout
	a.fall_to = fall_to
	a.pose(post, 0.0)


## Up from the hold: the two who brought the prisoner take their places.
func _deck_posts() -> void:
	_place(gaoler, "lamp_up")
	_place(guard, "sword_low")
	gaoler.busy_l = true
	lamp.visible = true


func _hand_at(a: Actor, side: String) -> Vector3:
	if a.layer == null or not a.layer.hand_xf.has(side):
		return ship.to_local(a.global_position) + Vector3(0, 1.0, 0)
	return ship.to_local(a.hero.skeleton.global_transform * ((a.layer.hand_xf[side] as Transform3D) * Vector3(0, 0.08, 0)))


## The lantern hangs from its hand, and the hauled rope runs through both of hers.
func _things_in_hand() -> void:
	if lamp.visible:
		var p := _hand_at(gaoler, "Left")
		lamp.position = Vector3(p.x, maxf(p.y, 0.44), p.z)
	var her := crew[4]
	var held := her.mode == "haul"
	var pts := [Vector3(0.35, 10.6, Ship.MAIN_Z - 0.3), _hand_at(her, "Left"), _hand_at(her, "Right"), Vector3(2.35, 0.2, -2.15)]
	if not held:
		pts[1] = Vector3(1.6 + 0.2 * sin(time * 1.7), 1.3, -0.9 + 0.2 * sin(time * 1.3))
	for i in 3:
		var bit: MeshInstance3D = line_bits[i]
		bit.visible = her.visible and (held or i == 0)
		var d: Vector3 = pts[i + 1] - pts[i]
		if d.length() > 0.01:
			bit.transform = Transform3D(Basis(Quaternion(Vector3.UP, d.normalized())) * Basis.from_scale(Vector3(1, d.length(), 1)), (pts[i] + pts[i + 1]) / 2.0)


func _all_hands() -> Array:
	var out: Array = [captain, headsman]
	out.append_array(crew)
	out.append_array([gaoler, guard])
	return out


func _sea(k: String, v) -> void:
	(sea.material_override as ShaderMaterial).set_shader_parameter(k, v)


func update(dt: float) -> void:
	if asking and Game.testing and typed == "":
		typed = "Vesna"
		_name_done()
	if ship == null:
		return
	var t: float = time
	ship.rotation = Vector3(0.028 * sin(t * 0.83), 0, 0.05 * sin(t * 0.61 + 1.0)) * rock_amt
	ship.position.y = 0.28 * sin(t * 0.7) * rock_amt
	_sea("ship_inv", ship.global_transform.affine_inverse())
	_things_in_hand()
	if ship.props.wheel:   # nobody is holding it
		ship.props.wheel.rotation.z = 0.5 * sin(t * 0.7) * rock_amt + (0.0 if rock_amt < 1.5 else 1.6 * sin(t * 0.9))
	if hold_set:
		(hold_set.get_node("Swing") as Node3D).rotation = Vector3(0.16 * sin(t * 1.3), 0, 0.3 * sin(t * 1.05 + 1.0))
	flash = maxf(0.0, flash - dt * 2.6)
	(mood["sky"] as ShaderMaterial).set_shader_parameter("flash", flash * flash)
	(mood["sun"] as DirectionalLight3D).light_energy = 0.4 + flash * flash * 3.0
	# camera
	bob += dt * bob_amt
	var look := Vector2(cam_yaw, cam_pitch) + free_look
	var p := cam_p + Vector3(sin(bob) * 0.03, absf(cos(bob)) * 0.05 * minf(1.0, bob_amt), 0)
	var still := 0.0 if steady or not picks.is_empty() else breath
	p.y += sin(t * 1.9) * 0.008 * still
	var b := Basis.from_euler(Vector3(look.y + sin(t * 1.9) * 0.006 * still, look.x + PI, cam_roll + (0.0 if not picks.is_empty() else sin(t * 0.7) * 0.012)), EULER_ORDER_YXZ)
	var xf := Transform3D(b, p)
	if on_ship:
		xf = ship.global_transform * xf
	xf.origin += cam_shake()
	camera.global_transform = xf.orthonormalized()
	rain.global_position = camera.global_position + Vector3(0, 7, 0)
	free_look *= pow(0.75, dt)
	for b2 in demon_bits:
		if b2 is Callable:
			b2.call(t)


func mouse_move(_pos: Vector2, rel: Vector2) -> void:
	if paused or asking or steady or not picks.is_empty() or not on_ship or ship == null:
		return
	var k := 0.0011 * (0.5 + int(Game.settings["camSpeed"]) * 0.25)
	free_look = Vector2(clampf(free_look.x - rel.x * k, -0.6, 0.6), clampf(free_look.y - rel.y * k, -0.35, 0.35))


func thunder() -> void:
	flash = 1.0
	Sfx.play("thunder", -5.0, randf_range(0.85, 1.1))


# ---------------- camera ----------------
func cut(p: Vector3, at: Vector3, fov: float = 45.0, ship_space: bool = true, roll_a: float = 0.0) -> void:
	_glide_id += 1
	on_ship = ship_space
	cam_p = p
	var g := aim_at(p, at)
	cam_yaw = g.x
	cam_pitch = g.y
	cam_roll = roll_a
	free_look = Vector2.ZERO
	camera.fov = fov
	steady = false


## The court on deck, filmed from outside: past or beside whoever speaks. The prisoner has no face
## yet (that comes with character creation), so between these the view returns to their own eyes.
func shot_on(a: Actor, turn: float, away: float = 1.5, low: float = 0.0, fov: float = 30.0) -> void:
	var h := ship.to_local(a.head())
	var d := Vector3(sin(a.rotation.y + turn), 0, cos(a.rotation.y + turn))
	var p := h + d * away + Vector3(0, -low, 0)
	cut(p, h - Vector3(0, 0.12, 0), fov)
	glide(p - d * 0.14, h - Vector3(0, 0.12, 0), 7.0)
	steady = true


func own_eyes(at: Vector3) -> void:
	cut(Vector3(0, 0.98, -0.3), at, 68.0)


## Walks through points, looking ahead.
func walk(pts: Array, speed: float, look_last = null) -> void:
	bob_amt = 8.0
	var n := 0
	for i in pts.size():
		var p: Vector3 = pts[i]
		var d := cam_p.distance_to(p)
		var at: Vector3 = p + (p - cam_p).normalized() * 2.0
		if i == pts.size() - 1 and look_last != null:
			at = look_last
		glide(p, at, maxf(0.2, d / speed))
		var left := d / speed
		while left > 0.0:
			await tick
			left -= get_process_delta_time() * Game.story_speed
			if int(bob / PI) != n:
				n = int(bob / PI)
				Sfx.play("step_wood%d" % (1 + randi() % 3), -13.0, randf_range(0.85, 1.05))
	bob_amt = 0.0


# ---------------- before ----------------
func _before() -> void:
	Sfx.scene({"amb_ship": -7.0, "amb_ocean": -20.0}, 3.0)
	Music.play("music_ship", 6.0)
	hold_set = ship.hold()
	_ceiling()
	rain.emitting = false
	(mood["env"] as Environment).ambient_light_energy = 0.07
	for a in _all_hands().slice(0, -2):
		a.visible = false
	gaoler.snap(Vector3(-0.35, FLOOR, -1.1), PI)
	guard.snap(Vector3(0.75, FLOOR, -0.4), PI + 0.2)
	cut(Vector3(-0.35, FLOOR + 0.28, -4.5), Vector3(0.2, FLOOR + 0.9, -2.0), 68.0, true, 0.75)
	blur = 1.0
	await wait(1.6)
	fade_to(0.0, 4.0)
	glide(Vector3(-0.3, FLOOR + 0.7, -4.5), Vector3(0, FLOOR + 1.2, -1.0), 6.0, 0.12)
	ease_blur(0.35, 6.0)
	await wait(2.2)
	Sfx.play("chain", -8.0)
	for l in lines["hold_wake"]:
		var who: Actor = gaoler if l[0] == "First Sailor" else guard
		who.behave("talk")
		await say(l[0], l[1])
		who.behave("breathe")
	var gate: Node3D = hold_set.get_node("Gate")
	Sfx.play("door_clang", -5.0)
	_swing(gate, -1.9, 1.3)
	gaoler.behave("")
	gaoler.walk_to(Vector3(-0.35, FLOOR, -3.1), 1.3)
	await wait(1.6)
	gaoler.pose("grip", 0.35)
	Sfx.play("chain", -6.0, 0.9)
	await glide(Vector3(0, FLOOR + 1.55, -4.1), gaoler.position + Vector3(0, 1.6, 0), 1.1, -0.1)
	# hauled out and shoved across the hold
	gaoler.pose("stand", 0.4)
	gaoler.walk_to(Vector3(-1.2, FLOOR, -1.2), 1.6)
	Sfx.play("hit_flesh", -8.0)
	shake = 0.7
	await glide(Vector3(0, FLOOR + 1.5, -1.6), Vector3(0.6, FLOOR + 0.6, 1.0), 0.9, 0.25)
	Sfx.play("body_fall", -4.0)
	shake = 0.9
	blur = 0.8
	await glide(Vector3(0.1, FLOOR + 0.4, -0.8), Vector3(0.6, FLOOR + 0.05, 0.6), 0.45, 0.5)
	ease_blur(0.3, 4.0)
	guard.walk_to(Vector3(0.9, FLOOR, -0.9), 1.0)
	await wait(1.1)
	# past the bunks
	await glide(Vector3(0, FLOOR + 1.5, -0.5), Vector3(-2.2, FLOOR + 0.8, 1.4), 1.6)
	glide(Vector3(0.05, FLOOR + 1.55, 0.1), Vector3(-2.2, FLOOR + 0.9, 3.4), 4.5)
	await say("", line("bunks"))
	await glide(Vector3(0, FLOOR + 1.55, 0.2), Vector3(0, FLOOR + 1.7, 3.0), 1.1)
	# the stairs, one step ahead of a sword
	guard.snap(Vector3(0.1, FLOOR, -1.8), 0.0)
	Sfx.loop("crowd_murmur", -14.0, 4.0)
	await walk([Vector3(0, FLOOR + 1.6, 1.5)], 0.75)
	Sfx.scene({"amb_ship": -12.0, "amb_storm": -13.0, "amb_ocean": -14.0, "crowd_jeer": -13.0}, 4.0)
	for a in _all_hands().slice(0, -2):
		a.visible = true
	_crowd("jeer")
	rain.emitting = true
	await walk([Vector3(0, 0.1, 3.4), Vector3(0, 1.62, 5.2)], 0.75)
	(mood["env"] as Environment).ambient_light_energy = 0.2
	thunder()
	hold_set.visible = false
	gaoler.snap(Vector3(-1.5, 0, 1.0), PI)
	guard.snap(Vector3(1.6, 0, 6.2), PI)
	ease_blur(0.12, 2.0)
	_deck_posts()
	captain.pose("proud", 0.1)
	headsman.pose("axe_rest", 0.1)
	await walk([Vector3(1.6, 1.62, 4.6), Vector3(1.55, 1.62, 1.8)], 1.0)
	play_lines("deck_call")
	await walk([Vector3(0.4, 1.62, 0.6)], 0.8, captain.position + Vector3(0, 1.6, 0))
	guard.snap(Vector3(1.6, 0, 1.3), PI + 0.4)
	await wait(1.0)
	# thrown down
	Sfx.play("hit_flesh", -4.0, 0.8)
	shake = 1.0
	await glide(Vector3(0, 0.28, -0.5), Vector3(-0.5, 0.0, -1.6), 0.42, 0.6)
	Sfx.play("body_fall", -1.0)
	shake = 1.1
	blur = 1.0
	flash = 0.6
	ease_blur(0.3, 4.5)
	await wait(1.6)
	Sfx.loop("heartbeat", -13.0, 3.0)
	await glide(Vector3(0, 0.98, -0.3), captain.position + Vector3(0, 1.62, 0), 2.0)
	await until(func(): return sub_text == "")
	await _judgement()
	await _the_axe()
	_vision()


func _ceiling() -> void:
	var m := Kit.planks(2, Color(0.13, 0.075, 0.045), Color(0.04, 0.025, 0.018), 0.26, 0.4)
	Kit.box(hold_set, Vector3(5.6, 0.05, 7.3), Vector3(0, -0.07, -1.75), m)
	Kit.box(hold_set, Vector3(5.6, 0.05, 1.0), Vector3(0, -0.07, 5.62), m)
	for s in [-1, 1]:
		Kit.box(hold_set, Vector3(1.9, 0.05, 3.2), Vector3(s * 1.82, -0.07, 3.5), m)


func _swing(n: Node3D, yaw: float, secs: float) -> void:
	var y0 := n.rotation.y
	var t := 0.0
	while t < secs:
		await tick
		t += get_process_delta_time() * Game.story_speed
		n.rotation.y = lerpf(y0, yaw, smoothstep(0.0, 1.0, t / secs))


func _crowd(m: String) -> void:
	for a in _all_hands().slice(2):
		if a.mode == "haul":
			continue
		if m == "jeer" and not a.hero.cls in ["warrior", "guardian"]:
			a.behave(m)
			continue
		a.pose(a.post if a.post != "" else "stand", 0.6)
		a.behave("breathe")


## A scene on deck: whoever speaks moves while they do.
func act_lines(ls: Array) -> void:
	for l in ls:
		var a: Actor = {"Captain Hasp": captain, "Boatswain Tolly": headsman, "First Sailor": gaoler, "Second Sailor": guard}.get(l[0])
		if a:
			a.behave("talk")
		await say(l[0], l[1])
		if a:
			a.behave("breathe")


func play_lines_part(key: String, from: int, to: int) -> void:
	for l in (lines.get(key, []) as Array).slice(from, to):
		await say(l[0], l[1])


func _judgement() -> void:
	_crowd("")
	Sfx.loop("crowd_jeer", -80.0, 2.0)
	Sfx.loop("crowd_murmur", -17.0, 2.0)
	captain.pose("oratory", 0.9)
	var ls: Array = lines["captain"]
	var face := func(): return captain.position + Vector3(0, 1.6, 0)
	for i in ls.size():
		match i:
			1:
				shot_on(gaoler, 0.45)
			2:
				shot_on(captain, -0.5, 1.5, 0.25)
			3:
				own_eyes(face.call())
				captain.pose("point", 0.5)
				captain.walk_to(Vector3(0.0, 0, -2.5), 0.9)
				glide(Vector3(0, 0.98, -0.3), Vector3(0, 1.62, -2.5), 1.6)
			5:
				# a look round at the faces
				captain.pose("proud", 0.8)
				glide(Vector3(0, 0.98, -0.3), Vector3(-2.5, 1.5, -1.0), 2.2)
			6:
				shot_on(headsman, 0.4, 1.6)
			7:
				shot_on(captain, 0.45, 1.3, 0.1)
		await act_lines([ls[i]])
	captain.behave("breathe")
	headsman.look(captain.global_position)
	own_eyes(face.call())
	glide(Vector3(0, 0.98, -0.3), headsman.position + Vector3(0, 1.75, 0), 1.4)
	headsman.pose("axe_ready", 1.3)
	await act_lines(lines["tolly_ask"])
	glide(Vector3(0, 0.98, -0.3), face.call(), 1.4)
	captain.pose("stand", 0.8)
	var ask: Array = lines["captain_ask"]
	await act_lines(ask.slice(0, 1))
	shot_on(headsman, -0.45, 1.6)
	await act_lines(ask.slice(1, 2))
	own_eyes(face.call())
	await act_lines(ask.slice(2))
	var c: Array = lines["choice"]
	var i := await choose(c.map(func(x): return x[0]))
	if i == 2:   # almost grateful
		captain.pose({"spine": Vector3(8, 0, 0), "head": Vector3(22, 0, 0)}, 0.5)
		await wait(0.7)
		captain.pose("stand", 0.6)
	captain.behave("talk")
	await say("Captain Hasp", c[i][1])
	captain.pose("oratory", 0.8)
	await play_lines("captain_end")
	_crowd("jeer")
	Sfx.loop("crowd_jeer", -13.0, 1.0)
	glide(Vector3(0, 0.98, -0.3), Vector3(-2.5, 1.5, -1.0), 1.6)
	await play_lines("crew")
	captain.pose("arms_crossed", 0.8)
	captain.behave("breathe")


func _the_axe() -> void:
	Music.stop(3.0)
	Sfx.loop("heartbeat", -4.0, 2.0)
	Sfx.loop("tinnitus", -22.0, 3.0)
	guard.walk_to(Vector3(-0.75, 0, 0.6), 1.2)
	headsman.look(ship.to_global(KNEEL))
	await wait(0.7)
	Sfx.play("hit_flesh", -7.0)
	shake = 0.7
	blur = 0.55
	await glide(Vector3(0, 0.62, -0.55), Vector3(-0.1, 0.0, -1.3), 0.6, 0.2)
	await wait(0.9)
	# twist to look up at him
	await glide(Vector3(0, 0.6, -0.55), headsman.position + Vector3(0, 1.75, 0), 1.6, -0.35)
	await say("", line("axe"))
	headsman.pose("axe_raise", 1.7)
	headsman.behave("breathe")
	_crowd("jeer")
	await wait(2.0)
	thunder()
	Sfx.loop("tinnitus", -8.0, 1.0)
	glide(Vector3(0, 0.6, -0.55), Vector3(0.6, 0.0, -1.7), 0.9, 0.1)
	await wait(0.95)
	headsman.pose("axe_down", 0.22)
	Sfx.play("swing", -1.0, 0.75)
	await wait(0.17)
	fade_a = 1.0
	fade_goal = 1.0
	Sfx.scene({}, 0.25)


# ---------------- vision ----------------
func _vision() -> void:
	vision = true
	blur = 0.0
	fade_a = 1.0
	fade_goal = 1.0
	if ship:
		ship.visible = false
		sea.visible = false
	await wait(1.8)
	Sfx.scene({"vision_drone": -19.0, "heartbeat": -18.0}, 3.0)
	Music.play("music_vision", 3.0)
	await wait(1.4)
	for l in lines["vision_1"]:
		Sfx.play("vision_voice", -9.0, randf_range(0.92, 1.04))
		await say(l[0], l[1])
	sub_who = ""
	asking = true
	Sfx.speak("The Voice", line("vision_ask"))
	want_capture = false
	await until(func(): return not asking)
	want_capture = true
	hero_c = {"name": typed}
	for l in lines["vision_2"]:
		Sfx.play("vision_voice", -9.0, randf_range(0.92, 1.04))
		await say(l[0], l[1])
	Game.go("create", {"path": path_name, "fresh": true, "name": typed})


func modal() -> bool:
	return asking


func _name_done() -> void:
	typed = typed.strip_edges()
	if typed != "":
		asking = false
		Sfx.play("rune1", -10.0)


func text_input(s: String) -> void:
	if asking and not paused:
		typed = (typed + s).left(28)


func key(e: InputEventKey) -> void:
	if asking and not paused and e.keycode != KEY_ESCAPE:
		match e.keycode:
			KEY_BACKSPACE: typed = typed.left(-1) if typed.length() > 0 else ""
			KEY_ENTER, KEY_KP_ENTER: _name_done()
		return
	super(e)


func draw_over() -> void:
	if vision:
		_draw_vision()
	if card != "":
		UI.text(self, card, "black", 90, UI.BONE, Vector2(960, 480), "c", 0, true)


func _draw_vision() -> void:
	# embers of light drifting in the dark, gathering when the voice speaks
	var near := 0.35 + (0.4 if sub_text != "" else 0.0)
	for i in 90:
		var h := float(hash(i * 7919) % 10000) / 10000.0
		var h2 := float(hash(i * 104729) % 10000) / 10000.0
		var a: float = h * TAU + time * (0.05 + 0.06 * h2)
		var r: float = (120.0 + 620.0 * h2) * (1.0 + 0.1 * sin(time * 0.6 + h * 9.0))
		var p := Vector2(960 + cos(a) * r * 1.35, 500 + sin(a) * r * 0.62)
		var g: float = (0.5 + 0.5 * sin(time * (0.7 + h) + h2 * 20.0)) * near * (1.0 - h2 * 0.6)
		draw_texture_rect(Kit.dot(), Rect2(p - Vector2(1, 1) * (5 + 9 * h), Vector2(2, 2) * (5 + 9 * h)), false, Color(0.55, 0.12, 0.09, g))
	for i in 5:
		var s: float = 500.0 + i * 170.0 + 30.0 * sin(time * 0.8 + i)
		draw_texture_rect(Kit.dot(), Rect2(Vector2(960, 480) - Vector2(s, s * 0.6) / 2.0, Vector2(s, s * 0.6)), false, Color(0.35, 0.05, 0.05, 0.05 + 0.035 * near))
	if asking:
		UI.text(self, line("vision_ask"), "fell_i", 46, UI.BONE, Vector2(960, 420), "tc", 0, true)
		var r := Rect2(660, 510, 600, 70)
		UI.hline(self, r.position.x, r.end.x, r.end.y, UI.LINE_STRONG)
		var tr := UI.text(self, typed, "black", 56, UI.BONE, r.get_center(), "c")
		if int(time * 2.0) % 2 == 0:
			var cx := tr.end.x + 5 if typed != "" else 960.0
			draw_line(Vector2(cx, r.position.y + 12), Vector2(cx, r.end.y - 10), UI.BONE, 2.0)
		var b := Rect2(850, 610, 220, 54)
		UI.button(self, b, "Answer", btn(b, _name_done, typed.strip_edges() != ""), typed.strip_edges() != "", true)
		UI.text(self, "Type your name and press Enter", "serif_i", 21, UI.BONE_FAINT, Vector2(960, 684), "tc")


# ---------------- after ----------------
func _after() -> void:
	vision = true
	fade_a = 1.0
	fade_goal = 1.0
	captain.snap(Vector3(0, 0, -2.5), 0.0)
	captain.pose("arms_crossed", 0.0)
	gaoler.snap(Vector3(-1.5, 0, 1.0), PI - 0.6)
	guard.snap(Vector3(-0.9, 0, 0.75), PI - 0.4)
	_deck_posts()
	headsman.look(ship.to_global(KNEEL))
	headsman.pose("axe_raise", 0.0)
	headsman.behave("breathe")
	_crowd("jeer")
	hero = Actor.create(hero_c.merged({"cls": "ragged"}, true), [])
	ship.add_child(hero)
	hero.snap(KNEEL, PI)
	hero.pose("kneel_bound", 0.0)
	hero.behave("tremble")
	hero.expression({"Eyes_Large": 0.7, "Brow_Heavy": 0.5})
	_make_demon()
	Sfx.scene({"vision_drone": -10.0, "heartbeat": -14.0}, 1.5)
	Music.stop(2.0)
	await wait(1.2)
	Sfx.scene({"amb_storm": -14.0, "amb_ocean": -13.0, "crowd_jeer": -14.0, "heartbeat": -9.0, "tinnitus": -20.0}, 1.0)
	Sfx.play("gasp", -4.0)
	vision = false
	hero.visible = false
	cut(Vector3(0, 0.98, -0.35), Vector3(0, 1.55, -2.5), 66.0)
	blur = 0.9
	fade_to(0.0, 1.4, Color(0, 0, 0))
	ease_blur(0.25, 3.0)
	await wait(1.6)
	# the hero from outside
	hero.visible = true
	cut(Vector3(1.0, 0.75, -2.0), Vector3(0, 0.85, -0.4), 40.0)
	glide(Vector3(0.7, 0.85, -1.75), Vector3(0, 0.92, -0.45), 5.0)
	captain.pose("stand", 0.4)
	captain.behave("tremble")
	var half := func():
		await wait(2.4)
		if sub_text != "":
			hero.visible = false
			cut(Vector3(0, 0.98, -0.35), headsman.position + Vector3(0, 1.72, 0), 38.0)
			glide(Vector3(0, 1.0, -0.4), headsman.position + Vector3(0, 1.8, 0), 5.0)
	half.call()
	await say("", line("axe_still"))
	# the wind dies
	Sfx.scene({"amb_ocean": -26.0, "heartbeat": -7.0}, 1.2)
	_crowd("")
	captain.pose("stand", 0.8)
	_settle()
	hero.visible = false
	cut(Vector3(-0.2, 1.35, -2.0), headsman.position + Vector3(0, 1.72, 0), 40.0)
	glide(Vector3(0.0, 1.4, -1.8), headsman.position + Vector3(0, 1.76, 0), 5.0)
	headsman.behave("tremble")
	headsman.expression({"Eyes_Large": 0.9, "Brow_Heavy": 0.4})
	headsman.look(ship.to_global(KNEEL))
	await play_lines("tolly_lost")
	for a in crew + [headsman]:
		a.look(ship.to_global(Vector3(0, 0, -12)))
	captain.look(ship.to_global(Vector3(0, 0, -12)))
	hero.visible = false
	cut(Vector3(0, 0.98, -0.35), Vector3(0.0, 2.6, -6.0), 60.0)
	_rise()
	await wait(4.2)
	await _choking()
	await _speech()
	await _wreck()


func _make_demon() -> void:
	demon = Actor.create({"ancestry": "infernis", "body": "male", "cls": "", "skin": "#2a1a1a", "hair": "#141010", "hairStyle": "none", "face": {}}, [])
	ship.add_child(demon)
	demon.snap(Vector3(0, -3.6, -9.0), 0.0)
	demon.hero.scale = Vector3.ONE * 2.7
	var hide := StandardMaterial3D.new()
	hide.albedo_color = Color(0.022, 0.017, 0.018)
	hide.roughness = 0.62
	hide.metallic_specular = 0.25
	hide.rim_enabled = true
	hide.rim = 0.25
	hide.normal_enabled = true
	hide.normal_texture = Kit.noise("rock_n")
	hide.normal_scale = 0.8
	hide.uv1_triplanar = true
	hide.uv1_scale = Vector3.ONE * 1.6
	hide.emission_enabled = true
	hide.emission = Color(0.9, 0.12, 0.02)
	hide.emission_energy_multiplier = 0.0
	for mi in HeroModel._all(demon.hero, "MeshInstance3D"):
		(mi as MeshInstance3D).material_override = hide
	demon.pose("demon", 0.0)
	var att := BoneAttachment3D.new()
	demon.hero.skeleton.add_child(att)
	att.bone_name = "mixamorig_Head"
	for s in [-1, 1]:
		var e := Kit.ball(att, 0.017, Vector3(s * 0.034, 0.085, 0.116), Kit.glow(Color(1.0, 0.22, 0.05), 14.0), Vector3(1.4, 0.7, 0.6))
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Kit.lamp(att, Vector3(0, 0.1, 0.3), Color(1.0, 0.18, 0.05), 1.4, 5.0)
	var sm := Mood.smoke(demon, Vector3(0, 2.2, -0.5), 70, 1.9, Vector3(0.9, 2.0, 0.4), Color(0.012, 0.009, 0.011, 0.62), 0.9, 3.2)
	demon_bits.append(sm)
	demon.visible = false


func _settle() -> void:
	var t := 0.0
	while t < 3.0:
		await tick
		t += get_process_delta_time() * Game.story_speed
		rock_amt = lerpf(1.0, 0.12, t / 3.0)
		_sea("swell", lerpf(1.5, 0.3, t / 3.0))
	rain.emitting = false


func _rise() -> void:
	demon.visible = true
	Sfx.loop("vision_drone", -13.0, 2.0)
	Music.play("music_vision", 2.0)
	var t := 0.0
	while t < 3.4:
		await tick
		t += get_process_delta_time() * Game.story_speed
		demon.position = Vector3(0, lerpf(-2.6, 2.3, smoothstep(0.0, 1.0, t / 3.4)), -8.6 + t * 0.5)


func _choking() -> void:
	captain.look(ship.to_global(Vector3(0, 0, -7)))
	await wait(0.3)
	demon.pose("demon_clench", 0.7)
	shake = 0.5
	Sfx.play("growl", -4.0, 0.5)
	var d := 0.35
	for a in _all_hands().slice(1):
		a.choke_out(d)
		_let_go(a, d + 0.25)
		_ash(a, d + 1.2)
		d += 0.28 + randf() * 0.3
	Sfx.play_at("chain", headsman, -4.0)
	await wait(1.6)
	# among them
	cut(Vector3(-0.75, 1.4, -2.9), Vector3(-2.4, 1.4, -0.5), 46.0)
	glide(Vector3(-0.95, 1.1, -2.7), Vector3(-2.4, 0.8, -0.5), 3.6, 0.08)
	await wait(2.6)
	hero.visible = true
	cut(Vector3(0.1, 0.62, -2.0), Vector3(0.0, 0.95, 0.2), 46.0)
	glide(Vector3(-0.1, 0.66, -1.8), Vector3(0.0, 0.9, 0.2), 4.0)
	await wait(2.6)
	# the captain last
	captain.look(ship.to_global(KNEEL))
	cut(Vector3(0.35, 1.2, -1.3), Vector3(0, 1.62, -2.5), 36.0)
	play_lines("captain_lost")
	captain.choke_out(0.5)
	_ash(captain, 1.0)
	_glide_id += 1
	var t := 0.0
	var after := 0.0
	var mark := BoneAttachment3D.new()   # follows the posed head, which head() does not
	captain.hero.skeleton.add_child(mark)
	mark.bone_name = "mixamorig_Head"
	while after < 3.2:   # stay on his face as he goes down
		await tick
		var dt := get_process_delta_time() * Game.story_speed
		t += dt
		if t > 1.0 and sub_text == "" and after == 0.0:
			play_lines_ash()
		if after > 0.0 or (t > 1.0 and sub_text != "" and sub_who == ""):
			after += dt
		var h := ship.to_local(mark.global_position + Vector3(0, 0.06, 0))
		cam_p = cam_p.lerp(Vector3(0.3, clampf(h.y - 0.1, 0.4, 1.35), h.z + 1.1), 1.0 - exp(-dt * 3.5))
		var g := aim_at(cam_p, h + Vector3(0, 0.02, 0))
		cam_yaw = lerp_angle(cam_yaw, g.x, 1.0 - exp(-dt * 6.0))
		cam_pitch = lerpf(cam_pitch, g.y, 1.0 - exp(-dt * 6.0))
	cut(Vector3(2.7, 4.0, 0.0), Vector3(-0.4, 0.3, -2.0), 62.0)
	glide(Vector3(2.2, 3.4, -0.2), Vector3(-0.2, 0.5, -2.4), 5.0)
	await until(func(): return sub_text == "")
	await wait(1.4)


## Hands go to throats, and what was in them hits the deck.
func _let_go(a: Actor, delay: float) -> void:
	await wait(delay)
	a.let_go(ship.aft)


func play_lines_ash() -> void:
	await say("", line("ash"))


## Grey ash running from an open mouth.
func _ash(a: Actor, delay: float) -> void:
	await wait(delay)
	if a.hero == null or a.hero.skeleton == null:
		return
	var att := BoneAttachment3D.new()
	a.hero.skeleton.add_child(att)
	att.bone_name = "mixamorig_Head"
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 0.012
	m.direction = Vector3(0, -0.2, 1)
	m.spread = 14.0
	m.initial_velocity_min = 0.12
	m.initial_velocity_max = 0.4
	m.gravity = Vector3(0, -2.6, 0)
	m.scale_min = 0.4
	m.scale_max = 1.3
	var p := Kit.particles(att, Vector3(0, 0.035, 0.135), 700, 1.0, m, Vector2(0.021, 0.021), null, false, Color(0.4, 0.385, 0.37, 0.95))
	var look := (p.draw_pass_1 as QuadMesh).material as StandardMaterial3D
	look.emission_enabled = true
	look.emission = Color(0.1, 0.095, 0.09)
	p.local_coords = false
	await wait(9.0)
	p.emitting = false


func _speech() -> void:
	# it comes down to the hero
	demon.pose("demon", 1.2)
	hero.visible = false
	cut(Vector3(0, 0.95, -0.35), Vector3(0, 4.5, -6.6), 62.0)
	Sfx.play("body_fall", -2.0, 0.5)
	var t := 0.0
	var from := demon.position
	while t < 1.7:
		await tick
		t += get_process_delta_time() * Game.story_speed
		demon.position = from.lerp(Vector3(0, 0, -3.1), smoothstep(0.0, 1.0, t / 1.7))
	shake = 0.8
	for a in _all_hands():
		if a.position.distance_to(Vector3(0, 0, -3.0)) < 1.4:
			a.position.x += 1.2 * signf(a.position.x + 0.1)
	demon.pose({"spine": Vector3(46, 0, 0), "head": Vector3(-6, 0, 10), "arm_l": 1.0, "arm_r": 1.0, "hand_l": Vector3(0.5, -0.2, 0.3), "hand_r": Vector3(-0.12, -0.28, 0.5), "curl": 0.5}, 1.6)
	glide(Vector3(0, 0.95, -0.2), Vector3(0, 3.2, -2.0), 1.8)
	await wait(1.7)
	Sfx.play("demon_voice", 0.0)
	Sfx.loop("heartbeat", -2.0, 1.0)
	await play_lines("demon")
	hero.visible = true
	cut(Vector3(1.7, 1.2, 0.9), Vector3(-0.1, 1.7, -1.5), 50.0)
	glide(Vector3(1.5, 1.0, 0.7), Vector3(-0.1, 1.5, -1.4), 5.0)
	Sfx.play("demon_voice", -1.0, 0.86)
	narrate(line("demon_after"))
	Sfx.play("rope_cut", -4.0)
	hero.pose("all_fours", 1.2)
	hero.position.z += 0.42   # clear of the block
	await wait(1.6)
	# gone
	Sfx.play("vision_voice", -5.0, 0.5)
	flash = 1.0
	demon.visible = false
	Mood.smoke(ship, Vector3(0, 1.8, -2.6), 40, 2.2, Vector3(0.8, 1.6, 0.6), Color(0.01, 0.008, 0.01, 0.7), 2.0, 2.4).one_shot = true
	await wait(2.2)


func _wreck() -> void:
	# the storm comes back all at once
	Sfx.scene({"amb_storm": -6.0, "amb_ocean": -8.0, "amb_ship": -5.0, "heartbeat": -12.0}, 0.8)
	Music.play("music_battle", 0.8, 41.7)   # the low voices, before any dancing
	thunder()
	rain.emitting = true
	rock_amt = 2.4
	_sea("swell", 2.1)
	rocks = Node3D.new()
	viewport.add_child(rocks)
	var m := Kit.surface("rock", 0.22, Color(0.3, 0.32, 0.33), 0.4)
	for spec in [[Vector3(1.5, -2, 6), Vector3(4.5, 8, 4), 3], [Vector3(-6, -2, 9), Vector3(5, 13, 5), 5], [Vector3(9, -2, 11), Vector3(6, 17, 6), 8], [Vector3(-15, -2, 3), Vector3(5, 9, 5), 11], [Vector3(16, -2, 0), Vector3(4, 7, 5), 4], [Vector3(0, -2, 24), Vector3(22, 22, 8), 6]]:
		var r := Kit.shape(rocks, Kit.rock_mesh(spec[2], 0.6, 40), spec[0], m)
		r.scale = spec[1]
	rocks.position = Vector3(0, 0, 62)
	hero.pose("half_kneel", 0.6)
	hero.look(ship.to_global(Vector3(0, 0, 10)))
	# the wheel, turning by itself
	cut(Vector3(0.75, 3.75, -5.3), Vector3(0, 3.25, -7.3), 48.0)
	glide(Vector3(0.6, 3.7, -5.5), Vector3(0, 3.25, -7.3), 3.0)
	_approach(9.5)
	play_lines("crash")
	await wait(1.6)
	cut(Vector3(1.5, 1.35, -2.3), Vector3(-0.1, 1.8, 6.0), 58.0)
	glide(Vector3(1.4, 1.2, -1.9), Vector3(0.0, 2.0, 6.0), 2.4)
	thunder()
	await wait(2.0)
	# from the water
	cut(Vector3(-22, 2.6, 17), Vector3(0, 5.0, 3), 50.0, false)
	glide(Vector3(-20, 1.8, 19), Vector3(1.0, 4.5, 6), 4.5)
	await wait(2.2)
	thunder()
	await wait(1.4)
	# first person into the rocks
	hero.visible = false
	cut(Vector3(1.35, 1.5, 1.4), Vector3(0.9, 2.6, 10.0), 72.0)
	await wait(1.9)
	Sfx.play("crash", 2.0)
	shake = 2.0
	flash = 1.0
	_split()
	cut(Vector3(-21, 4.6, -7), Vector3(0.5, 3.5, 6), 52.0, false)
	for i in 5:
		Mood.smoke(viewport, Vector3(1.0, -0.5, 11.5 - i * 1.6), 34, 3.4, Vector3(2.4, 0.6, 0.8), Color(0.62, 0.68, 0.7, 0.42), 9.0, 1.5).explosiveness = 0.5
	glide(Vector3(-19, 3.6, -5), Vector3(0, 2.5, 4), 3.4, 0.06)
	await wait(2.9)
	Sfx.play("crash", -2.0, 0.8)
	# and under
	on_ship = true
	cut(Vector3(0.6, 1.2, -1.2), Vector3(0.2, 0.6, 3.0), 74.0)
	shake = 1.6
	glide(Vector3(0.9, 0.3, 1.0), Vector3(0.2, -1.6, 4.0), 1.1, 0.9)
	await wait(0.85)
	Sfx.play("splash", 2.0)
	fade_a = 1.0
	fade_goal = 1.0
	fade_col = Color(0.0, 0.012, 0.016)
	Sfx.scene({"heartbeat": -10.0}, 0.5)
	Music.stop(0.6)
	await wait(3.4)
	Sfx.scene({}, 1.5)
	await wait(1.0)
	Game.go("wild", {"character": hero_c, "path": path_name, "run": run_id})


func _approach(secs: float) -> void:
	var t := 0.0
	while t < secs:
		await tick
		t += get_process_delta_time() * Game.story_speed
		rocks.position.z = lerpf(62.0, 6.5, t / secs)
		rock_amt = lerpf(2.4, 3.2, t / secs)


## The keel breaks: bow rides up, stern swings and sinks, masts come down.
func _split() -> void:
	rock_amt = 0.6
	_sea("hole", 0.0)
	for a in _all_hands() + [hero]:
		a.reparent(ship.fore if a.position.z > Ship.BREAK_Z else ship.aft)
	var t := 0.0
	while t < 6.0:
		await tick
		var dt := get_process_delta_time() * Game.story_speed
		t += dt
		var e := smoothstep(0.0, 1.0, t / 3.6)
		ship.fore.rotation = Vector3(-0.3 * e, 0.1 * e, 0.16 * e)
		ship.fore.position = Vector3(0.3, 0.9, 0.3) * e
		ship.aft.rotation = Vector3(0.24 * e, -0.2 * e, -0.3 * e)
		ship.aft.position = Vector3(-1.2 * e, -1.9 * e * e, -1.4 * e)
		var f := pow(clampf(t / 2.4, 0.0, 1.0), 2.4)
		ship.mast_main.rotation = Vector3(0.95 * f, 0, 0.75 * f)
		ship.mast_fore.rotation = Vector3(0.5 * f, 0, -1.0 * f)
