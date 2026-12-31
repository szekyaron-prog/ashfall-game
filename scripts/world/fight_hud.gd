class_name FightHud
extends RefCounted
## What is on the screen in a fight, laid out like the tactical screens it is modelled on: the turn order
## along the top, the party down the left edge, and in the middle at the bottom the bar of whoever's turn it is:
## what anyone can do, their cards, their own face with the glass that ends the turn, and what they carry.

const SLOT := preload("res://assets/ui/slot.png")
const S := 62.0              # a slot
const G := 5.0               # the gap between two
const TOP := 918.0           # upper edge of the bar
const TIME_COL := Color(0.95, 0.74, 0.36)

var f: Fight
var w: WildScreen
var wish := 0.0              # seconds the thing under the mouse would cost
var _wish_was := 0.0
var _list := []              # moves in the order of the numbers
var _all := []
var _all_at := -1
var _areas: Array[Rect2] = []
var _left_v := 0.0


func _init(fight: Fight) -> void:
	f = fight
	w = fight.w


## The portrait of someone, null until it is ready. Foes can bring a picture of their own: "face" in their entry.
func _portrait(n: Fighter) -> Texture2D:
	if n.face_pic == null:
		if n is Ally:
			var a := n as Ally
			n.face_pic = w.faces.look(a.id, a.c, Items.outfit(f.you.state) if a.you else a.c["outfit"])
		elif (n as Foe).o.has("face"):
			n.face_pic = load((n as Foe).o["face"])
		elif (n as Foe).actor:
			var c: Dictionary = (n as Foe).actor._c
			n.face_pic = w.faces.look(n.id, c, c["outfit"] if c.get("outfit") is Array else [])
	return n.face_pic


## Is the mouse over any of it?
func covers(p: Vector2) -> bool:
	return _areas.any(func(r): return r.has_point(p))


func numbered() -> Array:
	return _list


func icon(m: Dictionary) -> Texture2D:
	if m.get("pic", "") != "":
		return w.art.get_icon(m["pic"])
	return Portraits.icon(m.get("icon", "strike"))


func draw() -> void:
	_areas.clear()
	_wish_was = wish
	wish = 0.0
	f.top.draw()
	_order()
	_party()
	_enemy()
	if f.cur is Ally:
		_bar(f.cur)
	else:
		_waiting()


# ---------------- who comes when ----------------
## From whoever's turn it is to the end of the round, then those who come again in the next one.
func _order() -> void:
	var all := f.order.filter(func(x): return not x.down or x is Ally)
	if all.is_empty() or not f.staged:
		return
	var now: Array = f.group if not f.group.is_empty() else [f.cur]
	var at := maxi(0, all.find(now[0]))
	var line := all.slice(at) + all.slice(0, at)
	var next := all.size() - at      # here the next round begins
	var small := Vector2(64, 82)
	var big := Vector2(86, 110)
	var wide := 0.0
	var gaps := []
	for i in line.size():
		wide += big.x if line[i] in now else small.x
		var gap := 0.0
		if i > 0:
			gap = 46.0 if i == next else (20.0 if _together(line[i - 1], line[i]) else 28.0)
		gaps.append(gap)
		wide += gap
	var x := 960.0 - wide / 2.0
	var mid := 22.0 + big.y / 2.0
	UI.text(w, "Round", "fell_i", 21, UI.BONE_DIM, Vector2(x - 28, mid - 19), "mr", 0, true)
	UI.text(w, str(f.rounds), "black", 40, UI.BONE, Vector2(x - 34, mid + 12), "mr", 0, true)
	for i in line.size():
		var n: Fighter = line[i]
		var lit := n in now
		var size := big if lit else small
		x += gaps[i]
		var c := Vector2(x - gaps[i] / 2.0, mid)
		var r := Rect2(x, mid - size.y / 2.0, size.x, size.y)
		if i == next and i > 0:      # the round turns over
			w.draw_line(c + Vector2(0, -36), c + Vector2(0, 36), UI.with_a(UI.GOLD, 90), 1.5)
			UI.diamond(w, c, 17, Color(0.03, 0.02, 0.02))
			UI.diamond(w, c, 17, UI.with_a(UI.GOLD, 190), true, 1.6)
			UI.text(w, str(f.rounds + 1), "serif_b", 17, UI.BONE, c, "c")
		elif i > 0 and _together(line[i - 1], n):
			w.hud.portraits.braid(c - Vector2(12, 0), c + Vector2(12, 0), UI.GOLD)
		elif i > 0:
			w.hud.portraits.point(c, 15.0, UI.with_a(UI.BONE, 170))
		_card(r, n, lit)
		if n is Foe:
			w.tip(r, n.title, "Difficulty %d. A hit of %d damage or more marks 2 Hit Points, %d or more marks 3.%s" % [(n as Foe).difficulty(), n.thr[0], n.thr[1], " It has advantage on whoever another of the pack is already at." if n.o.get("pack", false) else ""], _state(n), "Enemy, level %d" % int(n.o.get("level", 1)))
			if n == f.aim and f.choosing:
				UI.diamond(w, Vector2(r.get_center().x, r.end.y + 13), 6, WorldScreen.FEAR_RED)
		else:
			w.tip(r, n.title, "Evasion %d.%s" % [(n as Ally).evasion(), " Shares this turn: click to act with them." if f.can_take(n) else ""], _state(n), "Your side")
		_areas.append(r.grow(5))
		x = r.end.x
	if f.fear > 0:
		w.hud.stone(Vector2(x + 40, mid), true, Color8(186, 110, 206), "fear", 0.95)
		UI.text(w, "Fear %d" % f.fear, "fell_i", 24, Color8(204, 140, 222), Vector2(x + 62, mid), "ml", 0, true)
		w.gloss(Rect2(x + 22, mid - 18, 120, 36), "fear", "Rule") if Game.data["GLOSSARY"].has("fear") else null


