class_name Hud
extends RefCounted
## What stays on the screen while walking: the compass, the bronze gauge with Hit Points as a bar and
## Hope and Stress as stones, the hint of the quest being followed, and word of quests.

const GAUGE := preload("res://assets/ui/gauge.png")
const COMPASS := preload("res://assets/ui/compass.png")
const MEDAL := preload("res://assets/ui/medal.png")
const GEM := preload("res://assets/ui/gem.png")
const SOCKET := preload("res://assets/ui/socket.png")
const HOPE_STONE := Color(1.0, 0.78, 0.3)
const STRESS_STONE := Color(0.62, 0.45, 0.95)
const STEEL := Color(0.62, 0.72, 0.8)
const INK := Color8(44, 28, 18)
const HALF := 1.35               # how far to each side the compass sees, in radians
const NEWS_T := 5.0

var w: WildScreen
var art: ItemArt
var hp_v := -1.0                 # the bar, sliding to where it should be
var hp_ghost := 0.0              # what was just lost, fading behind it
var was := {}
var flash := {}                  # "hope3" -> seconds since that stone changed
var news := []                   # [[words, quest], ...] still to show
var news_t := 0.0


func _init(screen: WildScreen, pictures: ItemArt) -> void:
	w = screen
	art = pictures


func update(dt: float) -> void:
	var hp := float(w.state["hp"])
	if hp_v < 0.0:
		hp_v = hp
		hp_ghost = hp
	hp_v = move_toward(hp_v, hp, dt * 6.0)
	hp_ghost = maxf(hp_v, move_toward(hp_ghost, hp, dt * 1.3))
	for k in ["hope", "stress", "armor"]:
		var v := int(w.state[k])
		if was.has(k) and was[k] != v:
			for i in range(mini(v, was[k]), maxi(v, was[k])):
				flash["%s%d" % [k, i]] = 0.0
		was[k] = v
	for k in flash.keys():
		flash[k] += dt
		if flash[k] > 0.8:
			flash.erase(k)
	if not news.is_empty() and w.fade_a < 0.3 and w.sub_text == "" and w.picks.is_empty():
		if news_t == 0.0:
			Sfx.play("step_leaf2", -8.0, 0.7)
		news_t += dt
		if news_t > NEWS_T:
			news.pop_front()
			news_t = 0.0


func tell(items: Array) -> void:
	for n in items:
		if news.size() > 3:
			break
		news.append(n)


# ---------------- the gauge ----------------
func stone(c: Vector2, on: bool, col: Color, key: String, k: float = 1.0) -> void:
	var s := Vector2(36, 36) * k
	w.draw_texture_rect(SOCKET, Rect2(c - s / 2.0, s), false)
	var f: float = flash.get(key, 9.0)
	if on:
		w.draw_texture_rect(GEM, Rect2(c - s / 2.0, s), false, col)
	if f < 0.8:
		var g := s * (1.0 + f * 1.6)
		w.draw_texture_rect(GEM, Rect2(c - g / 2.0, g), false, Color(col.lightened(0.4), 0.7 * (1.0 - f / 0.8)))


func medal(c: Vector2, icon: Texture2D, dimmed: bool = false, size: float = 86.0) -> void:
	w.draw_texture_rect(MEDAL, Rect2(c - Vector2.ONE * size / 2.0, Vector2.ONE * size), false)
	if icon:
		var s := size * 0.6
		w.draw_texture_rect(icon, Rect2(c - Vector2.ONE * s / 2.0, Vector2.ONE * s), false, Color(1, 1, 1, 0.3) if dimmed else Color.WHITE)


