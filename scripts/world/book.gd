class_name Book
extends RefCounted
## The pack, the map, the journal and the character page: one book with four tabs, opened over the
## world. Everything in it is read from the screen's state, so it needs no saving of its own.

const TABS := [["pack", "Inventory", "I"], ["map", "Map", "M"], ["journal", "Journal", "J"], ["hero", "Character", "C"]]
const PAGE := preload("res://assets/ui/page.webp")
const SLOT := preload("res://assets/ui/slot.png")
const BACK := Color(0.022, 0.018, 0.017)
const INK := Color8(48, 30, 19)
const INK_SOFT := Color8(98, 72, 50)
const INK_RED := Color8(132, 28, 18)
const CELL := 2.0                       # metres to a square of the map's veil
const MAP_AT := Rect2(80, 150, 1330, 830)
const LIST_AT := Rect2(80, 160, 520, 800)
const PAGE_AT := Rect2(640, 138, 1200, 850)
const HERO_AT := Rect2(1262, 130, 646, 690)
const COLS := 7
const ROWS := 4

var w: WildScreen
var art: ItemArt
var tab := ""                           # "" while closed
var shown := 0.0                        # fades in
# pack
var kind := 0
var pick := ""
var scroll := 0
# journal
var quest := ""
var read_y := 0.0                       # how far the page is scrolled
var read_h := 0.0
var list_y := 0.0
var list_h := 0.0
# map
var maps := {}
var papers := {}                        # sheet -> its picture, once looked at
var sheet := ""                         # the one being looked at
var veil := {}                          # sheet -> [Image, ImageTexture]
var _veil_from := Vector2(1e6, 0)
var at := Vector2.ZERO                  # middle of the view, in metres
var ppm := 10.0                         # pixels to a metre
var _pull = null                        # dragging the map or turning the hero
var _pulled := 0.0
# the figure
var view: SubViewport
var figure: HeroModel
var _cam: Camera3D
var _dressed := ""
var turn := 0.35
var who := "you"                        # whose pack and character pages these are: "you" or a companion


func _init(screen: WildScreen, pictures: ItemArt) -> void:
	w = screen
	art = pictures
	maps = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/maps.json"))
	maps.erase("_about")


func on() -> bool:
	return tab != ""


func open(id: String) -> void:
	if not on():
		shown = 0.0
		who = "you"
		Sfx.play("step_leaf1", -9.0, 0.8)
		if quest == "" or Quests.status(Quests.by_id(quest), w.state["flags"]) == "":
			quest = Quests.tracked(w.state).get("id", "")
		w.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED   # the world holds its picture behind the book
	elif id != tab:
		Sfx.play("step_leaf3", -14.0, 0.9)
	tab = id
	_pull = null
	if id == "map":
		_look_here()
	if id in ["pack", "hero"]:
		_dress_figure()
	if view:
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if id in ["pack", "hero"] else SubViewport.UPDATE_DISABLED


func close() -> void:
	tab = ""
	w.company.redress()
	w.viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	if view:
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED


func update(dt: float) -> void:
	shown = minf(1.0, shown + dt * 6.0) if on() else 0.0
	_uncover()
	if on() and figure:
		figure.rotation.y = turn


# ---------------- input ----------------
func key(e: InputEventKey) -> void:
	var k := e.physical_keycode if e.physical_keycode != 0 else e.keycode
	for t in TABS:
		if k == OS.find_keycode_from_string(t[2]):
			if tab == t[0]:
				close()
			else:
				open(t[0])
			return
	match k:
		KEY_TAB: close()
		KEY_L:
			close()
			w.level_up()
		KEY_Q, KEY_E:
			var i := TABS.map(func(t): return t[0]).find(tab)
			open(TABS[posmod(i + (1 if k == KEY_E else -1), TABS.size())][0])
		KEY_ENTER, KEY_KP_ENTER:
			if tab == "pack":
				use(pick)
			elif tab == "journal":
				follow(quest)
		KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN:
			_step(k)


func _step(k: int) -> void:
	if tab == "pack":
		var ids := _shelf().map(func(h): return h[0])
		if ids.is_empty():
			return
		var i := ids.find(pick) + int({KEY_LEFT: -1, KEY_RIGHT: 1, KEY_UP: -COLS, KEY_DOWN: COLS}[k])
		pick = ids[clampi(i, 0, ids.size() - 1)]
	elif tab == "journal" and k in [KEY_UP, KEY_DOWN]:
		var ids := []
		for g in _groups():
			ids.append_array(g[1].map(func(q): return q["id"]))
		if not ids.is_empty():
			_read(ids[clampi(ids.find(quest) + (1 if k == KEY_DOWN else -1), 0, ids.size() - 1)])
	elif tab == "map":
		at += Vector2(int(k == KEY_RIGHT) - int(k == KEY_LEFT), int(k == KEY_DOWN) - int(k == KEY_UP)) * 60.0 / ppm
		_keep_on_sheet()


## Presses that are not on a button. Returns true when used up.
func press(p: Vector2, button: int) -> bool:
	if tab == "map" and MAP_AT.has_point(p):
		if button == MOUSE_BUTTON_LEFT:
			_pull = p
			_pulled = 0.0
		elif button == MOUSE_BUTTON_RIGHT:
			_put_pin(p)
		return true
	if tab in ["pack", "hero"] and button == MOUSE_BUTTON_LEFT and HERO_AT.has_point(p):
		_pull = p
		return true
	if tab == "pack" and button == MOUSE_BUTTON_RIGHT:
		for h in _cells():
			if (h[0] as Rect2).has_point(p):
				pick = h[1]
				use(pick)
				return true
	return button != MOUSE_BUTTON_LEFT


func release() -> void:
	_pull = null


func drag(rel: Vector2) -> void:
	if _pull == null:
		return
	if tab == "map":
		at -= rel / ppm
		_keep_on_sheet()
	else:
		turn += rel.x * 0.01


func wheel(dy: float) -> void:
	var m := w.get_local_mouse_position()
	match tab:
		"map":
			var under := _to_world(m)
			ppm = clampf(ppm * (1.15 if dy > 0.0 else 1.0 / 1.15), _least(), 26.0)
			if MAP_AT.has_point(m):
				at += under - _to_world(m)
			_keep_on_sheet()
		"journal":
			if m.x < PAGE_AT.position.x:
				list_y = clampf(list_y - dy * 60.0, 0.0, maxf(0.0, list_h - LIST_AT.size.y))
			else:
				read_y = clampf(read_y - dy * 60.0, 0.0, maxf(0.0, read_h - (PAGE_AT.size.y - 130.0)))
		"pack":
			scroll = clampi(scroll - int(signf(dy)), 0, maxi(0, ceili(_shelf().size() / float(COLS)) - ROWS))


# ---------------- using things ----------------
func use(id: String) -> void:
	if id == "" or not (Items.has(w.state, id) or _theirs(id)):
		return
	var o := Items.info(id)
	if who != "you":
		Party.give(w, who, id)
		_dress_figure()
	elif id == "draught":
		w.drink()
	elif o.has("use"):
		w.consume(id)
	elif o.has("slot"):
		w.wear(id)
		_dress_figure()


