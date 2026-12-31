class_name Stances
extends RefCounted
## How somebody stands: a motion-captured clip for the body (tools/characters/people/mocap.py) and, laid over it,
## what the arms do with the weapon. Different by weapon and from person to person; a character entry can say more:
## "stance": {"clips": the ways they stand, what they do most first, "blade", "heavy" ...: [[clip, hold], ...] with that
## in hand, "walk", "run": a clip, "ready": [clip, hold] in a fight, "rest": [[clip, hold], ...] whatever they hold}.

## Ways to hold something while the body stands, walks or waits (PoseLayer poses, arms only).
const HOLDS := {
	"": {},
	"low": {"carry_r": 1.0, "tip_r": Vector3(-0.10, -0.42, 0.90)},
	"low_out": {"carry_r": 1.0, "tip_r": Vector3(-0.45, -0.55, 0.70)},
	"low_both": {"carry_r": 1.0, "tip_r": Vector3(-0.05, -0.35, 0.93), "carry_l": 1.0, "tip_l": Vector3(0.05, -0.35, 0.93)},
	"bow": {"carry_l": 1.0, "tip_l": Vector3(0.08, -0.30, 0.95)},
	"shield": {"carry_r": 1.0, "tip_r": Vector3(-0.10, -0.42, 0.90), "arm_l": 1.0, "hand_l": Vector3(0.23, -0.25, 0.27), "elbow_l": Vector3(1, -0.7, -0.4), "carry_l": 1.0, "tip_l": Vector3(0.0, 1.0, 0.12)},
	"shoulder": {"tool": 1.0, "grip": Vector3(-0.225, -0.135, 0.235), "haft": Vector3(0.02, 0.78, -0.62), "elbow_r": Vector3(-1, -0.7, -0.2)},
	"planted": {"tool": 1.0, "grip": Vector3(-0.01, -0.34, 0.30), "haft": Vector3(0, -1.0, 0.06), "two": 1.0, "reach": -0.08, "plant": 0.80, "elbow_l": Vector3(1, -0.5, -0.1), "elbow_r": Vector3(-1, -0.5, -0.1)},
	"across": {"tool": 1.0, "grip": Vector3(-0.21, -0.40, 0.17), "haft": Vector3(0.86, 0.42, 0.16), "two": 1.0, "reach": 0.36, "elbow_l": Vector3(1, -0.6, -0.2), "elbow_r": Vector3(-1, -0.4, -0.4)},
	"staff": {"tool": 1.0, "grip": Vector3(-0.33, -0.06, 0.24), "haft": Vector3(-0.06, 1.0, 0.05), "elbow_r": Vector3(-1, -0.7, -0.2)},
	"staff_both": {"tool": 1.0, "grip": Vector3(-0.09, -0.10, 0.31), "haft": Vector3(0.06, 1.0, 0.03), "two": 1.0, "reach": -0.13, "elbow_l": Vector3(1, -0.8, 0), "elbow_r": Vector3(-1, -0.7, -0.1)},
	# ready to fight
	"guard_blade": {"tool": 1.0, "grip": Vector3(-0.06, -0.24, 0.30), "haft": Vector3(0.10, 0.80, 0.58), "two": 1.0, "reach": -0.09, "elbow_l": Vector3(1, -0.8, 0), "elbow_r": Vector3(-1, -0.7, -0.1)},
	"guard_one": {"tool": 1.0, "grip": Vector3(-0.20, -0.16, 0.32), "haft": Vector3(0.20, 0.70, 0.68), "elbow_r": Vector3(-1, -0.8, -0.2)},
	"guard_shield": {"tool": 1.0, "grip": Vector3(-0.24, -0.16, 0.26), "haft": Vector3(0.15, 0.80, 0.55), "elbow_r": Vector3(-1, -0.8, -0.2),
		"arm_l": 1.0, "hand_l": Vector3(0.09, -0.06, 0.36), "elbow_l": Vector3(1, -0.8, 0.1), "carry_l": 1.0, "tip_l": Vector3(0.0, 1.0, 0.1)},
	"guard_two": {"tool": 1.0, "grip": Vector3(-0.21, -0.14, 0.31), "haft": Vector3(0.25, 0.55, 0.78), "elbow_r": Vector3(-1, -0.8, -0.2),
		"arm_l": 1.0, "hand_l": Vector3(0.15, -0.13, 0.36), "elbow_l": Vector3(1, -0.8, -0.1), "carry_l": 1.0, "tip_l": Vector3(-0.45, 0.50, 0.70)},
	"guard_bow": {"arm_l": 1.0, "hand_l": Vector3(0.14, -0.16, 0.42), "elbow_l": Vector3(1, -0.6, 0), "carry_l": 1.0, "tip_l": Vector3(-0.45, 0.85, 0.15),
		"arm_r": 1.0, "hand_r": Vector3(-0.07, -0.19, 0.27), "elbow_r": Vector3(-1, -0.4, -0.3), "point_r": Vector3(0.75, 0.0, 0.65), "palm_r": Vector3(0.5, -0.2, -0.8), "curl": 0.45},
	"guard_heavy": {"tool": 1.0, "grip": Vector3(-0.17, -0.27, 0.24), "haft": Vector3(0.62, 0.76, 0.2), "two": 1.0, "reach": 0.34, "elbow_l": Vector3(1, -0.7, 0), "elbow_r": Vector3(-1, -0.6, -0.2)},
	"guard_staff": {"tool": 1.0, "grip": Vector3(-0.16, -0.20, 0.27), "haft": Vector3(0.45, 0.80, 0.38), "two": 1.0, "reach": 0.30, "elbow_l": Vector3(1, -0.7, 0), "elbow_r": Vector3(-1, -0.7, -0.1)},
}