## The gauge, with its middle at c.
func draw_gauge(c: Vector2) -> void:
	var o := c - GAUGE.get_size() / 2.0
	w.draw_texture(GAUGE, o)
	# Hit Points
	var bar := Rect2(o.x + 61, o.y + 20, 538, 16)
	var top := float(w.stats["hp"])
	_fill(Rect2(bar.position, Vector2(bar.size.x * hp_ghost / top, bar.size.y)), Color(0.78, 0.62, 0.5), Color(0.5, 0.35, 0.28))
	_fill(Rect2(bar.position, Vector2(bar.size.x * hp_v / top, bar.size.y)), Color(0.83, 0.16, 0.1), Color(0.36, 0.03, 0.03))
	for i in range(1, int(top)):
		var x := bar.position.x + bar.size.x * i / top
		w.draw_line(Vector2(x, bar.position.y), Vector2(x, bar.end.y), Color(0, 0, 0, 0.75), 2.0)
		w.draw_line(Vector2(x + 1.5, bar.position.y), Vector2(x + 1.5, bar.end.y), Color(1, 0.7, 0.5, 0.12), 1.0)
	w.tip(bar.grow(3), "Hit Points  %d / %d" % [int(w.state["hp"]), int(top)], "Damage takes these. At none, you fall. Draughts and rest bring them back.", "", "Rule")
	# Hope on the left, Stress on the right
	var y := o.y + 55
	UI.text(w, "Hope", "fell_i", 19, HOPE_STONE.darkened(0.12), Vector2(o.x + 68, y), "ml")
	for i in 6:
		stone(Vector2(o.x + 128 + i * 25, y), i < int(w.state["hope"]), HOPE_STONE, "hope%d" % i)
	w.gloss(Rect2(o.x + 60, y - 13, 220, 26), "hope", "Rule")
	var n := int(w.stats["stress"])
	var x0 := o.x + 540 - (n - 1) * 25
	UI.text(w, "Stress", "fell_i", 19, STRESS_STONE.lightened(0.15), Vector2(o.x + 594, y), "mr")
	for i in n:
		stone(Vector2(x0 + i * 25 - 10, y), i < int(w.state["stress"]), STRESS_STONE, "stress%d" % i)
	w.gloss(Rect2(x0 - 24, y - 13, o.x + 600 - x0 + 24, 26), "stress", "Rule")
	# Armor Slots ride on top of the frame
	var am := w.armor_max()
	for i in am:
		stone(Vector2(c.x + (i - (am - 1) / 2.0) * 23, o.y + 6), i < int(w.state["armor"]), STEEL, "armor%d" % i, 0.8)
	if am > 0:
		w.gloss(Rect2(c.x - am * 12, o.y - 6, am * 24, 22), "armor", "Rule")
	# what is in hand, and what heals
	var l := Vector2(o.x - 22, c.y)
	medal(l, art.get_icon(w.state["weapon"]))
	if w.state["weapon"] != "":
		w.tip(Rect2(l - Vector2(38, 38), Vector2(76, 76)), Items.info(w.state["weapon"])["name"], Items.info(w.state["weapon"])["text"], Items.info(w.state["weapon"])["effect"], "In hand")
	var r := Vector2(o.x + GAUGE.get_width() + 22, c.y)
	var p := int(w.state["potions"])
	medal(r, art.get_icon("draught"), p <= 0)
	_key(r + Vector2(-27, 27), "Q")
	if w.has_method("holster") and w.state["weapon"] != "":
		_key(l + Vector2(27, 27), "R")
	UI.text(w, str(p), "serif_b", 24, UI.BONE if p > 0 else UI.BONE_FAINT, r + Vector2(28, 26), "c", 0, true)
	w.tip(Rect2(r - Vector2(38, 38), Vector2(76, 76)), "Red Draught", Items.info("draught")["text"], Items.info("draught")["effect"], "Press Q to drink")


## Those who walk along, down the left side: a portrait, a bar, and a mark for each one's Stress.
func draw_party() -> void:
	var ids := Party.active(w.state)
	for i in ids.size():
		var id: String = ids[i]
		var c := Vector2(76, 330 + i * 124)
		var r := Party.record(w.state, id)
		var s := Party.stats(w.state, id)
		w.book.portrait(id, c, 92.0)
		var bar := Rect2(c.x - 42, c.y + 48, 84, 9)
		w.draw_rect(bar.grow(2), Color(0, 0, 0, 0.75))
		_fill(Rect2(bar.position, Vector2(bar.size.x * float(r["hp"]) / float(s["hp"]), bar.size.y)), Color(0.83, 0.16, 0.1), Color(0.36, 0.03, 0.03))
		for k in int(r["stress"]):
			w.draw_circle(Vector2(c.x - 38 + k * 12, c.y + 65), 3.5, STRESS_STONE)
		w.tip(Rect2(c - Vector2(46, 46), Vector2(92, 116)), Party.character(id)["name"], "%s\n\nHit Points %d / %d, Stress %d / %d, Hope %d, Armor Slots %d / %d" % [Party.sheet(id)["title"], int(r["hp"]), int(s["hp"]), int(r["stress"]), int(s["stress"]), int(r["hope"]), int(r["armor"]), int(s["score"])], "", "Companion")


