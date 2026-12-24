class_name WorldScreen
extends Screen
## Base for the 3D story scenes: the viewport, subtitles and narrator, the dice table,
## objectives, fades and the pause menu. Everything waits on `tick`, so pausing or leaving
## a scene stops its script cleanly.

signal tick
signal _rolled

const FEAR_RED := Color8(208, 55, 42)
const NARRATOR := "Narrator"
const BOLD_OK := Color8(154, 208, 138)

var box: SubViewportContainer
var viewport: SubViewport
var camera: Camera3D
var hero_c := {}
var path_name := "Strenuous"
var lines := {}          # assets/data/opening.json

var paused := false
var cutscene := false    # letterbox, no control, can be skipped
var talking := false     # a conversation shown from outside: letterbox, lines can be clicked on
var want_capture := false
var fade_a := 1.0
var fade_goal := 0.0
var fade_rate := 1.0
var fade_col := Color.BLACK
var letter := 0.0
var blur := 0.0          # red-black closing in at the edges (pain, exhaustion)
var shake := 0.0

var sub_who := ""
var picks := []        # answers on offer
var picked := -1
var picks_t := 0.0
var sub_text := ""
var sub_t := 0.0
var sub_len := 0.0
var sub_wait := false
var sub_next := false
var narr := ""
var narr_t := 0.0
var narr_len := 0.0
var narr_q: Array = []
var objective := ""
var obj_t := 0.0
var tutorial := ""

# camera rig: eye position and angles, yaw 0 looks along +Z
var cam_p := Vector3(0, 1.6, 0)
var cam_yaw := 0.0
var cam_pitch := 0.0
var cam_roll := 0.0
var _glide_id := 0

var dice := {}           # the open roll, empty when closed
var menu_note := ""
var menu_note_t := 0.0


func _init() -> void:
	super()
	background = "stage"
	vignette = 0.75
	animated = true


func is_transient() -> bool:
	return true


func build_view(scale_3d: float = 1.0) -> void:
	lines = Game.opening()
	box = SubViewportContainer.new()
	box.size = Vector2(1920, 1080)
	box.stretch = true
	box.show_behind_parent = true
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	viewport = SubViewport.new()
	viewport.size = Vector2i(1920, 1080)
	viewport.own_world_3d = true
	viewport.audio_listener_enable_3d = true
	viewport.positional_shadow_atlas_size = 2048
	if scale_3d < 1.0 and RenderingServer.get_current_rendering_method() == "forward_plus":
		viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
		viewport.scaling_3d_scale = scale_3d
	else:
		viewport.msaa_3d = Viewport.MSAA_2X
	box.add_child(viewport)
	camera = Camera3D.new()
	camera.near = 0.06
	camera.far = 400.0
	viewport.add_child(camera)


