class_name DenFight
extends Fight
## The fight with the Damwright, under the rules of fight.gd. What is its own: it warns before the
## great blow with its tail, it plays tricks for Fear, and it is worse when it is hurt.

const HOME := Vector2(0, -449)      # where it sleeps
const START := Vector2(0, -440)     # where the player plants their feet
const LOGS := [Vector2(-7.6, -450), Vector2(7.4, -444), Vector2(6, -454.5)]
const POOLS := [Vector2(-5.2, -443), Vector2(6.5, -452)]
const WHO := {"name": "The Damwright", "hp": 14, "difficulty": 12, "thresholds": [8, 15], "attack": 2, "reach": 3.55, "size": 2.0, "pace": 9.0, "face": "res://assets/ui/fight/face_damwright.webp"}
const MORE := 7                      # Hit Points more for everyone who came along
const ZONE_R := 2.4                 # how much ground the great blow covers

var beast: Beast
var it: BeastFoe
var tail_up := false                # the great blow is coming
var warned := 0                     # rounds since the last one
var cover_log: Node3D


func setup(screen: WildScreen) -> void:
	super(screen)
	arena = Vector2(0, -447)
	radius = 9.4
	back = [0.4, -433.5, PI]
	party_first = true


func place() -> void:
	beast = Beast.new()
	w.land.add_child(beast)
	beast.global_position = Vector3(HOME.x, 0.03, HOME.y)
	beast.facing = 0.5
	beast.rotation.y = 0.5
	beast.play("sleep", 0.0, 60.0)
	_enemy(WHO)


func _enemy(who: Dictionary) -> void:
	it = BeastFoe.new()
	it.id = "beast"
	it.setup(self, who.merged({"name": w.line("beast_name")}, true))
	it.take_beast(beast)
	it.hp_max += MORE * Party.active(w.state).size()
	it.hp = it.hp_max
	it.o["attack"] = int(it.o["attack"]) + mini(2, Party.active(w.state).size())
	foes = [it]


## The beast as it fell, for a game loaded after the fight.
func lay_dead(at: Vector2, yaw: float) -> void:
	place()
	beast.global_position = Vector3(at.x, 0.03, at.y)
	beast.facing = yaw
	beast.rotation.y = yaw
	beast.dead = true
	beast.play("die", 0.0, 7.0)
	beast.act_t = 5.0
	w.land.block(at, 1.1)
	_remains()


## What can be taken from it, from whichever side one stands.
func _remains() -> void:
	w.lootable("den_beast", beast.flat(), 0.5, func(): return not on, 4.2)


# ---------------- beginning ----------------
func intro() -> void:
	aim = it
	Sfx.scene({"amb_cave": -14.0, "heartbeat": -14.0}, 1.0)
	Music.stop(1.0)
	_follow_in(START, 1.5)
	await w.wait(1.2)
	Sfx.play_at("growl", beast, -2.0)
	w.narrate(w.line("beast_wake"), true)
	beast.play("growl", 0.0, 2.2)
	await w.wait(2.2)
	beast.look_at_p = w.camera.global_position
	beast.face(w.pos)
	await w.wait(0.8)
	beast.play("roar", 2.3)
	Sfx.play_at("roar", beast, 3.0)
	w.shake = 1.1
	await w.wait(2.3)
	Sfx.scene({"amb_cave": -16.0}, 1.5)
	Music.play("music_battle", 0.1)
	w.narrate(w.line("combat_tut_1"))
	w.narrate(w.line("combat_tut_2"))


## The player steps to a spot, the companions to either side of it.
func _follow_in(to: Vector2, speed: float) -> void:
	w.dash(to, speed)
	line_up(to, it.at)


func rounds_go() -> void:
	you.place(w.pos)
	it.at = beast.flat()
	await super()


# ---------------- the beast ----------------
func wound(n: Foe, k: int, dmg: int) -> void:
	_drop_cover()
	super(n, k, dmg)
	if it.hp <= it.hp_max / 2 and not beast.rage and it.hp > 0:
		beast.rage = true
		w.narrate(w.line("combat_rage"))


func _drop_cover() -> void:
	it.cover = false
	if cover_log:
		cover_log.queue_free()
		cover_log = null


