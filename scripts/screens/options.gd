extends SubScreen
## Options: tabs of cycle and bar settings, saved immediately.

const TABS := ["Game", "Graphics", "Sound", "Controls"]
const OPTIONS := {
	"Game": [
		["goreLevel", "Gore and blood visuals", "cycle", ["Off", "Restrained", "Grim", "Brutal"], "How much blood and dismemberment combat shows."],
		["aiAggro", "A.I. combat aggressiveness", "cycle", ["Cautious", "Measured", "Stressful", "Relentless"], "How boldly enemies press attacks and flank."],
		["diceShow", "Show dice rolls", "cycle", ["Always", "Important only", "Never"], "Show the Duality Dice roll on screen for every check."],
		["dice", "Your dice", "link", "Choose", "Pick how your Hope and Fear dice look, and try them on the table."],
		["autoEnd", "Auto-end turn", "cycle", ["Off", "On"], "End your turn automatically when no actions are left."],
		["envDamage", "Environment damage intensity", "bar", 3, "How strongly fire, falls and hazards hurt."],
		["hud", "HUD visibility", "cycle", ["Full", "Minimal", "Hidden"], "Full keeps the hint of your quest on screen. Minimal lets it fade. Hidden leaves only the world."],
		["subs", "Subtitles", "cycle", ["Off", "Cutscene only", "Always"], "When subtitles appear."],
	],
	"Graphics": [
		["fps", "Frame rate limit", "cycle", [30, 60, 120, 0], "Caps frames per second. 60 keeps fans quiet and laptops cool. 0 means unlimited."],
		["fullscreen", "Fullscreen", "cycle", ["Off", "On"], "Also toggled any time with F11."],
		["brightness", "Brightness", "bar", 5, "Overall image brightness."],
		["grain", "Film grain", "cycle", ["Off", "On"], "Subtle film grain overlay."],
	],
	"Sound": [
		["master", "Master volume", "bar", 5, "Overall volume."],
		["music", "Music", "bar", 5, "Music volume."],
		["sfx", "Effects", "bar", 5, "Combat and world sounds."],
		["voice", "Voices", "bar", 5, "The narrator and everyone who speaks."],
		["diceSfx", "Dice sounds", "cycle", ["Off", "On"], "The clatter of dice on every roll."],
	],
	"Controls": [
		["view", "View while exploring", "cycle", ["First person", "Third person", "From above"], "How you see the world while you walk about. Fights are always seen from above. V changes it in the game."],
		["camSpeed", "Camera rotation speed", "bar", 5, "How fast the camera turns."],
		["edgePan", "Edge panning", "cycle", ["Off", "On"], "Seen from above, move the camera by touching the screen edge."],
		["headBob", "Head bobbing", "cycle", ["Off", "Gentle", "Full"], "How much the view sways as you walk. Turn it down if it makes you queasy."],
	],
}

var tab = 0
var row = 0


func rows() -> Array:
	return OPTIONS[TABS[tab]]


func change(d: int, r: int = -1) -> void:
	if r >= 0:
		row = r
	var o: Array = rows()[row]
	var k: String = o[0]
	var st = Game.settings
	if o[2] == "link":
		Game.go(k)
		return
	if o[2] == "bar":
		st[k] = clampi(int(st[k]) + d, 0, int(o[3]))
	else:
		var vals: Array = o[3]
		var idx: int = vals.find(int(st[k])) if k == "fps" else int(st[k])
		idx = (idx + d + vals.size()) % vals.size()
		st[k] = vals[idx] if k == "fps" else idx
	Game.apply_settings()


func set_tab(i: int) -> void:
	tab = i
	row = 0


