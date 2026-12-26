class_name Portraits
extends RefCounted
## Faces in square iron frames with their Hit Points across the foot, wherever they are shown: down the left
## edge for the party, in the turn order of a fight, in the book and by the fire.

const ICONS := "res://assets/ui/fight/%s.svg"
const IRON := Color(0.16, 0.13, 0.115)
const BLOOD := Color(0.83, 0.16, 0.1)
const AT := Vector2(26, 232)     # where the party's stack begins
const CARD := Vector2(82, 98)
const STEP := 122.0
const STATES := {        # what is wrong with somebody: icon, colour, name, words
	"vulnerable": ["shove", Color8(230, 190, 90), "Vulnerable", "Everyone has advantage against them."],
	"restrained": ["thorn", Color8(110, 170, 70), "Held fast", "They cannot walk."],
	"dazed": ["whirl", Color8(150, 100, 190), "Dazed", "They lose their next turn."],
	"spellbound": ["words", Color8(230, 110, 140), "Spellbound", "They see only the one who did this, and strike badly."]}

static var _pics := {}

var w: WildScreen


func _init(screen: WildScreen) -> void:
	w = screen


static func icon(k: String) -> Texture2D:
	if not _pics.has(k):
		_pics[k] = load(ICONS % k) if ResourceLoader.exists(ICONS % k) else null
	return _pics[k]


## A face in its frame. o: col (the frame), lit, dim, foe, name (its first letter stands in while there is no picture)
func card(r: Rect2, pic: Texture2D, o: Dictionary = {}) -> void:
	var col: Color = o.get("col", UI.GOLD)
	var lit: bool = o.get("lit", false)
	var foe: bool = o.get("foe", false)
	w.draw_rect(r.grow(7), Color(0, 0, 0, 0.35))
	w.draw_rect(r.grow(5), Color(0.02, 0.014, 0.014, 0.96))
	# iron, lighter where the light falls
	var g := r.grow(4)
	w.draw_polygon(PackedVector2Array([g.position, Vector2(g.end.x, g.position.y), g.end, Vector2(g.position.x, g.end.y)]), PackedColorArray([IRON.lightened(0.16), IRON, IRON.darkened(0.5), IRON.darkened(0.25)]))
	var a := Color(0.2, 0.045, 0.035) if foe else Color(0.15, 0.125, 0.1)
	var b := a.darkened(0.75)
	w.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), PackedColorArray([a, a, b, b]))
	if pic:
		var want := r.size.x / r.size.y
		var sz := pic.get_size()
		var src := Rect2(0, 0, sz.x, sz.x / want) if sz.x / want <= sz.y else Rect2((sz.x - sz.y * want) / 2, 0, sz.y * want, sz.y)
		src.position.y = (sz.y - src.size.y) / 2
		w.draw_texture_rect_region(pic, r, src, Color(0.33, 0.28, 0.28) if o.get("dim", false) else (Color.WHITE if lit else Color(0.86, 0.83, 0.82)))
	else:
		UI.text(w, String(o.get("name", "?")).trim_prefix("The ").left(1), "black", int(r.size.y * 0.5), UI.BONE_DIM, r.get_center(), "c")
	UI.rect(w, Color(0, 0, 0, 0.9), r, true, 1.5)
	UI.rect(w, Color(col, 1.0 if lit else 0.62), r.grow(2.5), true, 2.6 if lit else 1.6)
	for c in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
		var out: Vector2 = c + (c - r.get_center()).sign() * 3.0
		UI.diamond(w, out, 6.5 if lit else 5.0, Color(0.03, 0.02, 0.02))
		UI.diamond(w, out, 4.5 if lit else 3.0, col if lit else col.darkened(0.3))


## Hit Points across the foot of a card.
func bar(r: Rect2, hp: int, most: int, size: int = 19) -> void:
	var tall := size * 0.78
	var h := Rect2(r.position.x + 1, r.end.y - tall, r.size.x - 2, tall)
	w.draw_rect(h, Color(0.07, 0.012, 0.012, 0.95))
	w.hud._fill(Rect2(h.position, Vector2(h.size.x * clampf(float(hp) / maxf(1.0, most), 0.0, 1.0), h.size.y)), BLOOD, Color(0.4, 0.035, 0.03))
	w.draw_line(h.position, Vector2(h.end.x, h.position.y), Color(0, 0, 0, 0.85), 1.5)
	UI.text(w, str(hp) if hp > 0 else "Down", "serif_b", size if hp > 0 else size - 3, UI.BONE, h.get_center() - Vector2(0, 1), "c", 0, true)


