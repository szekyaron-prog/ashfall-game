class_name Encounters
## What comes at the player on the road: wolves, two bands of robbers, a young stag (assets/data/encounters.json,
## described there). Where and when is up to the place; this makes them, fights and leaves them lying.
## What is over is in state.encounters: {id: {zone, lie: [[x, z, yaw], ...]}}.

static var _all := {}


static func info(id: String) -> Dictionary:
	if _all.is_empty():
		_all = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/encounters.json"))
	return _all.get(id, {})


static func done(state: Dictionary, id: String) -> bool:
	return state.get("encounters", {}).has(id)


## The enemies that come for a party of this size, the player counted in.
static func band(id: String, many: int) -> Array:
	var all: Array = info(id)["who"]
	return all.slice(0, clampi(int(info(id).get("alone", 1)) + many - 1, 1, all.size()))


static func start(w: WildScreen, id: String, at: Vector2, level: int = 0) -> String:
	if info(id).is_empty() or w.fight and w.fight.on:
		push_error("no encounter %s now" % id)
		return "none"
	w.busy = true
	w.vel = Vector2.ZERO
	w.book.close()
	if w.panel:
		w.panel.close()
	# the player has to stand on the ground that is fought over
	if w.pos.distance_to(at) > 7.6:
		at = w.pos + (at - w.pos).normalized() * 6.0
	elif w.pos.distance_to(at) < 0.5:
		at = w.pos + Vector2(sin(w.cam_yaw), cos(w.cam_yaw)) * 4.0
	var f: Fight = YearlingFight.new() if info(id)["who"][0]["foe"] == "yearling" else BandFight.new()
	f.setup(w)
	f.arena = at
	f.radius = 10.0
	f.set("what", id)
	f.set("strength", level if level > 0 else w.area_level(at))
	var off := w.land.settle(w.pos + (w.pos - at).normalized() * 7.0)
	f.back = [off.x, off.y, w.yaw_t]
	w.fight = f
	f.call("gather")
	var won := await f.begin()
	if not won or not is_instance_valid(w) or not w.is_inside_tree():
		return "lost"
	(w.state.get_or_add("encounters", {}) as Dictionary)[id] = {"zone": w.zone, "lie": f.call("bodies")}
	_remains(w, id)
	w.busy = false
	w.play = true
	w.narrate(info(id)["won"], true)
	w.save_now("Auto Save")
	return "won"


## In the way of feet, and something to search.
static func _remains(w: WildScreen, id: String) -> void:
	var lie: Array = w.state["encounters"][id]["lie"]
	if not lie.is_empty():
		w.lootable(info(id)["loot"], Vector2(lie[0][0], lie[0][1]), 0.4, func(): return not (w.fight and w.fight.on), 2.8)


## The dead of earlier fights, for a place entered again.
static func lay_out(w: WildScreen) -> void:
	for id in w.state.get("encounters", {}):
		var e: Dictionary = w.state["encounters"][id]
		if e["zone"] != w.zone or info(id).is_empty():
			continue
		for i in e["lie"].size():
			var l: Array = e["lie"][i]
			var o: Dictionary = info(id)["who"][mini(i, info(id)["who"].size() - 1)]
			var at := Vector3(l[0], w.land.height(l[0], l[1]), l[1])
			if o.has("look"):
				var a := person(w, o, [])
				a.snap(at, l[2])
				a.pose("dead_side", 0.0)
				if a.hero.player:
					a.hero.player.speed_scale = 0.0
			else:
				var b := beast(w, o["foe"])
				b.global_position = at
				b.facing = l[2]
				b.call("lie")
		_remains(w, id)


static func person(w: WildScreen, o: Dictionary, weapons: Array) -> Actor:
	var a := Actor.person(o["look"]["body"], "", weapons, o["look"])
	w.land.add_child(a)
	WildScreen._dusk(a)
	a.ground = w.land.height
	return a


static func beast(w: WildScreen, kind: String) -> Beast:
	var b: Beast = Stag.new() if kind == "yearling" else Wolf.new()
	if kind == "yearling":
		b.set("size", YearlingFight.SIZE)
	b.set("ground", w.land.height)
	w.land.add_child(b)
	if kind == "wolf_mother":
		b.scale = Vector3.ONE * 1.16
	if kind == "yearling":
		YearlingFight.pale(b as Stag)
	return b


## What is said as they come.
static func opening(w: WildScreen, id: String) -> Array:
	var o := info(id)
	return o["else"] if o.has("after") and not done(w.state, o["after"]) else o["in"]
