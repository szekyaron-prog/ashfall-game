class_name Ally
extends Fighter
## Someone on the player's side. Everything counts from their own character and numbers. While it is
## their turn the screen works with them: take_over() lends their numbers to it.

const OWN := ["hp", "stress", "hope", "armor", "weapon", "worn", "sheathed"]   # the rest of the state is the company's

var you := false
var c := {}
var state := {}              # their own numbers; the screen's state while lent
var rec := {}                # where a companion's numbers are saved
var stats := {}
var doll: Actor              # their body, seen from outside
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
var time_left := 0.0         # of their turn, while someone who shares it is acting
var finished := false        # their turn is over


func health() -> int:
	return int(state["hp"])


func health_max() -> int:
	return int(stats["hp"])


func node() -> Node3D:
	return doll


func head() -> Vector3:
	return doll.head() if doll and doll.is_inside_tree() else f.ground(at, 1.62)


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
	await walk_actor(doll, way, speed if speed > 0.0 else pace_real, stance())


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


## Back to standing after an action that has run out.
func stand_easy() -> void:
	if not down and doll and doll.hero.current_anim == "Idle":
		doll.anim(stance())


## The fight is over: everyone stays where they are.
func stop_here() -> void:
	if down:
		down = false
		doll.hero.play("Get_Up")
	if you:
		doll.anim("Idle")
		doll = null      # outlook.gd goes on with it


# ---------------- who acts ----------------
func take_over() -> void:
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


## Gives back what is the company's, and keeps their own.
func hand_back() -> void:
	place(at)
	if you:
		return
	for k in state:
		if k in OWN:
			rec[k] = state[k]
		else:
			f.you.state[k] = state[k]
	state = rec
