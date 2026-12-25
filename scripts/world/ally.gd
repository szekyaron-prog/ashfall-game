class_name Ally
extends Fighter
## Someone on the player's side. Everything counts from their own character and numbers. While it is
## their turn the screen looks out of their eyes: enter_eyes() lends their numbers to the screen.

const Hands = preload("res://scripts/world/hands.gd")
const OWN := ["hp", "stress", "hope", "armor", "weapon", "worn", "sheathed"]   # the rest of the state is the company's
const COVERING := ["Hood", "Cloak", "Cape", "Helm", "Hat", "Pauldron", "Mantle", "Mask", "Cowl", "Coif", "Shawl", "Scarf", "Legs", "Feet", "Skirt", "Greave", "Tasset", "Quiver"]

var you := false
var c := {}
var state := {}              # their own numbers; the screen's state while lent
var rec := {}                # where a companion's numbers are saved
var stats := {}
var doll: Actor              # their body, seen from outside
var hands: Hands
var eye := 1.62
var cards := []
# in effect
var atk_bonus := 0
var dmg_bonus := 0
var eva_bonus := 0
var eva_once := 0            # until they are hit
var follow_up := false
var volatile := false
var brace := 0
var not_this := false
var blind := false           # something in the eyes: the next attack is at a disadvantage
var stride_free := 0.0       # metres that cost no time
var powered := false
var used := {}               # card -> times in this fight
var bonus_had := false       # Hope has given time this turn


func health() -> int:
	return int(state["hp"])


func health_max() -> int:
	return int(stats["hp"])


func node() -> Node3D:
	return doll


func head() -> Vector3:
	return doll.head() if doll and doll.is_inside_tree() else f.ground(at, eye)


func chest() -> Vector3:
	return head() - Vector3(0, 0.4, 0)


func place(p: Vector2) -> void:
	at = p
	if doll:
		to_actor(doll, p, w.land)
	if f.eyes == self:
		w.pos = p


func look(p: Vector2) -> void:
	if doll:
		doll.facing = atan2(p.x - at.x, p.y - at.y)


func evasion() -> int:
	return int(stats["evasion"]) + eva_bonus + eva_once


func weapon() -> Dictionary:
	return Game.data["WEAPONS"].get(state["weapon"], Game.data["WEAPONS"]["dagger"])


func far_weapon() -> bool:
	return not String(weapon()["range"]) in ["Melee", "Very Close"]


func spell_trait() -> String:
	var sub = stats["sub"]
	if sub and sub.get("spell"):
		return String(sub["spell"]).to_lower()
	# a scroll can be read by anyone, as well as they can
	var best := "knowledge"
	for t in ["knowledge", "instinct", "presence"]:
		if Game.trait_mod(c, t) > Game.trait_mod(c, best):
			best = t
	return best


func stance() -> String:
	var kind: String = FirstPersonArms.WEAPON_KIND.get(state["weapon"], "")
	return "Pose_Ranger" if kind == "bow" else ("Pose_Wizard" if kind == "staff" else ("Pose_Guardian" if kind == "heavy" else "Sword_Idle"))


func walk(way: PackedVector2Array, speed: float = 0.0) -> void:
	speed = speed if speed > 0.0 else pace_real
	if f.eyes != self:
		await walk_actor(doll, way, speed, stance())
		return
	for p in way:
		var t := 0.0
		while w.pos.distance_to(p) > 0.09 and t < 6.0:
			await w.tick
			var dt := w.get_process_delta_time()
			t += dt
			var d := p - w.pos
			w.vel = w.vel.lerp(d.normalized() * speed, 1.0 - exp(-dt * 9.0))
			w.step_to(w.pos + (d.normalized() * w.vel.length() * dt).limit_length(d.length()), dt)
			at = w.pos
			to_actor(doll, at, w.land)
			doll.facing = atan2(d.x, d.y)
			doll.anim("Run" if speed > 2.6 else "Walk")
	w.vel = Vector2.ZERO
	at = w.pos
	doll.anim(stance())


func flinch() -> void:
	doll.hero.play("Hit" if randf() < 0.6 else "Hit_Head")


func dodge() -> void:
	doll.hero.play("Stagger")


func fall() -> void:
	down = true
	conds.clear()
	doll.hero.play("Death")
	doll.hero.current_anim = "Fallen"      # not an action that ends in standing up again
	Sfx.play_at("body_fall", doll, -2.0)


func rise() -> void:
	down = false
	state["hp"] = 1
	doll.hero.play("Get_Up")
	await w.wait(1.4)
	doll.anim(stance())


## The arms before the eyes, made once.
func make_hands() -> void:
	if you:
		hands = w.hands
		eye = w.eye
		return
	hands = Hands.new()
	w.camera.add_child(hands)
	hands.dress(c, state["weapon"])
	hands.hero.set_outfit(sleeves())
	for mi in HeroModel._all(hands.hero, "MeshInstance3D"):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hands.set_sheathed(false)
	hands.up = 1.0
	hands.visible = false
	hands.process_mode = Node.PROCESS_MODE_DISABLED


## Their clothes, without what would hang in front of the eyes.
func sleeves() -> Array:
	var on = c.get("outfit", "")
	if not on is Array:
		on = People.OUTFITS.get(on if on != "" else c.get("cls", ""), People.OUTFITS["ragged"])
	return on.filter(func(g): return not COVERING.any(func(n): return n in String(g[0])))


## Back to standing after an action that has run out.
func stand_easy() -> void:
	if not down and doll and doll.hero.current_anim == "Idle":
		doll.anim(stance())


## The fight is over: the player's own figure goes, the companions stay where they are.
func stop_here() -> void:
	if you:
		doll.queue_free()
		doll = null
		return
	if hands:
		hands.queue_free()
	if down:
		down = false
		doll.hero.play("Get_Up")
	doll.visible = true


# ---------------- whose eyes ----------------
func enter_eyes() -> void:
	if not you:
		var lent: Dictionary = f.you.state.duplicate(false)
		for k in OWN:
			lent[k] = rec.get(k)
		lent["sheathed"] = false
		state = lent
	w.state = state
	w.stats = stats
	w.hero_c = c
	w.pos = at
	w.vel = Vector2.ZERO
	w.ground_y = w.land.height(at.x, at.y)
	w.eye = eye
	w.hands = hands
	hands.process_mode = Node.PROCESS_MODE_INHERIT


## Gives back what is the company's, and keeps their own.
func leave_eyes() -> void:
	place(w.pos)
	hands.visible = false
	hands.process_mode = Node.PROCESS_MODE_DISABLED
	if you:
		return
	for k in state:
		if k in OWN:
			rec[k] = state[k]
		else:
			f.you.state[k] = state[k]
	state = rec
