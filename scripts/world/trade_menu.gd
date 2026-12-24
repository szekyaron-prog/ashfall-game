class_name TradeMenu
extends RefCounted
## Trading, with the trader's face between the two packs. Things go into the trays in the middle, the
## scales say who owes what, and nothing changes hands before the deal is struck.

signal closed

const MINE := Rect2(56, 176, 546, 728)
const THEIRS := Rect2(1318, 176, 546, 728)
const COLS := 6
const ROWS := 8
const CELL := 91.0
const GIVE := Rect2(676, 640, 270, 200)
const GET := Rect2(974, 640, 270, 200)

var w: WildScreen
var id := ""
var info := {}
var stall := {}
var give := {}                # thing -> how many, from the player
var want := {}                # and from the trader
var scroll := [0, 0]          # rows, the player's side and the trader's
var said := ""                # the trader's last words
var said_t := 0.0
var dealt := false
var tilt := 0.0               # of the scales
var t := 0.0


func _init(screen: WildScreen, who: String) -> void:
	w = screen
	id = who
	info = Trade.info(id)
	stall = Trade.stall(w.state, id)
	Sfx.play("step_leaf1", -9.0, 0.8)


func price(thing: String, selling: bool) -> int:
	return Trade.price(w.state, w.hero_c, id, thing, selling)


## What the player has to pay for the trays as they are; below zero the trader pays.
func due() -> int:
	var sum := 0
	for k in want:
		sum += price(k, false) * want[k]
	for k in give:
		sum -= price(k, true) * give[k]
	return sum


## My things or theirs, less what lies in the trays: [[thing, how many], ...]
func shelf(mine: bool) -> Array:
	var out := []
	var all: Array = Items.held(w.state) if mine else stall["goods"].keys().map(func(k): return [k, int(stall["goods"][k])])
	for h in all:
		var n: int = h[1] - int((give if mine else want).get(h[0], 0))
		if n > 0:
			out.append([h[0], n])
	if mine:   # what this trader won't have goes to the end
		return out.filter(func(h): return Trade.refuse(w.state, id, h[0]) == "") + out.filter(func(h): return Trade.refuse(w.state, id, h[0]) != "")
	return out


func update(dt: float) -> void:
	t += dt
	said_t += dt
	var d := due()
	tilt = lerpf(tilt, clampf(d / 60.0, -1.0, 1.0), 1.0 - exp(-dt * 6.0))


func close() -> void:
	if w.panel == self:
		w.panel = null
		closed.emit()


func _say(key: String) -> void:
	said = info.get(key, "")
	said_t = 0.0
	Sfx.speak(id, said)


# ---------------- moving things ----------------
func _all() -> bool:
	return Input.is_key_pressed(KEY_SHIFT)


func offer(thing: String, mine: bool) -> void:
	if mine:
		var no := Trade.refuse(w.state, id, thing)
		if no == "" and _last_weapon(thing):
			no = "You would have nothing left to fight with"
		if no != "":
			w.note(no)
			Sfx.play("fail", -18.0)
			return
	var tray := give if mine else want
	if not tray.has(thing) and tray.size() >= 6:
		w.note("The tray is full")
		return
	var left := 0
	for h in shelf(mine):
		if h[0] == thing:
			left = h[1]
	if not mine:
		left = mini(left, Items.room(w.state, thing) - int(want.get(thing, 0)))
		if left <= 0:
			w.note("You can't carry more of these")
			return
	tray[thing] = int(tray.get(thing, 0)) + (left if _all() else 1)
	Sfx.play("pickup", -13.0, 1.1)


func back(thing: String, mine: bool) -> void:
	var tray := give if mine else want
	tray[thing] = 0 if _all() else int(tray[thing]) - 1
	if tray[thing] <= 0:
		tray.erase(thing)
	Sfx.play("pickup", -15.0, 0.85)


func _last_weapon(thing: String) -> bool:
	if Items.info(thing).get("slot", "") != "weapon":
		return false
	var n := 0
	for h in shelf(true):
		if Items.info(h[0]).get("slot", "") == "weapon":
			n += h[1]
	return n <= 1


func can_deal() -> bool:
	return (not give.is_empty() or not want.is_empty()) and due() <= Items.count(w.state, "coin")


