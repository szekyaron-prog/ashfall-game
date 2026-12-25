class_name Fight
extends RefCounted
## The fight with the Damwright. First person, by turns, but nothing ever freezes: while the player
## chooses, the beast prowls its den and may try one trick. Every attack is rolled unseen
## with Daggerheart dice; only the number shows.

const HOME := Vector2(0, -449)      # where it sleeps
const START := Vector2(0, -440)     # where the player plants their feet
const DIFF := 12
const REACH := 3.55                 # from its middle to striking distance: it has a lot of front
const THR := [8, 15]                # beast's major and severe thresholds
const LOGS := [Vector2(-7.6, -450), Vector2(7.4, -444), Vector2(6, -454.5)]
const POOLS := [Vector2(-5.2, -443), Vector2(6.5, -452)]

# another fight may set its own (see deer_fight.gd)
var arena := WildsC
var diff := DIFF
var thr := THR
var reach := REACH

var w: WildScreen
var beast: Beast
var on := false
var choosing := false               # it is the player's turn and nothing is playing
var over := false
var hp_max := 9
var hp := 9
var fear := 1
var before := {}                    # the player's state when the fight began, for a retry
var turn := "none"
var acted := false
var swift := false
var chain := 0                      # turns in a row
var mud := false
var cover := false
var splash := false
var tail_up := false
var moved := false                  # repositioned since the tail went up
var trick_done := false
var turn_t := 0.0
var rounds := 0
var prowl_t := 0.0
var prowl_at := Vector2.ZERO
# class powers in effect
var atk_bonus := 0
var dmg_bonus := 0
var eva_bonus := 0
var diff_mod := 0
var follow_up := false
var volatile := false
var brace := 0        # guardian: hits still softened
var not_this := false
var used_power := false
var picked := ""
var cover_log: Node3D
var _look := Vector2.ZERO


func setup(screen: WildScreen) -> void:
	w = screen
	hp_max = {"Wayfarer": 7, "Merciless": 10}.get(w.path_name, 9)
	hp = hp_max


func place() -> void:
	beast = Beast.new()
	w.land.add_child(beast)
	beast.global_position = Vector3(HOME.x, 0.03, HOME.y)
	beast.facing = 0.5
	beast.rotation.y = 0.5
	beast.play("sleep", 0.0, 60.0)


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


# ---------------- dice, unseen ----------------
static func dmg_roll(spec: String, crit: bool = false) -> int:
	var s := spec.get_slice(" ", 0)
	var plus := int(s.get_slice("+", 1)) if "+" in s else 0
	var die := s.get_slice("+", 0)
	var n := maxi(1, int(die.get_slice("d", 0)))
	var sides := int(die.get_slice("d", 1))
	var t := plus
	for i in n:
		t += randi_range(1, sides)
	return t + (n * sides if crit else 0)


static func marks(dmg: int, thr: Array) -> int:
	return 0 if dmg <= 0 else (1 if dmg < int(thr[0]) else (2 if dmg < int(thr[1]) else 3))


func beast_diff() -> int:
	return diff + (2 if cover else 0) - diff_mod


func evasion() -> int:
	return int(w.stats["evasion"]) + eva_bonus


func beast_attack_bonus() -> int:
	return {"Wayfarer": -1, "Merciless": 2}.get(w.path_name, 1)  # gentle numbers: the hero wears rags


func beast_damage(spec: String) -> int:
	return maxi(1, dmg_roll(spec) + int({"Wayfarer": -5, "Merciless": -1}.get(w.path_name, -3)))


# ---------------- beginning ----------------
func begin() -> void:
	on = true
	over = false
	before = w.state.duplicate(true)
	before["pos"] = [0.4, -433.5]
	before["hp"] = maxi(int(before["hp"]), ceili(float(w.stats["hp"]) * 0.67))  # a retry is never hopeless
	w.play = false
	w.vel = Vector2.ZERO
	w.tutorial = ""
	w.set_objective("")
	Sfx.scene({"amb_cave": -14.0, "heartbeat": -14.0}, 1.0)
	Music.stop(1.0)
	w.dash(START, 1.5)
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
	_player_turn()


