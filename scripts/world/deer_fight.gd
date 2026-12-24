class_name DeerFight
extends Fight
## The fight with the Stag in the Hollow Wood. The rules are those of fight.gd. What is its own:
## it rears up and comes down with both hands, it speaks with the voice of the man in its belly,
## and when it is dead it is not over yet.

const Hollow = preload("res://scripts/world/hollow.gd")
const FROM := Vector2(Hollow.X - 3.0, -70.5)      # where it steps out of the trees
const MEET := Vector2(Hollow.X + 0.5, -62.4)
const STAND := Vector2(Hollow.X, -55.6)           # where the player plants their feet

var stag: Stag


func setup(screen: WildScreen) -> void:
	w = screen
	arena = Hollow.GLADE
	diff = 13
	thr = [9, 17]
	reach = 2.9
	hp_max = {"Wayfarer": 8, "Merciless": 12}.get(w.path_name, 10)
	hp = hp_max


func place() -> void:
	stag = w.get("stag")
	beast = stag


func begin() -> void:
	on = true
	over = false
	before = w.state.duplicate(true)
	before["pos"] = [Hollow.X - 1.0, -46.5]
	before["yaw"] = PI
	before["hp"] = maxi(int(before["hp"]), ceili(float(w.stats["hp"]) * 0.67))
	w.play = false
	w.vel = Vector2.ZERO
	w.tutorial = ""
	w.set_objective("")
	place()
	stag.visible = true
	stag.goal = null
	stag.dead = false
	stag.play("", 0.0, 60.0)
	stag.global_position = w.land.at3(FROM)
	stag.facing = 0.3
	stag.rotation.y = 0.3
	Sfx.scene({"heartbeat": -15.0, "village_wind": -24.0}, 1.0)
	Music.stop(1.5)
	w.dash(STAND, 1.4)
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
	_player_turn()


func actions() -> Array:
	var out := super()
	for a in out:
		if a[0] in ["left", "right"]:
			a[2] = "Move to its %s, out from under its hands." % ("flank" if a[0] == "left" else "other flank")
	return out


func _tags() -> Array:
	return (["Reared up"] if tail_up else []) + (["In the mist, +2 Difficulty"] if cover else [])


func _woes() -> Array:
	return (["Bile in your eyes: disadvantage"] if mud else []) + (["Caught in brambles: you cannot reposition"] if splash else [])