## Do these two act in the same turn?
func _together(a: Fighter, b: Fighter) -> bool:
	return a.party and b.party


static func _state(n: Fighter) -> String:
	var out := ["%d / %d Hit Points" % [n.health(), n.health_max()]]
	for k in Portraits.STATES:
		if n.has(k):
			out.append(Portraits.STATES[k][2])
	return ", ".join(out)


## A fighter's card. Clicking it is like clicking the figure.
func _card(r: Rect2, n: Fighter, lit: bool, hp: bool = true) -> void:
	var mine := n == f.cur
	var spent: bool = n is Ally and n in f.group and (n as Ally).finished
	w.hud.portraits.card(r, _portrait(n), {"col": WorldScreen.FEAR_RED if n is Foe else UI.GOLD, "lit": lit and not spent, "foe": n is Foe, "dim": n.down or spent, "name": n.title})
	if hp:
		w.hud.portraits.bar(r, n.health(), n.health_max(), 17)
	if mine and lit:
		UI.rect(w, UI.with_a(UI.BONE if n is Ally else UI.BONE, int(150 + 70 * sin(w.time * 3.0))), r.grow(6), true, 2.0)
	if w.btn(r, f.pick.bind(n), f.choosing):
		UI.rect(w, UI.with_a(UI.BONE, 220), r.grow(4), true, 2.0)


# ---------------- the party ----------------
## Down the left edge, as while walking about, with what is in effect on each of them.
func _party() -> void:
	for i in f.allies.size():
		var a: Ally = f.allies[i]
		var r := Rect2(Portraits.AT + Vector2(0, i * Portraits.STEP), Portraits.CARD)
		_card(r, a, a == f.cur)
		w.hud.portraits._pips(r, a.state, int(a.stats["stress"]))
		if f.armed != "" and not a.down:
			UI.rect(w, UI.with_a(UI.GOLD, int(160 + 90 * sin(w.time * 6.0))), r.grow(8), true, 2.5)
		w.tip(r, a.title, "Hope %d, Stress %d of %d, Armor %d of %d, Evasion %d.%s" % [int(a.state["hope"]), int(a.state["stress"]), int(a.stats["stress"]), int(a.state["armor"]), int(a.stats["score"]), a.evasion(), " Click to act with them, or press F%d." % (i + 1) if f.can_take(a) else ""], _state(a), "Your side")
		w.hud.portraits.effects(Vector2(r.end.x + 24, r.position.y + 11), _effects(a))
		_areas.append(r.grow(6))