func _player_turn(again: bool = false) -> void:
	turn = "player"
	acted = false
	if not again:
		swift = false
		chain = 0
		trick_done = false
		splash = false
		rounds += 1
	turn_t = 0.0
	prowl_t = 0.0
	picked = ""
	choosing = true
	if Game.testing:
		_auto_pick()


## Test runs only: plays the turn by itself.
func _auto_pick() -> void:
	await w.wait(3.6)
	if tail_up and not swift and not splash:
		act("left")
	elif int(w.state["hp"]) <= 2 and int(w.state["potions"]) > 0 and not swift:
		act("drink")
	await w.wait(0.3)
	await w.until(func(): return choosing or over)
	act("power")
	await w.wait(0.4)
	act("oil" if int(w.state["oil"]) > 0 else "spell")
	if not acted:
		act("strike")

# ---------------- what the player can do ----------------
func actions() -> Array:
	var c: Dictionary = w.stats["cls"]
	var wp: Dictionary = Game.data["WEAPONS"].get(w.state["weapon"], Game.data["WEAPONS"]["dagger"])
	var sub = w.stats["sub"]
	var ready := choosing and not acted
	var quick := choosing and not swift
	var out := [["strike", "Strike", "%s %s against its Difficulty. Damage %s." % [wp["trait"], UI.fmt(Game.trait_mod(w.hero_c, String(wp["trait"]).to_lower())), String(wp["damage"]).trim_suffix(" phy")], ready, "Action"]]
	if sub and sub.get("spell"):   # null for those without magic
		var tr := String(sub["spell"])
		out.append(["spell", "Cast", "%s %s from where you stand. Damage d8+2, magic. Marks a Stress." % [tr, UI.fmt(Game.trait_mod(w.hero_c, tr.to_lower()))], ready and int(w.state["stress"]) < int(w.stats["stress"]), "Action"])
	if int(w.state["oil"]) > 0:
		out.append(["oil", "Throw oil", "The lamp oil bursts over it. Finesse, and it minds fire: 2 Hit Points on a hit, 1 on a miss.", ready, "Action"])
	out.append(["power", c["hope"][0], c["hope"][1], choosing and not used_power and int(w.state["hope"]) >= 3, "3 Hope"])
	out.append(["drink", "Drink", "A red draught: clears 1 to 4 Hit Points. %d left." % int(w.state["potions"]), quick and int(w.state["potions"]) > 0 and int(w.state["hp"]) < int(w.stats["hp"]), "Swift"])
	out.append(["steady", "Steady", "One slow breath. Clears a Stress and the mud from your eyes.", quick and (int(w.state["stress"]) > 0 or mud), "Swift"])
	out.append(["left", "Slip left", "Move to its flank, out from behind the tail.", quick and not splash, "Swift"])
	out.append(["right", "Slip right", "Move to its other flank, out from behind the tail.", quick and not splash, "Swift"])
	return out


func act(id: String) -> void:
	if not choosing:
		return
	if not actions().any(func(a): return a[0] == id and a[3]):
		return
	match id:
		"strike": _strike()
		"spell": _spell()
		"oil": _oil()
		"power": _power()
		"drink":
			swift = true
			w.drink()
		"steady":
			swift = true
			w.state["stress"] = maxi(0, int(w.state["stress"]) - 1)
			mud = false
			Sfx.play("gasp", -12.0, 0.8)
			w.note("Steadier")
		"left", "right":
			_slip(id)


func press(e: InputEventKey) -> void:
	var n := e.keycode - KEY_1
	var a := actions()
	if n >= 0 and n < a.size():
		act(a[n][0])
	elif e.keycode == KEY_Q and choosing:
		act("drink")
	elif e.keycode == KEY_SPACE and choosing:
		_end_player()


func _end_player() -> void:
	choosing = false
	_beast_turn()


func _slip(side: String) -> void:
	choosing = false
	swift = true
	moved = true
	var b := beast.flat()
	var d := w.pos - b
	var a := 1.25 if side == "left" else -1.25
	var goal := _inside(b + d.normalized().rotated(a) * clampf(d.length(), 4.0, 6.0))
	Sfx.play("step_stone2", -6.0)
	await w.dash(goal, 4.4)
	if not over:
		choosing = true


func _inside(p: Vector2, r: float = 7.6) -> Vector2:
	return arena + (p - arena).limit_length(r)


const WildsC := Vector2(0, -447)


