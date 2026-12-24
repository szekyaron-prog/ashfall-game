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
	for s in plan:
		if not is_instance_valid(w) or w.is_queued_for_deletion():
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
				eye.global_position = Vector3(s[1], s[2], s[3])
				eye.look_at(Vector3(s[4], s[5], s[6]))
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
				while is_instance_valid(w) and (w.busy or not w.play) and w.end_card <= 0.0 and t < 90.0:
					await get_tree().process_frame
					t += get_process_delta_time()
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
			"weak": w.fight.hp = int(s[1])      # an enemy near its end
			"fight":
				var round_ := -1
				var since := 0   # frames: a round that never ends is a fault
				while is_instance_valid(w) and not w.flag("stag_dead" if w.zone == "hollow" else "won"):
					if w.fight.rounds != round_:
						round_ = w.fight.rounds
						since = Engine.get_process_frames()
						print("BOT FIGHT t=%.0f round=%d hp=%s beast=%s" % [w.time, round_, w.state["hp"], w.fight.get("hp")])
					elif Engine.get_process_frames() - since == 1500:
						print("BOT FIGHT STUCK t=%.0f round=%d turn=%s choosing=%s acted=%s over=%s hp=%s tail_up=%s swift=%s splash=%s" % [w.time, round_, w.fight.turn, w.fight.choosing, w.fight.acted, w.fight.over, w.state["hp"], w.fight.tail_up, w.fight.swift, w.fight.splash])
					await get_tree().process_frame
				if not is_instance_valid(w):
					print("BOT FIGHT LOST")
	print("BOT DONE zone=%s pos=%s flags=%s" % [w.zone, w.pos, w.state["flags"].keys()])


## Lays the dead beast in many places in its den and looks for a way on foot to the exit.
func _passage(n: int) -> void:
	var shut := 0
	var goal := Vector2(2.2, -469.0)
	for i in n:
		var a := randf() * TAU
		var at: Vector2 = w.fight._inside(Vector2(0, -448) + Vector2(cos(a), sin(a)) * randf() * 9.0)
		var from: Vector2 = w.fight._inside(at + Vector2(0, 3.0).rotated(randf_range(-1.2, 1.2)))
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
	while not main.current_name in ["wild", "village", "hollow", "cult"]:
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
	while not todo.is_empty() and seen.size() < 120000:
		var c: Vector2i = todo.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = c + d
			if seen.has(q):
				continue
			seen[q] = false
			var p := org + Vector2(q) * 0.3
			if absf(p.x - org.x) < 60 and (absf(p.y) < 130 or (p.y < -300.0 and p.y > -490.0)) and w.land.settle(p).distance_to(p) < 0.04:
				seen[q] = true
				todo.append(q)
	var free := []
	for q in seen:
		if seen[q]:
			free.append(org + Vector2(q) * 0.3)
	for id in spots:
		var near := 1e9
		for p in free:
			near = minf(near, p.distance_to(spots[id][0]))
		if near > spots[id][1]:
			print("BOT OUT OF REACH ", id, " at ", spots[id][0], " nearest ", snappedf(near, 0.1))
	print("BOT CLEAR checked=%d free=%d" % [spots.size(), free.size()])