func draw_screen() -> void:
	UI.title_bar(self, "Options")
	var tw = 210.0
	var gap = 22.0
	var x = 960 - (TABS.size() * tw + (TABS.size() - 1) * gap) / 2
	for i in TABS.size():
		var r = Rect2(x + i * (tw + gap), 180, tw, 64)
		var hov = btn(r, set_tab.bind(i))
		var act = i == tab
		UI.frame(self, r, act, UI.rgba(20, 14, 15, 238) if act else UI.rgba(10, 7, 8, 150), 22)
		UI.text(self, TABS[i], "fell", 32, UI.BONE if act or hov else UI.BONE_FAINT, r.get_center(), "c")
	for kx in [["Q", x - 50], ["E", x + TABS.size() * (tw + gap) - gap + 18]]:
		var br = Rect2(kx[1], 196, 32, 32)
		UI.rect(self, UI.rgba(163, 154, 141, 200), br, true)
		UI.text(self, kx[0], "serif_b", 16, UI.BONE_DIM, br.get_center(), "c")
	var st = Game.settings
	var rs = rows()
	for i in rs.size():
		var o: Array = rs[i]
		var k: String = o[0]
		var r = Rect2(510, 300 + i * 78, 900, 66)
		if btn(r, change.bind(1, i)):
			row = i
		var act = i == row
		if act:
			UI.frame(self, r, true, UI.rgba(18, 13, 14, 240), 0)
		else:
			UI.hline(self, r.position.x, r.end.x, r.end.y, UI.rgba(236, 228, 214, 26))
		tip(r, o[1], o[4], "", "Option")
		UI.text(self, o[1], "serif", 25, UI.BONE if act else UI.BONE_DIM, Vector2(r.position.x + 32, r.get_center().y), "ml")
		var vc = Vector2(r.end.x - 230, r.get_center().y)
		if o[2] == "bar":
			var n: int = o[3]
			for j in n:
				var bx = vc.x - n * 34 + j * 68
				var pts = PackedVector2Array([Vector2(bx + 6, vc.y - 8), Vector2(bx + 56, vc.y - 8), Vector2(bx + 62, vc.y), Vector2(bx + 56, vc.y + 8), Vector2(bx + 6, vc.y + 8), Vector2(bx, vc.y)])
				if j < int(st[k]):
					draw_colored_polygon(pts, Color8(214, 206, 192))
				UI.poly_outline(self, pts, UI.BONE_DIM)
		elif o[2] == "link":
			UI.text(self, o[3], "serif", 25, UI.BONE if act else UI.BONE_DIM, vc - Vector2(0, 2), "c")
		else:
			var v = int(st[k])
			var vals: Array = o[3]
			var label = ("Unlimited" if v == 0 else "%d fps" % v) if k == "fps" else str(vals[v])
			UI.text(self, label, "serif", 25, UI.BONE if act else UI.BONE_DIM, vc - Vector2(0, 2), "c")
			if act:
				var cur: int = vals.find(v) if k == "fps" else v
				for j in vals.size():
					draw_circle(Vector2(vc.x - (vals.size() - 1) * 5 + j * 10, vc.y + 20), 2, UI.BONE if j == cur else UI.BONE_FAINT)
		if act and o[2] != "link":
			for d in [-1, 1]:
				var ax = vc.x + 190 * d
				btn(Rect2(ax - 22, vc.y - 22, 44, 44), change.bind(d, i))
				UI.arrow(self, Vector2(ax, vc.y), d, UI.BONE)
	UI.kbd_hints(self, [["Esc", "Back"], ["Left Right", "Change"], ["Q E", "Tabs"]])


func key(e: InputEventKey) -> void:
	var n = rows().size()
	match e.keycode:
		KEY_DOWN:
			row = (row + 1) % n
		KEY_UP:
			row = (row - 1 + n) % n
		KEY_LEFT:
			change(-1)
		KEY_RIGHT, KEY_ENTER:
			change(1)
		KEY_Q:
			set_tab((tab - 1 + TABS.size()) % TABS.size())
		KEY_E:
			set_tab((tab + 1) % TABS.size())
		KEY_ESCAPE, KEY_BACKSPACE:
			Game.go("main")
