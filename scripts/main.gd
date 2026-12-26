extends Node
## Root of the game: backdrop, screen host, overlays and screen switching.
## Pass `-- --screen=create` to start on a screen, or `-- --shots=DIR` to
## capture a screenshot of every screen and quit (used by the build).

const SCREENS := {
	"title": "res://scripts/screens/title.gd",
	"main": "res://scripts/screens/main_menu.gd",
	"load": "res://scripts/screens/load.gd",
	"options": "res://scripts/screens/options.gd",
	"dice": "res://scripts/screens/dice.gd",
	"credits": "res://scripts/screens/credits.gd",
	"path": "res://scripts/screens/path.gd",
	"view": "res://scripts/screens/view.gd",
	"create": "res://scripts/screens/creation.gd",
	"prologue": "res://scripts/screens/prologue.gd",
	"intro": "res://scripts/screens/intro.gd",
	"wild": "res://scripts/screens/wild.gd",
	"village": "res://scripts/screens/village.gd",
	"hollow": "res://scripts/screens/hollow.gd",
	"greatwood": "res://scripts/screens/greatwood.gd",
	"cult": "res://scripts/screens/cult.gd",
	"camp": "res://scripts/screens/camp.gd",
}

var backdrop: Node2D
var vignette: ColorRect
var host: CanvasLayer
var fade: ColorRect
var grain: ColorRect
var bright: ColorRect
var screens = {}
var current: Screen
var current_name = ""
var pending = []
var fading = 0.0
var par = Vector2.ZERO
var push = 0.0


func _ready() -> void:
	Game.main = self
	get_window().title = "%s %s %s" % Game.TITLE
	var bg = CanvasLayer.new()
	bg.layer = -10
	add_child(bg)
	backdrop = preload("res://scripts/backdrop.gd").new()
	bg.add_child(backdrop)

	var vl = CanvasLayer.new()
	vl.layer = -5
	add_child(vl)
	vignette = _shader_rect("res://shaders/vignette.gdshader")
	vl.add_child(vignette)

	host = CanvasLayer.new()
	add_child(host)

	var top = CanvasLayer.new()
	top.layer = 100
	add_child(top)
	bright = ColorRect.new()
	bright.size = Vector2(1920, 1080)
	bright.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(bright)
	grain = _shader_rect("res://shaders/grain.gdshader")
	top.add_child(grain)
	fade = ColorRect.new()
	fade.size = Vector2(1920, 1080)
	fade.color = Color(0, 0, 0, 0)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(fade)
	apply_look()

	var start = "title"
	var shots = ""
	var film = ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--screen="):
			start = a.split("=")[1]
		elif a.begins_with("--film="):
			film = a.split("=")[1]
		elif a.begins_with("--shots="):
			shots = a.split("=")[1]
	_switch(start, {})
	print("ASHFALL READY ", start)
	if film != "":
		var f = load("res://tools/film.gd").new()
		add_child(f)
		f.run(self, film)
	if shots != "":
		var shooter = preload("res://scripts/shots.gd").new()
		add_child(shooter)
		shooter.run(self, shots)


func _shader_rect(path: String) -> ColorRect:
	var r = ColorRect.new()
	r.size = Vector2(1920, 1080)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m = ShaderMaterial.new()
	m.shader = load(path)
	r.material = m
	return r


func apply_look() -> void:
	(grain.material as ShaderMaterial).set_shader_parameter("amount", 0.06 if int(Game.settings["grain"]) == 1 else 0.0)
	var b = int(Game.settings["brightness"])
	if b <= 3:
		bright.color = Color(0, 0, 0, (3 - b) * 0.12)
		bright.material = null
	else:
		bright.color = Color(1, 0.9, 0.85, (b - 3) * 0.045)
		var cm = CanvasItemMaterial.new()
		cm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		bright.material = cm


func go(screen: String, params: Dictionary = {}) -> void:
	if pending.is_empty():
		pending = [screen, params]


func _switch(screen: String, params: Dictionary) -> void:
	if current:
		current.leave()
		host.remove_child(current)
		if current.is_transient():
			screens.erase(current_name)
			current.queue_free()
	if not screens.has(screen):
		var s: Screen = load(SCREENS[screen]).new()
		s.name = screen
		screens[screen] = s
	current = screens[screen]
	current_name = screen
	host.add_child(current)
	if current.music != "":
		Music.play(current.music)
	current.enter(params)
	current.queue_redraw()
	backdrop.visible = current.background == "menu"
	if backdrop.visible:
		backdrop.show_chapter(Chapters.now())


func _process(dt: float) -> void:
	if not pending.is_empty():
		fading = minf(1.0, fading + dt * 5)
		if fading >= 1.0:
			_switch(pending[0], pending[1])
			pending = []
	elif fading > 0:
		fading = maxf(0.0, fading - dt * 4)
	fade.color.a = fading
	var m = current.get_local_mouse_position() if current else Vector2(960, 540)
	var target = Vector2(m.x / 1920.0 - 0.5, m.y / 1080.0 - 0.5)
	par += (target - par) * minf(1.0, dt * 2)
	push += (current.push - push) * minf(1.0, dt * 2)
	backdrop.par = par
	backdrop.push = push
	backdrop.dim = current.dim
	(vignette.material as ShaderMaterial).set_shader_parameter("strength", current.vignette)


func _input(e: InputEvent) -> void:
	if current == null:
		return
	var pos = current.get_local_mouse_position()
	if e is InputEventMouseMotion:
		current.mouse_move(pos, (e as InputEventMouseMotion).relative)
		current.queue_redraw()
	elif e is InputEventMouseButton:
		var mb = e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if mb.pressed:
				current.wheel(1.0 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0)
		elif mb.pressed:
			if pending.is_empty():
				current.mouse_down(pos, mb.button_index)
		else:
			current.mouse_up(pos, mb.button_index)
		current.queue_redraw()
	elif e is InputEventKey and e.pressed:
		var k = e as InputEventKey
		if k.keycode == KEY_F11 and not k.echo:
			Game.toggle_fullscreen()
		elif pending.is_empty():
			current.key(k)
			if k.unicode >= 32 and not k.ctrl_pressed and not k.alt_pressed:
				current.text_input(char(k.unicode))
		current.queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		Game.write_store()
	elif what == NOTIFICATION_PREDELETE:
		for s in screens.values():
			if is_instance_valid(s) and not s.is_inside_tree():
				s.free()
