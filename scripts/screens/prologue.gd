extends Screen
## Prologue placeholder: test your fate with the Duality Dice.

var hero = {}
var rolling = 0.0
var result = []
var trait_id = "agility"
var diff = 12
var dice = ["?", "?"]


func _init() -> void:
	super()
	dim = 0.5
	vignette = 0.95
	push = 1.0


func enter(p: Dictionary) -> void:
	hero = p.get("character", {})
	result = []
	dice = ["?", "?"]


func roll() -> void:
	rolling = 0.8
	result = []
	animated = true


func set_trait(t: String) -> void:
	trait_id = t


func set_diff(dd: int) -> void:
	diff = clampi(diff + dd, 5, 30)


func trait_mod(t: String) -> int:
	var v = hero.get("traits", {}).get(t)
	return int(v) if v != null else 0


func update(dt: float) -> void:
	if rolling > 0:
		rolling -= dt
		dice = [randi_range(1, 12), randi_range(1, 12)]
		if rolling <= 0:
			var h = randi_range(1, 12)
			var f = randi_range(1, 12)
			dice = [h, f]
			var mod = trait_mod(trait_id)
			result = [h, f, mod, h + f + mod]
			animated = false
			queue_redraw()


func draw_screen() -> void:
	var d = Game.data
	UI.title_bar(self, "Prologue")
	var P = Rect2(460, 170, 1000, 780)
	UI.frame(self, P, true, UI.rgba(14, 10, 11, 230), 34)
	var a = Game.by_id(d["ANCESTRIES"], hero.get("ancestry", "human"))
	var k = Game.by_id(d["CLASSES"], hero.get("cls"))
	var intro = "%s, %s %s, stands at the foot of the Last Vigil as the blood moon rises." % [hero.get("name", "Wanderer"), String(a["name"]).to_lower(), String(k["name"]).to_lower() if k else "wanderer"]
	var y = P.position.y + 40
	for line in UI.wrap_text(intro, "fell_i", 32, 880):
		UI.text(self, line, "fell_i", 32, UI.BONE, Vector2(960, y), "tc")
		y += 42
	UI.text(self, "The campaign begins here once the story plan arrives. Until then, test your fate.", "serif_i", 22, UI.BONE_DIM, Vector2(960, y + 10), "tc")
	y += 70
	var tw = 150.0
	var x0 = 960 - (6 * tw + 5 * 8) / 2
	var i = 0
	for tr in d["TRAITS"]:
		var r = Rect2(x0 + i * (tw + 8), y, tw, 40)
		var hov = btn(r, set_trait.bind(tr["id"]))
		var on: bool = trait_id == tr["id"]
		if on:
			draw_rect(r, UI.BLOOD)
		UI.rect(self, UI.BLOOD_BRIGHT if on else UI.rgba(236, 228, 214, 150 if hov else 60), r, true)
		UI.text(self, "%s %s" % [tr["name"], UI.fmt(trait_mod(tr["id"]))], "serif", 19, UI.BONE, r.get_center(), "c")
		tip(r, tr["name"], tr["desc"], tr["verbs"], "Trait")
		i += 1
	y += 80
	var specs = [[Color8(217, 179, 90), Color8(26, 18, 6), "Hope Die", "A d12. If it rolls higher than the Fear Die, the roll is made with Hope and you gain a Hope."],
		[Color8(122, 42, 144), Color8(240, 224, 255), "Fear Die", "A d12. If it rolls higher than the Hope Die, the roll is made with Fear and the GM gains a Fear."]]
	for j in 2:
		var sp: Array = specs[j]
		var cc = Vector2(960 + (j * 2 - 1) * 70, y + 55)
		var jit = randf_range(-4, 4) * 0.03 if rolling > 0 else 0.0
		var pts = PackedVector2Array()
		for q in 6:
			var ang = PI / 3 * q + PI / 6 + jit
			pts.append(cc + Vector2(cos(ang), sin(ang)) * 56)
		draw_colored_polygon(pts, sp[0])
		UI.poly_outline(self, pts, CharacterModel.dim(sp[0], 0.6), 3.0)
		UI.text(self, str(dice[j]), "serif_b", 44, sp[1], cc, "c")
		tip(Rect2(cc.x - 56, cc.y - 56, 112, 112), sp[2], sp[3], "", "Duality Dice")
	y += 140
	UI.text(self, "Difficulty", "serif", 22, UI.BONE_DIM, Vector2(900, y + 18), "mr")
	for dd in [[-1, 920.0], [1, 1010.0]]:
		var br = Rect2(dd[1], y, 36, 36)
		UI.button(self, br, "-" if dd[0] < 0 else "+", btn(br, set_diff.bind(dd[0])), true, false, 22)
	UI.text(self, str(diff), "serif_b", 26, UI.BONE, Vector2(983, y + 18), "c")
	y += 60
	var rb = Rect2(810, y, 300, 56)
	UI.button(self, rb, "Roll the Duality Dice", btn(rb, roll))
	gloss(rb, "duality", "Rule")
	y += 80
	if not result.is_empty():
		var h: int = result[0]
		var f: int = result[1]
		var mod: int = result[2]
		var tot: int = result[3]
		UI.text(self, "%d + %d %s %d = %d  vs  %d" % [h, f, "+" if mod >= 0 else "−", absi(mod), tot, diff], "serif", 28, UI.BONE, Vector2(960, y), "tc")
		if h == f:
			UI.text(self, "Critical Success! You gain a Hope and clear a Stress.", "fell", 30, UI.GOLD, Vector2(960, y + 40), "tc")
		else:
			var ok = tot >= diff
			UI.text(self, "%s %s" % ["Success" if ok else "Failure", "with Hope" if h > f else "with Fear"], "fell", 32, Color8(154, 208, 138) if ok else UI.BLOOD_BRIGHT, Vector2(960, y + 40), "tc")
	var kb = Rect2(650, P.end.y - 80, 300, 52)
	UI.button(self, kb, "Enter the Hall of Embers", btn(kb, Game.go.bind("keep", {"character": hero})), true, true, 21)
	tip(kb, "Hall of Embers", "Walk your hero through the castle hall: click to move, double click to run.", "", "Testing grounds")
	var bb = Rect2(970, P.end.y - 80, 300, 52)
	UI.button(self, bb, "Return to Main Menu", btn(bb, Game.go.bind("main", {})), true, false, 21)


func key(e: InputEventKey) -> void:
	match e.keycode:
		KEY_ESCAPE:
			Game.go("main")
		KEY_ENTER, KEY_SPACE:
			roll()
