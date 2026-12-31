class_name Fighter
extends RefCounted
## One side's man in a fight: where they stand, how hurt they are, and how they move when told to.
## Ally (the player and the companions) and Foe are the two kinds; Fight decides what happens to them.

var f: Fight
var w: WildScreen
var id := ""
var title := ""
var party := false
var at := Vector2.ZERO
var size := 0.4              # how much ground the body takes
var pace_real := 3.3         # metres a second, to look at
var quick := 0               # added to the roll for the turn order
var conds := {}              # vulnerable, restrained, dazed, spellbound: turns left
var bound_to: Fighter        # who a spellbound one sees
var walking := 0              # on the way somewhere
var down := false            # dead, or out of the fight
var face_pic: Texture2D      # their portrait, once it is ready


func health() -> int:
	return 0


func health_max() -> int:
	return 1


func head() -> Vector3:
	return chest() + Vector3(0, 0.45, 0)


func chest() -> Vector3:
	return f.ground(at, 1.2)


## The thing itself in the world.
func node() -> Node3D:
	return null


func look(_at: Vector2) -> void:
	pass


## Along the points, on foot. Returns on arrival.
func walk(_way: PackedVector2Array, _speed: float = 0.0) -> void:
	pass


func flinch() -> void:
	pass


func dodge() -> void:
	pass


## Moves back in a straight line, as far as there is room.
func thrown(from: Vector2, far: float) -> void:
	var dir := (at - from).normalized()
	var goal := at
	var step := 0.25
	while step <= far and f.is_free(at + dir * step, self):
		goal = at + dir * step
		step += 0.25
	var a := at
	var t := 0.0
	walking += 1
	while t < 0.35:
		await w.tick
		t += w.get_process_delta_time()
		place(a.lerp(goal, 1.0 - pow(1.0 - minf(1.0, t / 0.35), 2.0)))
	walking -= 1


func place(p: Vector2) -> void:
	at = p


func has(cond: String) -> bool:
	return int(conds.get(cond, 0)) > 0


## At the end of one's own turn.
func tick_conds() -> void:
	for k in conds.keys():
		conds[k] = int(conds[k]) - 1
		if conds[k] <= 0:
			conds.erase(k)


## A person of flesh, whoever's side they are on.
static func to_actor(a: Actor, p: Vector2, land: Node) -> void:
	a._walk_to = null
	a.global_position = Vector3(p.x, land.height(p.x, p.y), p.y)


## Steps an Actor along a way. on_step gets every new place.
func walk_actor(a: Actor, way: PackedVector2Array, speed: float, stance: String) -> void:
	walking += 1
	var trod := 0.0
	for p in way:
		while at.distance_to(p) > 0.04 and not down:
			await w.tick
			var d := p - at
			var n := minf(d.length(), speed * w.get_process_delta_time())
			at += d.normalized() * n
			to_actor(a, at, w.land)
			if f.eyes == self:
				w.pos = at
			trod += n
			if trod > 0.85:
				trod = 0.0
				var s := w.land.surface_at(at)
				Sfx.play_at("splash" if s == "splash" else "step_%s%d" % [s, 1 + randi() % 3], a, -16.0 if s == "splash" else -8.0, randf_range(0.88, 1.08))
			a.facing = atan2(d.x, d.y)
			a.anim("Run" if speed > 2.6 else "Walk")
	walking -= 1
	if not down:
		a.anim(stance)
