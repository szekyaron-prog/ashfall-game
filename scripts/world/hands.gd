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
	up = 1.0
	attack(hit)
	await contact


func _process(dt: float) -> void:
	up = move_toward(up, up_goal, dt * 1.7)
	super(dt)


func _update_targets(dt: float) -> void:
	super(dt)
	# walking carries the weapon at 0.7: the hand stays at the ready, so a long blade never shows without its grip
	var low := 1.0 - smoothstep(0.0, 0.7, up)
	right_target.position += Vector3(0.05, -0.42, 0.1) * low
	# a long blade needs its grip and fist in view, not just the steel
	if kind == "blade" or kind == "heavy":
		right_target.position += Vector3(-0.02, 0.085, -0.05) * (1.0 - low)
	# the left hand only comes up to do something
	var rest := left_target.position + Vector3(-0.04, -0.4, 0.12)
	if kind == "heavy" or offhand != "":
		rest = left_target.position + Vector3(0, -0.42, 0.1) * low
	left_target.position = rest.lerp(reach_at, reach_w)
	visible = up > 0.01 or reach_w > 0.01
