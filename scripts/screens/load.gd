extends SubScreen
## Load Game: your saves first, then sample slots.

const SAMPLE_SAVES := [
	{"name": "The Weeping Spire", "path": "Strenuous", "progress": 44, "kind": "Auto Save", "date": "2026-11-30T21:14:00", "tint": "crimson", "sample": true},
	{"name": "Ossuary of Hollow Kings", "path": "Merciless", "progress": 81, "kind": "Manual Save", "date": "2026-10-02T02:51:00", "tint": "amber", "sample": true},
	{"name": "Drowned Chapel of Saint Vire", "path": "Wayfarer", "progress": 17, "kind": "Auto Save", "date": "2026-09-07T15:32:00", "tint": "verdant", "sample": true},
]
const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

var sel = 0
var first = 0  # the list scrolls when there are more than five
var toast = 0.0
var saves = []
var pics := {}  # place -> its picture


func enter(_p: Dictionary) -> void:
	saves = Game.saves.duplicate()
	saves.append_array(SAMPLE_SAVES)
	sel = 0


func leave() -> void:
	pics.clear()


func wheel(dy: float) -> void:
	first = clampi(first - int(signf(dy)), 0, maxi(0, saves.size() - 5))
	sel = clampi(sel, first, first + 4)


func update(dt: float) -> void:
	if toast > 0:
		toast = maxf(0.0, toast - dt)
		queue_redraw()


func load_slot(i: int) -> void:
	var sv: Dictionary = saves[i]
	if sv.get("sample", false):
		toast = 2.0
	else:
		Game.resume(sv)


static func fmt_date(iso: String) -> Array:
	var d = Time.get_datetime_dict_from_datetime_string(iso, false)
	var h: int = d["hour"]
	var ap = "AM" if h < 12 else "PM"
	var h12 = h % 12
	if h12 == 0:
		h12 = 12
	return ["%s %02d, %d" % [MONTHS[d["month"] - 1], d["day"], d["year"]], "%02d:%02d %s" % [h12, d["minute"], ap]]


## Which place to show for a save; the samples borrow one.
static func _place(sv: Dictionary, i: int) -> String:
	return ["den", "night", "wood"][i % 3] if sv.get("sample", false) else Chapters.of_save(sv)


## The place, cut to a strip and fading out to the left, under the words.
func _picture(r: Rect2, id: String) -> void:
	if not pics.has(id):
		pics[id] = Chapters.picture(id)
	var t: Texture2D = pics[id]
	var tall := r.size.y / r.size.x * 0.5
	var none := Color(1, 1, 1, 0)
	draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), PackedColorArray([none, Color.WHITE, Color.WHITE, none]),
		PackedVector2Array([Vector2(0.3, 0.62 - tall), Vector2(0.86, 0.62 - tall), Vector2(0.86, 0.62 + tall), Vector2(0.3, 0.62 + tall)]), t)


func draw_screen() -> void:
	UI.title_bar(self, "Load Game")
	var x = 510.0
	var y0 = 190.0
	var w = 900.0
	var h = 148.0
	first = clampi(first, maxi(0, sel - 4), sel)
	for i in range(first, mini(first + 5, saves.size())):
		var sv: Dictionary = saves[i]
		var r = Rect2(x, y0 + (i - first) * (h + 24), w, h)
		if btn(r, load_slot.bind(i)):
			sel = i
		var active = i == sel
		draw_rect(r, UI.rgba(10, 7, 8, 200 if active else 160))
		_picture(Rect2(r.end.x - 330, r.position.y + 4, 326, h - 8), _place(sv, i))
		UI.frame(self, r, active, Color(0, 0, 0, 0), 32)
		if not active:
			draw_rect(r, UI.rgba(0, 0, 0, 70))
		var c = UI.BONE if active else UI.BONE_DIM
		UI.text(self, sv["name"], "fell_i", 38, c, Vector2(r.position.x + 30, r.position.y + 14))
		UI.hline(self, r.position.x + 30, r.position.x + 560, r.position.y + 62, UI.rgba(236, 228, 214, 60), "right")
		var extra = (" · %s" % sv["hero"]) if sv.has("hero") else ""
		UI.text(self, "%s %d%%%s" % [sv["path"], int(sv["progress"]), extra], "serif", 22, UI.BONE_DIM, Vector2(r.position.x + 30, r.position.y + 68))
		var dt = fmt_date(sv["date"])
		var xx = r.position.x + 30
		for mtxt in [sv["kind"], dt[0], dt[1]]:
			var rr = UI.text(self, mtxt, "serif", 22, UI.BONE_DIM, Vector2(xx, r.position.y + 106))
			xx = rr.end.x + 26
		if sv.get("sample", false):
			UI.text(self, "SAMPLE", "serif", 14, UI.BONE_FAINT, Vector2(r.end.x - 14, r.end.y - 8), "br", 3)
	if toast > 0:
		var tr = Rect2(960 - 280, 960 - 26, 560, 52)
		UI.frame(self, tr, true, UI.rgba(18, 13, 14, 245), 0)
		UI.text(self, "Sample save: the campaign is not built yet.", "fell", 23, UI.BONE, tr.get_center(), "c")
	UI.kbd_hints(self, [["Esc", "Back"], ["Enter", "Load"]])


func key(e: InputEventKey) -> void:
	var n = saves.size()
	match e.keycode:
		KEY_DOWN:
			sel = (sel + 1) % n
		KEY_UP:
			sel = (sel - 1 + n) % n
		KEY_ENTER, KEY_KP_ENTER:
			load_slot(sel)
		KEY_ESCAPE, KEY_BACKSPACE:
			Game.go("main")
