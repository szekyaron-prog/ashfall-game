extends OmniLight3D
## Firelight that breathes and gutters.

var base := 2.0
var phase := randf() * 20.0


func _process(_dt: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0 + phase
	light_energy = base * (0.86 + 0.09 * sin(t * 8.7) + 0.06 * sin(t * 19.3 + 1.0) + 0.05 * sin(t * 31.0))
