extends Node2D
## Draws one backdrop layer's draw list (cached by the engine after the first draw).
var ops := []


func _draw() -> void:
	Art.draw_ops(self, ops)