## The player's hidden attack roll. Shows the number over the beast; returns the result.
func _attack_roll(trait_id: String) -> Dictionary:
	var adv := -1 if mud else 0
	mud = false
	var r := WorldScreen.throw_values(Game.trait_mod(w.hero_c, trait_id) + atk_bonus, beast_diff(), adv)
	if r["crit"]:
		w.state["stress"] = maxi(0, int(w.state["stress"]) - 1)
	if r["hope"]:
		w.state["hope"] = mini(6, int(w.state["hope"]) + 1)
	else:
		fear = mini(6, fear + 1)
	return r


func _show_roll(r: Dictionary, miss_word: String = "Miss") -> void:
	var word := "Critical" if r["crit"] else ("Hit" if r["ok"] else miss_word)
	w.add_float(str(r["total"]), "%s, with %s" % [word, "Hope" if r["hope"] else "Fear"], beast.head_pos() + Vector3(0, 0.9, 0), UI.GOLD if r["crit"] else (WorldScreen.BOLD_OK if r["ok"] else UI.BONE_DIM))


func _wound(n: int, dmg: int) -> void:
	hp = maxi(0, hp - n)
	w.add_float("−%d" % n, "%d damage" % dmg if dmg > 0 else "fire", beast.chest_pos() + Vector3(0, 0.2, 0), WorldScreen.FEAR_RED, 52)
	beast.play("flinch", 0.6, 16.0)
	beast.bleed(0.45 * (1.0 - float(hp) / hp_max))
	Sfx.play_at("growl", beast, 0.0, 1.35)
	if int(Game.settings["goreLevel"]) > 0:
		var p := Mood.smoke(w.land, beast.chest_pos(), 10 * int(Game.settings["goreLevel"]), 0.22, Vector3(0.15, 0.15, 0.15), Color(0.16, 0.006, 0.004, 0.9), 2.4, 0.7)
		p.one_shot = true
		p.explosiveness = 0.95
	if cover:
		_drop_cover()
	if hp <= hp_max / 2 and not beast.rage and hp > 0:
		beast.rage = true
		w.narrate(w.line("combat_rage"))


func _drop_cover() -> void:
	cover = false
	if cover_log:
		cover_log.queue_free()
		cover_log = null


func _strike() -> void:
	choosing = false
	acted = true
	var wp: Dictionary = Game.data["WEAPONS"][w.state["weapon"] if w.state["weapon"] != "" else "dagger"]
	var r := _attack_roll(String(wp["trait"]).to_lower())
	# up to it, whatever it is doing
	beast.stop()
	if not tail_up:
		beast.play("growl", 0.0)
	var b := beast.flat()
	var off := (w.pos - b).normalized()
	if not tail_up:
		beast.face(w.pos)
	picked = "rush"
	await w.dash(b + off * reach, 4.9)
	if not r["ok"] and not tail_up:
		beast.play("dodge", 0.65, 18.0)
	await w.strike_motion(r["ok"])
	_show_roll(r)
	if r["ok"]:
		var dmg := dmg_roll(wp["damage"], r["crit"]) + dmg_bonus
		var n := marks(dmg, thr) + (1 if follow_up else 0)
		follow_up = false
		Sfx.play("hit_flesh", 0.0)
		w.shake = 0.55
		_wound(n, dmg)
	else:
		Sfx.play("hit_wood", -10.0, 0.7)
		w.shake = 0.2
	await w.wait(0.7)
	picked = ""
	if hp > 0:
		await w.dash(_inside(beast.flat() + (w.pos - beast.flat()).normalized() * 6.0), 3.6)
	_after_action(r)


