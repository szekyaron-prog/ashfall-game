class_name DeerFight
extends DenFight
## The fight with the Stag in the Hollow Wood. The rules are those of fight.gd. What is its own:
## it rears up and comes down with both hands, it speaks with the voice of the man in its belly,
## and when it is dead it is not over yet.

const Hollow = preload("res://scripts/world/hollow.gd")
const FROM := Vector2(Hollow.X - 3.0, -70.5)      # where it steps out of the trees
const MEET := Vector2(Hollow.X + 0.5, -62.4)
const STAND := Vector2(Hollow.X, -55.6)           # where the player plants their feet
const STAG := {"name": "The Hollow Stag", "hp": 14, "difficulty": 13, "thresholds": [9, 17], "attack": 1, "reach": 2.9, "size": 1.3, "pace": 9.0, "xp": 40, "face": "res://assets/ui/fight/face_stag.webp"}

var stag: Stag


func setup(screen: WildScreen) -> void:
	super(screen)
	arena = Hollow.GLADE
	radius = 10.4
	back = [Hollow.X - 1.0, -46.5, PI]


func place() -> void:
	stag = w.get("stag")
	beast = stag
	_enemy(STAG)


## It has waited for whoever comes, however long that took them.
func level() -> int:
	return Levels.of(w.hero_c)


func open() -> void:
	place()
	super()


func intro() -> void:
	aim = it
	stag.visible = true
	stag.goal = null
	stag.dead = false
	stag.play("", 0.0, 60.0)
	stag.global_position = w.land.at3(FROM)
	stag.facing = 0.3
	stag.rotation.y = 0.3
	Sfx.scene({"heartbeat": -15.0, "village_wind": -24.0}, 1.0)
	Music.stop(1.5)
	_follow_in(STAND, 1.4)
	stag.go(MEET, 1.0)
	await w.wait(1.6)
	w.narrate(w.line("beast_wake"), true)
	await w.wait(3.4)
	stag.stop()
	stag.face(w.pos)
	stag.play("rear", 0.0, 2.6)
	await w.wait(2.4)
	stag.play("roar", 2.3, 5.0)
	stag.eyes(1.6)
	Sfx.play_at("roar", stag, 3.0, 0.72)
	w.shake = 1.1
	await w.wait(2.2)
	Sfx.scene({"village_wind": -22.0}, 1.5)
	Music.play("music_battle", 0.1)
	w.narrate(w.line("combat_tut_1"))


func _trick(t: Ally) -> void:
	var opts := ["voice", "mist", "snag"]
	if not t.blind:
		opts.append("bile")
	fear -= 1
	match opts.pick_random():
		"voice":
			stag.face(t.at)
			stag.play("speak", 2.6)
			Sfx.play_at("choke2", stag, 1.0, 0.7)
			_shaken(t)
			w.narrate(w.line("trick_voice"), true)
		"bile":
			stag.face(t.at)
			stag.play("retch", 1.7)
			Sfx.play_at("choke1", stag, 0.0, 0.6)
			await w.wait(0.8)
			Mood.smoke(w.land, stag.head_pos() + _toward(t) * 0.8 - Vector3(0, 0.3, 0), 26, 0.45, Vector3(0.3, 0.2, 0.3), Color(0.14, 0.12, 0.03, 0.85), 4.5, 0.8).one_shot = true
			Sfx.play_at("splash", stag, -5.0, 0.8)
			t.blind = true
			w.narrate(w.line("trick_bile"), true)
		"mist":
			stag.play("listen", 2.4)
			it.cover = true
			for i in 3:
				var p := Mood.smoke(w.land, stag.global_position + Vector3(0, 0.7 + i * 0.6, 0), 12, 3.4, Vector3(2.4, 0.4, 2.4), Color(0.4, 0.47, 0.49, 0.2), 0.4, 5.0)
				p.one_shot = true
				p.explosiveness = 0.6
			w.narrate(w.line("trick_mist"), true)
		"snag":
			stag.face(t.at)
			stag.play("scratch", 2.0)
			Sfx.play_at("rope_cut", stag, -6.0, 0.6)
			t.conds["restrained"] = 1
			w.shake = 0.3
			w.narrate(w.line("trick_snag"), true)
	await w.wait(2.0)


func _blow_kind() -> String:
	return "gore" if randf() < (0.6 if stag.rage else 0.35) else "claw"


func _warn(t: Ally) -> void:
	tail_up = true
	warned = 0
	await it.walk(reach(it, way_round(it, t, 3.1), 9.0), 2.6)
	stag.face(t.at)
	stag.play("rear", 0.0, 3.6)
	Sfx.play_at("growl", stag, 1.0, 0.6)
	zones = [{"at": t.at, "r": ZONE_R, "words": "Its hands are over you. Get out from under them"}]
	w.narrate(w.line("combat_tail"), true)
	_moved()
	await w.wait(1.7)


func _slam() -> void:
	tail_up = false
	stag.play("slam", 1.5, 20.0)
	await w.wait(0.2)
	Sfx.play_at("tail_slam", stag, 4.0, 0.85)
	w.shake = 1.4
	Mood.smoke(w.land, stag.hand_pos("L").lerp(stag.hand_pos("R"), 0.5), 24, 1.1, Vector3(0.8, 0.1, 0.8), Color(0.12, 0.1, 0.085, 0.5), 2.6, 1.2).one_shot = true
	_crush()
	await w.wait(1.3)
	stag.play("")
	if not standing().is_empty():
		stag.face(nearest_of(standing(), it.at).at)


func ending() -> void:
	top.leave()
	_drop_cover()
	zones = []
	Music.danger = false
	await see_through(you)
	stag.stop()
	stag.look_at_p = null
	stag.eyes(0.35)
	# not too close, so that there is room for what comes out
	var off := (w.pos - stag.flat()).normalized()
	if stag.flat().distance_to(w.pos) < 4.6:
		you.walk(way_from(you, stag.flat() + off * 4.9), 3.0)
	stag.fall_towards(w.pos)
	stag.dead = true
	Sfx.play_at("roar", stag, 0.0, 0.55)
	stag.play("die", 0.0, 7.0)
	await w.wait(1.55)
	Sfx.play_at("body_fall", stag, 5.0, 0.5)
	w.shake = 1.0
	Music.stop(1.2)
	Sfx.scene({"village_wind": -20.0}, 2.0)
	w.narrate(w.line("win_1"), true)
	await w.wait(2.6)
	# it is dead, and its belly is not
	Sfx.scene({"heartbeat": -5.0, "village_wind": -26.0}, 1.0)
	w.narrate(w.line("win_2"), true)
	for i in 4:
		await w.wait(0.95 - i * 0.16)
		Sfx.play_at("hit_flesh", stag, -9.0 + i * 3.0, 0.5 + i * 0.06)
		w.shake = 0.12 + i * 0.09
	await w.wait(0.35)
	await w.call("burst")
	Music.sting("music_victory")
	w.mark("stag_dead")
	await w.wait(2.6)
	w.narrate(w.line("win_3"), true)


func after() -> void:
	w._auto("The Hollow Wood")


## Down at it once it lies there, not along with its head.
func look_at_goal() -> Vector3:
	return stag.belly_pos() if stag and stag.dead else super()