func burn(_n: Foe) -> void:
	var f := Mood.fire(beast, Vector3(0, 1.5, 0.2), 2.6, 5.0, 14.0)
	var f2 := Mood.fire(beast, Vector3(0.3, 1.2, -0.7), 2.0, 2.0, 8.0)
	Sfx.play_at("roar", beast, 0.0, 1.2)
	w.get_tree().create_timer(1.9).timeout.connect(func():
		if not is_instance_valid(beast):
			return
		for l in [f, f2]:
			l.queue_free()
		for ch in beast.get_children():
			if ch is GPUParticles3D:
				ch.emitting = false)
	await w.wait(0.3)


## What it does first for a point of Fear. It cannot hurt anyone, only make their next turn harder.
func _trick(t: Ally) -> void:
	var opts := ["roar", "log", "splash"]
	if not t.blind:
		opts.append("mud")
	fear -= 1
	match opts.pick_random():
		"mud":
			beast.face(t.at)
			beast.play("mud", 1.4)
			await w.wait(0.5)
			Mood.smoke(w.land, beast.global_position + Vector3(0, 0.4, 0) + _toward(t) * 1.2, 26, 0.5, Vector3(0.4, 0.2, 0.4), Color(0.05, 0.036, 0.022, 0.9), 5.0, 0.8).one_shot = true
			Sfx.play_at("splash", beast, -6.0, 0.7)
			t.blind = true
			w.narrate(w.line("trick_mud"), true)
			await w.wait(1.2)
		"roar":
			beast.face(t.at)
			beast.play("roar", 1.9)
			Sfx.play_at("roar", beast, 1.0)
			w.shake = 0.8
			_shaken(t)
			w.narrate(w.line("trick_roar"), true)
			await w.wait(2.0)
		"log":
			beast.play("drag", 1.9)
			Sfx.play_at("hit_wood", beast, -4.0, 0.6)
			it.cover = true
			beast.face(t.at)
			cover_log = w.land.plant(w.land, "log", beast.global_position + _toward(t) * 1.7 + Vector3(0, 0.05, 0), beast.facing, 0.75, "cut")
			w.narrate(w.line("trick_log"), true)
			await w.wait(1.9)
		"splash":
			beast.play("slam", 0.9, 14.0)
			await w.wait(0.2)
			Mood.smoke(w.land, beast.tail_pos(), 30, 0.7, Vector3(0.7, 0.1, 0.7), Color(0.4, 0.46, 0.46, 0.5), 5.0, 0.9).one_shot = true
			Sfx.play_at("splash", beast, 0.0)
			t.conds["restrained"] = 1
			w.shake = 0.4
			w.narrate(w.line("trick_splash"), true)
			await w.wait(1.2)


func _shaken(t: Ally) -> void:
	if int(t.state["hope"]) > 0:
		t.state["hope"] = int(t.state["hope"]) - 1
		w.note("Lost 1 Hope")
	else:
		t.state["stress"] = mini(t.stats["stress"], int(t.state["stress"]) + 1)
		w.note("Marked a Stress")


func _toward(t: Fighter) -> Vector3:
	var d := (t.at - beast.flat()).normalized()
	return Vector3(d.x, 0, d.y)


func _foe_turn(n: Foe) -> void:
	_drop_cover()
	await w.wait(0.3)
	var t := choose_target(it)
	if t == null:
		return
	await watch(t)
	if it.has("dazed"):
		w.add_float("Dazed", "loses its turn", it.head() + Vector3(0, 0.4, 0), UI.BONE_DIM, 40)
		await w.wait(1.2)
		return
	warned += 1
	if tail_up:
		await _slam()
	elif warned > 1 and (warned >= 3 or randf() < 0.2) and not it.has("restrained"):
		await _warn(t)
		return
	else:
		if fear > 0 and randf() < 0.45:
			await _trick(t)
		if not it.has("restrained"):
			await _come(t)
		if it.at.distance_to(t.at) <= it.reach_to(t) + 0.6:
			await foe_attack(it, t, _blow_kind())
			if fear >= 2 and not over and not t.down and randf() < 0.6:
				fear -= 2
				await foe_attack(it, t, _blow_kind())
		# it does not wait its turn as long as each of a party does
		var rest := standing().filter(func(x): return x != t)
		if not over and allies.size() > 1 and not rest.is_empty():
			var t2: Ally = nearest_of(rest, it.at)
			await watch(t2)
			if not it.has("restrained"):
				await _come(t2)
			if it.at.distance_to(t2.at) <= it.reach_to(t2) + 0.6:
				await foe_attack(it, t2, _blow_kind())
	if not over:
		beast.play("")