func _spell() -> void:
	choosing = false
	acted = true
	w.state["stress"] = int(w.state["stress"]) + 1
	var r := _attack_roll(String(w.stats["sub"]["spell"]).to_lower())
	w.left_p = Vector3(-0.2, -0.6, -0.25)
	var orb := Kit.ball(w.land, 0.07, w.camera.global_position, Kit.glow(Color(0.45, 0.75, 1.0), 7.0))
	var lamp := Kit.lamp(orb, Vector3.ZERO, Color(0.5, 0.78, 1.0), 2.4, 9.0)
	Sfx.play("vision_voice", -9.0, 1.6)
	var t := 0.0
	while t < 0.8:
		await w.tick
		t += w.get_process_delta_time()
		w.left_w = minf(1.0, t * 3.0)
		w.left_p = Vector3(-0.2, -0.6, -0.25).lerp(Vector3(-0.1, -0.1, -0.6), smoothstep(0.0, 0.6, t))
		orb.global_position = w.camera.global_transform * (w.left_p + Vector3(0.03, 0.1, -0.12))
		orb.scale = Vector3.ONE * (0.12 + t * 0.45)
	var from := orb.global_position
	var goal := beast.chest_pos() + (Vector3.ZERO if r["ok"] else Vector3(1.6, 0.9, -1.0))
	t = 0.0
	Sfx.play("swing", -6.0, 1.6)
	while t < 0.32:
		await w.tick
		t += w.get_process_delta_time()
		orb.global_position = from.lerp(goal, t / 0.32)
	orb.queue_free()
	_show_roll(r)
	w.left_w = 0.0
	if r["ok"]:
		var dmg := dmg_roll("d8+2", r["crit"]) + dmg_bonus
		if volatile:
			dmg = maxi(dmg, dmg_roll("d8+2", r["crit"]) + dmg_bonus)
			volatile = false
		Sfx.play_at("thunder", beast, -10.0, 1.6)
		_wound(marks(dmg, thr), dmg)
	else:
		beast.play("dodge", 0.6, 16.0)
	await w.wait(1.0)
	_after_action(r)


func _oil() -> void:
	choosing = false
	acted = true
	w.state["oil"] = 0
	var r := _attack_roll("finesse")
	await w._reach_out()
	w.busy = false
	_show_roll(r, "Splash")
	Sfx.play("crash", -16.0, 1.8)
	var f := Mood.fire(beast, Vector3(0, 1.5, 0.2), 2.6, 5.0, 14.0)
	var f2 := Mood.fire(beast, Vector3(0.3, 1.2, -0.7), 2.0, 2.0, 8.0)
	_wound(2 if r["ok"] else 1, 0)
	Sfx.play_at("roar", beast, 0.0, 1.2)
	await w.wait(0.6)
	beast.play("shake", 1.3)
	await w.wait(1.3)
	for l in [f, f2]:
		l.queue_free()
	for ch in beast.get_children():
		if ch is GPUParticles3D:
			ch.emitting = false
	_after_action(r)


func _power() -> void:
	w.state["hope"] = int(w.state["hope"]) - 3
	used_power = true
	Sfx.play("success", -10.0)
	var c: Dictionary = w.stats["cls"]
	w.note(c["hope"][0])
	match String(c["id"]):
		"bard": diff_mod = 2
		"druid":
			atk_bonus += 1
			dmg_bonus += 2
		"guardian": brace = 2  # no armor to mend yet: the next two hits hurt less instead
		"ranger": follow_up = true
		"rogue": eva_bonus = 2
		"seraph": w.state["hp"] = mini(w.stats["hp"], int(w.state["hp"]) + 1)
		"sorcerer": volatile = true
		"warrior": atk_bonus += 1
		"wizard": not_this = true
	if String(c["id"]) in ["guardian", "seraph", "ranger", "sorcerer", "wizard"]:
		used_power = false


func _after_action(r: Dictionary) -> void:
	if hp <= 0:
		_win()
		return
	if not tail_up:
		beast.play("")
	if r["ok"] and r["hope"] and chain < 1:
		chain += 1
		w.note("Hope holds. Act again.")
		_player_turn(true)
		return
	await w.wait(0.35)
	_beast_turn()


# ---------------- the beast ----------------
## While the player thinks: wander, gnaw, scratch, sniff. Never an attack.
func _prowl(dt: float) -> void:
	turn_t += dt
	prowl_t -= dt
	if tail_up:
		return
	if prowl_t <= 0.0 and beast.goal == null:
		var k := randf()
		if k < 0.58:
			# circle around the player, never through them
			var d := beast.flat() - w.pos
			var p := _inside(w.pos + d.normalized().rotated(randf_range(0.5, 1.15) * (1.0 if randf() < 0.5 else -1.0)) * randf_range(5.6, 7.4), 8.6)
			beast.play("")
			beast.go(p, randf_range(1.2, 1.9))
			prowl_t = randf_range(1.5, 3.0)
		else:
			var a: String = ["gnaw", "scratch", "sniff", "shake"][randi() % 4]
			var secs := randf_range(1.6, 2.6) if a != "shake" else 1.2
			beast.play(a, secs, 5.0)
			if a in ["gnaw", "scratch"]:
				Sfx.play_at("hit_wood", beast, -13.0, 0.7)
			prowl_t = secs + 0.4
	if not trick_done and turn_t > 2.6:
		trick_done = true
		_trick()


