class_name BandFight
extends Fight
## Several who were waiting by the road, or in the trees: robbers and wolves (encounters.gd).

const ASIDE := [0.0, -2.3, 2.3, -4.2, 4.2]      # where they stand, across the way

var what := ""               # which encounter
var strength := 1            # their level


func _is_pack() -> bool:
	return foes[0] is BeastFoe


## They are put where they come from, on the far side as the player sees it.
func gather() -> void:
	party_first = true      # nobody should be half dead before they have done anything
	var ahead := (arena - w.pos).normalized()
	var side := ahead.orthogonal()
	var who := Encounters.band(what, 1 + Party.active(w.state).size())
	for i in who.size():
		var o: Dictionary = who[i]
		var stand: Vector2 = arena + ahead * (2.4 - absf(ASIDE[i]) * 0.3) + side * ASIDE[i]
		var from := w.land.settle(stand + ahead * (7.0 if not o.has("look") else 1.5) + side * ASIDE[i] * 0.6, 0.45)
		var o2 := {"level": strength}
		if o.has("name"):
			o2["name"] = o["name"]
		var n: Foe
		if o.has("look"):
			var a := Encounters.person(w, o, [o["weapon"]])
			a.snap(Vector3(from.x, w.land.height(from.x, from.y), from.y), atan2(-ahead.x, -ahead.y))
			n = foe(o["foe"], a, o2)
		else:
			var b := Encounters.beast(w, o["foe"])
			b.global_position = Vector3(from.x, w.land.height(from.x, from.y), from.y)
			b.facing = atan2(-ahead.x, -ahead.y)
			b.rotation.y = b.facing
			n = pack(o["foe"], b, o2)
		if Party.active(w.state).is_empty():      # one alone has it hard enough
			n.o["attack"] = int(n.o.get("attack", 0)) - 1
		n.set_meta("stand", stand)


func intro() -> void:
	aim = nearest_of(foes, you.at)
	for n in foes:
		n.look(you.at)
	var wolves := _is_pack()
	if wolves:
		Sfx.play("howl", -7.0)
		Sfx.scene({"heartbeat": -18.0}, 2.0)
	line_up(you.at, arena)
	var words := Encounters.opening(w, what)
	if words[0] is String:
		w.narrate(words[0], true)
		await w.wait(3.6)
	for n in foes:       # everybody at once, the last ones a little later
		n.walk(reach(n, way_from(n, n.get_meta("stand")), 30.0), 5.6 if wolves else 2.0)
	if wolves:
		await w.wait(1.6)
		(foes[0] as BeastFoe).beast.play("growl", 2.4)
		Sfx.play_at("growl", foes[0].node(), 2.0, 1.1)
	for l in words.slice(1):
		if l is Array:
			await w.say(l[0], l[1])
		else:
			w.narrate(l)
			await w.wait(3.2)
	await w.wait(0.6)
	for n in foes:
		n.ready_stance()
		n.look(you.at)
	_moved()
	Sfx.scene({"heartbeat": -16.0}, 1.0)
	Music.play("music_battle", 0.1)
	w.ready_weapon()
	w.shake = 0.3
	await w.wait(0.9)


func update(dt: float) -> void:
	super(dt)
	if on and not over:
		for n in foes:
			if n is BeastFoe and not n.down:
				var t := nearest_of(standing(), n.at)
				(n as BeastFoe).beast.look_at_p = t.head() if t else null


func ending() -> void:
	await super()
	for n in foes:
		if n is BeastFoe:
			(n as BeastFoe).beast.steps = false


## Where they lie, in the order they came.
func bodies() -> Array:
	return foes.map(func(n):
		var yaw: float = (n as BeastFoe).beast.facing if n is BeastFoe else n.actor.facing
		return [snappedf(n.at.x, 0.01), snappedf(n.at.y, 0.01), snappedf(yaw, 0.01)])
