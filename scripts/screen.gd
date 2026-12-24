class_name Screen
extends Control
## Base for all screens: immediate-mode drawing in draw_screen(),
## with clickable regions and tooltips registered while drawing.

var background = "menu"  # "menu" or "stage"
var dim = 1.0           # backdrop brightness
var vignette = 0.85
var music = "music_menu"  # what plays here, "" when the scene decides for itself
var push = 0.0          # backdrop zoom toward the camera on sub-screens
var animated = false    # redraw every frame?

var buttons = []  # [Rect2, Callable, enabled]
var tips = []     # [Rect2, title, body, meta, kind]
var mouse = Vector2.ZERO
var time = 0.0


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	size = Vector2(1920, 1080)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	time += delta
	update(delta)
	if animated:
		queue_redraw()


func _draw() -> void:
	buttons.clear()
	tips.clear()
	mouse = get_local_mouse_position()
	draw_screen()
	for i in range(tips.size() - 1, -1, -1):
		var t: Array = tips[i]
		if (t[0] as Rect2).has_point(mouse):
			UI.tooltip(self, mouse, t[1], t[2], t[3], t[4])
			break


## Registers a clickable region; returns true when hovered.
func btn(r: Rect2, cb: Callable, enabled: bool = true) -> bool:
	buttons.append([r, cb, enabled])
	return enabled and r.has_point(mouse)


func tip(r: Rect2, title: String, body: String, meta: String = "", kind: String = "") -> void:
	tips.append([r, title, body, meta, kind])


func gloss(r: Rect2, key: String, kind: String = "") -> void:
	var g: Array = Game.data["GLOSSARY"][key]
	tip(r, g[0], g[1], "", kind)


# ---- overridables ----
## Heavy 3D scenes are freed when left instead of kept for the next visit.
func is_transient() -> bool:
	return false



func enter(_params: Dictionary) -> void:
	pass


func leave() -> void:
	pass


func update(_dt: float) -> void:
	pass


func draw_screen() -> void:
	pass


func mouse_down(pos: Vector2, button: int) -> void:
	if button != MOUSE_BUTTON_LEFT:
		return
	for i in range(buttons.size() - 1, -1, -1):
		var b: Array = buttons[i]
		if b[2] and (b[0] as Rect2).has_point(pos):
			(b[1] as Callable).call()
			return


func mouse_up(_pos: Vector2, _button: int) -> void:
	pass


func mouse_move(_pos: Vector2, _rel: Vector2) -> void:
	pass


func wheel(_dy: float) -> void:
	pass


func key(_e: InputEventKey) -> void:
	pass


func text_input(_s: String) -> void:
	pass
