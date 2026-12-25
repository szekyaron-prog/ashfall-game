class_name Byways
extends Node
## The people beside the roads of the Harrow Wood, what can be found off them, and the small quests that
## come of it (assets/data/byways.json and quests_byways.json; every flag begins with b_).
##   Byways.place(self)      in the forest, once its land and body are there
##   Byways.words(tale)      in Dunmarrow, right after dunmarrow.json is read: what Tibb and Mosk ask for
##   Byways.settle_up(self)  in Dunmarrow, once its land is there: hands over what was promised
## Places are given in metres of the forest, whatever stands there: everything is set on ground one can walk on.

const DATA := "res://assets/data/byways.json"
const NEAR := 62.0            # further off than this nobody is drawn, moved or animated
const ALL := {      # who, where, what they look at, how they stand, and the flag after which they are gone
	"tobin": {"at": Vector2(961.4, 9.6), "to": Vector2(959.0, 7.2), "pose": "sit", "seat": true, "label": "Talk to the man with the shoes"},
	"gunn": {"at": Vector2(1001.0, 14.6), "to": Vector2(1004.0, 4.0), "pose": "shade_eyes", "label": "Talk to the woman shouting at the trees"},
	"osk": {"at": Vector2(0, 2.0), "by": "lea_grave", "to": Vector2.ZERO, "pose": "weary", "label": "Talk to the old man by the stone"},
	"pim": {"at": Vector2(986.4, -10.6), "to": Vector2(982.0, -4.0), "pose": "proud", "label": "Talk to the boy by the cart"},
	"dunstan": {"at": Vector2(952.6, 58.8), "to": Vector2(948.0, 70.0), "pose": "huddle", "rock": 1.5, "label": "Talk to the man on the rock", "gone": "b_dun_down"},
	"washer": {"at": Vector2(1045.6, -26.0), "to": Vector2(1050.0, -26.0), "pose": "kneel", "label": "Talk to the woman washing", "gone": "washer_gone"},
	"una": {"at": Vector2(1007.6, 25.0), "to": Vector2(1012.0, 25.0), "pose": "arms_crossed", "label": "Talk to the two women with the door", "gone": "b_door_gone"},
	"ebba": {"at": Vector2(1007.6, 27.6), "to": Vector2(1012.0, 27.0), "pose": "weary", "gone": "b_door_gone"}}
## What happens behind the player's back: once [these] hold and the player is so many metres from there, the flag is set.
const AWAY := [["b_note_who|b_note_better", Vector2(971, 19.6), 80.0, "b_night_passed"], ["b_candle", Vector2(965.6, 20.4), 70.0, "b_candle_gone"],
	["b_washed", Vector2(1045.6, -26), 42.0, "washer_gone"], ["b_door", Vector2(1007.6, 26), 48.0, "b_door_gone"]]
## Seen from the path: [flag, narration, where, within]
const SEEN := [["b_saw_fall", "b_fall_seen", Vector2(1044, -192), 21.0], ["b_saw_fall", "b_fall_seen", Vector2(924, -179), 16.0], ["b_saw_hole", "b_hole_seen", Vector2(1200, -118), 15.0]]
## Where the crow sits down, from Gunn's elbow to its nest.
const PERCHES := [Vector2(1003, 3), Vector2(1013, -8), Vector2(1012, -21), Vector2(1023, -27), Vector2(1032.5, -26.0)]
const TREELESS := 4.2        # so far no branch hangs before them
const BARE := 1.5
const SHY := 6.0
const CART := Vector2(980.2, -10.6)

static var _data := {}

var w: WildScreen
var village := false
var away := {}                # id -> Actor, while they are too far off to be drawn
var crow: Node3D
var perches := []             # the tops of the stakes
var fly := -1.0               # 0 to 1 on the way to the next stake
var from := Vector3.ZERO
var caw := 2.0
var mare: Livestock
var bell := 1.0
var notice := 0.0
var _count := -1


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	return _data


static func words(tale: Dictionary) -> void:
	for id in data()["village"]:
		tale["people"][id]["topics"].append_array(data()["village"][id])


static func settle_up(screen: WildScreen) -> Byways:
	var b := Byways.new()
	b.w = screen
	b.village = true
	screen.land.add_child(b)
	return b