func _key(c: Vector2, k: String) -> void:
	w.draw_circle(c, 13, Color(0.05, 0.04, 0.035, 0.95))
	w.draw_arc(c, 13, 0, TAU, 28, UI.with_a(UI.GOLD, 190), 1.5, true)
	UI.text(w, k, "serif_b", 17, UI.BONE, c, "c")


func _fill(r: Rect2, a: Color, b: Color) -> void:
	if r.size.x < 0.5:
		return
	var m := a.lightened(0.18)
	var h := r.size.y
	for s in [[0.0, 0.28, a.darkened(0.15), m], [0.28, 1.0, a, b]]:
		var y0: float = r.position.y + h * s[0]
		var y1: float = r.position.y + h * s[1]
		w.draw_polygon(PackedVector2Array([Vector2(r.position.x, y0), Vector2(r.end.x, y0), Vector2(r.end.x, y1), Vector2(r.position.x, y1)]), PackedColorArray([s[2], s[2], s[3], s[3]]))


# ---------------- the compass ----------------
## 0 is north (-Z), a quarter turn is east (+X).
static func bearing(d: Vector2) -> float:
	return atan2(d.x, -d.y)


func draw_compass() -> void:
	var o := Vector2(960 - COMPASS.get_width() / 2.0, 10)
	w.draw_texture(COMPASS, o)
	var r := Rect2(o.x + 61, o.y + 19, 518, 26)
	var mid := r.get_center()
	var pale := Color8(206, 184, 140)
	var dark := Color8(84, 66, 46)
	for s in [[r.position.x, mid.x, dark, pale], [mid.x, r.end.x, pale, dark]]:
		w.draw_polygon(PackedVector2Array([Vector2(s[0], r.position.y), Vector2(s[1], r.position.y), Vector2(s[1], r.end.y), Vector2(s[0], r.end.y)]), PackedColorArray([s[2], s[3], s[3], s[2]]))
	var face := bearing(Vector2(sin(w.cam_yaw), cos(w.cam_yaw)))
	for i in 24:
		var x := _on_strip(TAU * i / 24.0 - face, r)
		if x < 0.0:
			continue
		if i % 3 == 0:
			var big := i % 6 == 0
			UI.text(w, ["N", "NE", "E", "SE", "S", "SW", "W", "NW"][i / 3], "serif_b" if big else "serif", 27 if big else 17, INK, Vector2(x, mid.y), "c")
		else:
			w.draw_line(Vector2(x, r.end.y - 7), Vector2(x, r.end.y - 1), Color(INK, 0.6), 1.5)
	# places found, then the quest, then the player's own mark
	var here := w.pos
	var named := ""
	for m in w.book.marks():
		var to: Vector2 = m["at"] - here
		var far := to.length()
		var inside: bool = far < float(m.get("r", 0.0))
		var x := mid.x if inside else _on_strip(wrapf(bearing(to) - face, -PI, PI), r)
		if x < 0.0:
			if not m["kind"] in ["quest", "pin"]:
				continue
			x = r.position.x + 10 if wrapf(bearing(to) - face, -PI, PI) < 0.0 else r.end.x - 10   # out of sight: waits at the edge
		var near := clampf(1.0 - (far - 12.0) / 90.0, 0.35, 1.0)
		if m["kind"] == "place" and far < 5.0:
			continue
		var c := Vector2(x, mid.y)
		match m["kind"]:
			"quest":
				if inside:
					w.draw_arc(Vector2(mid.x, o.y + 62), 13 + sin(w.time * 2.4) * 1.5, 0, TAU, 30, Color(m["col"], 0.8), 2.0, true)
					UI.diamond(w, Vector2(mid.x, o.y + 62), 7, m["col"])
				else:
					UI.diamond(w, c, 13, INK)
					UI.diamond(w, c, 10, m["col"])
			"pin":
				w.book.draw_pin(c, 0.85)
			_:
				w.book.draw_glyph(m["glyph"], c, 0.62 + 0.3 * near, Color(INK, 0.35 + 0.6 * near))
		if absf(x - mid.x) < 16 and not inside and far < 70.0 and m["kind"] == "place":
			named = m["name"]
	if named != "":
		UI.text(w, named, "fell_i", 21, UI.with_a(UI.BONE, 215), Vector2(960, o.y + 58), "tc", 0, true)
	var upset := int(w.state.get("unease", 0))
	if w.zone == "village" and upset > 0:
		_eye(Vector2(o.x - 14, mid.y), upset)


