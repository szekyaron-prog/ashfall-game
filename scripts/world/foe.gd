class_name Foe
extends Fighter
## An enemy. This one is a person, moved by an Actor; BeastFoe (den_fight.gd) is anything else.
## What it does with its turn is in Fight._foe_turn.

var o := {}                  # its entry in foes.json, with any changes
var hp := 3
var hp_max := 3
var diff := 11
var thr := [6, 12]
var actor: Actor
var cover := false           # harder to hit until it is hit or its turn comes


func setup(fight: Fight, entry: Dictionary) -> void:
	f = fight
	w = fight.w
	o = entry
	title = o.get("name", "Enemy")
	hp_max = maxi(1, int(o.get("hp", 3)) + {"Wayfarer": -1, "Merciless": 1}.get(w.path_name, 0))
	hp = hp_max
	diff = int(o.get("difficulty", 11))
	thr = o.get("thresholds", [6, 12])
	quick = int(o.get("quick", 0))
	size = float(o.get("size", 0.4))


func take(a: Actor) -> void:
	actor = a
	at = Vector2(a.global_position.x, a.global_position.z)


func ready_stance() -> void:
	actor._walk_to = null
	actor.behave("")
	actor.pose("stand", 0.4)
	actor.anim(o.get("stance", "Sword_Idle"))


func health() -> int:
	return hp


func health_max() -> int:
	return hp_max


func difficulty() -> int:
	return diff + (2 if cover else 0)


func is_far() -> bool:
	return o.get("range", "melee") != "melee"


## From its middle to the middle of someone it can hit.
func reach_to(t: Fighter) -> float:
	return 30.0 if is_far() else size + t.size + 1.0


func node() -> Node3D:
	return actor


func head() -> Vector3:
	return actor.head()


func chest() -> Vector3:
	return actor.bone_point("Spine2")


func look(p: Vector2) -> void:
	actor.facing = atan2(p.x - at.x, p.y - at.y)


func place(p: Vector2) -> void:
	at = p
	to_actor(actor, p, w.land)


func walk(way: PackedVector2Array, speed: float = 0.0) -> void:
	await walk_actor(actor, way, speed if speed > 0.0 else pace_real, o.get("stance", "Sword_Idle"))


## The blow or the throw. Returns at the moment it lands.
func swing(_kind: String = "") -> void:
	actor.hero.play("Cast" if is_far() and o.get("fx", "") != "arrow" else "Attack")
	await w.wait(0.45)


func flinch() -> void:
	actor.hero.play("Hit" if randf() < 0.6 else "Hit_Head")


func dodge() -> void:
	actor.hero.play("Stagger")


func settle_down() -> void:
	if not down and actor.hero.current_anim == "Idle":
		actor.anim(o.get("stance", "Sword_Idle"))


func bleed() -> void:
	pass


func fall() -> void:
	down = true
	conds.clear()
	cover = false
	actor.hero.play("Death")
	actor.hero.current_anim = "Fallen"
	actor.expression({"Eyes_Large": 0.3})
	Sfx.play_at("choke%d" % randi_range(1, 3), actor, -4.0, 0.9)
	await w.wait(0.7)
	Sfx.play_at("body_fall", actor, 0.0, 0.9)