## Takes away what would hide the dead, the mare and the crow. Called while the forest is planted, once everything has its
## place, so that nothing else moves. woods: trees by kind; low: plants by "kind|cell".
static func clear(land: Wilds, woods: Dictionary, low: Dictionary) -> void:
	var spots := [Vector2(952, -33.5)] + PERCHES
	for g in data()["graves"]:
		spots.append(Vector2(g["at"][0], g["at"][1]))
	for set: Dictionary in [woods, low]:
		var r := TREELESS if set == woods else BARE
		for id in set:
			if id == "witchtree":
				continue
			set[id] = set[id].filter(func(t: Transform3D):
				var p := Vector2(t.origin.x, t.origin.z)
				if not spots.any(func(s): return p.distance_to(s) < r):
					return true
				if set == woods:
					land.unblock(p)
				return false)
	for id in low.keys():
		if low[id].is_empty():
			low.erase(id)


static func place(screen: WildScreen) -> Byways:
	var b := Byways.new()
	b.w = screen
	screen.land.add_child(b)
	screen.lines.merge(data()["narration"])
	if screen.cams == null:
		screen.film_talks()
	if not is_instance_valid(screen.near_light):
		screen._eyes_adjust()
	b._people()
	b._finds()
	b._graves()
	b._crow()
	b._mare()
	b._furniture()
	return b


# ---------------- setting it up ----------------
func _at3(p: Vector2, up: float = 0.0) -> Vector3:
	return Vector3(p.x, w.land.height(p.x, p.y) + up, p.y)


func _people() -> void:
	for id in ALL:
		var o: Dictionary = ALL[id]
		if o.has("gone") and w.flag(o["gone"]):
			continue
		var base: Vector2 = w.land.spots[o["by"]] if o.has("by") else Vector2.ZERO
		var at: Vector2 = w.land.settle(base + o["at"])
		var to: Vector2 = base + o["to"]
		var up := 0.0
		if o.has("rock"):
			up = o["rock"]
			var r := Kit.shape(w.land, Kit.rock_mesh(3, 0.3, 24), _at3(at, up - 1.25), w.land.rock_m)
			r.name = "DunstansRock"
			r.scale = Vector3(1.35, 1.2, 1.3)
			w.land.block(at, 1.45)
		elif o.has("seat"):
			var s := Kit.cyl(w.land, 0.26, 0.29, 0.5, _at3(at, 0.2), w.land.bark_m["dead"])
			s.name = "Seat"
			w.land.block(at, 0.35)
		else:
			w.land.block(at, 0.3)
		var a := w._person(Cast.WAYSIDE[id])
		var y: float = _at3(at, up).y
		a.ground = func(_x, _z): return y
		a.snap(Vector3(at.x, y, at.y), atan2(to.x - at.x, to.y - at.y))
		a.pose(o["pose"], 0.0)
		w.people[id] = a
		if o.has("label"):
			var met := w.flag("met_" + id)
			w.thing("way_" + id, "Talk to " + ("the washerwoman" if id == "washer" else id.capitalize()) if met else o["label"], at, up + 1.2, _talk.bind(id), Callable(), false, 3.4 if o.has("rock") else 2.8)


func _finds() -> void:
	for t in data()["things"]:
		var at: Vector2 = ALL[t["at"]]["at"] if t["at"] is String else Vector2(t["at"][0], t["at"][1])
		at = w.land.settle(at)
		if t["id"] == "b_mare":
			at = w.land.settle(at + Vector2(0, 1.4))
		if t.has("flower") and not w.flag(t["id"]):
			var bed := Node3D.new()
			bed.name = t["id"]
			w.land.add_child(bed)
			for i in 6:
				var q := at + Vector2(cos(i * 2.4), sin(i * 2.4)) * 0.13 * i
				w.land.plant(bed, t["flower"], _at3(q, -0.03), i * 1.9, 0.9)
		w.thing(t["id"], t["label"], at, t["up"], _use.bind(t), _offered.bind(t), true, t.get("r", 2.6))


func _offered(t: Dictionary) -> bool:
	return w._open(t) and not w.flag(t["sets"]) and (not t.has("has") or Items.has(w.state, t["has"]))


func _graves() -> void:
	for g in data()["graves"]:
		var at: Vector2 = w.land.settle(Vector2(g["at"][0], g["at"][1]))
		if w.flag(g["id"]):
			_mound(at, g["yaw"])
			continue
		var a := w._dead(Cast.UNBURIED[g["look"]], at, g["yaw"], g["pose"])
		away[g["id"]] = a
		w.thing(g["id"], "Look at the " + (g["label"] as String).get_slice(" the ", 1), at, 0.5, _corpse.bind(g, a, at), func(): return not w.flag(g["id"]), true, 2.7)


