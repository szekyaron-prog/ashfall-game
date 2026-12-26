extends Node
## Test player for the wild screen: walks a route, using things on the way, the way a person would.
## params: "bot": [["go", x, z], ["use", "id"], ["look", yaw_deg, pitch_deg], ["wait", s], ["weapon", "longsword"]]

var w: WildScreen
var plan := []
var fast := true
var eye: Camera3D


func run(screen: WildScreen, steps: Array) -> void:
	w = screen
	plan = steps
	while not w.play:
		await get_tree().process_frame
	_watch()
	for s in plan:
		if not is_instance_valid(w) or w.is_queued_for_deletion():
			var c = Game.main.current      # it walked out of one place and into another
			print("BOT LEFT FOR ", Game.main.current_name, " at ", c.get("pos"), " night=", c.get("night"), " play=", c.get("play"))
			var now = get_parent().get_parent().current
			print("BOT ELSEWHERE screen=%s zone=%s pos=%s" % [get_parent().get_parent().current_name, now.get("zone"), now.get("pos")])
			return
		match s[0]:
			"go": await _go(Vector2(s[1], s[2]))
			"use": await _use(s[1])
			"wait": await get_tree().create_timer(s[1]).timeout
			"book": w.book.close() if s[1] == "" else w._open_book(s[1])      # ["book", "map"], ["book", ""]
			"weapon": w.arm(s[1])
			"reload": await _reload()
			"look":
				w.yaw_t = deg_to_rad(s[1])
				w.pitch_t = deg_to_rad(s[2])
			"swing": w.strike_motion(randf() < 0.5)
			"face":   # stand in front of a villager, close, with a light on them
				var a = w.get("people")[s[1]] if s[1] is String else w.get("folk")[int(s[1])]
				var f: Vector3 = a.global_position + a.global_basis.z.normalized() * 1.9
				w.pos = Vector2(f.x, f.z)
				w.yaw_t = atan2(a.global_position.x - f.x, a.global_position.z - f.z)
				w.pitch_t = -0.12
				var li := OmniLight3D.new()
				li.light_energy = 1.5
				li.omni_range = 5.0
				w.land.add_child(li)
				li.global_position = f + Vector3(0.6, 2.1, 0)
			"cam":   # look from anywhere: ["cam", x, y, z, target x, y, z, fov]
				if eye == null:
					eye = Camera3D.new()
					w.land.add_child(eye)
				eye.far = 400.0
				eye.fov = s[7] if s.size() > 7 else 60.0
				var up: float = w.land.height(s[1], s[3]) if w.zone == "greatwood" else 0.0      # in the big forest heights count from the ground
				var up2: float = w.land.height(s[4], s[6]) if w.zone == "greatwood" else 0.0
				eye.global_position = Vector3(s[1], s[2] + up, s[3])
				eye.look_at(Vector3(s[4], s[5] + up2, s[6]))
				eye.make_current()
			"clear": _clear()
			"pick":           # a number, or pieces of the answers to give: ["pick", ["father", "Goodbye"]], the last option when none fits
				var want = s[1]
				w.set("test_pick", want if not want is Array else func(options: Array) -> int:
					for k in want:
						for i in options.size():
							if k in options[i]:
								print("BOT SAYS ", options[i])
								return i
					return options.size() - 1)
			"free":
				var t := 0.0
				var round_ := -1
				while is_instance_valid(w) and (w.busy or not w.play) and w.end_card <= 0.0 and t < 90.0:
					await get_tree().process_frame
					t += get_process_delta_time()
					if is_instance_valid(w) and w.fight != null and w.fight.on:       # a fight takes as long as it takes, but a round does not
						if w.fight.rounds != round_:
							round_ = w.fight.rounds
							t = 0.0
							_tell()
				if not is_instance_valid(w):
					print("BOT FIGHT LOST")
					return
				if t >= 90.0:
					print("BOT NEVER FREE")
			"state":
				print("BOT HAND weapon=%s sheathed=%s away=%.2f" % [w.state["weapon"], w.state.get("sheathed", false), w.hands.away])
				print("BOT STATE clues=%s unease=%s stress=%s night=%s end=%.1f" % [w.state["flags"].keys().filter(func(k): return k.begins_with("clue_")), w.state.get("unease", 0), w.state["stress"], w.get("night"), w.end_card])
			"key":
				var e := InputEventKey.new()
				e.keycode = int(s[1])
				e.pressed = true
				w.key(e)
			"passage": _passage(int(s[1]))
			"weak":      # enemies near their end
				for n in w.fight.foes:
					n.hp = int(s[1])
			"hold": Fight.by_itself = false      # the fight waits for the steps that follow
			"act": await w.fight.act(s[1])
			"walk": await w.fight.go_there(Vector2(s[1], s[2]))
			"tell": _tell()
			"where":
				print("BOT WHERE ", w.fight.allies.map(func(a): return [a.title, a.at, a.doll.position, a.doll.visible]), " body ", w.body.visible, w.body.position)
			"point":      # the mouse over a spot on the ground, seen from above
				get_viewport().warp_mouse(w.get_global_transform_with_canvas() * w.camera.unproject_position(w.top.ground(Vector2(s[1], s[2]))))
			"view":       # 0 first person, 1 third person, 2 from above
				w.change_view(int(s[1]))
			"zoom":       # ["zoom", metres, yaw in degrees]
				w.top.dist_t = float(s[1])
				if s.size() > 2:
					w.top.yaw_t = deg_to_rad(s[2])
			"tap":        # a click on the ground from above, and the walk there: ["tap", x, z]
				w.outlook.send(Vector2(s[1], s[2]))
				await _arrive(Vector2(s[1], s[2]), 0.8)
			"taps":       # the same for a thing, which is then used
				for q in w.things:
					if q["id"] == s[1]:
						w.outlook.send(Outlook._flat(q), q)
						var t := 0.0
						while is_instance_valid(w) and w.outlook.errand != null and t < 60.0:
							await get_tree().process_frame
							t += get_process_delta_time()
						print("BOT TAPPED ", s[1], " busy=", w.busy if is_instance_valid(w) else "left", " from ", w.pos if is_instance_valid(w) else null)
						while is_instance_valid(w) and w.busy and w.end_card < 1.0:
							await get_tree().process_frame
						break
			"begin": w.fight.begin()
			"quit": get_tree().quit()
			"shot":      # ["shot", "/tmp/a.jpg"]
				if RenderingServer.render_loop_enabled:
					await RenderingServer.frame_post_draw
				else:
					for i in 3:
						RenderingServer.force_draw(false)
				get_viewport().get_texture().get_image().save_jpg(s[1], 0.88)
			"turn":      # until someone of the party is to choose
				while not w.fight.choosing:
					await get_tree().process_frame
			"meet":      # ["meet", "wolves", level, metres ahead]: an encounter, here and now
				var how: String = await w.start_encounter(s[1], w.pos + Vector2(sin(w.cam_yaw), cos(w.cam_yaw)) * float(s[3] if s.size() > 3 else 6.0), int(s[2]) if s.size() > 2 else 0)
				print("BOT MET ", s[1], " ", how, " rounds=", w.fight.rounds if is_instance_valid(w) else -1, " hp=", w.state["hp"] if is_instance_valid(w) else -1, " xp=", w.state["xp"] if is_instance_valid(w) else -1)
			"meeting":   # the same, while the steps that follow go on; ["until", rounds] waits for the fight
				w.start_encounter(s[1], w.pos + Vector2(sin(w.cam_yaw), cos(w.cam_yaw)) * 6.0, int(s[2]))
			"until":
				while is_instance_valid(w) and (w.fight == null or not w.fight.on or w.fight.rounds < int(s[1]) or not w.fight.choosing):
					await get_tree().process_frame
			"small":     # a coarser world, drawn only for the shots: for pictures without a graphics card
				RenderingServer.render_loop_enabled = false
				w.viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
				w.viewport.scaling_3d_scale = float(s[1])
			"menu":      # the level menu with its first choices made
				var lm: LevelMenu = w.panel
				lm.toggle(Levels.data()["advancements"][0])
				lm.toggle(Levels.data()["advancements"][1])
				lm.toggle_trait("agility")
				lm.toggle_card(lm.offer[0])
			"level":     # up to a level, with the first choices there are
				while Levels.of(w.hero_c) < int(s[1]):
					w.state["xp"] = Levels.needed(Levels.of(w.hero_c) + 1)
					w.level_up()
					var m: LevelMenu = w.panel
					m.picks = ["traits", "hp"] if m.level == 2 else ["evasion", "hp"]
					m.traits = m._free_traits().slice(0, 2) if m.level == 2 else []
					m.cards = m.offer.slice(0, 1)
					m.take()
			"brawl": await _brawl(s[1], s[2] if s.size() > 2 else 0.0)      # ["brawl", ["cultist", "bandit"], stop after s]
			"fight":
				var round_ := -1
				var since := 0   # frames: a round that never ends is a fault
				while is_instance_valid(w) and not w.flag("stag_dead" if w.zone == "hollow" else "won"):
					if w.fight.rounds != round_:
						round_ = w.fight.rounds
						since = Engine.get_process_frames()
						_tell()
					elif Engine.get_process_frames() - since == 3000:
						print("BOT FIGHT STUCK")
						_tell()
					await get_tree().process_frame
				if not is_instance_valid(w):
					print("BOT FIGHT LOST")
	print("BOT DONE zone=%s pos=%s flags=%s" % [w.zone, w.pos, w.state["flags"].keys()])