func _effects(a: Ally) -> Array:
	var out := []
	for k in Portraits.STATES:
		if a.has(k):
			out.append(Portraits.STATES[k])
	var good := Color8(230, 170, 90)
	if a.blind:
		out.append(["eye", Color8(140, 120, 100), "Something in the eyes", "The next attack is at a disadvantage. Steady clears it."])
	if a.atk_bonus > 0 or a.dmg_bonus > 0:
		out.append(["strike", good, "Stronger", "+%d to attack rolls, +%d damage." % [a.atk_bonus, a.dmg_bonus]])
	if a.eva_bonus + a.eva_once > 0:
		out.append(["stride", Color8(120, 170, 200), "Hard to hit", "+%d Evasion%s." % [a.eva_bonus + a.eva_once, ", part of it until the next hit" if a.eva_once > 0 else ""]])
	if a.brace > 0:
		out.append(["push", Hud.STEEL, "Braced", "The next %d hits take one Hit Point less." % a.brace if a.brace > 1 else "The next hit takes one Hit Point less."])
	if a.follow_up:
		out.append(["thorn", good, "On the scent", "The next hit marks 1 more Hit Point."])
	if a.volatile:
		out.append(["chaos", good, "Volatile", "The damage of the next spell is rolled twice, and the better one counts."])
	if a.not_this:
		out.append(["hush", Color8(150, 170, 230), "Not this time", "The next enemy that would hit has to roll again."])
	if a.stride_free > 0.1:
		out.append(["stride", good, "Light on their feet", "%.1f m cost no time." % a.stride_free])
	return out


# ---------------- the enemy looked at ----------------
func _enemy() -> void:
	var n := f.top.hover as Foe
	if n == null or n.down or not f.choosing:
		return
	var y := 158.0
	UI.text(w, n.title, "fell", 28, UI.BONE, Vector2(960, y), "tc", 0, true)
	var r := Rect2(810, y + 38, 300, 11)
	w.draw_rect(r.grow(2), Color(0, 0, 0, 0.8))
	w.hud._fill(Rect2(r.position, Vector2(r.size.x * n.hp / n.hp_max, r.size.y)), Portraits.BLOOD, Color(0.4, 0.035, 0.03))
	for i in range(1, n.hp_max):
		var x := r.position.x + r.size.x * i / n.hp_max
		w.draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Color(0, 0, 0, 0.8), 1.5)
	UI.rect(w, UI.with_a(UI.BONE, 110), r.grow(1), true, 1.2)
	var tags := ["%d / %d" % [n.hp, n.hp_max], "Level %d" % int(n.o.get("level", 1))]
	if n.cover:
		tags.append("Covered, +2 Difficulty")
	for k in Portraits.STATES:
		if n.has(k):
			tags.append(Portraits.STATES[k][2])
	UI.text(w, "   ·   ".join(tags), "fell_i", 20, UI.BONE_DIM, Vector2(960, y + 56), "tc", 0, true)


func _woes(u: Ally) -> void:
	var mine := []
	for z in f.zones:
		if z["at"].distance_to(u.at) < z["r"]:
			mine.append(z["words"])
	if u.blind:
		mine.append("Something in your eyes: disadvantage")
	if u.has("restrained"):
		mine.append("Held fast: you cannot walk")
	if u.stride_free > 0.1:
		mine.append("%.1f m for free" % u.stride_free)
	if not mine.is_empty():
		UI.text(w, "   ·   ".join(mine), "fell_i", 24, Color8(224, 150, 104), Vector2(960, 792 if w.narr == "" else 690), "bc", 0, true)


func _waiting() -> void:
	if f.cur == null or f.over:
		return
	var r := Rect2(760, 976, 400, 56)
	w.draw_rect(r, Color(0, 0, 0, 0.5))
	UI.text(w, "%s's turn" % f.cur.title, "fell_i", 28, WorldScreen.FEAR_RED.lightened(0.25), r.get_center(), "c", 0, true)


