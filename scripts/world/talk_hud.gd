class_name TalkHud
## What a conversation looks like on screen: "Name: line" low in the picture, and when it is the
## player's turn a dark band with the last line on top and the numbered answers under it. Spoken answers
## are upright, deeds are in italics, answers that ask for a roll are gold with the trait in front.
## H opens everything said so far.

const BAND := Rect2(400, 0, 1120, 978)    # x, width and lower edge of the band
const LEFT := 470.0
const ROW := 42.0
const GOLD_TEXT := Color8(226, 186, 104)
const KEEP := 200

var w: WorldScreen
var log := []                # [who, text]: everything said here
var sel := -1                # the answer under the mouse or the arrow keys
var reading := false         # the history is open
var top := 760.0             # upper edge of the band
var _last := {}              # {who, text, at}: the line the answers belong to
var _mouse := Vector2.ZERO
var _signs := []             # [text, good, since]: who liked what the player did
var _back := 0.0             # how far the history is scrolled up


func _init(screen: WorldScreen) -> void:
	w = screen


func heard(who: String, text: String) -> void:
	log.append([who, text])
	if log.size() > KEEP:
		log.pop_front()
	_last = {"who": who, "text": text, "at": 0.0}


## Someone who walks along liked or disliked that: "Ilka approves", up at the left for a few seconds.
func approve(who: String, amount: int) -> void:
	if amount != 0:
		_signs.append(["%s %s%s" % [who, "greatly " if absi(amount) > 1 else "", "approves" if amount > 0 else "disapproves"], amount > 0, w.time])


func draw_signs() -> void:
	_signs = _signs.filter(func(x): return w.time - x[2] < 5.0)
	var y := 168.0
	for x in _signs:
		var t: float = w.time - x[2]
		var a := clampf(minf(t * 3.0, 5.0 - t), 0.0, 1.0)
		var wide := UI.text_width(x[0], "fell", 29) + 96.0
		_band(Rect2(20, y, wide, 46), 0.62 * a, 16.0)
		UI.diamond(w, Vector2(50, y + 23), 9, UI.with_a(UI.GOLD if x[1] else UI.BLOOD_BRIGHT, int(255 * a)), true, 2.0)
		UI.text(w, x[0], "fell", 29, UI.with_a(UI.BONE, int(250 * a)), Vector2(76, y + 23), "ml", 0, true)
		y += 54.0


func open() -> void:
	sel = -1
	reading = false
	_mouse = w.mouse
	# only a line that has just been said is an answer away
	if not _last.is_empty() and w.sub_text == "" and w.sub_t > w.sub_len + 2.5:
		_last = {}


## Is this something the player does, not says?
static func is_deed(s: String) -> bool:
	return s.begins_with("[") or (s.ends_with(".") and Acting.deed(s) != "" and not s.begins_with("\"") and _orders(s))


## "Sit in the mud.", "Knock three times." and not "I pulled one out."
static func _orders(s: String) -> bool:
	return s.split(" ")[0].trim_suffix(".").trim_suffix(",").to_lower() in ["eat", "put", "take", "reach", "hold", "sit", "hammer", "pull", "look", "hum", "knock", "pay", "give", "drink", "tip", "draw"]


const LEAVING := ["Leave", "Walk", "Step", "Not", "Stay.", "Sleep."]


static func shown(s: String) -> String:
	return s.trim_prefix("[").trim_suffix("]").trim_prefix("\"").trim_suffix("\"") if s.count("\"") != 1 else s


# ---------------- keys ----------------
func key(code: int) -> bool:
	if reading:
		match code:
			KEY_UP, KEY_PAGEUP:
				_back += 120.0
			KEY_DOWN, KEY_PAGEDOWN:
				_back -= 120.0
			KEY_H, KEY_ESCAPE, KEY_SPACE, KEY_ENTER:
				reading = false
		return true
	if w.picks.is_empty():
		return false
	match code:
		KEY_H:
			reading = true
			_back = 0.0
		KEY_UP:
			sel = posmod(sel - 1, w.picks.size()) if sel >= 0 else w.picks.size() - 1
		KEY_DOWN:
			sel = (sel + 1) % w.picks.size()
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E:
			if sel >= 0 and w.picks_t > 0.3:
				w.picked = sel
		_:
			return false
	return true