## Nobody may take a step outside their own turn. Being thrown by a blow is no step of theirs.
func _watch() -> void:
	var was := {}
	var steps := 0
	var cur: Fighter
	while is_instance_valid(w):
		await get_tree().process_frame
		if not is_instance_valid(w):
			return
		var f := w.fight
		if f == null or not f.from_above() or f.over or f.cur != cur:      # a last step in the frame the turn went on
			cur = f.cur if f else null
			was.clear()
			continue
		for n in f.foes + f.allies:
			var at: Vector3 = n.node().global_position
			var here := Vector2(at.x, at.z)
			if was.has(n) and here.distance_to(was[n]) > 0.01 and n != f.cur and not n.down:
				steps += 1
				if (f.choosing or n is Foe and f.cur is Foe) and steps < 20:
					print("BOT FAIL ", n.title, " moved in the turn of ", f.cur.title if f.cur else "nobody", " choosing=", f.choosing, " by ", snappedf(here.distance_to(was[n]), 0.001))
			was[n] = here


func _arrive(p: Vector2, near: float) -> void:
	var t := 0.0
	while is_instance_valid(w) and (w.outlook.paths.busy or not w.outlook.way.is_empty()) and t < 90.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	if is_instance_valid(w):
		print("BOT TAP ", "there" if w.pos.distance_to(p) < near else "NOT THERE", " wanted ", p, " is at ", w.pos, " after ", snappedf(t, 0.1))


