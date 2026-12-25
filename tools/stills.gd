extends Node
## Photographs the chapter pictures behind the main menu, each with a depth picture, from the game's own places.
## Run again after a place changes, then shrink the PNGs with tools/pack_stills.py:
## godot --path . --resolution 2208x1242 res://tools/stills.tscn -- --test --out=DIR --only=village,night

const SIZE := Vector2i(2208, 1242)       # 15 % larger than the screen, room for the menu's slow drift; --quick is half of it
const Dunmarrow := preload("res://scripts/world/dunmarrow.gd")
const Hollow := preload("res://scripts/world/hollow.gd")
const HollowScreen := preload("res://scripts/screens/hollow.gd")
const Greatwood := preload("res://scripts/world/greatwood.gd")
const GreatwoodScreen := preload("res://scripts/screens/greatwood.gd")
const Cult := preload("res://scripts/world/cult.gd")
const CultScreen := preload("res://scripts/screens/cult.gd")
const DEPTH := "shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, depth_test_disabled;
uniform sampler2D d : hint_depth_texture, filter_nearest;
uniform float far = 90.0;
void vertex(){ POSITION = vec4(VERTEX.xy, 1.0, 1.0); }
void fragment(){
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(d, SCREEN_UV).r, 1.0);
	float k = clamp(-v.z / v.w / far, 0.0, 1.0);
	ALBEDO = vec3(pow(sqrt(k), 2.2));
}"

## place, eye, look-at, fov, depth range, air
const DUSK := {"high": Color(0.05, 0.075, 0.115), "low": Color(0.17, 0.225, 0.29), "cloud": Color(0.035, 0.05, 0.07), "glow": Color(0.5, 0.62, 0.75), "glow_power": 0.3, "cover": 0.55,
	"sun_dir": Vector3(-0.5, 0.5, -0.75), "sun": Color(0.55, 0.7, 0.92), "sun_energy": 1.1, "ambient": 2.0, "ambient_col": Color(0.3, 0.4, 0.52),
	"fog": Color(0.2, 0.265, 0.33), "fog_density": 0.013, "fog_sky": 0.8, "scatter": 0.2, "volumetric": 0.003, "shafts": 0.9, "exposure": 1.75, "saturation": 0.85}
const NIGHT := {"high": Color(0.012, 0.02, 0.042), "low": Color(0.05, 0.075, 0.125), "cloud": Color(0.012, 0.018, 0.032), "glow": Color(0.4, 0.5, 0.75), "glow_power": 0.5, "cover": 0.45,
	"sun_dir": Vector3(-0.3, 0.45, -0.85), "sun": Color(0.45, 0.6, 1.0), "sun_energy": 1.7, "ambient": 2.2, "ambient_col": Color(0.2, 0.29, 0.48),
	"fog": Color(0.05, 0.078, 0.14), "fog_density": 0.013, "fog_sky": 0.55, "scatter": 0.15, "volumetric": 0.004, "shafts": 0.8, "exposure": 1.5, "saturation": 0.9}

const FILM := [Vector3(-30, 6.2, -4), Vector3(8, 2.2, 9), 46.0]   # where the village films (tools/menu_shot.gd) begin: eye, target, field of view

var out := "/tmp/stills"
var view: SubViewport
var cam: Camera3D


func _ready() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--only="):
			only = a.trim_prefix("--only=")
	DirAccess.make_dir_recursive_absolute(out)
	for id in ["village", "night", "beach", "wood", "den", "ship", "hollow", "burrow", "greatwood", "cult"]:
		if only == "" or id in only.split(","):
			await _shoot(id)
	print("STILLS DONE")
	get_tree().quit()


