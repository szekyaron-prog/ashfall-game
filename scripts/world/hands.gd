extends FirstPersonArms
## The player's hands in the world screens: FirstPersonArms, plus lowering them when there is
## nothing to hold, reaching out with the left, and drawing a weapon from below.

var up := 0.0                # 0 hanging out of sight, 1 at the ready
var up_goal := 0.0
var reach_w := 0.0           # left hand reaching: how far, and where to (camera space)
var reach_at := Vector3(-0.05, -0.16, -0.62)


func dress(c: Dictionary, id: String) -> void:
	var anc: String = c.get("ancestry", "human")
	var types := HeroModel.body_types(anc)
	var sex: String = c.get("body", "female")
	if not sex in types and not types.is_empty():
		sex = types[0]
	setup(anc, sex, "", [id] if id != "" else [], Color.html(c.get("skin", "#d9a77f")), Color.html(c.get("hair", "#3a2418")))
	for m in HeroModel._all(hero, "MeshInstance3D"):
		(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Everything below only makes sense once the arms have been set up.
func setup(anc: String, sex: String, cls: String, weapons: Array, skin := Color(0.8, 0.62, 0.5), hair := Color("#3a2418")) -> void:
	for n in [right_target, left_target]:
		if n.get_parent():
			n.get_parent().remove_child(n)
	super(anc, sex, cls, weapons, skin, hair)


## One blow. Returns when it lands or passes.
func blow(hit: bool) -> void:
	if away_goal > 0.5:
		draw()
	while away > 0.02 and is_inside_tree():
		await get_tree().process_frame
	up = 1.0
	attack(hit)
	await contact


# ---------------------------------------------------------------- putting the weapon away
## Steps of the motion: when, right hand, where the weapon points, left hand (camera space).
## Blades go to a scabbard on the left hip, daggers to the right one, the rest over the shoulder.
const SHEATH := {
	"hip": [
		[0.30, Vector3(0.10, -0.17, -0.44), Vector3(-0.55, 0.62, -0.56), Vector3(-0.19, -0.27, -0.36)],   # across the body
		[0.58, Vector3(-0.02, -0.17, -0.38), Vector3(-0.72, -0.55, -0.05), Vector3(-0.18, -0.215, -0.37)], # point down to the scabbard
		[1.00, Vector3(-0.13, -0.36, -0.27), Vector3(-0.42, -0.80, 0.42), Vector3(-0.19, -0.23, -0.35)]], # and home
	"thigh": [
		[0.35, Vector3(0.21, -0.16, -0.40), Vector3(0.10, 0.70, -0.45), Vector3(-0.22, -0.60, -0.22)],
		[0.62, Vector3(0.25, -0.22, -0.34), Vector3(0.15, -0.85, -0.30), Vector3(-0.22, -0.60, -0.22)],
		[1.00, Vector3(0.27, -0.50, -0.20), Vector3(0.05, -0.95, 0.10), Vector3(-0.22, -0.60, -0.22)]],
	"back": [
		[0.40, Vector3(0.26, -0.10, -0.40), Vector3(0.05, 0.95, -0.10), Vector3(-0.22, -0.60, -0.22)],
		[0.70, Vector3(0.30, 0.10, -0.22), Vector3(-0.10, 0.75, 0.65), Vector3(-0.22, -0.60, -0.22)],
		[1.00, Vector3(0.30, 0.16, 0.06), Vector3(-0.15, 0.30, 0.95), Vector3(-0.22, -0.60, -0.22)]],
}
const AWAY_SECS := 0.95
const DRAW_SECS := 0.62
var away := 1.0              # 0 in the hand, 1 in the scabbard
var away_goal := 1.0
var drawing := false         # on its way out (the way back in is slower)


func has_weapon() -> bool:
	return kind != "fists"


func is_sheathed() -> bool:
	return away_goal > 0.5


## In the hand and at the ready, no longer moving.
func is_out() -> bool:
	return away < 0.02 and away_goal < 0.5


func sheathe() -> void:
	if not has_weapon() or away_goal > 0.5:
		return
	away_goal = 1.0
	drawing = false
	Sfx.play("sheathe", -7.0, _pitch())


func draw() -> void:
	if not has_weapon() or away_goal < 0.5:
		return
	away_goal = 0.0
	drawing = true
	Sfx.play("draw_blade" if kind in ["blade", "thrust"] else "swing", -7.0, _pitch() if kind in ["blade", "thrust"] else 0.8)


## No motion: a loaded game, a new place.
func set_sheathed(on: bool) -> void:
	away_goal = 1.0 if on else 0.0
	away = away_goal
	up = 0.0


func _pitch() -> float:
	return 1.3 if kind == "thrust" else 1.0


func _place() -> String:
	return "hip" if kind == "blade" else ("thigh" if kind == "thrust" else "back")


func _process(dt: float) -> void:
	up = move_toward(up, up_goal, dt * 1.7)
	away = move_toward(away, away_goal, dt / (DRAW_SECS if drawing else AWAY_SECS))
	guard = smoothstep(0.7, 1.0, up)
	super(dt)


func _update_targets(dt: float) -> void:
	super(dt)
	var gone := false
	if has_weapon() and _swing < 0.0:
		gone = _along(away)
	if hero and hero.weapon_node:
		hero.weapon_node.visible = has_weapon() and not gone
	# before a weapon is found, and once it is put away, the hands hang out of sight
	var low := 1.0 - smoothstep(0.0, 0.7, up)
	if has_weapon():
		low = smoothstep(0.93, 1.0, away) if away_goal > 0.5 else 0.0
	right_target.position += Vector3(0.05, -0.42, 0.1) * low
	# the left hand only comes up to do something
	var rest := left_target.position + Vector3(-0.04, -0.4, 0.12)
	if kind == "heavy" or offhand != "":
		rest = left_target.position + Vector3(0, -0.42, 0.1) * low
	if has_weapon() and away > 0.0 and away < 1.0:
		rest = rest.lerp(_left_at(away), smoothstep(0.0, 0.25, away) * (1.0 - smoothstep(0.85, 1.0, away)))
	left_target.position = rest.lerp(reach_at, reach_w)
	visible = (up > 0.01 and not has_weapon()) or (has_weapon() and away < 0.995) or reach_w > 0.01


## Moves the right hand along the way to the scabbard. True once the weapon is inside.
func _along(k: float) -> bool:
	if k <= 0.0:
		return false
	var steps: Array = SHEATH[_place()]
	var from := right_target.position
	var dir := right_target.basis.y
	var side: Vector3 = (READY.get(kind, READY["fists"]) as Array)[2]
	var t0 := 0.0
	for st in steps:
		var t1: float = st[0]
		var e := clampf((k - t0) / (t1 - t0), 0.0, 1.0)
		if t0 == 0.0 or t1 == 1.0:
			e = smoothstep(0.0, 1.0, e)
		var d2: Vector3 = (st[1 + 1] as Vector3).normalized()
		if k <= t1:
			right_target.transform = Transform3D(_frame(dir.slerp(d2, e), side), from.lerp(st[1], e))
			break
		from = st[1]
		dir = d2
		t0 = t1
	return k > 0.93


func _left_at(k: float) -> Vector3:
	var steps: Array = SHEATH[_place()]
	var at: Vector3 = steps[0][3]
	var t0: float = steps[0][0]
	for st in steps:
		if k > t0 and float(st[0]) > t0:
			at = at.lerp(st[3], clampf((k - t0) / (float(st[0]) - t0), 0.0, 1.0))
			t0 = st[0]
	return at