func _tell() -> void:
	var f := w.fight
	var line := func(x): return "%s %s" % [x.title, "down" if x.down else ("hp %d+%d" % [x.health(), int(x.state["armor"])] if x is Ally else "hp %d" % x.hp)]
	print("BOT FIGHT t=%.0f round=%d turn=%s left=%.1f choosing=%s fear=%d | %s | %s" % [w.time, f.rounds, f.cur.title if f.cur else "-", f.left, f.choosing, f.fear, f.allies.map(line), f.foes.map(line)])


## A fight against people, here and now, for trying the rules out.
func _brawl(who: Array, secs: float) -> void:
	var f := Fight.new()
	f.setup(w)
	f.arena = w.pos + Vector2(sin(w.cam_yaw), cos(w.cam_yaw)) * 5.0
	f.radius = 9.0
	for i in who.size():
		var a := w._person(Cast.CREW[i % Cast.CREW.size()])
		a.set_weapons([{"bandit_archer": "shortbow", "cult_brute": "battleaxe", "cult_priest": "greatstaff"}.get(who[i], "longsword")])
		var p := w.land.settle(f.arena + Vector2(2.6 * (i - (who.size() - 1) / 2.0), 2.0).rotated(-w.cam_yaw))
		a.snap(Vector3(p.x, w.land.height(p.x, p.y), p.y), w.cam_yaw + PI)
		f.foe(who[i], a)
	w.fight = f
	if secs > 0.0:   # the steps that follow go on in the fight
		f.begin()
		await get_tree().create_timer(secs).timeout
		_tell()
		return
	var state := {"over": false, "won": false}
	var go := func():
		state["won"] = await f.begin()
		state["over"] = true
	go.call()
	var round_ := -1
	while is_instance_valid(w) and not state["over"]:
		if f.rounds != round_:
			round_ = f.rounds
			_tell()
		await get_tree().process_frame
	var now = get_parent().get_parent().current
	print("BOT BRAWL won=%s screen=%s hp=%s pos=%s eyes=%s" % [state["won"], is_instance_valid(w), now.state["hp"] if now is WildScreen else "-", now.pos if now is WildScreen else "-", now.hero_c.get("name", "") if now is WildScreen else "-"])