func wheel(dy: float) -> bool:
	if reading:
		_back += dy * 80.0
	return reading


# ---------------- drawing ----------------
func _name_line(who: String, text: String) -> String:
	return "%s: %s" % [who, text] if who != "" else text


## A line while it is spoken.
func draw_line(a: float) -> void:
	var font := "fell_i" if w.sub_who == "" else "fell"
	var ls := UI.wrap_text(_name_line(w.sub_who if w.sub_who != "" else WorldScreen.NARRATOR, w.sub_text), font, 31, 1180)
	var h := ls.size() * 40.0
	var y := (964.0 if w.cutscene else 948.0) - h
	_band(Rect2(300, y - 16, 1320, h + 30), 0.42 * a, 300.0)
	for l in ls:
		UI.text(w, l, font, 31, UI.with_a(UI.BONE, int(a * 255)), Vector2(960, y), "tc", 0, true)
		y += 40.0
	if w.talking:
		_hints([["Space", "Next"]], a)


func draw_picks() -> void:
	if reading:
		_draw_history()
		return
	var rows := []           # [option, first line?, text]
	for i in w.picks.size():
		var tag := _tag(i)
		var ls := UI.wrap_text(tag + shown(w.picks[i]), _font(i), 29, BAND.size.x - 170.0)
		for k in ls.size():
			rows.append([i, k == 0, ls[k]])
	var said := []
	if not _last.is_empty():
		said = UI.wrap_text(_name_line(_last["who"], _last["text"]), "fell_i" if _last["who"] == WorldScreen.NARRATOR else "fell", 29, BAND.size.x - 120.0)
	var h := rows.size() * ROW + 34.0 + (said.size() * 37.0 + 24.0 if not said.is_empty() else 0.0)
	var a := clampf(w.picks_t * 3.5, 0.0, 1.0)
	top = BAND.size.y - h
	_band(Rect2(BAND.position.x, top, BAND.size.x, h), 0.74 * a, 60.0)
	var y := top + 16.0
	for l in said:
		UI.text(w, l, "fell_i" if _last["who"] == WorldScreen.NARRATOR else "fell", 29, UI.with_a(UI.BONE, int(a * 245)), Vector2(960, y), "tc", 0, true)
		y += 37.0
	if not said.is_empty():
		y += 24.0
	if w.mouse.distance_to(_mouse) > 2.0:   # the mouse takes over from the keys once it moves
		_mouse = w.mouse
		sel = -1
		var yy := y
		for r in rows:
			if Rect2(BAND.position.x + 30, yy, BAND.size.x - 60, ROW).has_point(_mouse):
				sel = r[0]
			yy += ROW
	var ready := w.picks_t > 0.3
	for r in rows:
		var i: int = r[0]
		var on := i == sel
		var box := Rect2(BAND.position.x + 30, y, BAND.size.x - 60, ROW)
		w.btn(box, func(): w.picked = i, ready)
		if on:
			_band(box, 0.0, 120.0, Color(0.5, 0.36, 0.2, 0.34 * a))
		var col := GOLD_TEXT if _tag(i) != "" else UI.BONE
		col = UI.with_a(col.lightened(0.25) if on else col, int(a * (255 if on else 222)))
		if r[1]:
			UI.text(w, "%d." % (i + 1), "fell", 29, col, Vector2(LEFT, y + 2), "tl", 0, true)
		UI.text(w, r[2], _font(i), 29, col, Vector2(LEFT + 42, y + 2), "tl", 0, true)
		y += ROW
	_hints([["1-%d" % w.picks.size() if w.picks.size() > 1 else "1", "Select"], ["H", "Dialogue History"]], a)
	_draw_you(a)


func _tag(i: int) -> String:
	return "[%s] " % String(w.pick_tags[i]).to_upper() if i < w.pick_tags.size() and w.pick_tags[i] != "" else ""


func _font(i: int) -> String:
	var s: String = w.picks[i]
	return "fell_i" if is_deed(s) or LEAVING.any(func(x): return s.begins_with(x) and not s.begins_with("\"")) else "fell"


