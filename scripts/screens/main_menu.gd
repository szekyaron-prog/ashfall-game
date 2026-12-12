extends Screen
## Main menu with the thorn vine and the selected item framed.

const ITEMS := [
	["New Game", "path", "Begin a new chronicle. Choose your path, then forge your hero."],
	["Load Game", "load", "Return to a chronicle already begun."],
	["Hall of Embers", "keep", "Walk your latest hero through the castle hall. A testing ground for movement, light and models."],
	["Credits", "credits", "Those who built this place."],
	["Options", "options", "Game, graphics, sound and controls."],
	["Quit", "", "Leave the Vigil. Your settings are kept."],
]
var sel = 0


func activate(i: int) -> void:
	var to: String = ITEMS[i][1]
	if to == "":
		Game.quit()
	else:
		Game.go(to)


func draw_screen() -> void:
	var x0 = 170.0
	var y0 = 330.0
	UI.tex(self, UI.ornament("thorn_vine", 34, 470, "#cfc6b6"), Vector2(x0 - 44, y0 - 30))
	for i in ITEMS.size():
		var quit_ = i == ITEMS.size() - 1
		var h = 60.0 if quit_ else 80.0
		var r = Rect2(x0, y0 + i * 98, 450, h)
		if btn(r, activate.bind(i)):
			sel = i
		var active = sel == i
		if active:
			UI.frame(self, r, true, UI.rgba(20, 14, 15, 238), 34)
			UI.circled_x(self, Vector2(r.end.x - 40, r.get_center().y), UI.BONE)
		else:
			UI.hline(self, r.position.x, r.end.x, r.end.y, UI.rgba(236, 228, 214, 34))
		var c = UI.BONE if active else (UI.BONE_FAINT if quit_ else UI.BONE_DIM)
		UI.text(self, ITEMS[i][0], "fell", 26 if quit_ else 34, c, Vector2(r.position.x + 40, r.get_center().y), "ml")
	UI.para(self, ITEMS[sel][2], "fell_i", 24, UI.BONE_DIM, Vector2(x0 + 40, 900), 520, 30)
	var t: Array = Game.TITLE
	UI.text(self, t[0], "black", 66, Color8(236, 228, 214), Vector2(1830, 930), "br", 0, true)
	UI.text(self, "%s %s" % [t[1], t[2]], "black", 27, UI.BONE, Vector2(1830, 970), "br")
	UI.text(self, "v%s prototype · Godot · F11 fullscreen" % Game.VERSION, "serif", 16, UI.BONE_FAINT, Vector2(18, 1056), "bl")


func key(e: InputEventKey) -> void:
	match e.keycode:
		KEY_DOWN, KEY_S:
			sel = (sel + 1) % ITEMS.size()
		KEY_UP, KEY_W:
			sel = (sel - 1 + ITEMS.size()) % ITEMS.size()
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			activate(sel)
		KEY_ESCAPE:
			Game.go("title")