## What pressing Enter on a thing does, as a word; "" when nothing.
func verb(id: String) -> String:
	var o := Items.info(id)
	if who != "you":
		if o.has("use") or id == "draught":
			return "Give to %s" % Party.called(who)
		if o.has("slot") and not o.get("fixed", false) and not id in ["cloak", "rags"]:
			return ("" if o["slot"] == "weapon" else "Take back") if _theirs(id) else "Give to %s" % Party.called(who)
		return ""
	if o.has("use"):
		return {"drink": "Drink", "eat": "Eat", "mend": "Mend", "read": "Read"}[o["use"]] if w.helps(id) else ""
	if o.has("slot") and not o.get("fixed", false):
		return "Put away" if Items.is_worn(w.state, id) else ("Take in hand" if o["kind"] == "weapon" else "Wear")
	return ""


## Does the companion on the page have this on or in hand?
func _theirs(id: String) -> bool:
	return who != "you" and Items.info(id).has("slot") and Party.worn(w.state, who, Items.info(id)["slot"]) == id


## What whoever is on the page has in a slot.
func _worn(slot: String) -> String:
	return Items.worn(w.state, slot) if who == "you" else Party.worn(w.state, who, slot)


## Whose page this is: [character, numbers, how they are, name].
func _whose() -> Array:
	if who != "you" and not Party.has(w.state, who):
		who = "you"
	if who == "you":
		return [w.hero_c, w.stats, w.state, w.hero_c.get("name", "")]
	return [Party.grown(w.state, who), Party.stats(w.state, who), Party.record(w.state, who), Party.character(who)["name"]]


func _turn_to(id: String) -> void:
	if who != id:
		who = id
		Sfx.play("step_leaf3", -14.0, 1.1)
		_dress_figure()


## A face in a round frame, with its middle at c.
func portrait(id: String, c: Vector2, size: float, lit: bool = true) -> void:
	w.draw_texture_rect(Hud.MEDAL, Rect2(c - Vector2.ONE * size / 2.0, Vector2.ONE * size), false)
	var pic := w.faces.of(w, id)
	if pic == null:
		return
	var rad := size * 0.385
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in 32:
		var d := Vector2.from_angle(TAU * i / 32.0)
		pts.append(c + d * rad)
		uvs.append(Vector2(0.5, 0.5) + d * 0.5)
	w.draw_polygon(pts, PackedColorArray([Color.WHITE if lit else Color(0.55, 0.5, 0.46)]), uvs, pic)


## You and everyone who has joined, to choose whose page to look at.
func _draw_company(y: float) -> void:
	var all := ["you"] + Party.joined(w.state)
	if all.size() < 2:
		return
	var gap := minf(92.0, 640.0 / all.size())
	for i in all.size():
		var c := Vector2(HERO_AT.get_center().x + (i - (all.size() - 1) / 2.0) * gap, y)
		var r := Rect2(c - Vector2(42, 42), Vector2(84, 84))
		var hov := w.btn(r, _turn_to.bind(all[i]))
		portrait(all[i], c, 86.0 if who == all[i] or hov else 78.0, who == all[i] or hov)
		if who == all[i]:
			UI.diamond(w, c + Vector2(0, 47), 5, UI.GOLD)
		if all[i] != "you":
			w.tip(r, Party.character(all[i])["name"], Party.sheet(all[i])["about"], "Walks with you" if all[i] in Party.active(w.state) else "At the camp", Party.sheet(all[i])["title"])


func follow(id: String) -> void:
	if Quests.status(Quests.by_id(id), w.state["flags"]) == "open":
		w.state["track"] = id
		w.obj_t = 0.0
		Sfx.play("pickup", -16.0, 0.8)


# ---------------- drawing ----------------
func draw() -> void:
	var a := ease(shown, 0.4)
	w.draw_rect(Rect2(0, 0, 1920, 1080), Color(BACK, 0.98 * a))
	if a < 0.6:
		return
	var edge := Color(0, 0, 0, 0.55)
	w.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(1920, 0), Vector2(1920, 130), Vector2(0, 130)]), PackedColorArray([edge, edge, Color(0, 0, 0, 0), Color(0, 0, 0, 0)]))
	_draw_tabs()
	match tab:
		"pack": _draw_pack()
		"map": _draw_map()
		"journal": _draw_journal()
		"hero": _draw_hero()


func _draw_tabs() -> void:
	var gap := 270.0
	var x := 960.0 - gap * (TABS.size() - 1) / 2.0
	for i in TABS.size():
		var t: Array = TABS[i]
		var c := Vector2(x + i * gap, 58)
		var hov := w.btn(Rect2(c.x - 110, 26, 220, 64), open.bind(t[0]))
		var me: bool = tab == t[0]
		UI.text(w, t[1], "black" if me else "fell", 46 if me else 31, UI.BONE if me or hov else UI.BONE_FAINT, c, "c", 0, me)
		if me:
			UI.tex(w, UI.ornament("sigil", 58, 23, "#c9a45a"), Vector2(c.x - 29, 88))
	for k in [["Q", x - 150], ["E", x + gap * (TABS.size() - 1) + 150]]:
		var r := Rect2(k[1] - 15, 43, 30, 30)
		UI.rect(w, UI.with_a(UI.BONE_DIM, 170), r, true)
		UI.text(w, k[0], "serif_b", 17, UI.BONE_DIM, r.get_center(), "c")
	UI.hline(w, 80, 960, 118, UI.with_a(UI.GOLD, 90), "left")
	UI.hline(w, 960, 1840, 118, UI.with_a(UI.GOLD, 90), "right")


func _head(s: String, x: float, y: float, right: float) -> void:
	UI.text(w, s.to_upper(), "serif", 17, UI.GOLD, Vector2(x, y), "tl", 4)
	UI.hline(w, x, right, y + 26, UI.with_a(UI.GOLD, 90), "right")


# ---------------- inventory ----------------
func _shelf() -> Array:
	return Items.held(w.state, Items.KINDS[kind][0])


func _cells() -> Array:
	var out := []
	var shelf := _shelf()
	for i in range(scroll * COLS, mini(shelf.size(), (scroll + ROWS) * COLS)):
		var n := i - scroll * COLS
		out.append([Rect2(90 + (n % COLS) * 96, 246 + (n / COLS) * 96, 92, 92), shelf[i][0], shelf[i][1]])
	return out


func cell(r: Rect2, id: String, n: int, hov: bool) -> void:
	w.draw_texture_rect(SLOT, r, false)
	if id == "":
		return
	var rank: Color = Items.RANKS[int(Items.info(id).get("rank", 1))]
	var i := r.grow(-6)   # a wash of colour for how rare it is, strongest at the bottom
	w.draw_polygon(PackedVector2Array([i.position, Vector2(i.end.x, i.position.y), i.end, Vector2(i.position.x, i.end.y)]), PackedColorArray([Color(rank, 0.05), Color(rank, 0.05), Color(rank, 0.42), Color(rank, 0.42)]))
	var pic := art.get_icon(id)
	if pic:
		w.draw_texture_rect(pic, r.grow(-9), false)
	if n > 1:
		UI.text(w, str(n), "serif_b", 22, UI.BONE, r.end - Vector2(12, 7), "br", 0, true)
	if hov or id == pick:
		UI.rect(w, UI.GOLD if id == pick else UI.with_a(UI.BONE, 170), r.grow(-1), true, 2.0)


func _choose(id: String) -> void:
	if pick == id and w.time - _picked_t < 0.4:   # twice in a row uses it
		use(id)
	pick = id
	_picked_t = w.time