func _trick() -> void:
	var n := randi_range(1, 20)
	var hit := n >= 11
	w.add_float(str(n), "" if hit else "It only listens", stag.head_pos() + Vector3(0, 0.6, 0), Color8(186, 110, 206), 40)
	if not hit:
		return
	stag.stop()
	var opts := ["voice"]
	if not mud:
		opts.append("bile")
	if not cover:
		opts.append("mist")
	if not splash and not swift:
		opts.append("snag")
	prowl_t = 2.8
	match opts.pick_random():
		"voice":
			stag.face(w.pos)
			stag.play("speak", 2.6)
			Sfx.play_at("choke2", stag, 1.0, 0.7)
			if int(w.state["hope"]) > 0:
				w.state["hope"] = int(w.state["hope"]) - 1
				w.note("Lost 1 Hope")
			else:
				w.state["stress"] = mini(w.stats["stress"], int(w.state["stress"]) + 1)
				w.note("Marked a Stress")
			w.narrate(w.line("trick_voice"), true)
		"bile":
			stag.face(w.pos)
			stag.play("retch", 1.7)
			Sfx.play_at("choke1", stag, 0.0, 0.6)
			await w.wait(0.8)
			Mood.smoke(w.land, stag.head_pos() + _toward() * 0.8 - Vector3(0, 0.3, 0), 26, 0.45, Vector3(0.3, 0.2, 0.3), Color(0.14, 0.12, 0.03, 0.85), 4.5, 0.8).one_shot = true
			Sfx.play_at("splash", stag, -5.0, 0.8)
			mud = true
			w.narrate(w.line("trick_bile"), true)
		"mist":
			stag.play("listen", 2.4)
			cover = true
			for i in 3:
				var p := Mood.smoke(w.land, stag.global_position + Vector3(0, 0.7 + i * 0.6, 0), 12, 3.4, Vector3(2.4, 0.4, 2.4), Color(0.4, 0.47, 0.49, 0.2), 0.4, 5.0)
				p.one_shot = true
				p.explosiveness = 0.6
			w.narrate(w.line("trick_mist"), true)
		"snag":
			stag.face(w.pos)
			stag.play("scratch", 2.0)
			Sfx.play_at("rope_cut", stag, -6.0, 0.6)
			splash = true
			w.shake = 0.3
			w.narrate(w.line("trick_snag"), true)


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
		tail_up = true
		moved = false
		stag.play("")
		stag.go(_inside(w.pos + (stag.flat() - w.pos).normalized() * 3.1), 2.4)
		await _arrive()
		stag.stop()
		stag.face(w.pos)
		stag.play("rear", 0.0, 3.6)
		Sfx.play_at("growl", stag, 1.0, 0.6)
		w.narrate(w.line("combat_tail"), true)
		await w.wait(1.7)
	else:
		await _maul("gore" if randf() < (0.6 if stag.rage else 0.35) else "claw")
		if fear >= 2 and not over and randf() < 0.55:
			fear -= 2
			await _maul("claw" if randf() < 0.5 else "gore")
		if not over:
			stag.go(_inside(w.pos + (stag.flat() - w.pos).normalized().rotated(randf_range(-0.8, 0.8)) * 6.2, 8.4), 2.6)
			var t := 0.0
			while stag.goal != null and t < 2.2 and stag.flat().distance_to(w.pos) < 5.0:
				await w.tick
				t += w.get_process_delta_time()
	if not over:
		_player_turn()


func _slam() -> void:
	tail_up = false
	stag.play("slam", 1.5, 20.0)
	await w.wait(0.2)
	Sfx.play_at("tail_slam", stag, 4.0, 0.85)
	w.shake = 1.4
	Mood.smoke(w.land, stag.hand_pos("L").lerp(stag.hand_pos("R"), 0.5), 24, 1.1, Vector3(0.8, 0.1, 0.8), Color(0.12, 0.1, 0.085, 0.5), 2.6, 1.2).one_shot = true
	if moved:
		w.narrate(w.line("tail_miss"), true)
	else:
		_hurt(beast_damage("2d8+5"))
	await w.wait(1.3)
	stag.play("")
	stag.face(w.pos)


func _win() -> void:
	over = true
	choosing = false
	turn = "none"
	cover = false
	Music.danger = false
	stag.stop()
	stag.look_at_p = null
	stag.eyes(0.35)
	# not too close, so that there is room for what comes out
	var off := (w.pos - stag.flat()).normalized()
	if stag.flat().distance_to(w.pos) < 4.6:
		w.dash(_inside(stag.flat() + off * 4.9, 9.4), 3.0)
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
	Sfx.scene({"village_wind": -16.0, "amb_forest": -20.0}, 4.0)
	Music.play("music_night", 9.0)
	w.yaw_t = w.cam_yaw
	w.pitch_t = w.cam_pitch
	on = false
	w.play = true
	w.refresh_objective()
	w._auto("The Hollow Wood")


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
	await w.wait(3.6)
	w.narrate(w.line("retry"), true)
	await w.wait(2.6)
	Game.go("hollow", {"character": w.hero_c, "path": w.path_name, "run": w.run_id, "state": before})


func update(dt: float) -> void:
	super(dt)
	if on and over and stag and stag.dead:      # look down at it, not along with its head
		var g := WorldScreen.aim_at(w.cam_p, stag.belly_pos())
		w.yaw_t = lerp_angle(w.yaw_t, g.x, 1.0 - exp(-dt * 5.0))
		w.pitch_t = lerpf(w.pitch_t, clampf(g.y, -0.7, 0.6), 1.0 - exp(-dt * 5.0))