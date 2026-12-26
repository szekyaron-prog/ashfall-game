class_name BeastFoe
extends Foe
## An enemy that is a Beast: the Damwright, the Stag, a wolf. Its bones are moved by its own code.
## "blows" in its entry: what it does when nobody says which. "voice": how high it growls.

var beast: Beast


func take_beast(b: Beast) -> void:
	beast = b
	at = b.flat()


func ready_stance() -> void:
	beast.stop()


func node() -> Node3D:
	return beast


func head() -> Vector3:
	return beast.head_pos()


func chest() -> Vector3:
	return beast.chest_pos()


func look(p: Vector2) -> void:
	beast.face(p)


func place(p: Vector2) -> void:
	at = p
	beast.global_position = Vector3(p.x, beast.global_position.y, p.y)


func reach_to(_t: Fighter) -> float:
	return float(o["reach"])


func walk(way: PackedVector2Array, speed: float = 0.0) -> void:
	beast.play("")
	walking += 1
	for p in way:
		beast.go(p, speed if speed > 0.0 else 4.6)
		var t := 0.0
		while beast.goal != null and t < 3.5:
			await w.tick
			t += w.get_process_delta_time()
			at = beast.flat()
	beast.stop()
	while beast.speed > 0.0:      # it runs out, still in its own turn
		await w.tick
	at = beast.flat()
	walking -= 1


func swing(kind: String = "") -> void:
	if kind == "":
		kind = o.get("blows", ["claw"]).pick_random()
	beast.play(kind, 1.25, 22.0)
	Sfx.play_at("growl", beast, 2.0, 1.1 * _voice())
	await w.wait(0.5 if kind == "claw" else 0.42)


func flinch() -> void:
	beast.play("flinch", 0.6, 16.0)
	Sfx.play_at("growl", beast, 0.0, 1.35 * _voice())


func dodge() -> void:
	if not beast.act in ["tail_hold", "rear"]:
		beast.play("dodge", 0.6, 16.0)


func bleed() -> void:
	beast.bleed(0.45 * (1.0 - float(hp) / hp_max))


func settle_down() -> void:
	pass


func _voice() -> float:
	return float(o.get("voice", 1.0))


## One of several goes down while the others fight on. A beast that fights alone dies in its fight's own way.
func fall() -> void:
	down = true
	conds.clear()
	beast.stop()
	beast.look_at_p = null
	beast.dead = true
	beast.play("die", 0.0, 9.0)
	Sfx.play_at("growl", beast, 0.0, 1.7 * _voice())
	await w.wait(0.6)
	Sfx.play_at("body_fall", beast, -3.0, 1.1)