## Lays the dead beast in many places in its den and looks for a way on foot to the exit.
func _passage(n: int) -> void:
	var shut := 0
	var goal := Vector2(2.2, -469.0)
	for i in n:
		var a := randf() * TAU
		var at: Vector2 = w.land.settle(Vector2(0, -448) + Vector2(cos(a), sin(a)) * randf() * 9.0)
		var from: Vector2 = w.land.settle(at + Vector2(0, 3.0).rotated(randf_range(-1.2, 1.2)))
		w.land.block(at, 1.1)
		from = w.land.settle(from)
		var seen := {Vector2i.ZERO: true}
		var todo := [Vector2i.ZERO]
		var ok := false
		while not todo.is_empty() and not ok and seen.size() < 9000:
			var c: Vector2i = todo.pop_back()
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = c + d
				if seen.has(q):
					continue
				seen[q] = true
				var p := from + Vector2(q) * 0.25
				if w.land.settle(p).distance_to(p) < 0.03:
					todo.append(q)
					if p.distance_to(goal) < 2.4:
						ok = true
		if not ok:
			shut += 1
			print("BOT SHUT IN beast=%s from=%s cells=%d" % [at, from, seen.size()])
		var b = w.land.blocks.pop_back()
		for k in w.land.cells:
			w.land.cells[k].erase(b)
	print("BOT PASSAGE tried=%d shut=%d" % [n, shut])


func _go(p: Vector2) -> void:
	var t := 0.0
	var best := 1e9
	while is_instance_valid(w) and w.pos.distance_to(p) > 0.5:
		await get_tree().process_frame
		if not is_instance_valid(w):
			return
		t += get_process_delta_time()
		var d := p - w.pos
		if w.play:
			w.yaw_t = lerp_angle(w.yaw_t, atan2(d.x, d.y), minf(1.0, get_process_delta_time() * 3.0))
			w.pitch_t = lerpf(w.pitch_t, -0.05, 0.05)
			var f := Vector2(sin(w.cam_yaw), cos(w.cam_yaw))
			var n := d.normalized()
			w.bot_wish = {"dir": Vector2(n.dot(Vector2(-f.y, f.x)), n.dot(f)), "run": fast and d.length() > 2.5}
		if d.length() < best - 0.4:
			best = d.length()
			t = 0.0
		if t > 9.0:
			print("BOT STUCK at %s going to %s by %s" % [w.pos, p, w.land.blocks.filter(func(b): return b[0].distance_to(w.pos) < b[1] + 1.2)])
			break
	if is_instance_valid(w):
		w.bot_wish = {"dir": Vector2.ZERO}