var _picked_t := 0.0


func _draw_pack() -> void:
	# kinds of things
	for i in Items.KINDS.size():
		var c := Vector2(124 + i * 78, 184)
		var hov := w.btn(Rect2(c - Vector2(34, 34), Vector2(68, 68)), func(): kind = i; scroll = 0)
		var me := kind == i
		draw_glyph(["all", "sword", "shirt", "drop", "scroll", "key"][i], c, 1.35, UI.GOLD if me else (UI.BONE if hov else UI.BONE_FAINT))
		if me:
			w.draw_rect(Rect2(c.x - 26, c.y + 32, 52, 2), UI.GOLD)
	UI.text(w, Items.KINDS[kind][1], "fell", 28, UI.BONE, Vector2(756, 184), "mr")
	var cells := _cells()
	if pick == "" or not (Items.has(w.state, pick) or _theirs(pick)):
		pick = cells[0][1] if not cells.is_empty() else ""
	for n in COLS * ROWS:
		var r := Rect2(90 + (n % COLS) * 96, 246 + (n / COLS) * 96, 92, 92)
		if n < cells.size():
			var id: String = cells[n][1]
			cell(r, id, cells[n][2], w.btn(r, _choose.bind(id)))
			if who == "you" and Items.is_worn(w.state, id):
				UI.diamond(w, r.position + Vector2(15, 15), 7, UI.GOLD)
		else:
			cell(r, "", 0, false)
	_draw_words(Rect2(90, 662, 668, 330))
	# what is worn: weapon, body and the rest, in two columns
	_head("Worn and in hand", 850, 172, 1240)
	for i in Items.SLOTS.size():
		var s: Array = Items.SLOTS[i]
		var r := Rect2(862 + (i % 3) * 134, 214 + (i / 3) * 142, 104, 104)
		var id := _worn(s[0])
		var hov := w.btn(r, _choose.bind(id), id != "")
		cell(r, id, 1, hov)
		if id == "":
			draw_glyph({"weapon": "sword", "offhand": "shield", "head": "helm", "shoulders": "shoulder", "body": "shirt", "hands": "glove", "legs": "leg", "feet": "boot", "cloak": "cloak", "charm": "charm"}[s[0]], r.get_center(), 1.5, Color(0.6, 0.52, 0.42, 0.2))
		UI.text(w, s[1], "fell_i", 19, UI.BONE_DIM if id != "" else UI.BONE_FAINT, Vector2(r.get_center().x, r.end.y + 4), "tc")
	_head("Close at hand", 850, 806, 1240)
	var close_by := ["draught", "oil", "coin"]
	for i in 3:
		var r := Rect2(872 + i * 134, 850, 84, 84)
		var n := Items.count(w.state, close_by[i])
		var hov := w.btn(r, _choose.bind(close_by[i]), n > 0)
		cell(r, close_by[i] if n > 0 else "", n, hov)
		UI.text(w, ["Draught", "Lamp oil", "Purse"][i], "fell_i", 19, UI.BONE_DIM if n > 0 else UI.BONE_FAINT, Vector2(r.get_center().x, r.end.y + 4), "tc")
	_draw_figure()
	# the numbers that matter, under the figure
	var s: Dictionary = _whose()[1]
	var wp := Items.info(_worn("weapon")) if _worn("weapon") != "" else {}
	var rows := [["Hit Points", "%d / %d" % [int(_whose()[2]["hp"]), int(s["hp"])], "hp"], ["Evasion", str(int(s["evasion"])), "evasion"], ["Thresholds", "%d / %d" % [s["thr"][0], s["thr"][1]] if s["thr"] else "none", "thresholds"], ["Damage", String(wp.get("effect", "none")).trim_suffix(" damage"), "proficiency"]]
	for i in 4:
		var x := 1340 + (i % 2) * 250
		var y := 872 + (i / 2) * 50
		UI.text(w, rows[i][0], "serif", 23, UI.BONE_DIM, Vector2(x, y))
		UI.text(w, rows[i][1], "serif_b", 27, UI.BONE, Vector2(x + 225, y - 4), "tr")
		UI.hline(w, x, x + 225, y + 34, UI.with_a(UI.BONE, 40))
		w.gloss(Rect2(x, y - 6, 225, 42), rows[i][2], "Rule")
	var v := verb(pick)
	UI.kbd_hints(w, ([["Enter", v]] if v != "" else []) + [["Right click", "Use"], ["Drag", "Turn"], ["Q E", "Change page"], ["Tab", "Close"]], 1040)


## The chosen thing, in words.
func _draw_words(r: Rect2) -> void:
	if pick == "":
		UI.text(w, "Salt water, mostly.", "fell_i", 28, UI.BONE_DIM, r.position + Vector2(0, 20))
		return
	var o := Items.info(pick)
	var rank: Color = Items.RANKS[int(o.get("rank", 1))]
	UI.text(w, o["name"], "black", 42, UI.BONE, r.position)
	UI.text(w, "%s  ·  %s" % [["Worn out", "Common", "Good", "Rare", "Storied"][int(o.get("rank", 1))], kind_name(o)], "fell_i", 22, rank.lightened(0.25), Vector2(r.end.x, r.position.y + 18), "tr")
	UI.hline(w, r.position.x, r.end.x, r.position.y + 58, Color(rank, 0.7), "right")
	var y := r.position.y + 72
	if Items.effect(pick) != "":
		UI.text(w, Items.effect(pick), "serif_b", 26, Color8(226, 206, 168), Vector2(r.position.x, y))
		y += 38
	y = UI.para(w, o["text"], "fell_i", 25, UI.BODY, Vector2(r.position.x, y), r.size.x, 32)
	for l in about(pick):
		y = UI.para(w, l, "fell_i", 22, UI.GOLD, Vector2(r.position.x, y + 4), r.size.x, 27)
	if int(o.get("value", 0)) > 0 and pick != "coin":
		draw_price(int(o["value"]), Vector2(r.end.x, r.end.y - 28), 1.0)
	var v := verb(pick)
	if v != "":
		var b := Rect2(r.position.x, minf(y + 18, r.end.y - 54), 220, 52)
		UI.button(w, b, v, w.btn(b, use.bind(pick)), true, false, 24)


static func kind_name(o: Dictionary) -> String:
	for s in Items.SLOTS:
		if o["kind"] == "apparel" and o.get("slot", "") == s[0]:
			return s[1]
	return {"weapon": "Weapon", "apparel": "Apparel", "supply": "Supply", "paper": "Paper"}.get(o["kind"], "Odds and ends")


## More to know about a thing: the armor it belongs to, and what it would replace.
func about(id: String) -> Array:
	var out := []
	var armor := Items.set_of(id)
	if not armor.is_empty():
		out.append("%s: %d of %d worn. All of it: %s" % [armor["name"], Items.pieces_on(w.state, armor), armor["pieces"].size(), armor["effect"]])
	var o := Items.info(id)
	if o.has("slot") and not Items.is_worn(w.state, id):
		var now := _worn(o["slot"])
		if now != "":
			out.append("%s now: %s%s" % ["In hand" if o["slot"] == "weapon" else "Worn", Items.info(now)["name"], "" if Items.effect(now) == "" else " (%s)" % Items.effect(now)])
	return out