func _mound(at: Vector2, yaw: float) -> void:
	var n := Node3D.new()
	n.position = _at3(at)
	n.rotation.y = yaw
	w.land.add_child(n)
	var earth := Kit.mat(Color(0.075, 0.055, 0.04), 0.95, 0.0, "grain_n", 2.0)
	Kit.ball(n, 1.0, Vector3(0, -0.12, 0), earth, Vector3(0.55, 0.36, 1.05))
	for i in 9:
		Kit.ball(n, 0.09, Vector3(0.52 * cos(i * 2.1), 0.03, 0.95 * sin(i * 2.1)), earth, Vector3(1.2, 0.7, 1.0))
	Kit.beam(n, Vector3(0, -0.2, -1.1), Vector3(0.03, 0.8, -1.12), 0.028, w.land.bark_m["dead"])
	Kit.beam(n, Vector3(-0.24, 0.52, -1.1), Vector3(0.27, 0.56, -1.09), 0.024, w.land.bark_m["dead"])


func _furniture() -> void:
	var wood := Kit.planks(0, Color(0.1, 0.075, 0.055), Color(0.035, 0.026, 0.02), 0.22, 0.3, 0.1)
	var door := Kit.planks(1, Color(0.17, 0.11, 0.07), Color(0.06, 0.04, 0.028), 0.18, 0.3, 0.05)
	var paper := Kit.mat(Color(0.2, 0.17, 0.12), 0.95)
	var iron := Kit.mat(Color(0.05, 0.05, 0.05), 0.6, 0.5)
	# the board with the notes
	var b := Node3D.new()
	b.position = _at3(w.land.settle(Vector2(971.0, 20.3)))
	b.rotation.y = PI + 0.12
	w.land.add_child(b)
	w.land.block(Vector2(b.position.x, b.position.z), 0.3)
	for x in [-0.42, 0.42]:
		Kit.beam(b, Vector3(x, -0.3, 0), Vector3(x * 1.05, 1.75, 0), 0.045, wood)
	for i in 3:
		Kit.box(b, Vector3(1.05, 0.21, 0.035), Vector3(0, 1.12 + i * 0.22, 0.04), wood, Vector3(0, 0, 0.012 * (i - 1)))
	Kit.box(b, Vector3(1.3, 0.03, 0.34), Vector3(0, 1.79, 0.05), wood, Vector3(0.3, 0, 0))
	for i in 5:
		Kit.box(b, Vector3(0.15, 0.2, 0.004), Vector3(-0.38 + i * 0.19, 1.3 + 0.11 * sin(i * 2.6), 0.063), paper, Vector3(0, 0, 0.18 * sin(i * 4.1)))
	# a door without a house
	if w.people.has("una"):
		var d := Node3D.new()
		d.name = "Door"
		var p: Vector2 = ALL["una"]["at"].lerp(ALL["ebba"]["at"], 0.5)
		d.position = _at3(p, 0.02)
		d.rotation = Vector3(0, PI / 2.0 + 0.05, 0.03)
		w.land.add_child(d)
		w.land.block(p, 0.4)
		for i in 5:
			Kit.box(d, Vector3(0.18, 1.95, 0.05), Vector3(-0.37 + i * 0.185, 0.98, 0), door)
		for y in [0.35, 1.0, 1.65]:
			for z in [-0.034, 0.034]:
				Kit.box(d, Vector3(0.9, 0.06, 0.012), Vector3(0, y, z), iron)
		for z in [-0.07, 0.07]:
			Kit.ball(d, 0.035, Vector3(0.33, 1.05, z), iron)
	if w.flag("b_candle") and not w.flag("b_candle_gone"):
		_candle()
	# washing, and one shirt left of it
	var cloth := Kit.mat(Color(0.12, 0.115, 0.1), 0.95)
	var at: Vector2 = w.land.settle(ALL["washer"]["at"])
	var pile := Node3D.new()
	pile.position = _at3(at + Vector2(-0.5, 0.75))
	w.land.add_child(pile)
	Kit.box(pile, Vector3(0.7, 0.3, 0.5), Vector3(0, 0.05, 0), w.land.rock_m)
	for i in (1 if w.flag("washer_gone") else 7):
		Kit.box(pile, Vector3(0.42, 0.024, 0.3), Vector3(0.03 * sin(i * 3.0), 0.22 + 0.024 * i, 0.02 * cos(i * 2.0)), cloth, Vector3(0, 0.2 * sin(i * 5.0), 0))


