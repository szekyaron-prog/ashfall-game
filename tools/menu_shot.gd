extends Node3D
## The village in the mist, for the film behind the main menu.
## stills:  godot --path . res://tools/menu_shot.tscn -- --stills=DIR
## film:    godot --path . --write-movie DIR/f.png --fixed-fps 30 res://tools/menu_shot.tscn -- --shot=0
## Add --late for the darker film that plays after the bell.
## The menu's words stand on the right 40 percent, so the chapel and the fires are kept left of that.
## The camera comes back to where it began after LOOP seconds, so the end can be dissolved into the start.

const LOOP := 20.0
const TAIL := 3.0
const SHOTS := [   # eye, target, field of view, sway of the eye
	[Vector3(-39, 7.6, -11), Vector3(4, 2.0, 11), 44.0, Vector3(1.4, 0.35, 0.8)],
	[Vector3(-27, 3.4, -1.5), Vector3(10, 3.4, 10), 48.0, Vector3(1.0, 0.25, 0.7)],
	[Vector3(-30, 6.2, -4), Vector3(8, 2.2, 9), 46.0, Vector3(1.2, 0.3, 0.8)],
]
var land
var eye := Camera3D.new()
var shot := 0
var t := 0.0
var film := false


func _ready() -> void:
	var dir := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--stills="):
			dir = a.trim_prefix("--stills=")
		if a.begins_with("--shot="):
			shot = int(a.trim_prefix("--shot="))
			film = true
	land = preload("res://scripts/world/dunmarrow.gd").new()
	add_child(land)
	land.build(true)
	land.night(true)
	var o := {"high": Color(0.06, 0.085, 0.13), "low": Color(0.2, 0.25, 0.32), "cloud": Color(0.05, 0.065, 0.09), "glow": Color(0.5, 0.6, 0.75), "glow_power": 0.3, "cover": 0.6,
		"sun_dir": Vector3(0.75, 0.42, -0.5), "sun": Color(0.66, 0.76, 0.86), "sun_energy": 1.35, "ambient": 2.3, "ambient_col": Color(0.3, 0.37, 0.44),
		"fog": Color(0.095, 0.118, 0.14), "fog_density": 0.016, "fog_sky": 0.85, "scatter": 0.25, "volumetric": 0.013, "vol_col": Color(0.74, 0.8, 0.86), "shafts": 1.5, "exposure": 1.2, "saturation": 0.8, "puddles": true, "shadow": 70.0}
	if "--late" in OS.get_cmdline_user_args():
		o.merge({"high": Color(0.02, 0.028, 0.045), "low": Color(0.07, 0.09, 0.125), "sun": Color(0.5, 0.64, 0.88), "sun_energy": 0.6, "ambient": 1.5, "ambient_col": Color(0.24, 0.32, 0.45),
			"fog": Color(0.04, 0.054, 0.076), "vol_col": Color(0.66, 0.78, 0.95), "glow_power": 0.12, "exposure": 1.35, "saturation": 0.6}, true)
	var m := Mood.make(self, o)
	m["env"].volumetric_fog_length = 110.0
	land.mirror(o)
	for f in land.windows:
		f.emission_energy_multiplier = 3.0
	# mist lying low between the houses
	for q in [Vector3(-14, 0.6, 3), Vector3(6, 0.6, -4), Vector3(20, 0.8, 6), Vector3(-6, 0.6, -14), Vector3(8, 0.6, 14), Vector3(-34, 0.4, -2)]:
		var p: GPUParticles3D = Mood.smoke(self, q + Vector3(0, land.height(q.x, q.z), 0), 16, 9.0, Vector3(11, 0.5, 9), Color(0.5, 0.6, 0.74, 0.07), 0.3, 16.0)
		p.preprocess = 16.0
	for p in land.find_children("*", "GPUParticles3D", true, false):   # chimney smoke, pale against the dark roofs
		if is_equal_approx(p.lifetime, 7.0) and p.process_material is ParticleProcessMaterial:
			p.process_material.color = Color(2.0, 2.25, 2.5, 0.75)
			p.amount = 40
	add_child(eye)
	eye.far = 500.0
	eye.make_current()
	place()
	if dir != "":
		for i in SHOTS.size():
			shot = i
			place()
			await get_tree().create_timer(2.5).timeout
			get_viewport().get_texture().get_image().save_jpg(dir + "/%03d.jpg" % i, 0.9)
		get_tree().quit()


func place() -> void:
	var s: Array = SHOTS[shot]
	var a := TAU * t / LOOP
	var g: float = land.height(s[0].x, s[0].z)
	eye.fov = s[2]
	eye.position = s[0] + Vector3(0, g, 0) + Vector3(sin(a), 0.5 - 0.5 * cos(a), 0.5 - 0.5 * cos(a)) * s[3]
	eye.look_at(s[1] + Vector3(0, land.height(s[1].x, s[1].z), 0))


func _process(dt: float) -> void:
	if film:
		t += dt
		place()
		if t > LOOP + TAIL + 0.1:
			get_tree().quit()