func leave() -> void:
	Sfx.hush()
	Sfx.hold_voice(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# ---------------- time ----------------
func _process(dt: float) -> void:
	Sfx.hold_voice(paused)
	if not paused:
		super(dt)
		_step_ui(dt)
		tick.emit()
	else:
		queue_redraw()
	menu_note_t = maxf(0.0, menu_note_t - dt)
	var cap := want_capture and not paused and dice.is_empty() and picks.is_empty() and not modal()
	var mode := Input.MOUSE_MODE_CAPTURED if cap else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode != mode and DisplayServer.get_name() != "headless" and not Game.testing:
		Input.mouse_mode = mode


## Screens with their own windows (inventory, combat targeting) free the cursor here.
func modal() -> bool:
	return false


func wait(t: float) -> void:
	var left := t
	while left > 0.0:
		await tick
		left -= get_process_delta_time() * Game.story_speed


func until(cond: Callable) -> void:
	while not cond.call():
		await tick


func fade_to(a: float, secs: float = 1.0, col := Color.BLACK) -> void:
	fade_goal = a
	fade_rate = 1.0 / maxf(0.01, secs)
	fade_col = col


func fade_wait(a: float, secs: float = 1.0, col := Color.BLACK) -> void:
	fade_to(a, secs, col)
	await wait(secs)
	fade_a = a


func _step_ui(dt: float) -> void:
	fade_a = move_toward(fade_a, fade_goal, fade_rate * dt * Game.story_speed)
	letter = move_toward(letter, 1.0 if cutscene or talking else 0.0, dt * 1.6)
	shake = maxf(0.0, shake - dt * 0.9)
	sub_t += dt
	obj_t += dt
	picks_t += dt
	if narr != "":
		narr_t += dt
		if narr_t > narr_len:
			narr = ""
	if narr == "" and not narr_q.is_empty() and sub_text == "":
		narr = narr_q.pop_front()
		narr_t = 0.0
		narr_len = maxf(2.6 + narr.length() * 0.058, Sfx.speak("", narr) + 0.7)
	if not dice.is_empty():
		_step_dice(dt)


# ---------------- words ----------------
## A line someone speaks. Waits until it is read (or clicked away).
## No name means the narrator, and says so on screen.
## voice: whose recording to use, when that isn't the name on screen.
func say(who: String, text: String, hold: float = 0.0, voice = null) -> void:
	await until(func(): return narr == "" or not Sfx.speaking())
	sub_who = who
	sub_text = fill(text)
	var voiced := Sfx.speak(who if voice == null else voice, text)
	sub_t = 0.0
	sub_next = false
	sub_len = (maxf(hold, voiced + 0.3) if hold > 0.0 or voiced > 0.0 else 1.5 + sub_text.length() * 0.055) / Game.story_speed
	await until(func(): return sub_t >= sub_len or sub_next)
	if sub_next:
		Sfx.hush()
	sub_text = ""
	await wait(0.12)


## Plays a scene's lines from the data file: each is [speaker, text].
func play_lines(key: String) -> void:
	for l in lines.get(key, []):
		await say(l[0], l[1])


## The player answers: shows the options, waits, returns the index.
func choose(options: Array) -> int:
	picks = options
	picked = -1
	picks_t = 0.0
	if Game.testing:
		await wait(1.6)
		picked = randi() % options.size()
	await until(func(): return picked >= 0)
	picks = []
	return picked


func _draw_picks() -> void:
	var y := 958.0 - picks.size() * 56.0
	for i in picks.size():
		var a := clampf(picks_t * 3.0 - i * 0.35, 0.0, 1.0)
		var r := Rect2(610, y, 700, 48)
		var hov := btn(r, func(): picked = i, a > 0.6)
		draw_rect(r, Color(0.3, 0.05, 0.04, 0.62 * a) if hov else Color(0, 0, 0, 0.6 * a))
		UI.rect(self, UI.with_a(UI.BONE, int((170 if hov else 45) * a)), r, true)
		UI.text(self, str(i + 1), "serif", 19, UI.with_a(UI.GOLD, int(a * 200)), Vector2(r.position.x + 22, y + 13), "tl")
		UI.text(self, picks[i], "fell", 27, UI.with_a(UI.BONE, int(a * (255 if hov else 215))), Vector2(960, y + 8), "tc")
		y += 56.0


func line(key: String) -> String:
	var v = lines.get(key, key)
	return fill(v if v is String else v[randi() % v.size()])


func fill(s: String) -> String:
	return s.replace("{name}", hero_c.get("name", "") if hero_c.get("name", "") != "" else "prisoner")


## The narrator, talking over play. Lines queue up unless `now`.
func narrate(text: String, now: bool = false) -> void:
	text = fill(text)
	if now:
		narr_q.clear()
		narr = ""
		if sub_text == "":
			Sfx.hush()
	if text != narr and not text in narr_q:
		narr_q.append(text)


func set_objective(t: String) -> void:
	if t != objective:
		objective = t
		obj_t = 0.0


# ---------------- the dice ----------------
## Opens the Duality Dice for the player to throw. Returns
## {ok, hope, crit, h, f, total}. extra: [[label, bonus], ...]
func roll(title: String, why: String, trait_id: String, diff: int, extra: Array = [], advantage: int = 0) -> Dictionary:
	var mod := 0
	var parts := []
	if trait_id != "":
		mod = Game.trait_mod(hero_c, trait_id)
		var tr = Game.by_id(Game.data["TRAITS"], trait_id)
		parts.append([tr["name"], mod])
	for e in extra:
		mod += int(e[1])
		parts.append(e)
	dice = {"title": title, "why": why, "diff": diff, "mod": mod, "parts": parts, "state": "ready", "t": 0.0, "h": 12, "f": 12, "adv": advantage, "a": 0, "res": {}}
	if Game.testing:
		throw_dice()
	await _rolled
	var r: Dictionary = dice["res"]
	dice = {}
	return r


static func throw_values(mod: int, diff: int, adv: int = 0) -> Dictionary:
	var h := randi_range(1, 12)
	var f := randi_range(1, 12)
	var a := randi_range(1, 6) * adv
	var total := h + f + mod + a
	return {"h": h, "f": f, "a": a, "total": total, "crit": h == f, "hope": h >= f, "ok": h == f or total >= diff, "diff": diff, "mod": mod}


func throw_dice() -> void:
	if dice.is_empty() or dice["state"] != "ready":
		return
	dice["res"] = throw_values(dice["mod"], dice["diff"], dice["adv"])
	dice["state"] = "rolling"
	dice["t"] = 0.0
	if int(Game.settings["diceSfx"]) == 1:
		Sfx.play("dice", -4.0, randf_range(0.92, 1.08))


func _step_dice(dt: float) -> void:
	dice["t"] += dt * Game.story_speed
	match dice["state"]:
		"rolling":
			if int(dice["t"] * 22.0) % 2 == 0:
				dice["h"] = randi_range(1, 12)
				dice["f"] = randi_range(1, 12)
			if dice["t"] > 1.25:
				var r: Dictionary = dice["res"]
				dice["h"] = r["h"]
				dice["f"] = r["f"]
				dice["state"] = "shown"
				dice["t"] = 0.0
				Sfx.play("success" if r["ok"] else "fail", -9.0)
		"shown":
			if dice["t"] > 2.6 or (Game.testing and dice["t"] > 0.3):
				close_dice()


func close_dice() -> void:
	if not dice.is_empty() and dice["state"] == "shown":
		dice["state"] = "closed"
		_rolled.emit()


func _d12(c: Vector2, r: float, spin: float, face: Color, ink: Color, n: int, squash: float = 1.0) -> void:
	# a dodecahedron seen face on: outer ten-sided silhouette, inner pentagon, five shaded sides
	var out := PackedVector2Array()
	var inn := PackedVector2Array()
	for i in 10:
		var a := TAU * i / 10.0 + spin - PI / 2
		out.append(c + Vector2(cos(a), sin(a) * squash) * r)
	for i in 5:
		var a := TAU * i / 5.0 + spin - PI / 2
		inn.append(c + Vector2(cos(a), sin(a) * squash) * r * 0.62)
	draw_colored_polygon(out, face.darkened(0.55))
	for i in 5:
		var q := PackedVector2Array([inn[i], out[i * 2], out[(i * 2 + 1) % 10], out[(i * 2 + 2) % 10], inn[(i + 1) % 5]])
		var ang := TAU * (i + 0.5) / 5.0 + spin - PI / 2
		draw_colored_polygon(q, face.darkened(0.32 + 0.26 * sin(ang)))
	draw_colored_polygon(inn, face)
	for i in 5:
		draw_line(inn[i], inn[(i + 1) % 5], face.lightened(0.35), 1.6, true)
		draw_line(inn[i], out[i * 2], face.lightened(0.15), 1.4, true)
	UI.poly_outline(self, out, face.darkened(0.75), 2.5)
	UI.text(self, str(n), "serif_b", int(r * 0.72), ink, c, "c")


func draw_dice() -> void:
	draw_rect(Rect2(0, 0, 1920, 1080), Color(0, 0, 0, 0.5))
	var P := Rect2(610, 190, 700, 640)
	UI.frame(self, P, true, Color8(13, 10, 11, 242), 34)
	var cx := P.get_center().x
	UI.text(self, dice["title"], "black", 52, UI.BONE, Vector2(cx, P.position.y + 28), "tc")
	var y := P.position.y + 100
	for l in UI.wrap_text(dice["why"], "serif_i", 24, 580):
		UI.text(self, l, "serif_i", 24, UI.BONE_DIM, Vector2(cx, y), "tc")
		y += 29
	UI.text(self, "DIFFICULTY", "serif", 17, UI.BONE_FAINT, Vector2(cx, P.position.y + 172), "tc", 3)
	UI.text(self, str(dice["diff"]), "serif_b", 58, UI.BONE, Vector2(cx, P.position.y + 188), "tc")
	var t: float = dice["t"]
	var st: String = dice["state"]
	var rolling: bool = st == "rolling"
	var hop := absf(sin(t * 9.0)) * 46.0 * maxf(0.0, 1.0 - t / 1.2) if rolling else 0.0
	var spin := t * 17.0 * maxf(0.1, 1.0 - t * 0.7) if rolling else 0.0
	var dy := P.position.y + 352
	_d12(Vector2(cx - 118, dy - hop), 86, spin, Color8(196, 150, 62), Color8(28, 17, 5), dice["h"])
	_d12(Vector2(cx + 118, dy - hop * 0.8), 86, -spin * 1.1, Color8(92, 28, 104), Color8(238, 220, 250), dice["f"])
	UI.text(self, "Hope", "fell_i", 22, UI.HOPE, Vector2(cx - 118, dy + 94), "tc")
	UI.text(self, "Fear", "fell_i", 22, Color8(186, 110, 206), Vector2(cx + 118, dy + 94), "tc")
	tip(Rect2(cx - 210, dy - 90, 420, 180), Game.data["GLOSSARY"]["duality"][0], Game.data["GLOSSARY"]["duality"][1], "", "Rule")
	var bits := []
	for p in dice["parts"]:
		bits.append("%s %s" % [p[0], UI.fmt(int(p[1]))])
	if dice["adv"] != 0:
		bits.append("%s d6" % ("Advantage" if dice["adv"] > 0 else "Disadvantage"))
	UI.text(self, "   ·   ".join(bits), "serif", 23, UI.BONE_DIM, Vector2(cx, P.position.y + 492), "tc")
	var fy := P.position.y + 530
	if st == "ready":
		var rb := Rect2(cx - 150, fy + 8, 300, 60)
		UI.button(self, rb, "Throw the dice", btn(rb, throw_dice), true, true, 26)
	elif st == "shown":
		var r: Dictionary = dice["res"]
		var word := "Critical success" if r["crit"] else ("%s with %s" % ["Success" if r["ok"] else "Failure", "Hope" if r["hope"] else "Fear"])
		UI.text(self, "%d + %d %s %d%s  =  %d" % [r["h"], r["f"], "+" if r["mod"] >= 0 else "−", absi(r["mod"]), (" %s %d" % ["+" if r["a"] > 0 else "−", absi(r["a"])]) if r["a"] != 0 else "", r["total"]], "serif", 26, UI.BONE, Vector2(cx, fy), "tc")
		UI.text(self, word, "fell", 38, UI.GOLD if r["crit"] else (BOLD_OK if r["ok"] else FEAR_RED), Vector2(cx, fy + 34), "tc")


# ---------------- pause menu ----------------
func pause_items() -> Array:
	var out := [["Resume", toggle_pause]]
	if can_save():
		out.append(["Save Game", _menu_save])
	if cutscene and can_skip():
		out.append(["Skip Scene", _menu_skip])
	out.append(["Load Game", func(): Game.go("load")])
	out.append(["Main Menu", func(): Game.go("main")])
	return out


func can_save() -> bool:
	return false


func can_skip() -> bool:
	return false


func save_now(_kind: String) -> bool:
	return false


func skip() -> void:
	pass


func _menu_save() -> void:
	menu_note = "Saved." if save_now("Manual Save") else "You cannot save here."
	menu_note_t = 2.0


func _menu_skip() -> void:
	toggle_pause()
	skip()


func toggle_pause() -> void:
	paused = not paused
	viewport.process_mode = Node.PROCESS_MODE_DISABLED if paused else Node.PROCESS_MODE_INHERIT


func draw_pause() -> void:
	draw_rect(Rect2(0, 0, 1920, 1080), Color(0, 0, 0, 0.62))
	var items := pause_items()
	var P := Rect2(730, 260, 460, 150 + items.size() * 76)
	UI.frame(self, P, true, Color8(14, 10, 11, 245), 34)
	UI.text(self, "Paused", "black", 58, UI.BONE, Vector2(960, P.position.y + 22), "tc")
	for i in items.size():
		var r := Rect2(790, P.position.y + 112 + i * 76, 340, 58)
		UI.button(self, r, items[i][0], btn(r, items[i][1]), true, false, 25)
	if menu_note_t > 0.0:
		UI.text(self, menu_note, "fell_i", 26, UI.GOLD, Vector2(960, P.end.y + 18), "tc")


# ---------------- drawing ----------------
func draw_screen() -> void:
	draw_hud()
	if letter > 0.0:
		var h := 96.0 * letter
		draw_rect(Rect2(0, 0, 1920, h), Color.BLACK)
		draw_rect(Rect2(0, 1080 - h, 1920, h), Color.BLACK)
	if blur > 0.01:
		_draw_edges()
	if fade_a > 0.001:
		draw_rect(Rect2(0, 0, 1920, 1080), Color(fade_col.r, fade_col.g, fade_col.b, fade_a))
	draw_over()
	_draw_words()
	if not picks.is_empty():
		_draw_picks()
	if not dice.is_empty() and dice["state"] != "closed":
		draw_dice()
	if paused:
		buttons.clear()
		draw_pause()


func draw_hud() -> void:
	pass


## Drawn above the fade (for the vision and title cards).
func draw_over() -> void:
	pass


func _draw_edges() -> void:
	var c := Color(0.05, 0.0, 0.0, clampf(blur, 0.0, 1.0))
	var z := Color(0.05, 0.0, 0.0, 0.0)
	var w := 620.0
	var hh := 380.0
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, 1080), Vector2(0, 1080)]), PackedColorArray([c, z, z, c]))
	draw_polygon(PackedVector2Array([Vector2(1920 - w, 0), Vector2(1920, 0), Vector2(1920, 1080), Vector2(1920 - w, 1080)]), PackedColorArray([z, c, c, z]))
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(1920, 0), Vector2(1920, hh), Vector2(0, hh)]), PackedColorArray([c, c, z, z]))
	draw_polygon(PackedVector2Array([Vector2(0, 1080 - hh), Vector2(1920, 1080 - hh), Vector2(1920, 1080), Vector2(0, 1080)]), PackedColorArray([z, z, c, c]))


