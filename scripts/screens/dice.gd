extends Screen
## Your Dice, from the options: pick how the Hope and Fear dice look and try them out.

var table: DiceTable


func _init() -> void:
	super()
	animated = true
	dim = 0.5
	vignette = 0.95
	push = 1.0


func is_transient() -> bool:
	return true


func enter(_p: Dictionary) -> void:
	table = DiceTable.new()
	add_child(table)
	table.closed.connect(func(): Game.go("options"))
	table.open_styles(true)


func update(dt: float) -> void:
	table.step(dt)


func draw_screen() -> void:
	table.draw(self)


func key(e: InputEventKey) -> void:
	if not e.echo or e.keycode in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
		table.key(e.keycode)