## A sum in pennies with a coin beside it. at: the middle of the right end, or of the left one.
func draw_price(n: int, at: Vector2, a: float = 1.0, size: int = 24, from_left: bool = false, col: Color = UI.BONE) -> void:
	var r := size * 0.36
	var wide := UI.text_width(str(n), "serif_b", size)
	var c := at + Vector2(wide + 8 + r if from_left else -r, 0)
	w.draw_circle(c, r, Color(0.24, 0.23, 0.21, a))
	w.draw_circle(c, r - 1.5, Color(0.66, 0.64, 0.58, a))
	w.draw_arc(c, r - 4.0, 0, TAU, 20, Color(0.36, 0.34, 0.31, a), 1.5, true)
	UI.text(w, str(n), "serif_b", size, UI.with_a(col, int(255 * a)), at + Vector2(0.0 if from_left else -r * 2 - 8, 0), "ml" if from_left else "mr", 0, true)


# ---------------- the figure ----------------
func _dress_figure() -> void:
	if not HeroModel.available():
		return
	if view == null:
		view = SubViewport.new()
		view.size = Vector2i(HERO_AT.size * 1.25)
		view.transparent_bg = true
		view.own_world_3d = true
		view.msaa_3d = Viewport.MSAA_4X
		w.add_child(view)
		_cam = Camera3D.new()
		_cam.fov = 26.0
		_cam.near = 0.05
		view.add_child(_cam)
		var e := Environment.new()
		e.background_mode = Environment.BG_CLEAR_COLOR
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color(0.4, 0.42, 0.5)
		e.ambient_light_energy = 0.55
		e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		var we := WorldEnvironment.new()
		we.environment = e
		view.add_child(we)
		var sun := DirectionalLight3D.new()
		sun.light_color = Color(1.0, 0.86, 0.7)
		sun.light_energy = 1.9
		sun.shadow_enabled = true
		view.add_child(sun)
		sun.look_at_from_position(Vector3(-2.4, 3.4, 2.6), Vector3.ZERO)
		for l in [[Vector3(2.2, 2.2, -1.8), Color(0.45, 0.62, 1.0), 4.0], [Vector3(-2.2, 1.0, -1.6), Color(1.0, 0.5, 0.22), 2.2]]:
			var o := OmniLight3D.new()
			o.position = l[0]
			o.light_color = l[1]
			o.light_energy = l[2]
			o.omni_range = 7.0
			view.add_child(o)
		figure = HeroModel.new()
		view.add_child(figure)
	var c: Dictionary = w.hero_c if who == "you" else Party.look(w.state, who)
	var on: Array = Items.outfit(w.state) if who == "you" else c["outfit"]
	var held := [_worn("weapon"), _worn("offhand") if who == "you" or not Party.sheet(who).has("offhand") or _worn("offhand") != "" else String(Party.sheet(who)["offhand"])].filter(func(i): return i != "")
	var look := JSON.stringify([who, c.get("ancestry"), c.get("body"), held, on])
	if look == _dressed:
		return
	_dressed = look
	figure.dress_as({"cls": "", "hairStyle": "", "face": {}}.merged(c, true), held, on)
	figure.play("Idle")
	var h := figure.height
	_cam.look_at_from_position(Vector3(0, h * 0.62, h * 2.55), Vector3(0, h * 0.49, 0))


func _draw_figure() -> void:
	if view == null:
		return
	var c := HERO_AT.get_center()
	for i in 12:   # dim light behind
		w.draw_circle(c - Vector2(0, 60), 300.0 - i * 22.0, Color(0.5, 0.4, 0.3, 0.011))
	for i in 7:   # and a pool of it to stand in
		w.draw_set_transform(Vector2(c.x, HERO_AT.end.y - 52), 0.0, Vector2(1.0, 0.16))
		w.draw_circle(Vector2.ZERO, 210.0 - i * 26.0, Color(0.55, 0.42, 0.28, 0.035))
	w.draw_set_transform(Vector2.ZERO)
	w.draw_texture_rect(view.get_texture(), HERO_AT, false)
	var them := Party.joined(w.state).size() > 0
	UI.text(w, _whose()[3], "black", 34 if them else 40, UI.BONE, Vector2(HERO_AT.get_center().x, HERO_AT.end.y - (44 if them and tab == "pack" else 14)), "tc", 0, true)
	if them:
		_draw_company(HERO_AT.end.y + (86 if tab == "hero" else -HERO_AT.size.y + 44))


# ---------------- character ----------------
func _draw_hero() -> void:
	var q0 := _whose()
	var c: Dictionary = q0[0]
	var s: Dictionary = q0[1]
	var st: Dictionary = q0[2]
	var d: Dictionary = Game.data
	var anc = Game.by_id(d["ANCESTRIES"], c.get("ancestry"))
	var com = Game.by_id(d["COMMUNITIES"], c.get("community"))
	var cls = s["cls"]
	UI.text(w, c.get("name", "") if c.get("name", "") != "" else "Nobody", "black", 60, UI.BONE, Vector2(90, 146))
	var who := [anc["name"] if anc else "", com["name"] if com else "", ("%s, %s" % [cls["name"], s["sub"]["name"]]) if cls and s["sub"] else (cls["name"] if cls else ""), c.get("alignment") if c.get("alignment") else ""].filter(func(q): return q != "")
	UI.text(w, "  ·  ".join(who), "fell_i", 25, UI.GOLD, Vector2(92, 218))
	var lv := Levels.of(c)
	UI.text(w, "Level %d" % lv, "black", 44, UI.BONE, Vector2(1250, 150), "tr")
	var xp := int(w.state.get("xp", 0))
	var bar := Rect2(990, 214, 260, 8)
	var from := Levels.needed(lv)
	var to := Levels.needed(lv + 1)
	w.draw_rect(bar.grow(2), Color(0, 0, 0, 0.7))
	w.draw_rect(Rect2(bar.position, Vector2(bar.size.x * (1.0 if to <= from else clampf(float(xp - from) / (to - from), 0.0, 1.0)), bar.size.y)), UI.GOLD)
	UI.text(w, "%d XP, as far as this chapter goes" % xp if lv >= Levels.top() else ("%d XP. Press L to rise" % xp if Levels.waiting(w.hero_c, w.state) else "%d / %d XP" % [xp, to]), "fell_i", 21, UI.GOLD, Vector2(1250, 228), "tr")
	w.tip(Rect2(990, 146, 260, 108), "Level %d" % lv, "Fights and finished quests give XP to the whole company, and the companions rise with you. Every level raises your thresholds by 1 and lets you choose two advancements and a card. Level 2 adds a die to all your damage.", "Damage dice: %d" % Levels.proficiency(c), "Rule")
	_head("Traits", 90, 272, 1250)
	for i in d["TRAITS"].size():
		var t: Dictionary = d["TRAITS"][i]
		var p := Vector2(160 + i * 192, 366)
		w.draw_texture_rect(Hud.MEDAL, Rect2(p - Vector2(56, 56), Vector2(112, 112)), false)
		UI.text(w, UI.fmt(Game.trait_mod(c, t["id"])), "serif_b", 40, UI.BONE, p, "c")
		UI.text(w, t["name"], "fell", 24, UI.BONE, p + Vector2(0, 56), "tc")
		w.tip(Rect2(p - Vector2(70, 56), Vector2(140, 146)), t["name"], t["desc"], t["verbs"], "Trait")
	_head("Standing", 90, 476, 480)
	var rows := [["Hit Points", "%d / %d" % [int(st["hp"]), int(s["hp"])], "hp"], ["Stress", "%d / %d" % [int(st["stress"]), int(s["stress"])], "stress"], ["Hope", "%d / 6" % int(st["hope"]), "hope"],
		["Evasion", str(int(s["evasion"])), "evasion"], ["Thresholds", "%d / %d" % [s["thr"][0], s["thr"][1]] if s["thr"] else "none", "thresholds"], ["Armor Slots", "%d / %d" % [int(st["armor"]), int(s["score"])], "armor"]]
	for i in rows.size():
		var y := 520 + i * 48
		UI.text(w, rows[i][0], "serif", 25, UI.BONE_DIM, Vector2(90, y))
		UI.text(w, rows[i][1], "serif_b", 27, UI.BONE, Vector2(470, y - 1), "tr")
		UI.hline(w, 90, 470, y + 36, UI.with_a(UI.BONE, 36))
		w.gloss(Rect2(90, y - 6, 380, 44), rows[i][2], "Rule")
	var ex: Array = c.get("experiences", []).filter(func(q): return q != null and q != "")
	if not ex.is_empty():
		_head("Experiences", 90, 830, 480)
		for i in ex.size():
			UI.text(w, "%s  +2" % ex[i], "fell_i", 25, UI.BODY, Vector2(90, 870 + i * 36))
		w.gloss(Rect2(90, 860, 380, 40 * ex.size()), "experience", "Rule")
	_head("What you can do", 540, 476, 1250)
	var f := []
	for k in Levels.cards(c):
		f.append([Fight.card(k)["name"], Fight.card(k)["text"], "Card, level %d" % int(Fight.card(k)["level"])])
	if cls:
		f.append([cls["hope"][0], cls["hope"][1], "Hope"])
		for q in cls["features"]:
			f.append([q[0], q[1], cls["name"]])
	if s["sub"]:
		for q in s["sub"]["features"]:
			f.append([q[0], q[1], s["sub"]["name"]])
	if anc:
		for q in anc["features"]:
			f.append([q[0], q[1], anc["name"]])
	if com:
		f.append([com["feature"][0], com["feature"][1], com["name"]])
	var y := 520.0
	for q in f:
		var text := UI.wrap_text(q[1], "serif", 20, 700)
		if y + 32 + text.size() * 24 > 990:
			break
		UI.text(w, q[0], "fell", 25, UI.BONE, Vector2(540, y))
		UI.text(w, q[2], "fell_i", 19, UI.GOLD, Vector2(1240, y + 5), "tr")
		y += 32
		for l in text:
			UI.text(w, l, "serif", 20, UI.BONE_DIM, Vector2(540, y))
			y += 24
		y += 12
	_draw_figure()
	UI.kbd_hints(w, [["Drag", "Turn"], ["Q E", "Change page"], ["Tab", "Close"]], 1040)