func _draw_words() -> void:
	if sub_text != "":
		var a := clampf(sub_t * 5.0, 0.0, 1.0)
		var ls := UI.wrap_text(sub_text, "fell", 31, 1080)
		var y := 966.0 - ls.size() * 39
		_draw_speaker(sub_who, y - 34, a)
		for l in ls:
			UI.text(self, l, "fell", 31, UI.with_a(UI.BONE, int(a * 255)), Vector2(960, y), "tc", 0, true)
			y += 39
	if narr != "":
		var a := clampf(minf(narr_t * 3.0, (narr_len - narr_t) * 2.0), 0.0, 1.0)
		var ls := UI.wrap_text(narr, "fell_i", 28, 900)
		var h := ls.size() * 36.0
		var y := (870.0 if sub_text == "" else 760.0) - h
		var top := y - 48.0   # room for the name
		var mid := Color(0, 0, 0, 0.62 * a)
		var off := Color(0, 0, 0, 0)
		for side in [[400.0, 960.0, off, mid], [960.0, 1520.0, mid, off]]:
			draw_polygon(PackedVector2Array([Vector2(side[0], top), Vector2(side[1], top), Vector2(side[1], y + h + 14), Vector2(side[0], y + h + 14)]), PackedColorArray([side[2], side[3], side[3], side[2]]))
		_draw_speaker("", y - 34, a)
		for l in ls:
			UI.text(self, l, "fell_i", 28, UI.with_a(Color8(226, 212, 186), int(a * 255)), Vector2(960, y), "tc", 0, true)
			y += 36