func _blow_kind() -> String:
	return "bite" if beast.rage and randf() < 0.55 else "claw"


func _come(t: Ally) -> void:
	if it.at.distance_to(t.at) > it.reach_to(t):
		await it.walk(reach(it, way_round(it, t, it.reach_to(t) - 0.15), float(it.o["pace"])), 5.0)
	beast.face(t.at)
	_moved()


## A warning, not an attack: it spends the turn lining up. Whoever stands there on its next turn is hit.
func _warn(t: Ally) -> void:
	tail_up = true
	warned = 0
	await it.walk(reach(it, way_round(it, t, 4.6), 9.0), 2.8)
	var away := beast.flat() - t.at
	beast.facing = atan2(away.x, away.y)
	beast.play("tail_hold", 0.0, 4.0)
	Sfx.play_at("growl", beast, 0.0, 0.8)
	zones = [{"at": t.at, "r": ZONE_R, "words": "The tail is over you. Get out from under it"}]
	w.narrate(w.line("combat_tail"), true)
	_moved()
	await w.wait(1.5)


func foe_attack(n: Foe, t: Ally, kind: String) -> void:
	it.o["damage"] = _dice(kind)
	await super(n, t, kind)


func _dice(kind: String) -> String:
	return "2d6-1" if kind == "claw" else "2d8-1"


func _slam() -> void:
	tail_up = false
	beast.play("slam", 1.0, 20.0)
	await w.wait(0.2)
	Sfx.play_at("tail_slam", beast, 4.0)
	w.shake = 1.4
	Mood.smoke(w.land, beast.tail_pos(), 24, 1.2, Vector3(0.9, 0.1, 0.9), Color(0.2, 0.19, 0.17, 0.5), 2.6, 1.2).one_shot = true
	_crush()
	await w.wait(1.2)
	beast.play("")
	if not standing().is_empty():
		beast.face(nearest_of(standing(), it.at).at)


## Everyone still in the marked place is hit.
func _crush() -> void:
	var under := standing().filter(func(a): return zones.any(func(z): return z["at"].distance_to(a.at) < z["r"]))
	zones = []
	if under.is_empty():
		w.narrate(w.line("tail_miss"), true)
	for a in under:
		hurt(a, maxi(1, dmg_roll("2d8+2") + path_mod(-2, 2)))


# ---------------- the end ----------------
func ending() -> void:
	_drop_cover()
	zones = []
	beast.stop()
	beast.look_at_p = null
	beast.dead = true
	Sfx.play_at("roar", beast, 0.0, 0.7)
	beast.play("die", 0.0, 7.0)
	await w.wait(1.3)
	Sfx.play_at("body_fall", beast, 4.0, 0.5)
	w.shake = 1.0
	Sfx.scene({"amb_cave": -9.0}, 3.0)
	Music.sting("music_victory")
	await w.wait(1.6)
	w.narrate(w.line("win"), true)
	Sfx.play("stone_grind", -5.0)
	w.land.break_dam(false)
	w.shake = 0.8
	w.mark("won")
	await w.wait(2.4)
	Sfx.loop("amb_creek", -14.0, 3.0)
	Music.play("music_den", 10.0)
	w.land.block(beast.flat(), 1.1)
	w.state["beast_at"] = [snappedf(beast.flat().x, 0.01), snappedf(beast.flat().y, 0.01), snappedf(beast.facing, 0.01)]
	_remains()

func close() -> void:
	await super()
	Music.play("music_den", 10.0)
	w._auto("The Den")


func update(dt: float) -> void:
	super(dt)
	if beast and on and not over:
		beast.look_at_p = eyes.head() if top.on else w.camera.global_position
