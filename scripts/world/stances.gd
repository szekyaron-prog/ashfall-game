class_name Stances
extends RefCounted
## How somebody stands: a motion-captured clip for the body (tools/characters/people/mocap.py) and, laid over it,
## what the arms do with the weapon. Different by weapon, by class and from person to person; a character entry
## can say so itself: "stance": {"rest": [[clip, hold], ...], "ready": [clip, hold]}.

## Ways to hold something while the body stands, walks or waits (PoseLayer poses, arms only).
const HOLDS := {
	"": {},
	"low": {"carry_r": 1.0, "tip_r": Vector3(-0.10, -0.42, 0.90)},
	"low_out": {"carry_r": 1.0, "tip_r": Vector3(-0.45, -0.55, 0.70)},
	"low_both": {"carry_r": 1.0, "tip_r": Vector3(-0.05, -0.35, 0.93), "carry_l": 1.0, "tip_l": Vector3(0.05, -0.35, 0.93)},
	"bow": {"carry_l": 1.0, "tip_l": Vector3(0.10, 0.25, 0.96)},
	"shoulder": {"tool": 1.0, "grip": Vector3(-0.225, -0.135, 0.235), "haft": Vector3(0.02, 0.78, -0.62), "elbow_r": Vector3(-1, -0.7, -0.2)},
	"planted": {"tool": 1.0, "grip": Vector3(-0.01, -0.34, 0.30), "haft": Vector3(0, -1.0, 0.06), "two": 1.0, "reach": -0.08, "plant": 0.9, "elbow_l": Vector3(1, -0.5, -0.1), "elbow_r": Vector3(-1, -0.5, -0.1)},
	"axe_planted": {"tool": 1.0, "grip": Vector3(-0.01, -0.36, 0.33), "haft": Vector3(0.0, -1.0, 0.1), "two": 1.0, "reach": -0.085, "plant": 0.85, "elbow_l": Vector3(1, -0.5, -0.1), "elbow_r": Vector3(-1, -0.5, -0.1)},
	"staff": {"tool": 1.0, "grip": Vector3(-0.33, -0.06, 0.24), "haft": Vector3(-0.06, 1.0, 0.05), "elbow_r": Vector3(-1, -0.7, -0.2)},
	"staff_both": {"tool": 1.0, "grip": Vector3(-0.09, -0.10, 0.31), "haft": Vector3(0.06, 1.0, 0.03), "two": 1.0, "reach": -0.13, "elbow_l": Vector3(1, -0.8, 0), "elbow_r": Vector3(-1, -0.7, -0.1)},
	# ready to fight
	"guard_blade": {"tool": 1.0, "grip": Vector3(-0.06, -0.24, 0.30), "haft": Vector3(0.10, 0.80, 0.58), "two": 1.0, "reach": -0.09, "elbow_l": Vector3(1, -0.8, 0), "elbow_r": Vector3(-1, -0.7, -0.1)},
	"guard_one": {"tool": 1.0, "grip": Vector3(-0.20, -0.16, 0.32), "haft": Vector3(0.20, 0.70, 0.68), "elbow_r": Vector3(-1, -0.8, -0.2)},
	"guard_heavy": {"tool": 1.0, "grip": Vector3(-0.17, -0.27, 0.24), "haft": Vector3(0.62, 0.76, 0.2), "two": 1.0, "reach": 0.34, "elbow_l": Vector3(1, -0.7, 0), "elbow_r": Vector3(-1, -0.6, -0.2)},
	"guard_staff": {"tool": 1.0, "grip": Vector3(-0.16, -0.20, 0.27), "haft": Vector3(0.45, 0.80, 0.38), "two": 1.0, "reach": 0.30, "elbow_l": Vector3(1, -0.7, 0), "elbow_r": Vector3(-1, -0.7, -0.1)},
}

## People with empty hands.
const CALM := ["Stand_Plain", "Stand_Easy", "Stand_Shift", "Stand_Straight", "Stand_Wait"]
## What is held -> ways to stand with it when nothing is wrong. "*": any of CALM.
const REST := {
	"blade": [["*", "low"], ["Stand_Hip", "shoulder"], ["*", "planted"], ["Stand_Strong", "shoulder"]],
	"heavy": [["*", "axe_planted"], ["Stand_Hip", "shoulder"], ["Stand_Easy", "axe_planted"]],
	"reap": [["*", "staff"], ["Stand_Easy", "staff_both"]],
	"staff": [["*", "staff"], ["Stand_Hip", "staff"], ["*", "staff_both"]],
	"thrust": [["*", "low"], ["Stand_Hip", "low_out"]],
	"bow": [["*", "bow"]],
}
const READY := {"blade": ["Guard_Long", "guard_blade"], "heavy": ["Guard_Long", "guard_heavy"], "reap": ["Guard_Long", "guard_heavy"], "staff": ["Guard_Side", "guard_staff"],
	"thrust": ["Guard_Fists", "guard_one"], "bow": ["Guard_Side", "bow"], "": ["Guard_Fists", ""]}
const WALKING := {"blade": "low", "thrust": "low", "bow": "bow", "heavy": "shoulder", "reap": "staff", "staff": "staff"}


static func kind(weapons: Array) -> String:
	for w in weapons:
		var k: String = FirstPersonArms.WEAPON_KIND.get(String(w), "")
		if k != "" and k != "shield":
			return k
	return ""


static func both(weapons: Array) -> bool:
	return weapons.size() > 1 and FirstPersonArms.WEAPON_KIND.get(String(weapons[1]), "") == "thrust"


## Everything this person does while nothing happens, the first being what they do most: [[clip, hold], ...].
static func rest(weapons: Array, who: float, own: Dictionary = {}) -> Array:
	if own.has("rest"):
		return own["rest"]
	var k := kind(weapons)
	var out := []
	var n := int(who * 9973.0)
	if k == "":
		for i in 3:
			out.append([CALM[(n + i * 2) % CALM.size()], ""])
		return out
	var ways: Array = REST[k]
	var way: Array = ways[n % ways.size()]
	for i in 2:
		var clip: String = CALM[(n / 7 + i * 2) % CALM.size()] if way[0] == "*" else way[0]
		out.append([clip, "low_both" if way[1] == "low" and both(weapons) else way[1]])
	return out


static func ready(weapons: Array, own: Dictionary = {}) -> Array:
	if own.has("ready"):
		return own["ready"]
	var k := kind(weapons)
	if k == "blade" and weapons.size() > 1:
		return [READY[k][0], "guard_one"]
	return READY.get(k, READY[""])


static func walking(weapons: Array) -> String:
	var way: String = WALKING.get(kind(weapons), "")
	return "low_both" if way == "low" and both(weapons) else way