# ---------------- journal ----------------
func _groups() -> Array:
	var out := []
	for k in Quests.KINDS:
		var l := Quests.list(k[0], w.state)
		if not l.is_empty():
			out.append([k[1], l])
	var over := []
	for k in Quests.KINDS:
		over.append_array(Quests.list(k[0], w.state, ["done", "failed"]))
	if not over.is_empty():
		out.append(["Finished", over])
	return out


func _read(id: String) -> void:
	quest = id
	read_y = 0.0
	Sfx.play("step_leaf3", -16.0, 1.0)


func _draw_journal() -> void:
	var flags: Dictionary = w.state["flags"]
	var groups := _groups()
	var on_q: String = Quests.tracked(w.state).get("id", "")
	var top := LIST_AT.position.y
	var y := top - list_y
	var vis := func(h: float) -> bool: return y >= top - 4 and y + h <= LIST_AT.end.y + 4
	if groups.is_empty():
		UI.text(w, "Nothing written yet.", "fell_i", 27, UI.BONE_DIM, LIST_AT.position + Vector2(0, 20))
	for g in groups:
		if vis.call(40):
			_head("%s  %d" % [g[0], g[1].size()], LIST_AT.position.x, y + 4, LIST_AT.end.x)
		y += 46
		for q in g[1]:
			var st := Quests.status(q, flags)
			if vis.call(58):
				var r := Rect2(LIST_AT.position.x, y, LIST_AT.size.x, 56)
				var hov := w.btn(r, _read.bind(q["id"]))
				var me: bool = q["id"] == quest
				if me:
					w.draw_texture_rect(preload("res://assets/ui/brush.png"), r.grow_individual(8, 0, 44, 0), false)
				elif hov:
					w.draw_rect(r, Color(1, 0.9, 0.75, 0.06))
				var col: Color = Quests.COLOURS[q["kind"]]
				if st != "open":
					col = col.darkened(0.45)
				UI.diamond(w, Vector2(r.position.x + 34, r.get_center().y), 10, INK if me else Color(0, 0, 0, 0.6))
				UI.diamond(w, Vector2(r.position.x + 34, r.get_center().y), 7, col.darkened(0.15) if me else col)
				UI.text(w, q["title"], "fell", 27, INK if me else (UI.BONE if st == "open" else UI.BONE_FAINT), Vector2(r.position.x + 62, r.get_center().y), "ml")
				var tail: String = "followed" if q["id"] == on_q else ({"done": "done", "failed": "too late"}.get(st, ""))
				UI.text(w, tail, "fell_i", 19, INK_RED if me else UI.GOLD, Vector2(r.end.x - 22, r.get_center().y), "mr")
			y += 62
		y += 18
	list_h = y + list_y - top
	w.draw_texture_rect(PAGE, PAGE_AT, false)
	var q := Quests.by_id(quest)
	if q.is_empty() or Quests.status(q, flags) == "":
		UI.text(w, "The page is empty. The sea took the rest.", "fell_i", 28, INK_SOFT, PAGE_AT.get_center(), "c")
	else:
		_draw_page(q)
	UI.kbd_hints(w, [["Enter", "Follow"], ["Wheel", "Scroll"], ["Q E", "Change page"], ["Tab", "Close"]], 1040)


