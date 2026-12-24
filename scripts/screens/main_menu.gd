extends Screen
## Main menu: the place the story has reached fills the screen, the choices stand on the right,
## and a stroke of paint marks the chosen one.

const BRUSH := preload("res://assets/ui/brush.png")
const INK := Color8(44, 26, 18)
const X := 1500.0               # middle of the column
const W := 560.0

var items := []                 # [words, what it does, one line about it]
var sel := 0
var stroke := 1.0               # how much of it is painted
var here := ""                  # the chapter behind the menu


func _init() -> void:
	super()
	animated = true
	vignette = 0.6


func enter(_p: Dictionary) -> void:
	here = Chapters.now()
	items = []
	if not Game.saves.is_empty():
		var sv: Dictionary = Game.saves[0]
		items.append(["Continue", func(): Game.resume(sv), "%s. %s, %s." % [sv.get("hero", "") if sv.get("hero", "") != "" else "A prisoner", sv["name"], sv["path"]]])
	items.append_array([
		["New Game", Game.go.bind("path"), "Choose your path, and wake up in chains."],
		["Load Game", Game.go.bind("load"), "Go back to a story already begun."],
		["Options", Game.go.bind("options"), "Game, graphics, sound and controls."],
		["Credits", Game.go.bind("credits"), "Those who built this place."],
		["Quit", Game.quit, "Leave the Vigil. Your settings are kept."],
	])
	sel = clampi(sel, 0, items.size() - 1)


func _choose(i: int) -> void:
	if i != sel:
		sel = i
		stroke = 0.0


func update(dt: float) -> void:
	stroke = minf(1.0, stroke + dt * 4.0)


func draw_screen() -> void:
	# the picture darkens under the words
	var none := Color(0.01, 0.012, 0.016, 0.0)
	var dark := Color(0.01, 0.012, 0.016, 0.62)
	for i in 12:   # in small steps, or bright fog shows where it begins
		var a := 860.0 + i * 640.0 / 12.0
		var ca := Color(dark, dark.a * smoothstep(0.0, 1.0, i / 12.0))
		var cb := Color(dark, dark.a * smoothstep(0.0, 1.0, (i + 1) / 12.0))
		draw_polygon(PackedVector2Array([Vector2(a, 0), Vector2(a + 640.0 / 12.0, 0), Vector2(a + 640.0 / 12.0, 1080), Vector2(a, 1080)]), PackedColorArray([ca, cb, cb, ca]))
	draw_polygon(PackedVector2Array([Vector2(1500, 0), Vector2(1920, 0), Vector2(1920, 1080), Vector2(1500, 1080)]), PackedColorArray([dark, dark, dark, dark]))
	draw_polygon(PackedVector2Array([Vector2(0, 760), Vector2(1920, 760), Vector2(1920, 1080), Vector2(0, 1080)]), PackedColorArray([none, none, dark, dark]))
	# the name of the game
	var t: Array = Game.TITLE
	var sg := UI.ornament("sigil", 96, 38, "#c9a45a")
	UI.tex(self, sg, Vector2(X - 48, 92))
	UI.text(self, t[0], "black", 148, UI.BONE, Vector2(X, 128), "tc", 0, true)
	UI.text(self, "%s %s" % [t[1], t[2]], "black", 46, Color8(206, 184, 146), Vector2(X, 304), "tc", 0, true)
	UI.hline(self, X - W / 2, X, 384, UI.with_a(UI.GOLD, 150), "left")
	UI.hline(self, X, X + W / 2, 384, UI.with_a(UI.GOLD, 150), "right")
	UI.diamond(self, Vector2(X, 384), 5, UI.GOLD)
	# the choices
	var y := 424.0
	for i in items.size():
		var r := Rect2(X - W / 2, y, W, 66)
		if btn(r, items[i][1]) and mouse != _still:
			_choose(i)
		if i == sel:
			var k := ease(stroke, 0.35)
			draw_texture_rect_region(BRUSH, Rect2(r.position.x, r.position.y - 3, W * k, 72), Rect2(0, 0, BRUSH.get_width() * k, BRUSH.get_height()))
		UI.text(self, items[i][0], "fell", 40 if i == sel else 36, INK if i == sel else UI.BONE_DIM, Vector2(X, r.get_center().y), "c", 1, i != sel)
		y += 74
	y += 22
	for l in UI.wrap_text(items[sel][2], "fell_i", 25, W - 40):
		UI.text(self, l, "fell_i", 25, Color8(200, 188, 166), Vector2(X, y), "tc", 0, true)
		y += 32
	# where the story stands
	var ch: Array = Chapters.ALL[here]
	UI.text(self, String(ch[0]).to_upper(), "serif", 19, UI.GOLD, Vector2(76, 872), "tl", 6, true)
	UI.text(self, ch[1], "black", 74, UI.BONE, Vector2(72, 888), "tl", 0, true)
	UI.text(self, ch[2], "fell_i", 27, Color8(206, 194, 172), Vector2(76, 982), "tl", 0, true)
	UI.text(self, "v%s   ·   F11 full screen" % Game.VERSION, "serif", 17, UI.BONE_FAINT, Vector2(1844, 1046), "br")


var _still := Vector2(-1, -1)   # the mouse, since the keys were last used


func key(e: InputEventKey) -> void:
	match e.keycode:
		KEY_DOWN, KEY_S:
			_choose((sel + 1) % items.size())
		KEY_UP, KEY_W:
			_choose((sel - 1 + items.size()) % items.size())
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			(items[sel][1] as Callable).call()
		KEY_ESCAPE:
			Game.go("title")
	_still = get_local_mouse_position()