## Saves, opens Load Game, picks the top slot and compares what comes back.
func _reload() -> void:
	var saved := w.save_now("Manual Save")
	var a := JSON.stringify(w.state)
	var main = get_parent().get_parent()
	Game.go("load")
	while main.current_name != "load":
		await get_tree().process_frame
	await get_tree().create_timer(1.2).timeout
	print("BOT LOAD LIST ", main.current.saves.slice(0, 2).map(func(s): return [s["name"], s["kind"], s["progress"]]))
	main.current.load_slot(0)
	while not main.current_name in ["wild", "village", "hollow", "greatwood", "cult"]:
		await get_tree().process_frame
	w = main.current
	while not w.play:
		await get_tree().process_frame
	var b := JSON.stringify(w.state)
	print("BOT RELOAD saved=%s same=%s at=%s things=%s" % [saved, a == b, w.pos, w.things.map(func(t): return t["id"])])
	if a != b:
		print("BOT DIFF ", a, " | ", b)


func _use(id: String) -> void:
	for t in w.things:
		if t["id"] == id:
			for again in 3:                  # whoever walks about may have walked on
				var at: Vector3 = t["at"]
				var dir := Vector2(at.x, at.z) - w.pos
				if dir.length() > t["r"] - 0.3:
					await _go(Vector2(at.x, at.z) - dir.normalized() * (float(t["r"]) - 0.8))
				for i in 40:
					var a := WorldScreen.aim_at(w.cam_p, t["at"])
					w.yaw_t = a.x
					w.pitch_t = a.y
					await get_tree().process_frame
				if w.near_thing != null and w.near_thing["id"] == id:
					break
			if w.near_thing == null or w.near_thing["id"] != id:
				print("BOT CANNOT USE ", id, " near=", w.near_thing["id"] if w.near_thing else "none", " from ", w.pos)
			w.use()
			await get_tree().create_timer(0.3).timeout
			while is_instance_valid(w) and w.busy and w.end_card < 1.0:
				await get_tree().process_frame
			if is_instance_valid(w):
				print("BOT USED ", id)
			return
	print("BOT NO SUCH THING ", id)


## Is anyone standing in a wall or a barrel, and can everything be walked to?
func _clear() -> void:
	var spots := {}
	for t in w.things:
		spots["thing " + t["id"]] = [Vector2(t["at"].x, t["at"].z), maxf(1.0, float(t["r"]))]
	for id in (w.get("people") if w.get("people") else {}):
		var q: Vector3 = w.get("people")[id].global_position
		spots["person " + id] = [Vector2(q.x, q.z), 1.6]
	for i in (w.get("folk").size() if w.get("folk") else 0):
		var q: Vector3 = w.get("folk")[i].global_position
		spots["folk %d" % i] = [Vector2(q.x, q.z), 1.6]
	for r in (w.ROUNDS if w.zone == "village" else []):
		for p in r:
			spots["round %s" % p] = [p, 0.5]
	for id in spots:
		var p: Vector2 = spots[id][0]
		if not id.begins_with("thing") and w.land.settle(p).distance_to(p) > 0.12:
			print("BOT BLOCKED ", id, " at ", p, " pushed ", w.land.settle(p) - p)
	var seen := {}
	var org: Vector2 = w.land.settle(w.pos)
	var todo := [Vector2i.ZERO]
	seen[Vector2i.ZERO] = true
	var big: bool = w.zone == "greatwood"
	var step := 0.5 if big else 0.3
	while not todo.is_empty() and seen.size() < (400000 if big else 200000):
		var c: Vector2i = todo.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = c + d
			if seen.has(q):
				continue
			seen[q] = false
			var p := org + Vector2(q) * step
			if (big or absf(p.x - org.x) < 135) and (absf(p.y) < 130 or (p.y < -300.0 and p.y > -490.0)) and w.land.settle(p).distance_to(p) < 0.04:
				seen[q] = true
				todo.append(q)
	var free := []
	for q in seen:
		if seen[q]:
			free.append(org + Vector2(q) * step)
	for id in spots:
		var near := 1e9
		for p in free:
			near = minf(near, p.distance_to(spots[id][0]))
		if near > spots[id][1]:
			print("BOT OUT OF REACH ", id, " at ", spots[id][0], " nearest ", snappedf(near, 0.1))
	print("BOT CLEAR checked=%d free=%d" % [spots.size(), free.size()])