## People with empty hands.
const CALM := ["Stand_Plain", "Stand_Easy", "Stand_Shift", "Stand_Straight", "Stand_Wait"]
## What is held -> ways to stand with it when nothing is wrong. "*": any of CALM.
const REST := {
	"blade": [["*", "low"], ["Stand_Hip", "shoulder"], ["*", "planted"], ["Stand_Strong", "shoulder"]],
	"heavy": [["*", "across"], ["Stand_Hip", "shoulder"], ["Stand_Strong", "shoulder"]],
	"reap": [["*", "staff"], ["Stand_Easy", "staff_both"]],
	"staff": [["*", "staff"], ["Stand_Hip", "staff"], ["*", "staff_both"]],
	"thrust": [["*", "low"], ["Stand_Hip", "low_out"]],
	"bow": [["*", "bow"]],
}
const READY := {"blade": ["Guard_Long", "guard_blade"], "heavy": ["Guard_Long", "guard_heavy"], "reap": ["Guard_Long", "guard_heavy"], "staff": ["Guard_Long", "guard_staff"],
	"thrust": ["Guard_Long", "guard_one"], "bow": ["Guard_Long", "guard_bow"], "": ["Guard_Fists", ""]}
## How people walk, and how fast each clip goes on the ground (metres a second, tools/characters/people/mocap.py says).
const STROLL := ["Walk_Plain", "Walk_Easy", "Walk_Slow", "Walk_Easy", "Walk_Graceful"]
const RUN := ["Run_Easy", "Run_Long", "Run_Jog"]
const PACE := {"Walk_Plain": 1.52, "Walk_Easy": 1.32, "Walk_Slow": 1.15, "Walk_Graceful": 1.59, "Walk_Proud": 0.72, "Walk_Stern": 2.07,
	"Walk_Old": 0.42, "Walk_Drunk": 0.71, "Walk_Sad": 0.51, "Run_Easy": 3.15, "Run_Long": 3.55, "Run_Jog": 2.82}
const WALKING := {"blade": "low", "thrust": "low", "bow": "bow", "heavy": "shoulder", "reap": "staff", "staff": "staff"}


static func kind(weapons: Array) -> String:
	for w in weapons:
		var k: String = FirstPersonArms.WEAPON_KIND.get(String(w), "")
		if k != "" and k != "shield":
			return k
	return ""


static func second(weapons: Array) -> String:
	return FirstPersonArms.WEAPON_KIND.get(String(weapons[1]), "") if weapons.size() > 1 else ""


## The hold for one weapon, or for what the other hand has as well.
static func _with(way: String, weapons: Array) -> String:
	var other := second(weapons)
	if way in ["low", "low_out", "shoulder", "planted"]:
		return "shield" if other == "shield" else ("low_both" if other == "thrust" and way != "shoulder" else way)
	if way in ["guard_blade", "guard_one"]:
		return "guard_shield" if other == "shield" else ("guard_two" if other == "thrust" else way)
	return way


## Everything this person does while nothing happens, the first being what they do most: [[clip, hold], ...].
static func rest(weapons: Array, who: float, own: Dictionary = {}) -> Array:
	if own.has("rest"):
		return own["rest"]
	var k := kind(weapons)
	if own.has(k) and k != "":
		return own[k].map(func(way): return [way[0], _with(way[1], weapons)])
	var calm: Array = own.get("clips", CALM)
	var out := []
	var n := int(who * 9973.0) if not own.has("clips") else 0      # their own come in the order given
	if k == "":
		for i in 3:
			out.append([calm[(n + i * 2) % calm.size()], ""])
		return out
	var ways: Array = REST[k]
	var way: Array = ways[n % ways.size()]
	for i in 2:
		var clip: String = calm[(n / 7 + i * 2) % calm.size()] if way[0] == "*" else way[0]
		out.append([clip, _with(way[1], weapons)])
	return out


static func ready(weapons: Array, own: Dictionary = {}) -> Array:
	if own.has("ready"):
		return own["ready"]
	var way: Array = READY.get(kind(weapons), READY[""])
	return [way[0], _with(way[1], weapons)]


static func walking(weapons: Array) -> String:
	return _with(WALKING.get(kind(weapons), ""), weapons)


static func walk(who: float, own: Dictionary = {}) -> String:
	return own.get("walk", STROLL[int(who * 9973.0) % STROLL.size()])


static func run(who: float, own: Dictionary = {}) -> String:
	return own.get("run", RUN[int(who * 9973.0) % RUN.size()])