func _on_strip(a: float, r: Rect2) -> float:
	a = wrapf(a, -PI, PI)
	return -1.0 if absf(a) > HALF - 0.06 else r.get_center().x + a / HALF * r.size.x / 2.0


## The village is watching: an eye that opens wider each time a rule is broken.
func _eye(c: Vector2, n: int) -> void:
	medal(c, null, false, 62)
	var open := 4.0 + 3.0 * mini(n, 3)
	var up := PackedVector2Array()
	for i in 13:
		var t := i / 12.0
		up.append(c + Vector2(-14 + 28 * t, -sin(t * PI) * open))
	for i in range(12, -1, -1):
		var t := i / 12.0
		up.append(c + Vector2(-14 + 28 * t, sin(t * PI) * open))
	w.draw_colored_polygon(up, Color(0.85, 0.78, 0.64))
	w.draw_circle(c, minf(5.0, open - 0.5), Color(0.55, 0.1, 0.06))
	w.draw_circle(c, 2.2, Color.BLACK)
	w.tip(Rect2(c - Vector2(31, 31), Vector2(62, 62)), "They have noticed", "You have broken a rule of the village. Break too many and you will spend the night outside.", "", "Dunmarrow")


# ---------------- quests ----------------
## The breadcrumb of the quest being followed, top right.
func draw_hint(a: float) -> void:
	var q := Quests.tracked(w.state)
	if q.is_empty() or a <= 0.0:
		return
	var col: Color = Quests.COLOURS[q["kind"]]
	var r := UI.text(w, q["title"], "fell", 27, UI.with_a(UI.BONE, int(a * 245)), Vector2(1872, 40), "tr", 0, true)
	UI.diamond(w, Vector2(r.position.x - 18, r.get_center().y + 2), 8, Color(col, a))
	var y := 78.0
	for l in UI.wrap_text(Quests.hint(q, w.state["flags"]), "fell_i", 22, 440):
		UI.text(w, l, "fell_i", 22, UI.with_a(Color8(214, 202, 180), int(a * 235)), Vector2(1872, y), "tr", 0, true)
		y += 28


func draw_news() -> void:
	if news.is_empty() or news_t <= 0.0:
		return
	var a := clampf(minf(news_t * 2.5, (NEWS_T - news_t) * 1.6), 0.0, 1.0)
	var q: Dictionary = news[0][1]
	var col: Color = Quests.COLOURS[q["kind"]]
	var y := 132.0
	var wide := maxf(300.0, UI.text_width(q["title"], "black", 46) / 2.0 + 90.0)
	for s in [[960 - wide, 960.0, 0.0, 0.55], [960.0, 960 + wide, 0.55, 0.0]]:
		w.draw_polygon(PackedVector2Array([Vector2(s[0], y - 12), Vector2(s[1], y - 12), Vector2(s[1], y + 96), Vector2(s[0], y + 96)]), PackedColorArray([Color(0, 0, 0, s[2] * a), Color(0, 0, 0, s[3] * a), Color(0, 0, 0, s[3] * a), Color(0, 0, 0, s[2] * a)]))
	UI.text(w, String(news[0][0]).to_upper(), "serif", 18, Color(col, a), Vector2(960, y), "tc", 5)
	UI.text(w, q["title"], "black", 46, UI.with_a(UI.BONE, int(a * 255)), Vector2(960, y + 20), "tc", 0, true)
	UI.hline(w, 960 - wide * 0.7, 960, y + 86, Color(col, 0.7 * a), "left")
	UI.hline(w, 960, 960 + wide * 0.7, y + 86, Color(col, 0.7 * a), "right")