## Small round marks in a column. all: [[icon, colour, name, words], ...]
func effects(at: Vector2, all: Array, down: int = 4) -> void:
	for i in all.size():
		var c := at + Vector2((i / down) * 30.0, (i % down) * 28.0)
		var e: Array = all[i]
		w.draw_circle(c, 13.5, Color(0, 0, 0, 0.75))
		w.draw_circle(c, 12.0, (e[1] as Color).darkened(0.78))
		var pic := icon(e[0])
		if pic:
			w.draw_texture_rect(pic, Rect2(c - Vector2(10, 10), Vector2(20, 20)), false)
		w.draw_arc(c, 12.0, 0, TAU, 24, e[1], 1.8, true)
		w.tip(Rect2(c - Vector2(13, 13), Vector2(26, 26)), e[2], e[3], "", "In effect")


## Hope and Stress, as small stones under a card.
func _pips(r: Rect2, state: Dictionary, stress: int) -> void:
	var y := r.end.y + 13
	for i in 6:
		UI.diamond(w, Vector2(r.position.x + 4 + i * 8.6, y), 4.6, Color(0, 0, 0, 0.8))
		UI.diamond(w, Vector2(r.position.x + 4 + i * 8.6, y), 3.4, Hud.HOPE_STONE if i < int(state["hope"]) else Color(0.2, 0.17, 0.13))
	for i in int(state["stress"]):
		w.draw_circle(Vector2(r.end.x - 3 - i * 7.0, y), 3.6, Color(0, 0, 0, 0.8))
		w.draw_circle(Vector2(r.end.x - 3 - i * 7.0, y), 2.6, Hud.STRESS_STONE if int(state["stress"]) < stress else BLOOD)


# ---------------- the party, down the left edge ----------------
## While walking about. Alone, the gauge says it all.
func party() -> void:
	var ids := Party.active(w.state)
	if ids.is_empty():
		return
	ids = ["you"] + ids
	for i in ids.size():
		var id: String = ids[i]
		var you := id == "you"
		var st: Dictionary = w.state if you else Party.record(w.state, id)
		var s: Dictionary = w.stats if you else Party.stats(w.state, id)
		var r := Rect2(AT + Vector2(0, i * STEP), CARD)
		var nm: String = w.hero_c.get("name", "") if you else Party.character(id)["name"]
		card(r, w.faces.of(w, id), {"lit": you, "name": nm})
		bar(r, int(st["hp"]), int(s["hp"]))
		_pips(r, st, int(s["stress"]))
		var more := []
		if you and Levels.waiting(w.hero_c, w.state):
			more.append(["hope", UI.GOLD, "A new level", "Press L to choose what you have learned."])
		var b: Dictionary = w.state.get("boons", {})
		if not b.is_empty():
			more.append(["strike", Color8(230, 170, 90), "Ready for them", "In the next fight: +%d to attack rolls, +%d damage, +%d Evasion." % [int(b.get("attack", 0)), int(b.get("damage", 0)), int(b.get("evasion", 0))]])
		if int(st["hp"]) * 3 <= int(s["hp"]):
			more.append(["mend", BLOOD, "Badly hurt", "Something to eat or drink helps, and so does a rest."])
		if int(st["stress"]) >= int(s["stress"]):
			more.append(["hush", Hud.STRESS_STONE, "At the end of their nerves", "No room for more Stress. A rest clears it."])
		effects(Vector2(r.end.x + 24, r.position.y + 11), more)
		w.tip(r, nm if nm != "" else "You", "%sHit Points %d / %d, Stress %d / %d, Hope %d, Armor Slots %d / %d" % ["" if you else Party.sheet(id)["title"] + "\n\n", int(st["hp"]), int(s["hp"]), int(st["stress"]), int(s["stress"]), int(st["hope"]), int(st["armor"]), int(s["score"])], "", "You" if you else "Companion")


# ---------------- who comes when ----------------
## A pointed link from one card to the next.
func point(c: Vector2, tall: float, col: Color) -> void:
	for q in [[1.0, Color(0.02, 0.014, 0.014, 0.95)], [0.66, col]]:
		var h: float = tall * q[0]
		var x: float = 7.0 * q[0]
		w.draw_colored_polygon(PackedVector2Array([c + Vector2(-x, -h), c + Vector2(x * 0.1, -h), c + Vector2(x * 1.3, 0), c + Vector2(x * 0.1, h), c + Vector2(-x, h), c + Vector2(x * 0.3, 0)]), q[1])


## A braid: these two act in the same turn, in whichever order one likes.
func braid(a: Vector2, b: Vector2, col: Color) -> void:
	for row in [-16.0, 0.0, 16.0]:
		var one := PackedVector2Array()
		var two := PackedVector2Array()
		for i in 13:
			var t := i / 12.0
			var p := a.lerp(b, t) + Vector2(0, row)
			one.append(p + Vector2(0, sin(t * TAU) * 5.0))
			two.append(p - Vector2(0, sin(t * TAU) * 5.0))
		for l in [one, two]:
			w.draw_polyline(l, Color(0.02, 0.014, 0.014, 0.95), 5.5, true)
		w.draw_polyline(one, col, 2.4, true)
		w.draw_polyline(two, col.darkened(0.3), 2.4, true)