func _candle() -> void:
	var c := Node3D.new()
	c.name = "WaysideCandle"
	c.position = _at3(Vector2(965.0, 20.7), 0.0)
	w.land.add_child(c)
	Kit.box(c, Vector3(0.3, 0.24, 0.3), Vector3(0, 0.06, 0), w.land.rock_m)
	Kit.cyl(c, 0.025, 0.028, 0.14, Vector3(0, 0.25, 0), Kit.mat(Color(0.42, 0.36, 0.24), 0.6))
	Kit.ball(c, 0.014, Vector3(0, 0.345, 0), Kit.glow(Color(1.0, 0.6, 0.25), 5.0), Vector3(1, 2, 1))
	var l := Kit.lamp(c, Vector3(0, 0.5, 0), Color(1.0, 0.58, 0.26), 0.6, 3.6)
	l.set_script(preload("res://scripts/world/flicker.gd"))
	l.set("base", 0.6)


# ---------------- the crow ----------------
func _crow() -> void:
	var stake: Material = w.land.bark_m["dead"]
	for i in PERCHES.size():
		var p: Vector2 = w.land.settle(PERCHES[i])
		var tall := 1.7 + 0.35 * sin(i * 2.3)
		var foot := _at3(p, -0.3)
		var top := _at3(p, tall) + Vector3(0.12, 0, 0.08)
		var last := i == PERCHES.size() - 1
		Kit.beam(w.land, foot, top, 0.2 if last else 0.07, stake, 9)
		if not last:
			Kit.beam(w.land, foot.lerp(top, 0.7), foot.lerp(top, 0.7) + Vector3(0.4, 0.45, -0.2), 0.03, stake)
		w.land.block(p, 0.25 if last else 0.12)
		perches.append(top)
	var nest: Vector3 = perches[-1] - Vector3(0, 0.75, 0)       # as high as one can reach
	for i in 34:
		var a := i * 2.399
		var r := 0.3 + 0.06 * sin(i * 1.7)
		var q := nest + Vector3(cos(a) * r, 0.05 * sin(i * 3.1), sin(a) * r)
		Kit.beam(w.land, q, q + Vector3(-sin(a), 0.2 * sin(i * 2.0), cos(a)) * 0.4, 0.011, stake, 4)
	var p := Vector2(nest.x, nest.z)
	w.lootable("b_nest", p, nest.y - w.land.height(p.x, p.y) + 0.1, func(): return w.flag("b_crow"), 2.7)
	crow = _bird()
	w.land.add_child(crow)
	crow.position = perches[clampi(int(w.state.get("b_perch", 0)), 0, perches.size() - 1)]


## A crow made of a few dark shapes: body, head, beak, tail and two wings that beat.
func _bird() -> Node3D:
	var n := Node3D.new()
	n.name = "Crow"
	var black := Kit.mat(Color(0.012, 0.013, 0.017), 0.42)
	var horn := Kit.mat(Color(0.03, 0.028, 0.026), 0.4)
	Kit.ball(n, 0.1, Vector3(0, 0.13, 0), black, Vector3(0.78, 0.8, 1.6)).rotation.x = -0.42
	Kit.ball(n, 0.058, Vector3(0, 0.25, 0.13), black, Vector3(0.9, 0.95, 1.15))
	Kit.cyl(n, 0.003, 0.02, 0.085, Vector3(0, 0.243, 0.225), horn, Vector3(PI / 2.0 + 0.12, 0, 0), 7)
	Kit.box(n, Vector3(0.075, 0.014, 0.2), Vector3(0, 0.06, -0.2), black, Vector3(-0.35, 0, 0))
	for s in [-1.0, 1.0]:
		var j := Node3D.new()
		j.name = "WingL" if s < 0.0 else "WingR"
		j.position = Vector3(0.05 * s, 0.17, 0.02)
		n.add_child(j)
		Kit.ball(j, 0.1, Vector3(0.2 * s, 0, -0.03), black, Vector3(2.1, 0.1, 0.95))
		Kit.ball(j, 0.1, Vector3(0.38 * s, 0, -0.07), black, Vector3(1.5, 0.06, 0.7))
		Kit.beam(n, Vector3(0.03 * s, 0.07, 0.01), Vector3(0.035 * s, 0, 0.03), 0.006, horn, 5)
	_fold(n, 0.0, 0.0)
	return n


