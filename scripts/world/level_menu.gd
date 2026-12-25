class_name LevelMenu
extends RefCounted
## Taking a level: two advancements and a card, as Daggerheart has it. The companions choose for
## themselves, and what they chose stands at the bottom.

const LEFT := 190.0
const RIGHT := 1000.0
const WIDE := 730.0

var w: WildScreen
var level := 2
var picks := []              # advancements; the same one can be in it twice
var traits := []
var cards := []
var offer := []              # cards to choose from
var t := 0.0
var _pics := {}              # kept: a texture nobody holds is gone before it is drawn


func _init(screen: WildScreen) -> void:
	w = screen
	level = Levels.of(w.hero_c) + 1
	offer = Levels.choices(w.hero_c, level)
	if offer.size() == 1:
		cards = offer.duplicate()
	Sfx.play("success", -14.0, 0.7)


func close() -> void:
	if w.panel == self:
		w.panel = null


# ---------------- choosing ----------------
func _most(o: Dictionary) -> int:
	return int(o["most"]) - Levels.times(w.hero_c, o["id"])


func cards_wanted() -> int:
	return mini(offer.size(), 1 + picks.count("card"))


func able(o: Dictionary) -> bool:
	if o["id"] == "card" and offer.size() < 2:
		return false
	return _most(o) > 0 and (o["id"] != "traits" or _free_traits().size() >= 2)


## Traits not raised yet.
func _free_traits() -> Array:
	return Game.data["TRAITS"].map(func(q): return q["id"]).filter(func(id): return Levels.trait_plus(w.hero_c, id) == 0)


## A press takes it; pressing again takes it twice where that is allowed, and then gives it back.
func toggle(o: Dictionary) -> void:
	if not able(o):
		Sfx.play("fail", -18.0)
		return
	var id: String = o["id"]
	var most := 1 if id in ["traits", "card"] else mini(2, _most(o))
	if picks.count(id) >= most:
		while id in picks:
			picks.erase(id)
	else:
		if picks.size() >= 2:
			picks.erase(picks.filter(func(p): return p != id).front() if picks.any(func(p): return p != id) else id)
		picks.append(id)
	if not "traits" in picks:
		traits.clear()
	while cards.size() > cards_wanted():
		cards.pop_front()
	Sfx.play("pickup", -18.0, 1.3)


func _keep(list: Array, id: String, most: int) -> void:
	if id in list:
		list.erase(id)
	else:
		list.append(id)
		while list.size() > most:
			list.pop_front()
	Sfx.play("pickup", -18.0, 1.3)


func toggle_trait(id: String) -> void:
	if not "traits" in picks or not id in _free_traits():
		return
	_keep(traits, id, 2)


func toggle_card(id: String) -> void:
	_keep(cards, id, cards_wanted())


## What is still to be chosen, "" when nothing is.
func missing() -> String:
	if picks.size() < 2:
		return "Choose two advancements" if picks.is_empty() else "Choose one more advancement"
	if "traits" in picks and traits.size() < 2:
		return "Choose which two traits"
	if cards.size() < cards_wanted():
		return "Choose a card" if cards_wanted() == 1 else "Choose two cards"
	return ""


func take() -> void:
	if missing() != "":
		Sfx.play("fail", -16.0)
		return
	close()
	w.take_level({"picks": picks, "traits": traits, "cards": cards})
	if Levels.waiting(w.hero_c, w.state):
		w.panel = LevelMenu.new(w)
	else:
		w.note("Level %d" % level)


# ---------------- input ----------------
func update(dt: float) -> void:
	t += dt


func key(e: InputEventKey) -> void:
	if t < 0.15:
		return
	match e.physical_keycode if e.physical_keycode != 0 else e.keycode:
		KEY_ENTER, KEY_KP_ENTER, KEY_E: take()
		KEY_L, KEY_TAB, KEY_Q: close()


func wheel(_dy: float) -> void:
	pass


func press(_p: Vector2, button: int) -> void:
	if button == MOUSE_BUTTON_RIGHT:
		close()


# ---------------- drawing ----------------
func draw() -> void:
	var a := ease(minf(1.0, t * 5.0), 0.4)
	w.draw_rect(Rect2(0, 0, 1920, 1080), Color(0.01, 0.008, 0.008, 0.9 * a))
	if a < 0.5:
		return
	UI.text(w, "Level %d" % level, "black", 66, UI.BONE, Vector2(960, 46), "tc", 0, true)
	UI.text(w, "Your damage thresholds rise by 1." + (" All your weapons and cards roll one more damage die." if level == 2 else ""), "fell_i", 26, UI.GOLD, Vector2(960, 124), "tc")
	_title("Choose two", LEFT)
	var y := 230.0
	for o in Levels.data()["advancements"]:
		_row(Rect2(LEFT, y, WIDE, 78), o["name"], o["text"], "", picks.count(o["id"]), able(o), toggle.bind(o))
		y += 86
	for i in Game.data["TRAITS"].size():
		var q: Dictionary = Game.data["TRAITS"][i]
		var r := Rect2(LEFT + i * 122.4, y + 6, 116, 62)
		var ok: bool = "traits" in picks and q["id"] in _free_traits()
		var on: bool = q["id"] in traits
		var hov := w.btn(r, toggle_trait.bind(q["id"]), ok)
		_box(r, on, hov and ok)
		UI.text(w, q["name"], "fell", 21, UI.BONE if on else (UI.BONE_DIM if ok else UI.BONE_FAINT), r.get_center() - Vector2(0, 12), "c")
		UI.text(w, UI.fmt(Game.trait_mod(w.hero_c, q["id"]) + (1 if on else 0)), "serif_b", 22, UI.GOLD if on else UI.BONE_FAINT, r.get_center() + Vector2(0, 14), "c")
		w.tip(r, q["name"], q["desc"], q["verbs"], "Trait")
	_title("Choose a card" if cards_wanted() < 2 else "Choose two cards", RIGHT)
	y = 230.0
	for id in offer:
		var m := Fight.card(id)
		_row(Rect2(RIGHT, y, WIDE, 96), m["name"], m["text"], _what(m), 1 if id in cards else 0, true, toggle_card.bind(id), m.get("icon", "strike"))
		y += 104
	if offer.is_empty():
		UI.text(w, "There is no new card for you at this level.", "fell_i", 24, UI.BONE_DIM, Vector2(RIGHT, y))
	_company()
	var why := missing()
	var b := Rect2(810, 944, 300, 62)
	UI.button(w, b, "Rise" if why == "" else why, w.btn(b, take), why == "", why == "", 28 if why == "" else 22)
	UI.kbd_hints(w, [["Enter", "Rise"], ["Tab", "Later"]], 1040)