## One quest, written out. Lines above or below the sheet are left out.
func _draw_page(q: Dictionary) -> void:
	var flags: Dictionary = w.state["flags"]
	var st := Quests.status(q, flags)
	var x := PAGE_AT.position.x + 70
	var wide := PAGE_AT.size.x - 140
	var top := PAGE_AT.position.y + 48
	var low := PAGE_AT.end.y - 92
	var pen := {"y": top - read_y}
	var put := func(s: String, font: String, size: int, col: Color, lh: float, inset: float = 0.0):
		for l in UI.wrap_text(s, font, size, wide - inset):
			if pen["y"] >= top - 2 and pen["y"] + lh <= low + 6:
				UI.text(w, l, font, size, col, Vector2(x + inset, pen["y"]))
			pen["y"] += lh
	put.call(q["title"], "black", 54, INK, 74)
	var giver: String = q.get("giver", "")
	var from := "" if giver == "" or not flags.get("met_" + giver, false) or w.get("tale") == null else String(w.get("tale")["people"][giver]["day"])
	put.call("  ·  ".join([{"main": "Main quest", "side": "Side quest", "companion": "Companion quest"}[q["kind"]], q["chapter"], from].filter(func(s): return s != "")), "fell_i", 22, INK_SOFT, 42)
	if st == "open":
		var leads := Quests.leads(q, flags).filter(func(s): return s.get("hint", "") != "")
		if not leads.is_empty():
			var y0: float = pen["y"]
			pen["y"] += 14
			put.call("What I could follow", "fell", 24, INK_RED, 34, 26)
			for s in leads:
				var by: float = pen["y"] + 17
				if by > top and by < low:
					UI.diamond(w, Vector2(x + 34, by), 5, INK_RED)
				put.call(s["hint"], "fell_i", 27, INK, 34, 54)
				pen["y"] += 6
			pen["y"] += 10
			var a := maxf(y0, top)
			var b := minf(pen["y"], low)
			if b > a:
				w.draw_rect(Rect2(x, a, wide, b - a), Color(0.35, 0.16, 0.08, 0.09))
				w.draw_rect(Rect2(x, a, 4, b - a), Color(INK_RED, 0.75))
			pen["y"] += 20
	else:
		put.call(Quests.ending(q, flags), "fell_i", 28, INK_RED, 36)
		pen["y"] += 18
	put.call(q["summary"], "fell", 25, INK, 32)
	pen["y"] += 14
	for s in Quests.stages(q, flags):
		put.call(s["text"], "fell", 25, INK, 32)
		pen["y"] += 14
	var known := Quests.clues(q, flags)
	if not known.is_empty():
		pen["y"] += 8
		put.call("What I have found out", "fell", 24, INK_RED, 36)
		for t in known:
			var by: float = pen["y"] + 16
			if by > top and by < low:
				w.draw_circle(Vector2(x + 10, by), 3.0, INK_SOFT)
			put.call(t, "fell_i", 24, INK_SOFT.darkened(0.25), 31, 28)
			pen["y"] += 5
	read_h = pen["y"] + read_y - top + 60
	if read_h > low - top + 60:   # how far down the page one is
		var full := low - top
		var bar := full * full / read_h
		w.draw_rect(Rect2(PAGE_AT.end.x - 44, top + read_y / read_h * full, 3, bar), Color(INK, 0.4))
	if st == "open":
		var me: bool = Quests.tracked(w.state).get("id", "") == q["id"]
		var b := Rect2(x, low + 14, 250, 46)
		_ink_button(b, "Following" if me else "Follow this quest", follow.bind(q["id"]), not me)
		if not _areas(q).is_empty():
			_ink_button(Rect2(x + 270, low + 14, 220, 46), "Show on the map", func(): follow(q["id"]); open("map"); at = _areas(q)[0]["at"]; _keep_on_sheet(), true)


func _ink_button(r: Rect2, s: String, cb: Callable, able: bool) -> void:
	var hov := w.btn(r, cb, able)
	w.draw_rect(r, Color(INK, 0.9 if hov else (0.0 if not able else 0.12)))
	UI.rect(w, Color(INK, 0.8 if able else 0.35), r, true, 1.5)
	UI.text(w, s, "fell", 23, PAGE_INK_ON if hov else (INK if able else INK_SOFT), r.get_center(), "c")


const PAGE_INK_ON := Color8(232, 214, 178)


# ---------------- map ----------------
func _here() -> String:
	for id in maps:
		if maps[id]["zone"] == w.zone:
			return id
	return ""


func _rect(id: String) -> Rect2:
	var r: Array = maps[id]["rect"]
	return Rect2(r[0], r[1], r[2], r[3])


func _look_here() -> void:
	sheet = _here()
	if w.zone == "camp":   # the sheet of the country it was made in
		for id in maps:
			if maps[id]["zone"] == w.state["camp"]["zone"]:
				sheet = id
				ppm = _least()
				at = _rect(id).get_center()
				_keep_on_sheet()
		return
	if sheet != "":
		ppm = maxf(_least(), 11.0)
		at = w.pos
		_keep_on_sheet()


func _least() -> float:
	var r := _rect(sheet)
	return minf(MAP_AT.size.x / r.size.x, MAP_AT.size.y / r.size.y)


func _keep_on_sheet() -> void:
	var r := _rect(sheet)
	var half := MAP_AT.size / ppm / 2.0
	for i in 2:
		var lo := r.position[i] + half[i]
		var hi := r.end[i] - half[i]
		at[i] = r.get_center()[i] if lo > hi else clampf(at[i], lo, hi)


func _to_world(p: Vector2) -> Vector2:
	return at + (p - MAP_AT.get_center()) / ppm


func _to_page(p: Vector2) -> Vector2:
	return MAP_AT.get_center() + (p - at) * ppm


## The veil over places never visited: one square to CELL metres, kept in the save as text.
func _veil(id: String) -> Array:
	if veil.has(id):
		return veil[id]
	var s := (_rect(id).size / CELL).ceil()
	var img := Image.create(int(s.x), int(s.y), false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 1))
	var kept: String = w.state.get("seen", {}).get(id, "")
	if kept != "":
		var raw := Marshalls.base64_to_raw(kept).decompress(int(s.x * s.y), FileAccess.COMPRESSION_DEFLATE)
		if raw.size() == int(s.x * s.y):
			for i in raw.size():
				img.set_pixel(i % int(s.x), i / int(s.x), Color(1, 1, 1, raw[i] / 255.0))
	veil[id] = [img, ImageTexture.create_from_image(img)]
	return veil[id]


## Walking takes the veil off and puts names to places.
func _uncover() -> void:
	var id := _here()
	if id == "" or not w.play or w.pos.distance_to(_veil_from) < 1.5:
		return
	_veil_from = w.pos
	var v := _veil(id)
	var img: Image = v[0]
	var o := (w.pos - _rect(id).position) / CELL
	var see := float(maps[id]["sight"]) / CELL
	var n := ceili(see) + 1
	for y in range(maxi(0, int(o.y) - n), mini(img.get_height(), int(o.y) + n + 1)):
		for x in range(maxi(0, int(o.x) - n), mini(img.get_width(), int(o.x) + n + 1)):
			var k := smoothstep(see * 0.62, see, Vector2(x + 0.5, y + 0.5).distance_to(o))
			if k < img.get_pixel(x, y).a:
				img.set_pixel(x, y, Color(1, 1, 1, k))
	(v[1] as ImageTexture).update(img)
	img = img.duplicate()
	var raw := PackedByteArray()
	var all := img.get_data()
	for i in range(3, all.size(), 4):
		raw.append(all[i])
	(w.state.get_or_add("seen", {}) as Dictionary)[id] = Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_DEFLATE))
	var found: Array = w.state.get_or_add("found", [])
	for p in maps[id]["places"]:
		if not p["name"] in found and w.pos.distance_to(Vector2(p["at"][0], p["at"][1])) < float(p["r"]):
			found.append(p["name"])


## The areas of a quest's live leads that lie on a sheet.
func _areas(q: Dictionary, id: String = "") -> Array:
	id = id if id != "" else (_here() if _here() != "" else sheet)
	var out := []
	if id == "":
		return out
	var r := _rect(id)
	for s in Quests.leads(q, w.state["flags"]):
		if s.has("area") and s["area"] != null and r.has_point(Vector2(s["area"][0], s["area"][1])):
			out.append({"at": Vector2(s["area"][0], s["area"][1]), "r": float(s["area"][2])})
	return out