## One roll each player turn: it may do nothing, or make the turn harder. It cannot hurt anyone.
func _trick() -> void:
	var n := randi_range(1, 20)
	var hit := n >= 11
	w.add_float(str(n), "" if hit else "It only watches", beast.head_pos() + Vector3(0, 0.6, 0), Color8(186, 110, 206), 40)
	if not hit:
		return
	beast.stop()
	var opts := ["roar"]
	if not mud:
		opts.append("mud")
	if not cover:
		opts.append("log")
	if not splash and not swift:
		opts.append("splash")
	match opts.pick_random():
		"mud":
			prowl_t = 2.2
			beast.face(w.pos)
			beast.play("mud", 1.4)
			await w.wait(0.5)
			Mood.smoke(w.land, beast.global_position + Vector3(0, 0.4, 0) + _toward() * 1.2, 26, 0.5, Vector3(0.4, 0.2, 0.4), Color(0.05, 0.036, 0.022, 0.9), 5.0, 0.8).one_shot = true
			Sfx.play_at("splash", beast, -6.0, 0.7)
			mud = true
			w.narrate(w.line("trick_mud"), true)
		"roar":
			prowl_t = 2.6
			beast.face(w.pos)
			beast.play("roar", 1.9)
			Sfx.play_at("roar", beast, 1.0)
			w.shake = 0.8
			if int(w.state["hope"]) > 0:
				w.state["hope"] = int(w.state["hope"]) - 1
				w.note("Lost 1 Hope")
			else:
				w.state["stress"] = mini(w.stats["stress"], int(w.state["stress"]) + 1)
				w.note("Marked a Stress")
			w.narrate(w.line("trick_roar"), true)
		"log":
			prowl_t = 2.6
			beast.play("drag", 1.9)
			Sfx.play_at("hit_wood", beast, -4.0, 0.6)
			cover = true
			beast.face(w.pos)
			var at := beast.global_position + _toward() * 1.7
			cover_log = w.land.plant(w.land, "log", at + Vector3(0, 0.05, 0), beast.facing, 0.75, "cut")
			w.narrate(w.line("trick_log"), true)
		"splash":
			prowl_t = 2.2
			beast.play("slam", 0.9, 14.0)
			await w.wait(0.2)
			Mood.smoke(w.land, beast.tail_pos(), 30, 0.7, Vector3(0.7, 0.1, 0.7), Color(0.4, 0.46, 0.46, 0.5), 5.0, 0.9).one_shot = true
			Sfx.play_at("splash", beast, 0.0)
			splash = true
			w.shake = 0.4
			w.narrate(w.line("trick_splash"), true)


func _toward() -> Vector3:
	var d := (w.pos - beast.flat()).normalized()
	return Vector3(d.x, 0, d.y)


func _beast_turn() -> void:
	if over:
		return
	turn = "beast"
	choosing = false
	_drop_cover()
	await w.wait(0.5)
	if tail_up:
		await _slam()
	elif rounds % 3 == 0 or (rounds > 1 and randf() < 0.16):
		# a warning, not an attack: it spends the turn lining up
		tail_up = true
		moved = false
		beast.play("")
		beast.go(_inside(w.pos + (beast.flat() - w.pos).normalized() * 4.6), 2.6)
		await _arrive()
		var away := beast.flat() - w.pos
		beast.facing = atan2(away.x, away.y)
		beast.play("tail_hold", 0.0, 4.0)
		Sfx.play_at("growl", beast, 0.0, 0.8)
		w.narrate(w.line("combat_tail"), true)
		await w.wait(1.5)
	else:
		await _maul("bite" if beast.rage and randf() < 0.55 else "claw")
		if fear >= 2 and not over and randf() < 0.6:
			fear -= 2
			await _maul("claw" if randf() < 0.5 else "bite")
		if not over:
			beast.go(_inside(w.pos + (beast.flat() - w.pos).normalized().rotated(randf_range(-0.7, 0.7)) * 6.4, 8.6), 3.0)
			var t := 0.0
			while beast.goal != null and t < 2.2 and beast.flat().distance_to(w.pos) < 5.2:
				await w.tick
				t += w.get_process_delta_time()
	if not over:
		_player_turn()


