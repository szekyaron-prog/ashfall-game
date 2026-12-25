class_name LootMenu
extends RefCounted
## The list of what lies in a body or a box, over the world: take one thing, take everything, or leave
## it. What stays behind is still there next time.

signal closed

const AT := Rect2(1090, 200, 640, 660)
const ROW := 78.0
const SHOWN := 6

var w: WildScreen
var id := ""
var info := {}
var pick := 0
var top := 0                  # first row in sight
var took := {}
var t := 0.0
var went := []                # rows on their way out: [thing, how many, y, seconds]
var _over := -1


func _init(screen: WildScreen, what: String) -> void:
	w = screen
	id = what
	info = Loot.info(id)
	Loot.left(w.state, id, w.run_id)
	Sfx.play({"box": "step_wood3", "beast": "rope_cut", "sack": "step_leaf2"}.get(info["kind"], "step_leaf1"), -8.0, 0.75)


func rows() -> Array:
	return Loot.rows(w.state, id)


func update(dt: float) -> void:
	t += dt
	for g in went:
		g[3] += dt
	went = went.filter(func(g): return g[3] < 0.35)
	if rows().is_empty() and went.is_empty():
		close()


func close() -> void:
	if w.panel == self:
		w.panel = null
		closed.emit()


func take(i: int) -> void:
	var all := rows()
	if i < 0 or i >= all.size():
		return
	var n := Loot.take(w.state, id, all[i][0])
	if n == 0:
		w.note("You can't carry more of these")
		Sfx.play("fail", -18.0)
		return
	took[all[i][0]] = int(took.get(all[i][0], 0)) + n
	went.append([all[i][0], n, _y(i), 0.0])
	Sfx.play("chain" if all[i][0] in ["coin", "brass_key"] else "pickup", -10.0, 1.5 if all[i][0] == "coin" else randf_range(0.9, 1.1))
	pick = clampi(pick, 0, maxi(0, rows().size() - 1))
	_keep()


func take_all() -> void:
	var i := 0
	while i < rows().size():
		var before := rows().size()
		take(i)
		if rows().size() == before:   # no room for this one
			i += 1


func _keep() -> void:
	top = clampi(top, maxi(0, pick - SHOWN + 1), pick)
	top = clampi(top, 0, maxi(0, rows().size() - SHOWN))


# ---------------- input ----------------
func key(e: InputEventKey) -> void:
	if t < 0.15:
		return
	match e.physical_keycode if e.physical_keycode != 0 else e.keycode:
		KEY_E, KEY_ENTER, KEY_KP_ENTER: take(pick)
		KEY_R, KEY_SPACE: take_all()
		KEY_TAB, KEY_Q: close()
		KEY_UP, KEY_W: _step(-1)
		KEY_DOWN, KEY_S: _step(1)


func _step(d: int) -> void:
	pick = clampi(pick + d, 0, maxi(0, rows().size() - 1))
	_keep()


func wheel(dy: float) -> void:
	_step(-1 if dy > 0.0 else 1)


func press(_p: Vector2, button: int) -> void:
	if button == MOUSE_BUTTON_RIGHT:
		close()


# ---------------- drawing ----------------
func _y(i: int) -> float:
	return AT.position.y + 122 + (i - top) * ROW