func _shoot(id: String) -> void:
	view = SubViewport.new()
	view.size = SIZE / (2 if "--quick" in OS.get_cmdline_user_args() else 1)
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.positional_shadow_atlas_size = 2048
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	cam = Camera3D.new()
	cam.near = 0.1
	cam.far = 400.0
	view.add_child(cam)
	var air: Dictionary
	var far := 90.0
	match id:
		"village", "night":
			var town: Node3D = Dunmarrow.new()
			view.add_child(town)
			town.build(true)
			town.night(true)
			air = DUSK if id == "village" else NIGHT
			_aim(town.at3(Vector2(FILM[0].x, FILM[0].z), FILM[0].y), town.at3(Vector2(FILM[1].x, FILM[1].z), FILM[1].y), FILM[2])
			for h in Dunmarrow.HOUSES:
				Mood.smoke(view, town.at3(h["at"], 5.6), 26, 1.5, Vector3(0.15, 0.1, 0.15), Color(0.5, 0.56, 0.62, 0.10), 0.9, 7.0)
		"beach", "wood", "den":
			var land := Wilds.new()
			view.add_child(land)
			land.build(id != "den")
			if id == "beach":
				air = WildScreen.air("beach").merged({"volumetric": 0.002, "exposure": 2.5}, true)
				_aim(Vector3(-2.5, land.height(-2.5, -1.0) + 3.2, -1.0), Vector3(-6.0, 1.6, 20.0), 58.0)
			elif id == "wood":
				air = WildScreen.air("forest").merged({"fog": Color(0.09, 0.13, 0.135), "exposure": 1.0, "volumetric": 0.0025, "sun": Color(0.6, 0.75, 0.78), "low": Color(0.13, 0.17, 0.18)}, true)
				_aim(Vector3(1.0, land.height(1.0, -73.0) + 1.9, -73.0), Vector3(0, land.height(0, -90) + 2.4, -90), 58.0)
			else:
				air = WildScreen.air("lair").merged({"exposure": 2.2, "volumetric": 0.006}, true)
				_aim(Vector3(1.0, 1.9, -436.0), Vector3(-1.0, 1.7, -452.0), 66.0)
				far = 34.0
		"hollow", "burrow":
			var land := Hollow.new()
			view.add_child(land)
			land.build(id == "hollow")
			air = HollowScreen.night(id)
			if id == "hollow":
				_aim(land.at3(Vector2(299.6, -42.6), 1.7), land.at3(Vector2(299.4, -50.0), 2.7), 62.0)
			else:
				air = air.merged({"exposure": 2.3}, true)
				_aim(Vector3(302.9, 1.25, -421.9), Vector3(299.2, 1.35, -430.0), 66.0)
				far = 34.0
		"greatwood":
			var land := Greatwood.new()
			view.add_child(land)
			land.build(true)
			land.night(true)
			air = GreatwoodScreen.weather(false)
			_aim(land.at3(Vector2(1007.6, -42.0), 1.7), land.at3(Vector2(1010.5, -78.0), 5.0), 58.0)
		"cult":
			var land := Cult.new()
			view.add_child(land)
			land.build(false)
			air = CultScreen.night().merged({"exposure": 2.1}, true)
			for who in [["host", Vector2(0.9, -62.0), 0.1], ["singer", Vector2(-2.5, -63.6), 0.5], ["porter", Vector2(3.3, -64.6), -0.4]]:
				var a := Actor.person(Cast.CULT[who[0]]["body"], "", ["crook"] if who[0] == "host" else [], Cast.CULT[who[0]])
				land.add_child(a)
				a.snap(land.at3(Cult.put(who[1])), who[2])
				a.behave("breathe")
				a.pose("staff" if who[0] == "host" else "stand", 0.0)
			_aim(land.at3(Cult.put(Vector2(-0.5, -57.2)), 1.45), land.at3(Cult.put(Vector2(0.1, -66.0)), 1.95), 62.0)
			far = 34.0
		"ship":
			air = {"high": Color(0.02, 0.028, 0.04), "low": Color(0.09, 0.11, 0.135), "cloud": Color(0.012, 0.016, 0.022), "cover": 0.55, "speed": 1.0, "glow": Color(0.45, 0.55, 0.7), "glow_power": 0.5,
				"sun_dir": Vector3(0.6, 0.4, 0.5), "ambient": 0.9, "ambient_col": Color(0.38, 0.48, 0.6), "fog": Color(0.05, 0.065, 0.08), "fog_density": 0.012, "volumetric": 0.002,
				"sun": Color(0.55, 0.68, 0.9), "sun_energy": 1.6, "exposure": 1.7, "saturation": 0.8}
			var ship := Ship.make()
			view.add_child(ship)
			ship.rotation = Vector3(0.05, 0, 0.09)
			var sea := Kit.sea(view, Vector2(240, 240), Vector3(0, -2.0, 0), 1.0)
			(sea.material_override as ShaderMaterial).set_shader_parameter("swell", 1.5)
			(sea.material_override as ShaderMaterial).set_shader_parameter("hole", 1.0)
			(sea.material_override as ShaderMaterial).set_shader_parameter("ship_inv", ship.global_transform.affine_inverse())
			_aim(Vector3(-20.0, 1.7, 16.0), Vector3(8.0, 4.2, 5.0), 60.0)
	var mood := Mood.make(view, air)
	for n in view.get_children():   # the puddles show the sky
		if n.has_method("mirror"):
			n.mirror(air.merged({"fog": (air["fog"] as Color).darkened(0.65), "glow_power": 0.08}, true))
	var e: Environment = mood["env"]
	e.ssao_enabled = true
	e.ssao_radius = 1.2
	e.ssao_intensity = 2.4
	e.volumetric_fog_enabled = true
	e.volumetric_fog_density = air.get("volumetric", 0.01)
	e.volumetric_fog_albedo = Color(0.7, 0.78, 0.85)
	e.volumetric_fog_anisotropy = 0.5
	e.volumetric_fog_length = 80.0
	e.volumetric_fog_ambient_inject = 0.15
	(mood["sun"] as DirectionalLight3D).directional_shadow_max_distance = 90.0
	for i in 14:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png(out.path_join(id + ".png"))
	# the same view again, as distance
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(2, 2)
	q.mesh = qm
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = DEPTH
	m.set_shader_parameter("far", far)
	m.render_priority = 100
	q.material_override = m
	q.extra_cull_margin = 9999.0
	cam.add_child(q)
	q.position = Vector3(0, 0, -1)
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	e.tonemap_exposure = 1.0
	e.adjustment_enabled = false
	e.glow_enabled = false
	e.volumetric_fog_enabled = false
	e.fog_enabled = false
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png(out.path_join(id + "_depth.png"))
	print("STILL ", id)
	view.queue_free()
	await get_tree().process_frame


func _aim(from: Vector3, to: Vector3, fov: float) -> void:
	cam.fov = fov
	cam.look_at_from_position(from, to)
	cam.current = true