# ---------------- the bar ----------------
func _bar(u: Ally) -> void:
	_all = f.moves()
	_list = _all.filter(func(m): return m["group"] != "item")
	var acts := _all.filter(func(m): return m["group"] == "act")
	var cards := _all.filter(func(m): return m["group"] == "card")
	var items := _all.filter(func(m): return m["group"] == "item")
	var n1 := ceili(acts.size() / 2.0)
	var n2 := maxi(2, ceili(cards.size() / 2.0))
	var n3 := maxi(5, ceili(items.size() / 2.0))
	var w1 := n1 * (S + G) - G
	var w2 := n2 * (S + G) - G
	var w3 := n3 * (S + G) - G
	var face := Rect2(960 - 56, TOP - 6, 112, 140)
	var left := face.position.x - 34 - w1 - 22 - w2
	var right := face.end.x + 34 + w3
	var panel := Rect2(left - 24, TOP - 14, right - left + 48, 156)
	_areas.append(panel)
	_areas.append(Rect2(900, TOP - 110, 120, 110))
	# the board it all lies on
	w.draw_rect(panel, Color(0.045, 0.034, 0.032, 0.93))
	UI.rect(w, Color(0, 0, 0, 0.9), panel.grow(3), true, 3.0)
	UI.rect(w, UI.with_a(UI.GOLD, 110), panel, true, 1.6)
	UI.rect(w, UI.with_a(UI.GOLD, 40), panel.grow(-5), true)
	for c in [panel.position, Vector2(panel.end.x, panel.position.y), panel.end, Vector2(panel.position.x, panel.end.y)]:
		UI.diamond(w, c, 9, Color(0.05, 0.035, 0.03))
		UI.diamond(w, c, 9, UI.with_a(UI.GOLD, 200), true, 1.6)
	_health(u, panel, face)
	var y := TOP + 10
	_group(acts, left, y, n1, 1)
	_group(cards, left + w1 + 22, y, n2, 1 + acts.size())
	w.draw_line(Vector2(left + w1 + 11, y), Vector2(left + w1 + 11, y + 2 * S + G), UI.with_a(UI.GOLD, 60), 1.0)
	_group(items, face.end.x + 34, y, n3, 0)
	_card(face, u, true, false)
	w.tip(face, u.title, "Evasion %d. Thresholds %s." % [u.evasion(), "%d and %d" % [u.stats["thr"][0], u.stats["thr"][1]] if u.stats["thr"] else "none"], _state(u), String(u.stats["cls"]["name"]) if u.stats["cls"] else "")
	_stones(u, face, panel)
	_glass(face)
	_time(panel)
	_woes(u)
	if f.rounds <= 2 and w.narr == "" and f.armed == "":
		UI.text(w, "Click a friend to act with them, the ground to walk, an enemy to attack" if f.group.any(f.can_take) else "Click the ground to walk there, an enemy to attack it. Wheel: nearer and further, Q and E: turn", "fell_i", 24, UI.BONE_DIM, Vector2(960, 756), "bc", 0, true)
	if f.armed != "":
		UI.text(w, "Choose whom. Right click: never mind", "fell_i", 26, UI.GOLD, Vector2(960, 756), "bc", 0, true)


func _group(ms: Array, x0: float, y0: float, wide: int, first: int) -> void:
	for i in maxi(ms.size(), wide * 2):
		var r := Rect2(x0 + (i % wide) * (S + G), y0 + (i / wide) * (S + G), S, S)
		w.draw_texture_rect(SLOT, r, false, Color(0.8, 0.76, 0.72))
		if i >= ms.size():
			continue
		var m: Dictionary = ms[i]
		var ok: bool = m["ready"]
		var hov := w.btn(r, f.choose_move.bind(m), f.choosing)
		if hov and ok:
			wish = float(m["time"])
			if m["on"] == "foe" and f.aim and not f.in_range(f.cur, f.aim, m):
				wish += f.walk_time(Fight.length(f.cur.at, f.way_to(f.aim, m)))
			elif m["on"] == "side":
				wish = minf(f.left, f.walk_time(3.4))
		var pic := icon(m)
		if pic:
			w.draw_texture_rect(pic, r.grow(-6), false, Color.WHITE if ok else Color(0.5, 0.47, 0.47, 0.45))
		if ok and hov:
			w.draw_rect(r, Color(1.0, 0.8, 0.45, 0.13))
		UI.rect(w, UI.GOLD if f.armed == m["id"] or hov and ok else UI.with_a(UI.GOLD, 120 if ok else 45), r, true, 2.5 if f.armed == m["id"] or hov else 1.2)
		var cost: Dictionary = m.get("cost", {})
		var j := 0
		for k in cost:
			for q in int(cost[k]):
				UI.diamond(w, Vector2(r.end.x - 8 - j * 10, r.end.y - 8), 5, Color.BLACK)
				UI.diamond(w, Vector2(r.end.x - 8 - j * 10, r.end.y - 8), 4, {"hope": Hud.HOPE_STONE, "stress": Hud.STRESS_STONE, "hp": WorldScreen.FEAR_RED}[k] if ok else UI.BONE_FAINT)
				j += 1
		if first > 0 and first + i <= 9:
			UI.text(w, str(first + i), "serif_b", 16, UI.BONE if ok else UI.BONE_FAINT, r.position + Vector2(5, 0), "tl", 0, true)
		if int(m.get("count", 0)) > 1:
			UI.text(w, str(m["count"]), "serif_b", 19, UI.BONE, r.end - Vector2(5, 2), "br", 0, true)
		w.tip(r, m["name"], _words(m), _meta(m), m["why"] if m["why"] != "" and f.choosing else {"act": "Action", "card": "Card", "item": "Carried"}[m["group"]])