func _arrive() -> void:
	var t := 0.0
	while beast.goal != null and t < 3.5:
		await w.tick
		t += w.get_process_delta_time()


func _maul(kind: String) -> void:
	beast.play("")
	var off := (beast.flat() - w.pos).normalized()
	beast.go(w.pos + off * reach, 5.4)
	await _arrive()
	beast.stop()
	beast.face(w.pos)
	await w.wait(0.15)
	var n := randi_range(1, 20)
	var total := n + beast_attack_bonus()
	if not_this and total >= evasion():
		not_this = false
		total = randi_range(1, 20) + beast_attack_bonus()
		w.note("Not this time")
	var hit := total >= evasion() or n == 20
	beast.play(kind, 1.25, 22.0)
	Sfx.play_at("growl", beast, 2.0, 1.1)
	await w.wait(0.5 if kind == "claw" else 0.42)
	Sfx.play("swing", -3.0, 0.7)
	w.add_float(str(total), "Hits" if hit else "Misses you", beast.head_pos() + Vector3(0, 0.5, 0), WorldScreen.FEAR_RED if hit else UI.BONE_DIM)
	if hit:
		_hurt(beast_damage("2d6+2" if kind == "claw" else "2d8+2"))
	else:
		# the head jerks aside
		w.lean = 0.12 * (1.0 if randf() < 0.5 else -1.0)
		w.crouch = 0.25
	await w.wait(0.85)


func _slam() -> void:
	tail_up = false
	beast.play("slam", 1.0, 20.0)
	await w.wait(0.2)
	Sfx.play_at("tail_slam", beast, 4.0)
	w.shake = 1.4
	Mood.smoke(w.land, beast.tail_pos(), 24, 1.2, Vector3(0.9, 0.1, 0.9), Color(0.2, 0.19, 0.17, 0.5), 2.6, 1.2).one_shot = true
	if moved:
		w.narrate(w.line("tail_miss"), true)
	else:
		_hurt(beast_damage("2d8+5"))
	await w.wait(1.2)
	beast.play("")
	beast.face(w.pos)


func _hurt(dmg: int) -> void:
	eva_bonus = 0
	var n := marks(dmg, w.stats["thr"] if w.stats["thr"] else [6, 12])
	var soak := ""
	if n > 0 and int(w.state["armor"]) > 0:
		w.state["armor"] = int(w.state["armor"]) - 1
		n -= 1
		soak = ", armor took some"
	elif n > 0 and brace > 0:
		brace -= 1
		n -= 1
		soak = ", braced"
	w.state["hp"] = maxi(0, int(w.state["hp"]) - n)
	w.add_float("−%d" % n if n > 0 else "Blocked", "%d damage%s" % [dmg, soak], w.camera.global_position - w.camera.global_transform.basis.z * 2.0 - w.camera.global_transform.basis.y * 0.4, WorldScreen.FEAR_RED, 60)
	Sfx.play("hit_flesh", 1.0, 0.85)
	w.shake = 1.5
	w.blur = 0.85
	w.crouch = 0.4
	w.lean = 0.2 * (1.0 if randf() < 0.5 else -1.0)
	w.ease_blur(0.45 if int(w.state["hp"]) <= 2 else 0.0, 2.0)
	if int(w.state["hp"]) <= 0:
		_lose()


# ---------------- endings ----------------
func _win() -> void:
	over = true
	choosing = false
	turn = "none"
	_drop_cover()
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
	w.yaw_t = w.cam_yaw
	w.pitch_t = w.cam_pitch
	on = false
	w.play = true
	w.refresh_objective()
	w._auto("The Den")