## Wings: open 0 lies along the body, 1 is flight; beat is their angle.
static func _fold(n: Node3D, open: float, beat: float) -> void:
	for s in [-1.0, 1.0]:
		var j: Node3D = n.get_node("WingL" if s < 0.0 else "WingR")
		j.rotation = Vector3(-0.35 * (1.0 - open), 1.45 * s * (1.0 - open), beat * s * open - 0.12 * s * (1.0 - open))
		j.scale = Vector3.ONE * lerpf(0.62, 1.0, open)


func _step_crow(dt: float) -> void:
	var i := int(w.state.get("b_perch", 0))
	var here := Vector2(crow.position.x, crow.position.z)
	var far := here.distance_to(w.pos)
	crow.visible = far < NEAR
	if not crow.visible:
		return
	caw -= dt
	if caw <= 0.0 and not w.talking:
		caw = randf_range(3.5, 7.0) if w.flag("b_crow") and not w.flag("b_eye") else randf_range(14.0, 30.0)
		Sfx.play_at("crow", crow, -4.0, randf_range(0.92, 1.08), 60.0)
	if fly >= 0.0:
		fly += dt / clampf(from.distance_to(perches[i]) / 8.0, 0.8, 2.4)
		var u := smoothstep(0.0, 1.0, minf(fly, 1.0))
		var to: Vector3 = perches[i]
		crow.position = from.lerp(to, u) + Vector3.UP * 2.6 * sin(PI * u)
		crow.rotation.y = atan2(to.x - from.x, to.z - from.z)
		_fold(crow, minf(1.0, 6.0 * sin(PI * clampf(fly, 0.02, 0.98))), 0.75 * sin(w.time * 21.0))
		if fly >= 1.0:
			fly = -1.0
			crow.position = to
			_fold(crow, 0.0, 0.0)
		return
	crow.rotation.y = lerp_angle(crow.rotation.y, atan2(w.pos.x - here.x, w.pos.y - here.y) + 0.5 * sin(w.time * 0.7), dt * 3.0)
	if w.flag("b_crow") and i < perches.size() - 1 and far < SHY and not w.busy:
		w.state["b_perch"] = i + 1
		from = crow.position
		fly = 0.0
		Sfx.play_at("crow", crow, -2.0, 1.05, 60.0)
		if i == 0:
			w.narrate(w.line("b_crow_near"), true)
		elif i == perches.size() - 2:
			w.narrate(w.line("b_crow_nest"), true)


# ---------------- the horse ----------------
func _mare() -> void:
	var home := w.flag("b_mare")
	var p: Vector2 = CART if home else w.land.settle(Vector2(952, -34))
	mare = Livestock.add(w.land, "horse", _at3(p), 2.0 if home else 0.6)
	w.land.block(p, 0.75)


func _step_mare(dt: float) -> void:
	bell -= dt
	if bell > 0.0 or w.flag("b_mare") or not w.flag("b_bell") or w.talking:
		return
	bell = randf_range(1.6, 4.2)
	Sfx.play_at("mare_bell", mare, 7.0, randf_range(0.97, 1.03), 85.0)      # heard from the cart on, louder all the way


func _mare_home() -> void:
	w.narrate(w.line("b_mare_home"), true)
	for i in 4:
		Sfx.play_at("mare_bell", mare, 4.0 - i * 5.0, 1.0, 85.0)
		await w.wait(0.7)
	await w.fade_wait(1.0, 0.8)
	var p: Vector2 = mare.position.x * Vector2.RIGHT + mare.position.z * Vector2.DOWN
	mare.position = _at3(CART)
	mare.rotation.y = 2.0
	_unblock(p, 0.75)
	w.land.block(CART, 0.75)
	w.fade_to(0.0, 1.0)


## Takes one obstacle away again.
func _unblock(p: Vector2, r: float) -> void:
	for c in w.land.cells.values():
		for i in range(c.size() - 1, -1, -1):
			if (c[i][0] as Vector2).distance_to(p) < 0.05 and is_equal_approx(c[i][1], r):
				c.remove_at(i)


# ---------------- using and talking ----------------
func _talk(id: String) -> void:
	await Tale.talk(w, id, data()["people"][id])
	if not is_instance_valid(w) or not is_inside_tree():
		return
	for t in w.things:
		if t["id"] == "way_" + id and id != "washer" and id != "una":
			t["label"] = "Talk to " + id.capitalize()
	(w.people[id] as Actor).pose(ALL[id]["pose"], 0.6)
	if id == "dunstan" and w.flag("b_dun_down"):
		w.busy = true
		await w.fade_wait(1.0, 0.8)
		_leave(id)
		w.busy = false
		w.fade_to(0.0, 1.2)
	w._auto("The Harrow Wood")