func _meta(m: Dictionary) -> String:
	var out := []
	if float(m["time"]) > 0.0:
		out.append("%s s" % String.num(m["time"], 1).trim_suffix(".0"))
	elif m["on"] != "side":
		out.append("No time")
	for k in m.get("cost", {}):
		out.append("%d %s" % [m["cost"][k], {"hope": "Hope", "stress": "Stress", "hp": "Hit Point"}[k]])
	if m["on"] in ["foe", "ally"]:
		out.append(String(m.get("range", "melee")).capitalize())
	return ", ".join(out)


func _words(m: Dictionary) -> String:
	var out: String = m["text"]
	var u := f.cur as Ally
	if m.has("effect"):
		out += " " + m["effect"] + "."
	if m.has("damage"):
		out += " Damage %s." % f.damage_of(u, m)
	if m.get("roll", "") == "spell":
		var t: String = u.spell_trait()
		out += " Rolls %s %s." % [t.capitalize(), UI.fmt(Game.trait_mod(u.c, t) + u.atk_bonus)]
	var does: Dictionary = m.get("does", {})
	var says := {"vulnerable": "On a hit, everyone has advantage against it until its next turn is over.", "restrained": "On a hit it cannot walk on its next turn.", "dazed": "On a hit it loses its next turn.",
		"spellbound": "On a success it attacks only you on its next turn, at a disadvantage.", "push": "On a hit it is thrown %d m back." % int(does.get("push", 0)), "heal": "Clears %s Hit Point%s." % [does.get("heal", ""), "" if str(does.get("heal", "")) == "1" else "s"],
		"calm": "Clears %s Stress." % ("all" if int(does.get("calm", 0)) > 6 else str(int(does.get("calm", 0)))), "hope": "Gives %d Hope." % int(does.get("hope", 0)), "stride": "The next %d m cost no time." % int(does.get("stride", 0)),
		"evasion": "+%d Evasion until the next hit." % int(does.get("evasion", 0)), "brace": "The next %s one Hit Point less." % ("hit takes" if int(does.get("brace", 0)) == 1 else "%d hits take" % int(does.get("brace", 0)))}
	for k in does:
		out += " " + says[k]
	if m.has("adv"):
		out += " Rolled with advantage."
	if m["on"] == "around":
		out += " Every enemy within %s m." % String.num(m["area"], 1).trim_suffix(".0")
	if m.has("uses"):
		out += " %s in a fight." % ["", "Once", "Twice", "Three times"][int(m["uses"])]
	return out


## Hit Points run along the top of the board, as far as the face on both sides.
func _health(u: Ally, panel: Rect2, _face_r: Rect2) -> void:
	var r := Rect2(panel.position.x + 14, panel.position.y - 5, panel.size.x - 28, 12)
	w.draw_rect(r.grow(2), Color(0, 0, 0, 0.9))
	w.draw_rect(r, Color(0.14, 0.02, 0.02))
	var top := maxf(1.0, u.health_max())
	w.hud._fill(Rect2(r.position, Vector2(r.size.x * u.health() / top, r.size.y)), Color(0.83, 0.16, 0.1), Color(0.36, 0.03, 0.03))
	for i in range(1, int(top)):
		var x := r.position.x + r.size.x * i / top
		w.draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Color(0, 0, 0, 0.8), 2.0)
	UI.rect(w, UI.with_a(UI.GOLD, 120), r.grow(1), true)
	w.tip(r.grow(4), "Hit Points  %d / %d" % [u.health(), u.health_max()], "Damage takes these. At none, you fall.", "", "Rule")