func _lose() -> void:
	if over:
		return
	over = true
	choosing = false
	turn = "none"
	w.shake = 1.6
	w.blur = 1.0
	Sfx.scene({"heartbeat": -8.0}, 0.6)
	Music.sting("music_defeat")
	await w.fade_wait(1.0, 2.2)
	w.narrate(w.line("lose"), true)
	await w.wait(3.2)
	w.narrate(w.line("retry"), true)
	await w.wait(2.6)
	Game.go("wild", {"character": w.hero_c, "path": w.path_name, "run": w.run_id, "state": before})


# ---------------- every frame ----------------
func update(dt: float) -> void:
	if beast == null or not on:
		return
	Music.danger = not over and (beast.rage or int(w.state["hp"]) <= 2)
	if not over:
		beast.look_at_p = w.camera.global_position
		if choosing:
			_prowl(dt)
	# the eyes stay on it
	var at := beast.head_pos().lerp(beast.chest_pos(), 0.35)
	var g := WorldScreen.aim_at(w.cam_p, at)
	w.yaw_t = lerp_angle(w.yaw_t, g.x, 1.0 - exp(-dt * 3.4))
	w.pitch_t = lerpf(w.pitch_t, clampf(g.y, -0.7, 0.6), 1.0 - exp(-dt * 3.0))
	w.lean = move_toward(w.lean, 0.0, dt * 0.35)
	# it does not walk through the player
	if not beast.dead and picked == "" and turn == "player":
		var d := beast.flat() - w.pos
		if d.length() < 4.4 and beast.goal != null and (beast.goal - beast.flat()).dot(d) < 0.0:
			beast.stop()


## What the player should know about it, and about themselves.
func _tags() -> Array:
	return (["Tail raised"] if tail_up else []) + (["Behind a trunk, +2 Difficulty"] if cover else [])


func _woes() -> Array:
	return (["Mud in your eyes: disadvantage"] if mud else []) + (["Slipping: you cannot reposition"] if splash else [])


func draw() -> void:
	if over:
		return
	# its health
	UI.text(w, w.line("beast_name"), "black", 40, UI.BONE, Vector2(960, 36), "tc", 0, true)
	for i in hp_max:
		var c := Vector2(960 + (i - (hp_max - 1) / 2.0) * 34, 106)
		UI.diamond(w, c, 12, Color(0, 0, 0, 0.65))
		if i < hp:
			UI.diamond(w, c, 9.5, WorldScreen.FEAR_RED)
		UI.diamond(w, c, 12, UI.with_a(UI.BONE, 130), true, 1.3)
	var tags := _tags()
	if beast.rage:
		tags.append("Enraged")
	if fear > 0:
		tags.append("Fear %d" % fear)
	UI.text(w, "   ·   ".join(tags), "fell_i", 22, UI.BONE_DIM, Vector2(960, 128), "tc", 0, true)
	if turn != "player":
		return
	var mine := _woes()
	if not mine.is_empty():
		UI.text(w, "   ·   ".join(mine), "fell_i", 22, Color8(214, 150, 110), Vector2(960, 158), "tc", 0, true)
	if not choosing:
		return
	var list := actions()
	var bw := 158.0
	var x := 960.0 - (list.size() * (bw + 10) - 10) / 2.0
	for i in list.size():
		var a: Array = list[i]
		var r := Rect2(x + i * (bw + 10), 880, bw, 86)
		var hov := w.btn(r, act.bind(a[0]), a[3])
		var on_it: bool = a[3]
		UI.frame(w, r, hov, Color8(30, 18, 16, 235) if hov else Color8(12, 9, 10, 205), 18)
		var ink := (UI.GOLD if hov else UI.BONE) if on_it else UI.BONE_FAINT
		var size := 25
		while UI.text_width(a[1], "fell", size) > bw - 18 and size > 14:
			size -= 1
		UI.text(w, a[1], "fell", size, ink, Vector2(r.get_center().x, r.position.y + 36), "c")
		UI.text(w, a[4], "serif_i", 16, UI.BONE_DIM if on_it else UI.BONE_FAINT, Vector2(r.get_center().x, r.position.y + 66), "c")
		UI.text(w, str(i + 1), "serif", 15, UI.BONE_FAINT, r.position + Vector2(12, 8), "tl")
		w.tip(r, a[1], a[2], "", a[4])
	UI.text(w, "Space ends your turn", "serif_i", 17, UI.BONE_FAINT, Vector2(1420, 1012), "tl", 0, true)