## Everything the compass shows on the sheet the player is on: places found, the quest, the pin.
func marks(id: String = "") -> Array:
	id = id if id != "" else _here()
	var out := []
	if id == "":
		return out
	var found: Array = w.state.get("found", [])
	for p in maps[id]["places"]:
		if p["name"] in found:
			out.append({"kind": "place", "at": Vector2(p["at"][0], p["at"][1]), "name": p["name"], "glyph": p["glyph"]})
	var q := Quests.tracked(w.state)
	if not q.is_empty():
		for a in _areas(q, id).slice(0, 1):
			out.append({"kind": "quest", "at": a["at"], "r": a["r"], "name": q["title"], "col": Quests.COLOURS[q["kind"]]})
	var pin: Array = w.state.get("pin", [])
	if pin.size() == 3 and pin[0] == id:
		out.append({"kind": "pin", "at": Vector2(pin[1], pin[2]), "name": "Your mark"})
	return out


func _put_pin(p: Vector2) -> void:
	var q := _to_world(p)
	var old: Array = w.state.get("pin", [])
	if old.size() == 3 and old[0] == sheet and _to_page(Vector2(old[1], old[2])).distance_to(p) < 26:
		w.state["pin"] = []
	elif _rect(sheet).has_point(q):
		w.state["pin"] = [sheet, snappedf(q.x, 0.1), snappedf(q.y, 0.1)]
	Sfx.play("step_wood1", -14.0, 1.4)


func _draw_map() -> void:
	if sheet == "":
		UI.text(w, "No one has drawn this place.", "fell_i", 30, UI.BONE_DIM, MAP_AT.get_center(), "c")
		return
	var world := _rect(sheet)
	w.draw_rect(MAP_AT, Color8(26, 19, 14))
	if not papers.has(sheet):
		papers[sheet] = load(maps[sheet]["tex"])
	# only the part of the sheet that is in the window
	var part := Rect2(_to_world(MAP_AT.position), MAP_AT.size / ppm).intersection(world)
	var where := Rect2(_to_page(part.position), part.size * ppm)
	for l in [[papers[sheet], Color.WHITE], [_veil(sheet)[1], Color8(104, 82, 56, 238)]]:
		var t: Texture2D = l[0]
		var k := t.get_size() / world.size
		if l[1] != Color.WHITE:
			k = Vector2.ONE / CELL
		w.draw_texture_rect_region(t, where, Rect2((part.position - world.position) * k, part.size * k), l[1])
	var inside := func(p: Vector2, m: float) -> bool: return MAP_AT.grow(-m).has_point(p)
	# areas of the quest: vague circles
	var q := Quests.tracked(w.state)
	if not q.is_empty():
		var col: Color = (Quests.COLOURS[q["kind"]] as Color).darkened(0.35)
		for a in _areas(q, sheet):
			var c := _to_page(a["at"])
			var r: float = a["r"] * ppm
			var pts := PackedVector2Array()
			for i in 65:
				var t := TAU * i / 64.0
				pts.append((c + Vector2(cos(t), sin(t)) * r * (1.0 + 0.025 * sin(t * 5.0 + 1.0))).clamp(MAP_AT.position, MAP_AT.end))
			var fan := Geometry2D.convex_hull(pts)
			if fan.size() > 3:
				w.draw_colored_polygon(fan.slice(0, fan.size() - 1), Color(col, 0.13))
			w.draw_polyline(pts, Color(INK_RED, 0.75), 3.0, true)
	var near := w.get_local_mouse_position()
	for m in marks(sheet):
		var p := _to_page(m["at"])
		if not inside.call(p, 24):
			continue
		match m["kind"]:
			"place":
				w.draw_circle(p, 19, Color8(206, 180, 134, 235))
				w.draw_arc(p, 19, 0, TAU, 36, INK, 2.0, true)
				draw_glyph(m["glyph"], p, 0.95, INK)
				if ppm > 7.0 or near.distance_to(p) < 24:
					_label(m["name"], p + Vector2(0, 21))
			"pin":
				draw_pin(p, 1.3)
	if sheet == _here():
		var p := _to_page(w.pos)
		if inside.call(p, 12):
			var f := Vector2(sin(w.cam_yaw), cos(w.cam_yaw))
			var s := f.orthogonal()
			for k in [[1.0, Color8(236, 226, 204)], [0.68, INK_RED]]:
				w.draw_colored_polygon(PackedVector2Array([p + f * 24 * k[0], p - f * 13 * k[0] + s * 14 * k[0], p - f * 6 * k[0], p - f * 13 * k[0] - s * 14 * k[0]]), k[1])
	UI.rect(w, UI.with_a(UI.GOLD, 130), MAP_AT.grow(3), true, 2.0)
	_rose(MAP_AT.position + Vector2(76, 78))
	_draw_map_side(q)
	UI.kbd_hints(w, [["Wheel", "Zoom"], ["Drag", "Move"], ["Right click", "Leave a mark"], ["Q E", "Change page"], ["Tab", "Close"]], 1040)


func _label(s: String, p: Vector2) -> void:
	var r := UI.text_width(s, "fell", 21) / 2.0 + 8
	if p.x - r < MAP_AT.position.x or p.x + r > MAP_AT.end.x or p.y + 28 > MAP_AT.end.y:
		return
	w.draw_rect(Rect2(p.x - r, p.y, r * 2, 26), Color8(206, 180, 134, 190))
	UI.text(w, s, "fell", 21, INK, p, "tc")


func _rose(c: Vector2) -> void:
	w.draw_circle(c, 46, Color8(200, 174, 128, 220))
	w.draw_arc(c, 46, 0, TAU, 48, INK, 2.0, true)
	for i in 8:
		var a := TAU * i / 8.0
		var L := 38.0 if i % 2 == 0 else 22.0
		var d := Vector2(sin(a), -cos(a))
		var s := d.orthogonal() * 6
		w.draw_colored_polygon(PackedVector2Array([c + d * L, c + d * 7 + s, c]), INK)
		w.draw_colored_polygon(PackedVector2Array([c + d * L, c, c + d * 7 - s]), INK_SOFT.lightened(0.25))
	UI.text(w, "N", "serif_b", 25, UI.BONE, c - Vector2(0, 58), "c", 0, true)


func _draw_map_side(q: Dictionary) -> void:
	var x := MAP_AT.end.x + 40
	var y := 160.0
	for id in maps:   # sheets already walked on
		if id != _here() and not w.state.get("seen", {}).has(id):
			continue
		var r := Rect2(x - 10, y, 400, 46)
		var hov := w.btn(r, func(): sheet = id; ppm = _least(); at = _rect(id).get_center(); _keep_on_sheet())
		UI.text(w, maps[id]["name"], "fell", 27 if id == sheet else 24, UI.BONE if id == sheet or hov else UI.BONE_FAINT, Vector2(x, r.get_center().y), "ml")
		if id == _here():
			UI.text(w, "you are here", "fell_i", 18, UI.GOLD, Vector2(x, r.end.y - 4))
			y += 14
		y += 50
	y += 24
	if not q.is_empty():
		_head("Following", x, y, x + 390)
		y += 44
		y = UI.para(w, q["title"], "black", 34, UI.BONE, Vector2(x, y), 390, 40)
		y = UI.para(w, Quests.hint(q, w.state["flags"]), "fell_i", 24, UI.BODY, Vector2(x, y + 6), 380, 31) + 18
		if _areas(q, sheet).is_empty():
			y = UI.para(w, "Nothing about it is marked on this sheet.", "serif_i", 21, UI.BONE_FAINT, Vector2(x, y), 380, 27) + 12
	y = maxf(y + 10, 610)
	_head("Other quests", x, y, x + 390)
	y += 42
	for k in Quests.KINDS:
		for o in Quests.list(k[0], w.state):
			if o["id"] == q.get("id", "") or y > 950:
				continue
			var r := Rect2(x - 10, y, 400, 36)
			var hov := w.btn(r, follow.bind(o["id"]))
			UI.diamond(w, Vector2(x + 8, r.get_center().y), 7, Quests.COLOURS[k[0]])
			UI.text(w, o["title"], "fell", 23, UI.BONE if hov else UI.BONE_DIM, Vector2(x + 28, r.get_center().y), "ml")
			y += 38