func _title(s: String, x: float) -> void:
	UI.text(w, s, "fell", 32, UI.BONE, Vector2(x, 176))
	UI.hline(w, x, x + WIDE, 218, UI.LINE_STRONG, "right")


func _box(r: Rect2, on: bool, hov: bool) -> void:
	w.draw_rect(r, Color(0.32, 0.2, 0.08, 0.6) if on else Color(0.06, 0.047, 0.04, 0.8))
	UI.rect(w, UI.with_a(UI.GOLD, 230 if on else (130 if hov else 50)), r, true, 2.0 if on else 1.0)


func _row(r: Rect2, title: String, text: String, meta: String, n: int, ok: bool, cb: Callable, pic: String = "") -> void:
	var hov := w.btn(r, cb)
	_box(r, n > 0, hov and ok)
	var x := r.position.x + 20
	if pic != "":
		if not _pics.has(pic):
			_pics[pic] = load(FightHud.DIR % pic)
		var tex: Texture2D = _pics[pic]
		w.draw_texture_rect(tex, Rect2(x - 4, r.get_center().y - 30, 60, 60), false, Color.WHITE if n > 0 else Color(0.8, 0.77, 0.74))
		x += 72
	UI.text(w, title, "fell", 27, UI.BONE if ok else UI.BONE_FAINT, Vector2(x, r.position.y + 7))
	if meta != "":
		UI.text(w, meta, "serif_i", 19, UI.GOLD, Vector2(r.end.x - 18, r.position.y + 13), "tr")
	UI.para(w, text, "serif", 20, UI.BONE_DIM if ok else UI.BONE_FAINT, Vector2(x, r.position.y + 41), r.end.x - x - 40, 23)
	if n > 1:
		UI.text(w, "twice", "fell_i", 24, UI.GOLD, Vector2(r.end.x - 18, r.position.y + 10), "tr")
	elif not ok:
		UI.text(w, "taken" if pic == "" else "", "fell_i", 21, UI.BONE_FAINT, Vector2(r.end.x - 18, r.position.y + 11), "tr")


## The numbers of a card: dice as they will be at this level, and what it costs.
func _what(m: Dictionary) -> String:
	var out := []
	var plus := int(m.get("plus", 0))
	if m.has("damage"):
		out.append("Weapon damage%s" % (" +%d" % plus if plus > 0 else "") if m["damage"] == "weapon" else Levels.dice(m["damage"], {"level": level}))
	for k in m.get("cost", {}):
		out.append("%d %s" % [int(m["cost"][k]), String(k).capitalize()])
	var does: Dictionary = m.get("does", {})
	for k in does:
		out.append({"vulnerable": "Vulnerable", "restrained": "Holds fast", "dazed": "Loses a turn", "push": "Throws back", "heal": "Heals %s" % does[k], "calm": "−%s Stress" % str(does[k]).trim_suffix(".0"), "hope": "+%s Hope" % str(does[k]).trim_suffix(".0"),
			"stride": "%s m free" % str(does[k]).trim_suffix(".0"), "evasion": "+%s Evasion" % str(does[k]).trim_suffix(".0"), "brace": "Softens %s" % str(does[k]).trim_suffix(".0")}.get(k, String(k)))
	return "  ·  ".join(out)


func _company() -> void:
	var ids := Party.joined(w.state)
	if ids.is_empty():
		return
	UI.text(w, "They have learned something too", "fell_i", 24, UI.BONE_DIM, Vector2(960, 762), "tc")
	var gap := minf(300.0, 1600.0 / ids.size())
	for i in ids.size():
		var x := 960 + (i - (ids.size() - 1) / 2.0) * gap
		w.book.portrait(ids[i], Vector2(x, 836), 78.0)
		var plan: Array = Levels.data()["companions"].get(ids[i], [])
		if plan.size() < level - 1:
			continue
		var y := 878.0
		for l in UI.wrap_text(Levels.words(plan[level - 2]), "serif", 18, gap - 24):
			UI.text(w, l, "serif", 18, UI.BONE_DIM, Vector2(x, y), "tc")
			y += 20