## The name over a line, the narrator's like everyone else's.
func _draw_speaker(who: String, y: float, a: float) -> void:
	UI.text(self, who if who != "" else NARRATOR, "fell_i", 24, UI.with_a(UI.GOLD, int(a * 255)), Vector2(960, y), "tc", 0, true)


func draw_objective() -> void:
	if objective == "":
		return
	var a := clampf(obj_t * 1.5, 0.0, 1.0)
	UI.text(self, "OBJECTIVE", "serif", 15, UI.with_a(UI.GOLD, int(a * 230)), Vector2(1872, 44), "tr", 3)
	var y := 66.0
	for l in UI.wrap_text(objective, "fell", 25, 430):
		UI.text(self, l, "fell", 25, UI.with_a(UI.BONE, int(a * 235)), Vector2(1872, y), "tr", 0, true)
		y += 31


# ---------------- input ----------------
func mouse_down(pos: Vector2, button: int) -> void:
	if paused:
		super(pos, button)
		return
	if not dice.is_empty():
		if dice["state"] == "shown" and dice["t"] > 0.4:
			close_dice()
		else:
			super(pos, button)
		return
	if sub_text != "" and sub_t > 0.25 and button == MOUSE_BUTTON_LEFT and (cutscene or talking):
		sub_next = true
		return
	click(pos, button)


