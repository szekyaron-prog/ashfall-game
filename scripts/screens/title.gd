extends Screen
## Title card: game name over the place the story has reached, "press any key".


func _init() -> void:
	super()
	animated = true


func draw_screen() -> void:
	var t: Array = Game.TITLE
	var r = UI.text(self, t[0], "black", 300, Color8(239, 230, 214), Vector2(960, 300), "tc", 0, true)
	var w_of = UI.text_width("of", "black", 40)
	var w_the = UI.text_width("the", "black", 40)
	var w_rest = UI.text_width(t[2], "black", 118)
	var tw = maxf(w_of, w_the) + 18 + w_rest
	var x = 960 - tw / 2
	var y = r.end.y - 40
	UI.text(self, "of", "black", 40, UI.BONE, Vector2(x + (w_the - w_of), y + 20))
	UI.text(self, "the", "black", 40, UI.BONE, Vector2(x, y + 56))
	UI.text(self, t[2], "black", 118, UI.BONE, Vector2(x + w_the + 18, y))
	var sg = UI.ornament("sigil", 72, 29, "#a39a8d")
	UI.tex(self, sg, Vector2(960 - 36, 830))
	UI.text(self, "Prototype Edition", "fell_i", 32, Color8(207, 198, 182), Vector2(960, 862), "tc")
	UI.text(self, "for those who still roll the dice", "fell_i", 20, UI.BONE_DIM, Vector2(960, 902), "tc")
	var a = 0.47 + 0.53 * (0.5 + 0.5 * sin(time * 2.6))
	UI.text(self, "PRESS ANY KEY", "fell", 22, UI.with_a(UI.BONE_DIM, int(255 * a)), Vector2(960, 990), "tc", 6)
	var badge = Rect2(1690, 22, 200, 34)
	UI.text(self, "WORKING TITLE", "serif", 16, UI.BONE_FAINT, badge.get_center(), "c", 3)
	UI.rect(self, UI.rgba(109, 101, 92, 200), badge, true)
	tip(badge, "Placeholder title", "The real game title is still to be decided. Tell me the name and I will swap it in everywhere.", "", "Note")


func key(e: InputEventKey) -> void:
	if e.keycode == KEY_ESCAPE:
		Game.quit()
	elif e.keycode != KEY_F11:
		Game.go("main")


func mouse_down(_pos: Vector2, _button: int) -> void:
	Game.go("main")
