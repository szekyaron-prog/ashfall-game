class_name YearlingFight
extends DeerFight
## A young one of the Stag's kind, drinking at a waterfall (encounters.gd). It fights the way the Stag does,
## with less behind it, and when it is dead it stays dead.

const SIZE := 0.66
const YOUNG := {"name": "The Hollow Yearling", "hp": 8, "difficulty": 12, "thresholds": [7, 14], "attack": 0, "reach": 2.2, "size": 0.9, "pace": 9.0, "xp": 13, "more_damage": -2, "face": "res://assets/ui/fight/face_yearling.webp"}

var what := ""
var strength := 1


## Wetter and greyer than the old one.
static func pale(s: Stag) -> void:
	for m in s.hide:
		m.set_shader_parameter("tint", Color(0.70, 0.75, 0.76))


func level() -> int:
	return strength


func more_hp() -> int:
	return 3


func place() -> void:
	pass      # gather() has done it


func gather() -> void:
	w.lines = w.lines.merged(Encounters.info(what)["again"], true)
	party_first = true
	stag = Encounters.beast(w, "yearling") as Stag
	beast = stag
	var ahead := (arena - w.pos).normalized()
	var from := w.land.settle(arena + ahead * 4.5, 0.8)
	stag.global_position = w.land.at3(from) if w.land.has_method("at3") else Vector3(from.x, w.land.height(from.x, from.y), from.y)
	stag.facing = atan2(ahead.x, ahead.y)      # its back to whoever comes
	stag.rotation.y = stag.facing
	stag.play("sniff", 0.0, 60.0)
	_enemy(YOUNG)


func intro() -> void:
	aim = it
	var words := Encounters.opening(w, what)
	Sfx.scene({"heartbeat": -15.0}, 1.0)
	Music.stop(1.5)
	line_up(you.at, it.at)
	w.narrate(words[0], true)
	await w.wait(3.4)
	stag.play("listen", 1.8)
	await w.wait(1.4)
	stag.face(w.pos)
	stag.look_at_p = w.camera.global_position
	w.narrate(words[1], true)
	await w.wait(3.0)
	stag.play("roar", 2.0, 5.0)
	stag.eyes(1.3)
	Sfx.play_at("roar", stag, 1.0, 1.25)
	w.shake = 0.7
	w.ready_weapon()
	await w.wait(1.9)
	Music.play("music_battle", 0.1)


func ending() -> void:
	top.leave()
	_drop_cover()
	zones = []
	Music.danger = false
	await see_through(you)
	stag.stop()
	stag.look_at_p = null
	stag.eyes(0.2)
	stag.dead = true
	stag.play("die", 0.0, 7.0)
	Sfx.play_at("roar", stag, -4.0, 1.5)
	Music.stop(1.2)
	await w.wait(1.5)
	Sfx.play_at("body_fall", stag, 1.0, 0.8)
	w.shake = 0.4
	Music.sting("music_victory")
	await w.wait(2.4)


func after() -> void:
	pass      # encounters.gd says and keeps what comes next


func bodies() -> Array:
	var p := stag.flat()
	return [[snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(stag.facing, 0.01)]]