## The player's portrait and Hit Points, down in the corner.
func _draw_you(a: float) -> void:
	var ws := w as WildScreen
	if ws == null or ws.faces == null or not w.talking:
		return
	var r := Rect2(22, 948, 92, 112)
	w.draw_rect(r.grow(3), Color(0, 0, 0, 0.8 * a))
	var pic := ws.faces.of(ws, "you")
	if pic:
		w.draw_texture_rect_region(pic, Rect2(r.position, Vector2(92, 92)), Rect2(Vector2(16, 6), pic.get_size() - Vector2(32, 32)), Color(1, 1, 1, a))
	UI.rect(w, UI.with_a(UI.GOLD, int(150 * a)), r, true)
	w.draw_rect(Rect2(r.position + Vector2(0, 88), Vector2(92, 24)), Color(0, 0, 0, 0.7 * a))
	UI.text(w, "%d/%d" % [int(ws.state["hp"]), int(ws.stats["hp"])], "serif_b", 20, UI.with_a(UI.BONE, int(a * 255)), Vector2(r.get_center().x, r.position.y + 100), "c", 0, true)


## What the keys do, in a row under the band.
func _hints(items: Array, a: float) -> void:
	var gap := 46.0
	var wide := -gap
	for it in items:
		wide += UI.text_width(it[0], "serif_b", 20) + 26.0 + UI.text_width(it[1], "fell", 25) + gap
	var x := 960.0 - wide / 2.0
	for it in items:
		var kw := UI.text_width(it[0], "serif_b", 20) + 16.0
		var r := Rect2(x, 1009, kw, 28)
		w.draw_rect(r, Color(0, 0, 0, 0.6 * a))
		UI.rect(w, UI.with_a(UI.BONE, int(150 * a)), r, true)
		UI.text(w, it[0], "serif_b", 20, UI.with_a(UI.BONE, int(235 * a)), r.get_center(), "c")
		var words := UI.text(w, it[1], "fell", 25, UI.with_a(UI.BONE, int(225 * a)), Vector2(r.end.x + 10, 1023), "ml", 0, true)
		if it[0] == "H":
			w.btn(r.merge(words), key.bind(KEY_H))
		x = r.end.x + 10.0 + UI.text_width(it[1], "fell", 25) + gap


## A dark band that fades out at both ends.
func _band(r: Rect2, a: float, soft: float, c := Color(0.02, 0.015, 0.015)) -> void:
	var on := Color(c.r, c.g, c.b, a if a > 0.0 else c.a)
	var off := Color(c.r, c.g, c.b, 0.0)
	var l := r.position
	var e := r.end
	w.draw_polygon(PackedVector2Array([l, Vector2(l.x + soft, l.y), Vector2(l.x + soft, e.y), Vector2(l.x, e.y)]), PackedColorArray([off, on, on, off]))
	w.draw_rect(Rect2(l.x + soft, l.y, r.size.x - soft * 2.0, r.size.y), on)
	w.draw_polygon(PackedVector2Array([Vector2(e.x - soft, l.y), Vector2(e.x, l.y), e, Vector2(e.x - soft, e.y)]), PackedColorArray([on, off, off, on]))


func _draw_history() -> void:
	w.buttons.clear()
	w.draw_rect(Rect2(0, 0, 1920, 1080), Color(0, 0, 0, 0.72))
	var rows := []
	for l in log:
		var narr: bool = l[0] == WorldScreen.NARRATOR
		var ls := UI.wrap_text(_name_line(l[0], l[1]), "fell_i" if narr else "fell", 27, 1060)
		for k in ls.size():
			rows.append([ls[k], narr, k == ls.size() - 1])
	var tall := 0.0
	for r in rows:
		tall += 48.0 if r[2] else 34.0
	var area := Rect2(430, 170, 1060, 770)
	_back = clampf(_back, 0.0, maxf(0.0, tall - area.size.y))
	var y := area.end.y - tall + _back if tall > area.size.y else area.position.y
	for r in rows:
		if y >= area.position.y - 4.0 and y < area.end.y - 20.0:
			UI.text(w, r[0], "fell_i" if r[1] else "fell", 27, UI.BONE_DIM if r[1] else UI.BONE, Vector2(area.position.x, y), "tl", 0, true)
		y += 48.0 if r[2] else 34.0
	UI.text(w, "Dialogue History", "black", 54, UI.BONE, Vector2(960, 74), "tc")
	_hints([["H", "Close"]], 1.0)