func deal() -> void:
	if not can_deal():
		if due() > Items.count(w.state, "coin"):
			w.note("You haven't enough pennies")
			Sfx.play("fail", -18.0)
		return
	var d := due()
	var pays := -mini(-d, int(stall["coin"])) if d < 0 else d   # a trader with an empty purse gives what is in it
	for k in give:
		if Items.is_worn(w.state, k) and Items.count(w.state, k) <= give[k]:
			w.wear(k)
		Items.gain(w.state, k, -give[k])
		stall["goods"][k] = int(stall["goods"].get(k, 0)) + give[k]
	for k in want:
		Items.gain(w.state, k, want[k])
		stall["goods"][k] = int(stall["goods"][k]) - want[k]
		if stall["goods"][k] <= 0:
			stall["goods"].erase(k)
	Items.gain(w.state, "coin", -pays)
	stall["coin"] = int(stall["coin"]) + pays
	give.clear()
	want.clear()
	dealt = true
	Sfx.play("chain", -7.0, 1.4)
	_say("broke" if int(stall["coin"]) <= 0 else "deal")


## Once with each trader: Presence against the price.
func haggle() -> void:
	if int(stall["haggled"]) != 0:
		return
	var r: Dictionary = await w.roll("Haggle", "%s has named a price. You have opinions about it." % info["name"], "presence", Trade.HAGGLE)
	w.take_roll(r)
	stall["haggled"] = 1 if r["ok"] else -1
	_say("haggle" if r["ok"] else "offended")


# ---------------- input ----------------
func key(e: InputEventKey) -> void:
	if t < 0.15:
		return
	match e.physical_keycode if e.physical_keycode != 0 else e.keycode:
		KEY_ENTER, KEY_KP_ENTER, KEY_E: deal()
		KEY_H: haggle()
		KEY_TAB, KEY_Q: close()


func wheel(dy: float) -> void:
	var i := 0 if w.mouse.x < 960 else 1
	scroll[i] = clampi(scroll[i] - int(signf(dy)), 0, maxi(0, ceili(shelf(i == 0).size() / float(COLS)) - ROWS))


func press(_p: Vector2, _button: int) -> void:
	pass


# ---------------- drawing ----------------
func _btn(r: Rect2, cb: Callable, able: bool = true) -> bool:
	return w.btn(r, cb, able) if w.dice.is_empty() else false


func draw() -> void:
	var a := ease(minf(1.0, t * 4.0), 0.4)
	var deep := Color(Book.BACK, 0.95 * a)
	var off := Color(Book.BACK, 0.0)
	w.draw_rect(Rect2(0, 0, 620, 1080), deep)
	w.draw_rect(Rect2(1300, 0, 620, 1080), deep)
	for s in [[620.0, 780.0, deep, off], [1300.0, 1140.0, deep, off]]:
		w.draw_polygon(PackedVector2Array([Vector2(s[0], 0), Vector2(s[1], 0), Vector2(s[1], 1080), Vector2(s[0], 1080)]), PackedColorArray([s[2], s[3], s[3], s[2]]))
	w.draw_polygon(PackedVector2Array([Vector2(620, 480), Vector2(1300, 480), Vector2(1300, 640), Vector2(620, 640)]), PackedColorArray([off, off, deep, deep]))
	w.draw_rect(Rect2(620, 640, 680, 440), deep)
	if a < 0.5:
		return
	_side(true, MINE, w.hero_c.get("name", "") if w.hero_c.get("name", "") != "" else "You", Items.count(w.state, "coin"))
	_side(false, THEIRS, info["name"], int(stall["coin"]))
	_tray(true, GIVE, "You give")
	_tray(false, GET, "You get")
	_scales()
	if said != "" and said_t < 1.5 + said.length() * 0.06:
		var y := 500.0
		for l in UI.wrap_text(said, "fell", 28, 620):
			UI.text(w, l, "fell", 28, UI.BONE, Vector2(960, y), "tc", 0, true)
			y += 35
	UI.kbd_hints(w, [["Click", "Offer one"], ["Shift", "All of them"], ["Enter", "Strike the deal"]] + ([["H", "Haggle"]] if int(stall["haggled"]) == 0 else []) + [["Tab", "Leave"]], 1046)