func draw() -> void:
	var a := ease(minf(1.0, t * 5.0), 0.4)
	var off := Color(0, 0, 0, 0)
	var dim := Color(0, 0, 0, 0.8 * a)
	w.draw_polygon(PackedVector2Array([Vector2(260, 0), Vector2(640, 0), Vector2(640, 1080), Vector2(260, 1080)]), PackedColorArray([off, dim, dim, off]))
	w.draw_rect(Rect2(640, 0, 1280, 1080), dim)
	if a < 0.5:
		return
	var all := rows()
	UI.text(w, info["name"], "black", 52, UI.BONE, AT.position, "tl", 0, true)
	var theft: bool = info.has("theft")
	UI.text(w, "This belongs to %s" % info["owner"] if theft else {"body": "On the body", "box": "Inside", "sack": "Among the things", "beast": "What can be used"}[info["kind"]], "fell_i", 24, WorldScreen.FEAR_RED.lightened(0.25) if theft else UI.GOLD, AT.position + Vector2(4, 64))
	UI.hline(w, AT.position.x, AT.end.x, AT.position.y + 106, UI.with_a(WorldScreen.FEAR_RED if theft else UI.GOLD, 150), "right")
	for i in range(top, mini(all.size(), top + SHOWN)):
		var r := Rect2(AT.position.x, _y(i), AT.size.x, ROW - 6)
		if w.btn(r, take.bind(i)) and _over != i:   # the mouse only chooses when it moves to another row
			pick = i
			_over = i
		_row(r, all[i][0], all[i][1], i == pick, 1.0)
	if not all.is_empty() and not Rect2(AT.position.x, AT.position.y, AT.size.x, AT.size.y).has_point(w.mouse):
		_over = -1
	for g in went:
		var k: float = g[3] / 0.35
		_row(Rect2(AT.position.x - 90.0 * k * k, g[2], AT.size.x, ROW - 6), g[0], g[1], false, 1.0 - k)
	if all.size() > SHOWN:
		var full := SHOWN * ROW
		w.draw_rect(Rect2(AT.end.x + 12, AT.position.y + 122 + full * top / all.size(), 3, full * SHOWN / all.size()), UI.with_a(UI.GOLD, 160))
	if not all.is_empty():
		_card(all[clampi(pick, 0, all.size() - 1)][0], Rect2(600, 330, 440, 420))
	var y := AT.position.y + 122 + mini(maxi(all.size(), 1), SHOWN) * ROW + 14
	var word := "Steal" if theft else "Take"
	var b := Rect2(AT.position.x, y, 230, 54)
	UI.button(w, b, word + " everything", w.btn(b, take_all), true, false, 25)
	var c := Rect2(AT.position.x + 246, y, 150, 54)
	UI.button(w, c, "Leave it", w.btn(c, close), true, false, 25)
	UI.kbd_hints(w, [["E", word], ["R", word + " everything"], ["Tab", "Leave it"]], 1040)


func _row(r: Rect2, thing: String, n: int, me: bool, a: float) -> void:
	var o := Items.info(thing)
	var rank: Color = Items.RANKS[int(o.get("rank", 1))]
	var z := Color(rank, 0.0)
	var c := Color(rank, (0.42 if me else 0.2) * a)
	w.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), PackedColorArray([c, z, z, c]))
	if me:
		UI.rect(w, UI.with_a(UI.GOLD, int(200 * a)), r, true, 1.5)
	var pic := w.art.get_icon(thing)
	if pic:
		w.draw_texture_rect(pic, Rect2(r.position + Vector2(5, 3), Vector2(66, 66)), false, Color(1, 1, 1, a))
	UI.text(w, o["name"] if n == 1 else "%s  × %d" % [o["name"], n], "fell", 28, UI.with_a(UI.BONE, int(255 * a)), Vector2(r.position.x + 84, r.position.y + 8))
	var what := Items.effect(thing)
	UI.text(w, what if what != "" else Book.kind_name(o), "fell_i", 20, UI.with_a(UI.BONE_DIM, int(255 * a)), Vector2(r.position.x + 84, r.position.y + 42))
	if int(o.get("value", 0)) > 0 and thing != "coin":
		w.book.draw_price(int(o["value"]) * n, Vector2(r.end.x - 14, r.get_center().y), a)


## The chosen thing in words, and what it would replace.
func _card(thing: String, r: Rect2) -> void:
	var o := Items.info(thing)
	var rank: Color = Items.RANKS[int(o.get("rank", 1))]
	var pic := w.art.get_icon(thing)
	if pic:
		w.draw_texture_rect(pic, Rect2(r.get_center().x - 120, r.position.y - 170, 240, 240), false)
	var y := r.position.y + 84
	y = UI.para(w, o["name"], "black", 36, UI.BONE, Vector2(r.position.x, y), r.size.x, 40)
	UI.hline(w, r.position.x, r.end.x, y + 6, Color(rank, 0.8), "right")
	y += 18
	if Items.effect(thing) != "":
		y = UI.para(w, Items.effect(thing), "serif_b", 23, Color8(226, 206, 168), Vector2(r.position.x, y), r.size.x, 28) + 4
	y = UI.para(w, o.get("text", ""), "fell_i", 24, UI.BODY, Vector2(r.position.x, y), r.size.x, 30)
	for l in w.book.about(thing):
		y = UI.para(w, l, "fell_i", 21, UI.GOLD, Vector2(r.position.x, y + 8), r.size.x, 26)