## Clicks that are not for the menu, dice or subtitles.
func click(pos: Vector2, button: int) -> void:
	super.mouse_down(pos, button)


func key(e: InputEventKey) -> void:
	if e.keycode == KEY_ESCAPE:
		if not e.echo:
			if not paused and escape():
				return
			toggle_pause()
		return
	if paused or e.echo:
		return
	if not dice.is_empty():
		if e.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_E]:
			if dice["state"] == "ready":
				throw_dice()
			elif dice["state"] == "shown" and dice["t"] > 0.4:
				close_dice()
		return
	if not picks.is_empty():
		if e.keycode >= KEY_1 and e.keycode < KEY_1 + picks.size():
			picked = e.keycode - KEY_1
		return
	if e.keycode in [KEY_SPACE, KEY_ENTER] and sub_text != "" and (cutscene or talking):
		sub_next = true
		return
	press(e)


## Esc closes the scene's own window first; return true when it did.
func escape() -> bool:
	return false


func press(_e: InputEventKey) -> void:
	pass


static func aim_at(from: Vector3, to: Vector3) -> Vector2:
	var d := to - from
	return Vector2(atan2(d.x, d.z), atan2(d.y, Vector2(d.x, d.z).length()))


## Moves the eye to p while turning to face `at`. A newer glide replaces an older one.
func glide(p: Vector3, at: Vector3, secs: float, roll_goal: float = 0.0, ease_pow: float = 1.0) -> void:
	_glide_id += 1
	var id := _glide_id
	var p0 := cam_p
	var y0 := cam_yaw
	var pt0 := cam_pitch
	var r0 := cam_roll
	var g := aim_at(p, at)
	var t := 0.0
	while t < secs and id == _glide_id:
		await tick
		t += get_process_delta_time() * Game.story_speed
		var e := clampf(t / secs, 0.0, 1.0)
		e = pow(e, ease_pow)
		e = e * e * (3.0 - 2.0 * e)
		if id != _glide_id:
			return
		cam_p = p0.lerp(p, e)
		cam_yaw = lerp_angle(y0, g.x, e)
		cam_pitch = lerpf(pt0, g.y, e)
		cam_roll = lerpf(r0, roll_goal, e)


func ease_blur(goal: float, secs: float) -> void:
	var b0 := blur
	var t := 0.0
	while t < secs:
		await tick
		t += get_process_delta_time() * Game.story_speed
		blur = lerpf(b0, goal, minf(1.0, t / secs))


func cam_shake() -> Vector3:
	if shake <= 0.0:
		return Vector3.ZERO
	var t: float = time * 34.0
	return Vector3(sin(t * 1.13), sin(t * 1.71 + 2.0), sin(t * 0.93 + 4.0)) * shake * shake * 0.22
