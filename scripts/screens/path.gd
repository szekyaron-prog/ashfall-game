extends SubScreen
## Choose your Path: three arched difficulty cards with skulls.

const PATHS := [
	["Wayfarer", "For the tale, not the toll", 0, "Adversaries hit softer and the GM spends Fear sparingly. Death moves offer a second chance. Best if you are here for the story."],
	["Strenuous", "You will fall often, but fairly", 1, "Daggerheart as written. Adversaries use their full stat blocks and the GM spends Fear as the rules intend."],
	["Merciless", "The dice have no mercy", 2, "Adversaries gain +1 to attack and the GM gains an extra Fear each rest. Death is permanent: one save slot, no reloading."],
]
var sel := 1


func choose(i: int) -> void:
	Game.go("create", {"path": PATHS[i][0], "fresh": true})


static func arch(r: Rect2, inset: float) -> PackedVector2Array:
	var cw := r.size.x - inset * 2
	var c := Vector2(r.position.x + r.size.x / 2, r.position.y + r.size.x / 2)
	var pts := PackedVector2Array()
	pts.append(Vector2(r.position.x + inset, r.end.y - inset))
	for k in 33:
		var a := PI + PI * k / 32.0
		pts.append(c + Vector2(cos(a), sin(a)) * (cw / 2))
	pts.append(Vector2(r.end.x - inset, r.end.y - inset))
	return pts


func draw_screen() -> void:
	UI.title_bar(self, "Choose your Path")
	var cw := 390.0
	var ch := 660.0
	var gap := 60.0
	var x0 := 960 - (3 * cw + 2 * gap) / 2
	for i in 3:
		var p: Array = PATHS[i]
		var r := Rect2(x0 + i * (cw + gap), 190, cw, ch)
		if btn(r, choose.bind(i)):
			sel = i
		var act := i == sel
		if act:
			r.position.y -= 8
		tip(r, p[0], p[3], "Difficulty", "Path")
		var k := 1.0 if act else 0.58
		var outer := arch(r, 0)
		draw_colored_polygon(outer, Color(12 / 255.0, 8 / 255.0, 8 / 255.0, 0.98))
		# inner red glow
		var gc := Vector2(r.get_center().x, r.position.y + ch * 0.33)
		for g in range(14, 0, -1):
			draw_circle(gc, g * 14, Color((40 + g * 2) / 255.0 * k, 14 / 255.0 * k, 14 / 255.0 * k, 16 / 255.0))
		var edge := UI.BONE if act else UI.BONE_FAINT
		var o2 := outer.duplicate()
		o2.append(outer[0])
		draw_polyline(o2, edge, 2.0, true)
		var inner := arch(r, 14)
		inner.append(inner[0])
		draw_polyline(inner, UI.with_a(edge, 90), 1.0, true)
		var sz := 300 if act else 290
		var sk := Art.svg_texture(Art.skull(p[2]), sz, int(sz * 250 / 224.0))
		UI.tex(self, sk, Vector2(r.get_center().x - sz / 2.0, r.position.y + 70), false, false, Color(k, k, k) if not act else Color.WHITE)
		UI.text(self, p[0], "fell_i", 52, UI.BONE * Color(k, k, k), Vector2(r.get_center().x, r.end.y - 190), "tc")
		UI.text(self, p[1], "serif", 23, UI.BONE_DIM * Color(k, k, k), Vector2(r.get_center().x, r.end.y - 126), "tc")
	UI.kbd_hints(self, [["Esc", "Back"], ["Left Right", "Choose"], ["Enter", "Confirm"]])


func key(e: InputEventKey) -> void:
	match e.keycode:
		KEY_RIGHT:
			sel = (sel + 1) % 3
		KEY_LEFT:
			sel = (sel + 2) % 3
		KEY_ENTER, KEY_KP_ENTER:
			choose(sel)
		KEY_ESCAPE, KEY_BACKSPACE:
			Game.go("main")