func _stones(u: Ally, face: Rect2, panel: Rect2) -> void:
	var y := panel.position.y - 24
	var x := panel.position.x + 20
	UI.text(w, "Hope", "fell_i", 21, Hud.HOPE_STONE, Vector2(x, y), "ml", 0, true)
	for i in 6:
		w.hud.stone(Vector2(x + 58 + i * 20, y), i < int(u.state["hope"]), Hud.HOPE_STONE, "hope%d" % i, 0.92)
	w.gloss(Rect2(x, y - 12, 172, 24), "hope", "Rule")
	var n := int(u.stats["stress"])
	x += 190
	UI.text(w, "Stress", "fell_i", 21, Hud.STRESS_STONE.lightened(0.2), Vector2(x, y), "ml", 0, true)
	for i in n:
		w.hud.stone(Vector2(x + 64 + i * 20, y), i < int(u.state["stress"]), Hud.STRESS_STONE, "stress%d" % i, 0.92)
	w.gloss(Rect2(x, y - 12, 70 + n * 20, 24), "stress", "Rule")
	var am := int(u.stats["score"])
	for i in am:
		w.hud.stone(Vector2(face.get_center().x + (i - (am - 1) / 2.0) * 20, face.end.y + 2), i < int(u.state["armor"]), Hud.STEEL, "armor%d" % i, 0.72)
	if am > 0:
		w.gloss(Rect2(face.position.x, face.end.y - 10, face.size.x, 22), "armor", "Rule")


## The hourglass over the face: ends the turn.
func _glass(face: Rect2) -> void:
	var c := Vector2(face.get_center().x, face.position.y - 44)
	var r := Rect2(c - Vector2(38, 38), Vector2(76, 76))
	w.hud.medal(c, icon({"icon": "end"}), not f.choosing, 88)
	if w.btn(r, f.end_turn, f.choosing):
		w.draw_arc(c, 42, 0, TAU, 40, UI.GOLD, 2.5, true)
	w.tip(r, "End the turn", "The time you have not used is gone.", "", "Press Space")


## Seconds of the turn that are left: a row of six, with what the thing under the mouse would take.
func _time(panel: Rect2) -> void:
	_left_v = move_toward(_left_v, f.left, w.get_process_delta_time() * 7.0)
	var x := 1034.0
	var y := panel.position.y - 24
	UI.text(w, "Time", "fell_i", 21, TIME_COL, Vector2(x, y), "ml", 0, true)
	x += 48
	var cost := _wish_was
	for i in int(Fight.TURN):
		var r := Rect2(x + i * 33, y - 8, 30, 16)
		w.draw_rect(r.grow(1.5), Color(0, 0, 0, 0.85))
		w.draw_rect(r, Color(0.13, 0.1, 0.08))
		var full := clampf(_left_v - i, 0.0, 1.0)
		var stays := clampf(_left_v - cost - i, 0.0, 1.0)
		if full > 0.0:
			w.draw_rect(Rect2(r.position, Vector2(r.size.x * full, r.size.y)), Color(0.85, 0.25, 0.14, 0.6 + 0.35 * sin(w.time * 7.0)) if cost > 0.0 else TIME_COL)
			if cost > 0.0:
				w.draw_rect(Rect2(r.position, Vector2(r.size.x * stays, r.size.y)), TIME_COL)
		UI.rect(w, UI.with_a(UI.GOLD, 120), r, true)
	UI.text(w, "%.1f s" % f.left, "serif_b", 20, UI.BONE, Vector2(x + 33 * Fight.TURN + 6, y), "ml", 0, true)
	w.tip(Rect2(1034, y - 12, 300, 24), "Your turn's time", "Walking 2 metres takes a second, a blow takes three. The further you go, the less you can do. A hit with Hope gives 3 seconds back, once a turn.", "", "Rule")