# ---------------- small pictures ----------------
func draw_pin(c: Vector2, k: float) -> void:
	for s in [[5.5, INK], [3.0, Color8(196, 40, 26)]]:
		w.draw_line(c + Vector2(-9, -9) * k, c + Vector2(9, 9) * k, s[1], s[0] * k, true)
		w.draw_line(c + Vector2(-9, 9) * k, c + Vector2(9, -9) * k, s[1], s[0] * k, true)


## Little ink signs, drawn round c in a box of about 24 by 24 at size 1.
func draw_glyph(id: String, c: Vector2, k: float, col: Color) -> void:
	var line := func(pts: Array, wide: float = 2.0):
		var p := PackedVector2Array()
		for q in pts:
			p.append(c + Vector2(q[0], q[1]) * k)
		w.draw_polyline(p, col, maxf(1.2, wide * k), true)
	var fill := func(pts: Array):
		var p := PackedVector2Array()
		for q in pts:
			p.append(c + Vector2(q[0], q[1]) * k)
		w.draw_colored_polygon(p, col)
	var arc := func(x: float, y: float, r: float, a: float = 0.0, b: float = TAU):
		w.draw_arc(c + Vector2(x, y) * k, r * k, a, b, 24, col, maxf(1.2, 2.0 * k), true)
	match id:
		"house": fill.call([[-11, -1], [0, -11], [11, -1], [8, -1], [8, 9], [2.5, 9], [2.5, 2], [-2.5, 2], [-2.5, 9], [-8, 9], [-8, -1]])
		"cross":
			line.call([[0, -11], [0, 11]], 3.2)
			line.call([[-7, -4], [7, -4]], 3.2)
		"grave":
			line.call([[-7, 9], [-7, -3], [-5, -8], [0, -10], [5, -8], [7, -3], [7, 9], [-7, 9]])
			line.call([[0, -5], [0, 4]])
			line.call([[-3, -2], [3, -2]])
		"mill":
			arc.call(0, 0, 9)
			for i in 4:
				var d := Vector2.from_angle(PI / 4.0 * i) * 11.0
				line.call([[-d.x, -d.y], [d.x, d.y]])
		"fire":
			fill.call([[0, -12], [4, -5], [7, -7], [8, 1], [5, 7], [-5, 7], [-8, 1], [-5, -3], [-3, -1]])
			line.call([[-9, 10], [9, 10]], 2.6)
		"well":
			arc.call(0, 3, 7)
			line.call([[-8, 0], [-8, -9], [8, -9], [8, 0]])
		"gate":
			for x in [-8, -3, 3, 8]:
				line.call([[x, 9], [x, -8 if absi(x) == 8 else -5]], 2.4)
			line.call([[-9, -2], [9, -2]])
			line.call([[-9, 5], [9, 5]])
		"wave":
			for y in [-5, 1, 7]:
				line.call([[-10, y], [-6, y - 3], [-2, y], [2, y - 3], [6, y], [10, y - 3]])
		"stone":
			fill.call([[-6, 9], [-7, -3], [-3, -10], [4, -9], [7, -1], [6, 9]])
		"cave":
			fill.call([[-10, 9], [-9, -2], [-4, -9], [4, -9], [9, -2], [10, 9], [5, 9], [4, 2], [0, -2], [-4, 2], [-5, 9]])
		"skull":
			arc.call(0, -2, 8)
			w.draw_circle(c + Vector2(-3, -2) * k, 2.2 * k, col)
			w.draw_circle(c + Vector2(3, -2) * k, 2.2 * k, col)
			line.call([[-4, 5], [-4, 10], [4, 10], [4, 5]])
		"wreck":
			line.call([[-11, 3], [-7, 10], [7, 8], [11, 0], [-11, 3]])
			line.call([[-1, 3], [3, -11]])
			line.call([[-4, -6], [7, -4]])
		"all":
			for q in [[-6, -6], [6, -6], [-6, 6], [6, 6]]:
				line.call([[q[0] - 4, q[1] - 4], [q[0] + 4, q[1] - 4], [q[0] + 4, q[1] + 4], [q[0] - 4, q[1] + 4], [q[0] - 4, q[1] - 4]], 1.8)
		"sword":
			line.call([[10, -10], [-4, 4]], 3.0)
			line.call([[-8, 0], [0, 8]], 2.6)
			line.call([[-5, 5], [-10, 10]], 2.6)
		"shield":
			line.call([[-8, -9], [8, -9], [8, 1], [0, 10], [-8, 1], [-8, -9]])
			line.call([[0, -9], [0, 9]])
		"shirt": fill.call([[-4, -9], [4, -9], [11, -4], [8, 1], [6, 0], [6, 10], [-6, 10], [-6, 0], [-8, 1], [-11, -4]])
		"helm":
			line.call([[-8, 9], [-8, -2], [-4, -9], [4, -9], [8, -2], [8, 9], [3, 9], [3, 1], [-3, 1], [-3, 9], [-8, 9]])
		"glove": fill.call([[-5, 10], [-6, 0], [-10, -4], [-8, -7], [-5, -4], [-5, -11], [-2, -11], [-1, -11], [2, -11], [5, -10], [6, 0], [5, 10]])
		"boot": fill.call([[-5, -11], [3, -11], [3, 3], [10, 6], [10, 10], [-5, 10]])
		"shoulder":
			arc.call(0, 4, 10, PI, TAU)
			arc.call(0, 6, 6.5, PI, TAU)
			line.call([[-11, 5], [11, 5]])
		"leg": fill.call([[-7, -11], [7, -11], [8, 10], [2.5, 10], [0, -3], [-2.5, 10], [-8, 10]])
		"cloak":
			fill.call([[0, -11], [4, -7], [9, 10], [3, 8], [0, 10], [-3, 8], [-9, 10], [-4, -7]])
		"charm":
			arc.call(0, -3, 8, PI, TAU)
			line.call([[-8, -3], [0, 5], [8, -3]])
			UI.diamond(w, c + Vector2(0, 7) * k, 4.5 * k, col)
		"drop":
			fill.call([[-2.5, -11], [2.5, -11], [2.5, -5], [7, 1], [7, 7], [4, 10], [-4, 10], [-7, 7], [-7, 1], [-2.5, -5]])
		"scroll":
			line.call([[-6, -10], [7, -10], [7, 8], [-7, 8], [-7, -7]])
			for y in [-5, -1, 3]:
				line.call([[-3, y], [4, y]], 1.6)
		"key":
			arc.call(-4, -4, 5)
			line.call([[0, 0], [9, 9]], 2.6)
			line.call([[5, 5], [8, 2]], 2.4)
