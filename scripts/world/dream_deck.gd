class_name DreamDeck
extends Wilds
## The deck of the Contrition as Sabeth finds it in the player's sleep: whole, and under water.

const YOU := Vector2(0.6, -0.6)

var _bubbles: GPUParticles3D


static func air() -> Dictionary:
	var o := {"high": Color(0.05, 0.045, 0.075), "low": Color(0.022, 0.02, 0.036), "cloud": Color(0.04, 0.034, 0.06), "glow": Color(0.55, 0.42, 0.7), "glow_power": 0.3, "cover": 0.4,
		"sun_dir": Vector3(0.2, 0.95, 0.25), "sun": Color(0.62, 0.56, 0.86), "sun_energy": 2.6, "ambient": 4.4, "ambient_col": Color(0.34, 0.3, 0.46),
		"fog": Color(0.05, 0.042, 0.075), "fog_density": 0.055, "fog_sky": 1.0, "scatter": 0.3, "volumetric": 0.03, "shafts": 1.2, "exposure": 1.45, "saturation": 0.8}
	if Mood.plain():
		o["ambient"] *= 1.6
		o["sun_energy"] *= 2.5
	return o


func height(_x: float, _z: float) -> float:
	return 0.0


func normal_at(_x: float, _z: float) -> Vector3:
	return Vector3.UP


func settle(p: Vector2, r: float = 0.32) -> Vector2:
	var z := clampf(p.y, -5.0, 6.5)
	var wide := Ship.half_width(z) - 0.35 - r
	return Vector2(clampf(p.x, -wide, wide), z)


func lens_fits(p: Vector2) -> bool:
	return absf(p.x) < Ship.half_width(clampf(p.y, -5.6, 7.2)) - 0.2 and p.y > -5.6 and p.y < 7.2


func surface_at(_p: Vector2) -> String:
	return "wood"


func build(_outside: bool) -> void:
	_materials()
	out = Node3D.new()
	add_child(out)
	out.add_child(Ship.make())
	_bubbles = Mood.smoke(out, Vector3(0, 0.2, 0.5), 60, 0.05, Vector3(3.2, 0.2, 5.0), Color(0.7, 0.66, 0.85, 0.35), 0.5, 7.0)
	Kit.lamp(out, Vector3(1.6, 2.3, 0.6), Color(0.72, 0.5, 0.95), 1.6, 6.0)


func _process(_dt: float) -> void:
	pass
