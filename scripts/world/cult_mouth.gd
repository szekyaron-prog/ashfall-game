class_name CultMouth
## The way into the cave of the Table, for any land:
##   CultMouth.build(self, Vector2(1102, -92), -0.94)       where the hole is, and which way it looks
## Keeps about five metres round it for itself. Coming back out, the player stands in front of it again.


static func build(w: WildScreen, at: Vector2, yaw: float) -> Node3D:
	w.lines.merge(Linnet.tale()["narration"])
	var land := w.land
	var g := Node3D.new()
	g.name = "CultMouth"
	land.add_child(g)
	g.position = Vector3(at.x, land.height(at.x, at.y), at.y)
	g.rotation.y = yaw
	var face := Vector2(sin(yaw), cos(yaw))
	var side := Vector2(face.y, -face.x)
	var spot := func(x: float, z: float) -> Vector2: return at + side * x + face * z
	var low := func(x: float, z: float) -> float:        # the ground there, seen from the hole
		var q: Vector2 = spot.call(x, z)
		return land.height(q.x, q.y) - g.position.y
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.albedo_color = Color(0.006, 0.004, 0.003)
	dark.disable_fog = true
	Kit.ball(g, 1.0, Vector3(0, 0.75, -1.15), dark, Vector3(1.35, 1.45, 0.45))
	# the rock it is in: big blocks behind and above, broken ones at the sides
	for r in [[-2.1, 0.5, -0.9, 1.5], [2.15, 0.45, -0.8, 1.55], [-1.5, 1.9, -1.2, 1.25], [1.55, 1.95, -1.15, 1.3], [0.05, 2.75, -1.2, 1.5], [-2.9, 1.5, -2.2, 1.9], [3.0, 1.6, -2.1, 1.9], [0.7, 3.5, -2.3, 1.9], [-1.0, 3.4, -2.4, 1.8],
			[0.0, 1.9, -3.6, 2.9], [-3.6, 0.2, -0.4, 0.9], [3.5, 0.2, -0.2, 0.95], [-1.7, 0.1, 0.7, 0.5], [1.95, 0.05, 0.8, 0.45]]:
		var m := Kit.shape(g, Kit.rock_mesh(int(absf(r[0] * 7.0 + r[1] * 3.0)) % 7, 0.42, 26), Vector3(r[0], r[1] + minf(0.0, low.call(r[0], r[2])), r[2]), land.rock_m)
		m.scale = Vector3(1.0, 0.86, 0.95) * r[3] * 0.72
		m.rotation = Vector3(r[0], r[1] * 2.0, r[2])
	for b in [[-1.9, -0.8, 0.9], [1.95, -0.8, 0.9], [0.0, -2.2, 1.6], [-3.0, -1.8, 1.4], [3.0, -1.8, 1.4], [-3.4, -0.4, 0.6], [3.4, -0.3, 0.6]]:
		land.block(spot.call(b[0], b[1]), b[2])
	for i in 13:                # roots down over it, none of them straight
		var x := (i - 6) * 0.25
		var out := absf(i - 6) / 6.0
		var end := lerpf(1.75, -0.1, smoothstep(0.35, 0.8, out)) + 0.3 * sin(i * 2.3)
		var was := Vector3(x * 1.1, 2.75 - 0.5 * out, -0.85)
		var thick := 0.022 + 0.05 * out * (0.7 + 0.5 * absf(sin(i * 1.7)))
		for k in 6:
			var f := (k + 1) / 6.0
			var to := Vector3(x * (1.1 + 0.25 * sin(f * PI) * out) + 0.09 * sin(i * 3.1 + f * 7.0), lerpf(2.75 - 0.5 * out, end, f), -0.85 + 0.8 * sqrt(f) + 0.06 * sin(i * 5.3 + f * 6.0))
			Kit.beam(g, was, to, thick * (1.1 - 0.55 * f), land.bark_m["dead"], 7)
			Kit.ball(g, thick * (1.06 - 0.55 * f), to, land.bark_m["dead"])
			was = to
	Kit.bake(g)
	# poles with a rope between them, and heads that all look at whoever is coming
	for s in [-1.0, 1.0]:
		var y: float = low.call(s * 2.5, 1.7)
		Kit.beam(g, Vector3(s * 2.5, y - 0.2, 1.7), Vector3(s * 2.25, y + 3.0, 1.5), 0.055, land.bark_m["dead"], 7)
		Kit.beam(g, Vector3(s * 2.25, y + 2.95, 1.5), Vector3(s * 0.9, y + 3.3, 1.2), 0.035, land.bark_m["dead"], 6)
		land.block(spot.call(s * 2.5, 1.7), 0.15)
		for k in 2:
			GoatHead.hang(g, Vector3(s * (1.1 + 0.75 * k), y + 3.2 - 0.14 * k, 1.25 + 0.14 * k), 0.75 + 0.35 * k, 0.0, 1.1, k + (1 if s > 0.0 else 0))
	# today's loaf
	var ly: float = low.call(1.35, 1.35)
	var slab := Kit.shape(g, Kit.rock_mesh(2, 0.2, 18), Vector3(1.35, ly + 0.12, 1.35), land.rock_m)
	slab.scale = Vector3(0.42, 0.2, 0.32)
	Kit.ball(g, 0.12, Vector3(1.28, ly + 0.38, 1.35), Kit.mat(Color(0.3, 0.17, 0.08), 0.9, 0.0, "grain_n", 3.0), Vector3(1.2, 0.65, 0.9))
	Kit.cyl(g, 0.05, 0.075, 0.2, Vector3(1.55, ly + 0.42, 1.3), Kit.mat(Color(0.16, 0.1, 0.07), 0.8), Vector3.ZERO, 14)
	# somebody has left a light on
	var l := Kit.lamp(g, Vector3(0.25, 0.9, -0.35), Color(1.0, 0.52, 0.22), 1.6, 5.5)
	l.set_script(preload("res://scripts/world/flicker.gd"))
	l.set("base", 1.6)
	w.thing("cult_loaf", "Look at the loaf", spot.call(1.35, 1.35), 0.4, func(): await w._read_once("c_mouth", "c_mouth"), func(): return not w.flag("c_mouth"), true, 2.2)
	w.thing("cult_mouth", "Go into the cave", spot.call(0.0, 0.1), 1.0, go_in.bind(w, spot.call(0.0, 2.7), yaw), Callable(), false, 2.8)
	return g


static func go_in(w: WildScreen, back_at: Vector2, yaw: float) -> void:
	w.busy = true
	w.play = false
	w.vel = Vector2.ZERO
	w.narrate(w.line("c_mouth_heads"), true)
	await w.fade_wait(1.0, 1.5)
	w.state["cult_from"] = {"screen": Game.main.current_name if Game.main else "wild", "zone": w.zone, "pos": [back_at.x, back_at.y], "yaw": yaw}
	w.state["zone"] = "cult"
	w.state["pos"] = [600.0, -0.9]
	w.state["yaw"] = PI
	Game.go("cult", {"character": w.hero_c, "path": w.path_name, "run": w.run_id, "state": w.state})