func _leave(id: String) -> void:
	if not w.people.has(id):
		return
	w.things = w.things.filter(func(t): return t["id"] != "way_" + id)
	var a: Actor = w.people[id]
	w.people.erase(id)
	if w.cams:
		w.cams.unwatch(a)
	a.queue_free()


func _use(t: Dictionary) -> void:
	await w._reach_out(t.get("low", false))
	w.busy = true
	w.vel = Vector2.ZERO
	await w.converse(t["lines"])
	await w._follow(t)
	var bed := w.land.get_node_or_null(NodePath(t["id"])) if t.has("flower") else null
	if bed:
		Sfx.play("step_leaf1", -6.0)
		bed.queue_free()
	if t["id"] == "b_candle":
		_candle()
	if t.get("then", "") == "mare":
		await _mare_home()
	w.busy = false
	w.refresh_objective()


## Whoever has no spade can still look, and be sorry.
func _corpse(g: Dictionary, a: Actor, at: Vector2) -> void:
	w.busy = true
	w.vel = Vector2.ZERO
	await w.converse(g["lines"])
	if w.flag("b_spade") and await w.choose([g["label"] + ".", "Not now."]) == 0:
		await w.fade_wait(1.0, 1.0)
		for i in 4:
			Sfx.play("step_sand%d" % (i % 3 + 1), 2.0, 0.6 + 0.05 * i)
			await w.wait(0.55)
		away.erase(g["id"])
		a.queue_free()
		_mound(at, g["yaw"])
		w.mark(g["id"])
		w.fade_to(0.0, 1.4)
		await w.converse(g["after"])
		if not w.flag("b_dug_one"):
			w.mark("b_dug_one")
			w.narrate(w.line("b_buried_one"), true)
		w._auto("The Harrow Wood")
	w.busy = false
	w.refresh_objective()


# ---------------- every frame ----------------
func _process(dt: float) -> void:
	if not is_instance_valid(w) or w.land != get_parent() or w.state.is_empty():
		return
	if w.state["flags"].size() != _count and not w.busy:
		_count = w.state["flags"].size()
		_pay()
	if village:
		return
	_step_crow(dt)
	_step_mare(dt)
	notice -= dt
	if notice > 0.0 or w.talking or w.cutscene:
		return
	notice = 0.25
	if Encounters.done(w.state, "wolves") and not w.flag("b_wolves"):
		w.mark("b_wolves")
	for s in SEEN:
		if w.play and not w.busy and not w.flag(s[0]) and w.pos.distance_to(s[2]) < s[3]:
			w.mark(s[0])
			w.narrate(w.line(s[1]))
	for s in AWAY:
		if w.holds(s[0]) and not w.flag(s[3]) and w.pos.distance_to(s[1]) > s[2]:
			w.mark(s[3])
			_behind_ones_back(s[3])
	for id in ALL:
		if w.people.has(id):
			_show(w.people[id])
	for a in away.values():
		_show(a)


func _show(a: Actor) -> void:
	var on := Vector2(a.position.x, a.position.z).distance_to(w.pos) < NEAR
	if a.visible != on:
		a.visible = on
		a.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


func _behind_ones_back(what: String) -> void:
	match what:
		"washer_gone": _leave("washer")
		"b_door_gone":
			_leave("una")
			_leave("ebba")
			var d := w.land.get_node_or_null("Door")
			if d:
				d.queue_free()
		"b_candle_gone":
			var c := w.land.get_node_or_null("WaysideCandle")
			if c:
				c.queue_free()


## What was promised for a flag changes hands once, whenever and wherever it was set.
func _pay() -> void:
	var paid: Array = w.state.get_or_add("b_paid", [])
	for f in data()["pay"]:
		if w.flag(f) and not f in paid:
			paid.append(f)
			for g in data()["pay"][f]:
				w.gain(g[0], int(g[1]))
				if int(g[1]) < 0 and not Items.has(w.state, g[0]):
					var o := Items.info(g[0])
					if o.has("slot") and w.state.get("worn", {}).get(o["slot"], "") == g[0]:      # it was being worn
						w.state["worn"].erase(o["slot"])
						w.redress()