func _side(mine: bool, r: Rect2, who: String, purse: int) -> void:
	UI.text(w, who, "black", 42, UI.BONE, Vector2(r.position.x, 92), "tl", 0, true)
	w.book.draw_price(purse, Vector2(r.end.x, 122), 1.0, 28)
	UI.hline(w, r.position.x, r.end.x, 154, UI.with_a(UI.GOLD, 130), "right")
	var all := shelf(mine)
	var s: int = scroll[0 if mine else 1]
	for n in COLS * ROWS:
		var c := Rect2(r.position + Vector2(n % COLS, n / COLS) * CELL, Vector2(CELL - 4, CELL - 4))
		var i := n + s * COLS
		if i >= all.size():
			w.book.cell(c, "", 0, false)
			continue
		var thing: String = all[i][0]
		var no := Trade.refuse(w.state, id, thing) if mine else ""
		w.book.cell(c, thing, all[i][1], _btn(c, offer.bind(thing, mine)))
		if no != "":
			w.draw_rect(c.grow(-4), Color(Book.BACK, 0.72))
		elif mine and Items.is_worn(w.state, thing):
			UI.diamond(w, c.position + Vector2(15, 15), 7, UI.GOLD)
		_tip(c, thing, mine, no)
	if all.size() > COLS * ROWS:
		UI.text(w, "Wheel for more", "fell_i", 20, UI.BONE_FAINT, Vector2(r.get_center().x, r.end.y + 4), "tc")


func _tip(c: Rect2, thing: String, mine: bool, no: String = "") -> void:
	if not w.dice.is_empty():
		return
	var o := Items.info(thing)
	var body: String = o.get("text", "")
	if Items.effect(thing) != "":
		body = Items.effect(thing) + ". " + body
	for l in w.book.about(thing):
		body += " " + l + "."
	w.tip(c, o["name"], body, no if no != "" else ("Sells for %d" if mine else "Costs %d") % price(thing, mine), Book.kind_name(o))


func _tray(mine: bool, r: Rect2, title: String) -> void:
	var tray := give if mine else want
	UI.text(w, title, "fell_i", 24, UI.GOLD, Vector2(r.get_center().x, r.position.y - 34), "tc")
	var ids := tray.keys()
	for n in 6:
		var c := Rect2(r.position + Vector2(n % 3, n / 3) * 90.0, Vector2(86, 86))
		if n < ids.size():
			w.book.cell(c, ids[n], tray[ids[n]], _btn(c, back.bind(ids[n], mine)))
			_tip(c, ids[n], mine)
		else:
			w.book.cell(c, "", 0, false)


func _scales() -> void:
	# a small pair of scales between the trays
	var c := Vector2(960, 664)
	var d := due()
	var ink := UI.GOLD
	var arm := Vector2(1, tilt * 0.55).normalized() * 13.0
	w.draw_line(c + Vector2(0, -8), c + Vector2(0, 46), ink, 2.0, true)
	w.draw_line(c + Vector2(-8, 46), c + Vector2(8, 46), ink, 2.0, true)
	w.draw_line(c - arm, c + arm, ink, 2.0, true)
	for q in [c - arm, c + arm]:
		w.draw_arc(q + Vector2(0, 12), 6, 0, PI, 10, ink, 2.0, true)
	var words := "An even trade" if d == 0 else ("You pay" if d > 0 else "You receive")
	if give.is_empty() and want.is_empty():
		words = "Nothing on the scales"
	var short := -d > int(stall["coin"])
	var y := 856.0
	if d == 0:
		UI.text(w, words, "fell", 28, UI.BONE_DIM, Vector2(960, y), "tc")
	else:
		var n := mini(-d, int(stall["coin"])) if d < 0 else d
		var bad := d > Items.count(w.state, "coin")
		var x := UI.text_width(words, "fell", 28)
		var x0 := 960.0 - (x + 48 + UI.text_width(str(n), "serif_b", 30)) / 2.0
		UI.text(w, words, "fell", 28, UI.BONE, Vector2(x0, y), "tl")
		w.book.draw_price(n, Vector2(x0 + x + 14, y + 18), 1.0, 30, true, WorldScreen.FEAR_RED if bad else UI.BONE)
		if bad:
			UI.text(w, "more than you have", "fell_i", 20, WorldScreen.FEAR_RED.lightened(0.2), Vector2(960, y + 34), "tc")
		elif short:
			UI.text(w, "worth %d, but that's all they have" % -d, "fell_i", 20, UI.GOLD, Vector2(960, y + 34), "tc")
	var b := Rect2(690, 922, 260, 54)
	UI.button(w, b, "Strike the deal", _btn(b, deal, can_deal()), can_deal(), can_deal(), 25)
	var h := Rect2(966, 922, 126, 54)
	var fresh := int(stall["haggled"]) == 0
	UI.button(w, h, "Haggle" if fresh else "Haggled", _btn(h, haggle, fresh), fresh, false, 25)
	if w.dice.is_empty():
		w.tip(h, "Haggle", "Roll Presence, once with each trader. It goes well: better prices for both of you to remember. It goes badly: worse ones.", "Difficulty %d" % Trade.HAGGLE, "Roll")
	var l := Rect2(1108, 922, 122, 54)
	UI.button(w, l, "Leave", _btn(l, close), true, false, 25)
