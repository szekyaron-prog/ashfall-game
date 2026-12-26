extends SubScreen
## Choose your view, before the story begins: three small films of the game itself, one for each way of
## walking about in it (assets/ui/views, made with tools/view_clips.gd). Can be changed at any time after.

const VIEWS := [
	["First person", "Out of your own eyes", "Close, dark and quiet. You see what your character sees, and nothing behind you. Move with W A S D, look with the mouse."],
	["Third person", "Over the shoulder", "You see your character, their clothes and whatever comes up behind. Move with W A S D, turn with the mouse, the wheel goes nearer and further."],
	["From above", "Point and click", "Look down on your party. Click the ground to walk, click people and things to use them. The wheel zooms, Q and E turn the view."],
]
const FILES := ["eyes", "shoulder", "above"]
const W := 548.0
const GAP := 34.0
const TOP := 206.0
const PIC := Vector2(516, 290)

var sel := 0
var path := "Strenuous"
var films := []
var glow := [0.0, 0.0, 0.0]


func _init() -> void:
	super()
	animated = true


func is_transient() -> bool:
	return true


func enter(p: Dictionary) -> void:
	path = p.get("path", "Strenuous")
	sel = clampi(int(Game.settings.get("view", 0)), 0, 2)
	for f in FILES:
		var v := VideoStreamPlayer.new()
		var at := "res://assets/ui/views/%s.ogv" % f
		if ResourceLoader.exists(at):
			v.stream = load(at)
		v.loop = true
		v.volume_db = -80.0
		v.visible = false      # only its picture is used
		add_child(v)
		if v.stream:
			v.play()
		films.append(v)


func update(dt: float) -> void:
	for i in 3:
		glow[i] = move_toward(glow[i], 1.0 if i == sel else 0.0, dt * 5.0)


func choose(i: int) -> void:
	Game.settings["view"] = i
	Game.write_store()
	Game.go("intro", {"path": path})


func draw_screen() -> void:
	UI.title_bar(self, "Choose your View")
	var x := 960.0 - (3 * W + 2 * GAP) / 2.0
	for i in 3:
		var v: Array = VIEWS[i]
		var r := Rect2(x + i * (W + GAP), TOP, W, 590)
		if btn(r, choose.bind(i)):
			sel = i
		var g: float = glow[i]
		r.position.y -= 8.0 * g
		draw_rect(r, Color8(12, 8, 8, 235))
		UI.rect(self, UI.with_a(UI.BONE.lerp(UI.GOLD, g), int(70 + 170 * g)), r, true, 1.5 + g)
		UI.rect(self, UI.with_a(UI.GOLD, int(20 + 60 * g)), r.grow(-7), true)
		var pic := Rect2(r.position + Vector2((W - PIC.x) / 2.0, 16), PIC)
		var film: VideoStreamPlayer = films[i]
		var tex := film.get_video_texture() if film.stream else null
		draw_rect(pic, Color.BLACK)
		if tex and tex.get_width() > 0:
			draw_texture_rect(tex, pic, false, Color(0.62, 0.6, 0.58).lerp(Color.WHITE, g))
		UI.rect(self, Color(0, 0, 0, 0.9), pic.grow(1), true, 3.0)
		UI.rect(self, UI.with_a(UI.GOLD, int(60 + 120 * g)), pic.grow(3), true, 1.4)
		for c in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
			UI.diamond(self, c, 8, Color8(12, 8, 8))
			UI.diamond(self, c, 8, UI.with_a(UI.GOLD, int(90 + 150 * g)), true, 1.6)
		var mid := r.get_center().x
		var pale := UI.BONE_DIM.lerp(UI.BONE, g)
		UI.text(self, v[0], "fell_i", 48, pale, Vector2(mid, pic.end.y + 20), "tc")
		UI.text(self, v[1], "serif", 23, UI.with_a(UI.GOLD, int(150 + 90 * g)), Vector2(mid, pic.end.y + 82), "tc")
		var y := pic.end.y + 128
		for l in UI.wrap_text(v[2], "serif", 22, W - 70):
			UI.text(self, l, "serif", 22, UI.BONE_DIM.lerp(UI.BONE, g * 0.6), Vector2(mid, y), "tc")
			y += 30
	UI.text(self, "Every fight is seen from above and played by turns, whichever view you choose.", "fell_i", 29, UI.BONE, Vector2(960, 832), "tc", 0, true)
	UI.text(self, "You can change it at any time: press V in the game, or look under Controls in the Options.", "fell_i", 24, UI.BONE_DIM, Vector2(960, 876), "tc", 0, true)
	UI.kbd_hints(self, [["Esc", "Back"], ["Left Right", "Choose"], ["Enter", "Begin"]])


func key(e: InputEventKey) -> void:
	match e.keycode:
		KEY_RIGHT, KEY_D:
			sel = (sel + 1) % 3
		KEY_LEFT, KEY_A:
			sel = (sel + 2) % 3
		KEY_ENTER, KEY_KP_ENTER:
			choose(sel)
		KEY_ESCAPE, KEY_BACKSPACE:
			Game.go("path")
