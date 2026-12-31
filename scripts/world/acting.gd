class_name Acting
## How people carry what they say. A mood is a pose for the hands and head, a movement on top of it and
## a feeling for the face, laid over whatever the person was doing. Two ways to a mood:
##   assets/data/acting.json names one for a line, by the line's place in its file (see `mark`);
##   anything without a note gets one guessed from its words.
## A note is a list of words: "plead" is the speaker, "ismay:mouth" somebody else, "me:give" the player,
## "*:down" whoever the player is talking to, "all:startle" everyone standing round.

const UP := Vector3(0, 1, 0.1)
## Hands are placed in the frame of the chest (see PoseLayer): +X is their left, +Y up, +Z ahead.
const MOODS := {
	"calm": {},
	"nod": {"move": "nod"},
	"no": {"move": "no", "feel": ["sadness", 0.3]},
	"tilt": {"pose": {"head": Vector3(2, 5, 13)}},
	"lean": {"pose": {"spine": Vector3(13, 0, 0), "head": Vector3(-6, 0, 5)}, "move": "small"},
	"away": {"pose": {"head": Vector3(9, 34, 4), "spine": Vector3(0, 7, 0)}, "feel": ["sadness", 0.4]},
	"down": {"pose": {"head": Vector3(23, 6, 3), "spine": Vector3(7, 0, 0)}, "feel": ["sadness", 0.8]},
	"explain": {"arm_r": [Vector3(-0.17, -0.12, 0.33), Vector3(0.15, 0.2, 0.97), UP], "pose": {"head": Vector3(0, 0, -5), "curl": 0.2}, "move": "beat"},
	"open": {"arm_l": [Vector3(0.27, -0.15, 0.29), Vector3(0.35, 0.15, 0.9), UP], "arm_r": [Vector3(-0.27, -0.15, 0.29), Vector3(-0.35, 0.15, 0.9), UP], "pose": {"curl": 0.2}, "move": "beat", "feel": ["surprise", 0.25]},
	"shrug": {"arm_l": [Vector3(0.32, -0.17, 0.2), Vector3(0.75, 0.1, 0.65), UP], "arm_r": [Vector3(-0.32, -0.17, 0.2), Vector3(-0.75, 0.1, 0.65), UP], "pose": {"head": Vector3(-3, 0, 12), "curl": 0.2}, "move": "shrug"},
	"joy": {"arm_l": [Vector3(0.3, -0.06, 0.3), Vector3(0.3, 0.6, 0.7), UP], "arm_r": [Vector3(-0.3, -0.06, 0.3), Vector3(-0.3, 0.6, 0.7), UP], "pose": {"spine": Vector3(-4, 0, 0), "head": Vector3(-5, 0, 6), "curl": 0.15}, "move": "beat", "feel": ["joy", 1.0]},
	"smile": {"pose": {"head": Vector3(3, 0, 8)}, "move": "small", "feel": ["joy", 0.7]},
	"smirk": {"pose": {"head": Vector3(5, -9, 11), "spine": Vector3(-3, 0, 0)}, "feel": ["smirk", 1.0]},
	"flirty": {"arm_r": [Vector3(-0.31, -0.47, 0.03), Vector3(0.5, -0.8, 0.2), Vector3(0.8, 0.2, -0.4)], "pose": {"spine": Vector3(4, 9, -5), "head": Vector3(7, -12, 14), "curl": 0.35}, "move": "small", "feel": ["flirty", 1.0]},
	"brave": {"arm_l": [Vector3(0.3, -0.44, 0.02), Vector3(0, -0.9, 0.3), Vector3(-1, 0, 0)], "arm_r": [Vector3(0.02, -0.06, 0.17), Vector3(0.9, 0.3, 0), Vector3(0, 0, -1)], "pose": {"spine": Vector3(-8, 0, 0), "head": Vector3(-7, 0, 0), "curl": 0.95}, "feel": ["brave", 1.0]},
	"laugh": {"arm_l": [Vector3(0.03, -0.3, 0.17), Vector3(-0.9, 0.1, 0.1), Vector3(0, 0, -1)], "pose": {"spine": Vector3(8, 0, 0), "head": Vector3(-9, 0, 5), "curl": 0.3}, "move": "laugh", "feel": ["joy", 1.0]},
	"think": {"arm_r": [Vector3(-0.035, 0.125, 0.2), Vector3(0.25, 0.9, 0.2), Vector3(0.2, 0, -1)], "arm_l": [Vector3(-0.09, -0.19, 0.2), Vector3(-0.95, 0.1, 0.0), Vector3(0, 0, -1)], "pose": {"head": Vector3(9, 13, 5), "curl": 0.5}},
	"count": {"arm_r": [Vector3(-0.15, 0.02, 0.29), Vector3(0.1, 1, 0.15), Vector3(0.2, 0, 1)], "pose": {"curl": 0.3}, "move": "count"},
	"point": {"arm_r": [Vector3(-0.12, 0.0, 0.52), Vector3(0.1, 0.05, 1), Vector3(0.6, -0.8, 0)], "pose": {"spine": Vector3(6, 6, 0), "curl": 0.55}},
	"there": {"arm_r": [Vector3(-0.52, 0.02, 0.22), Vector3(-0.95, 0.1, 0.3), Vector3(0, -0.4, 1)], "pose": {"head": Vector3(0, -24, 0), "curl": 0.35}},
	"stop": {"arm_r": [Vector3(-0.13, 0.03, 0.4), Vector3(0, 1, 0.15), Vector3(0, 0.1, 1)], "pose": {"spine": Vector3(-4, 0, 0), "curl": 0.05}, "move": "no", "feel": ["fear", 0.5]},
	"plead": {"arm_l": [Vector3(0.028, -0.06, 0.3), Vector3(-0.15, 0.9, 0.35), Vector3(-1, 0, 0)], "arm_r": [Vector3(-0.028, -0.06, 0.3), Vector3(0.15, 0.9, 0.35), Vector3(1, 0, 0)], "pose": {"spine": Vector3(9, 0, 0), "head": Vector3(-9, 0, 8), "curl": 0.3}, "move": "small", "feel": ["fear", 0.7]},
	"heart": {"arm_r": [Vector3(0.03, -0.04, 0.16), Vector3(0.95, 0.25, 0), Vector3(0, 0, -1)], "pose": {"head": Vector3(9, 0, 8), "curl": 0.15}, "move": "small", "feel": ["sadness", 0.5]},
	"cross": {"cross": true, "pose": {"head": Vector3(3, 0, -6)}, "feel": ["contempt", 0.7]},
	"proud": {"pose": {"spine": Vector3(-6, 0, 0), "head": Vector3(-6, 0, 0)}, "feel": ["contempt", 0.4]},
	"fist": {"arm_r": [Vector3(-0.17, -0.1, 0.32), Vector3(0.1, 0.5, 0.8), Vector3(1, 0, 0)], "arm_l": [Vector3(0.28, -0.4, 0.08), Vector3(0, -0.8, 0.6), Vector3(-1, 0, 0)], "pose": {"spine": Vector3(9, 0, 0), "head": Vector3(-3, 0, 0), "curl": 1.0}, "move": "beat", "feel": ["anger", 1.0]},
	"glare": {"pose": {"spine": Vector3(7, 0, 0), "head": Vector3(8, 0, 0)}, "feel": ["anger", 0.9]},
	"startle": {"arm_l": [Vector3(0.17, 0.02, 0.27), Vector3(0, 1, 0.1), Vector3(-0.2, 0, 1)], "arm_r": [Vector3(-0.17, 0.02, 0.27), Vector3(0, 1, 0.1), Vector3(0.2, 0, 1)], "pose": {"spine": Vector3(-12, 0, 0), "head": Vector3(6, 0, 0), "curl": 0.2}, "quick": true, "feel": ["surprise", 1.0]},
	"flinch": {"arm_l": [Vector3(0.12, 0.14, 0.28), Vector3(-0.3, 0.9, 0), Vector3(0, 0, 1)], "pose": {"spine": Vector3(-12, 12, 0), "head": Vector3(12, 24, 0), "curl": 0.3, "shake": 0.25}, "quick": true, "feel": ["fear", 1.0]},
	"tremble": {"arm_l": [Vector3(0.05, -0.24, 0.24), Vector3(-0.8, 0.2, 0.2), Vector3(0, 0, -1)], "arm_r": [Vector3(-0.05, -0.2, 0.26), Vector3(0.8, 0.2, 0.2), Vector3(0, 0, -1)], "pose": {"spine": Vector3(8, 0, 0), "head": Vector3(12, 0, 0), "curl": 0.7, "shake": 0.5}, "feel": ["fear", 0.9]},
	"mouth": {"arm_l": [Vector3(0.05, 0.16, 0.2), Vector3(-0.6, 0.75, 0), Vector3(-0.2, 0, -1)], "arm_r": [Vector3(-0.05, 0.13, 0.215), Vector3(0.6, 0.75, 0), Vector3(0.2, 0, -1)], "pose": {"head": Vector3(6, 0, 4), "curl": 0.15}, "feel": ["surprise", 0.8]},
	"sob": {"arm_l": [Vector3(0.06, 0.2, 0.2), Vector3(-0.35, 0.9, 0), Vector3(-0.1, 0, -1)], "arm_r": [Vector3(-0.06, 0.2, 0.2), Vector3(0.35, 0.9, 0), Vector3(0.1, 0, -1)], "pose": {"spine": Vector3(13, 0, 0), "head": Vector3(20, 0, 0), "curl": 0.2}, "move": "sob", "feel": ["sadness", 1.0]},
	"hands": {"arm_l": [Vector3(0.12, -0.13, 0.3), Vector3(-0.1, 0.35, 0.9), UP], "arm_r": [Vector3(-0.12, -0.13, 0.3), Vector3(0.1, 0.35, 0.9), UP], "pose": {"head": Vector3(25, 0, 0), "curl": 0.25}, "feel": ["sadness", 0.6]},
	"give": {"arm_r": [Vector3(-0.09, -0.12, 0.46), Vector3(0.05, 0.1, 1), UP], "pose": {"spine": Vector3(8, 5, 0), "head": Vector3(6, 0, 0), "curl": 0.35}},
	"take": {"arm_r": [Vector3(-0.09, -0.1, 0.46), Vector3(0.05, 0.1, 1), Vector3(0.9, 0.2, 0)], "pose": {"spine": Vector3(8, 5, 0), "head": Vector3(9, 0, 0), "curl": 0.5}, "move": "back"},
	"bow": {"pose": {"spine": Vector3(24, 0, 0), "head": Vector3(16, 0, 0)}, "feel": ["sadness", 0.3]},
	"hug": {"arm_l": [Vector3(-0.12, -0.05, 0.2), Vector3(-0.9, 0.3, -0.2), Vector3(0, 0, -1)], "arm_r": [Vector3(0.11, -0.1, 0.23), Vector3(0.9, 0.3, -0.2), Vector3(0, 0, -1)], "pose": {"spine": Vector3(12, 0, 0), "head": Vector3(9, 0, 5), "curl": 0.5, "shake": 0.15}, "feel": ["fear", 0.6]},
	"horns": {"arm_l": [Vector3(0.17, 0.36, 0.12), Vector3(-0.3, 0.9, 0), Vector3(-1, 0, 0)], "arm_r": [Vector3(-0.17, 0.36, 0.12), Vector3(0.3, 0.9, 0), Vector3(1, 0, 0)], "pose": {"head": Vector3(16, 0, 0), "curl": 0.7}, "feel": ["sadness", 1.0]},
	"work": {"arm_l": [Vector3(0.08, -0.25, 0.32), Vector3(-0.3, 0, 0.9), Vector3(0, -1, 0)], "arm_r": [Vector3(-0.08, -0.22, 0.33), Vector3(0.3, 0, 0.9), Vector3(0, -1, 0)], "pose": {"spine": Vector3(10, 0, 0), "head": Vector3(22, 0, 0), "curl": 0.6}, "move": "fiddle"},
	# what the player does when the answer is a deed
	"eat": {"arm_r": [Vector3(-0.05, 0.15, 0.24), Vector3(0.6, 0.6, 0.3), Vector3(0.5, 0, -0.9)], "pose": {"head": Vector3(8, 0, 0), "curl": 0.6}, "move": "chew", "hold": "bread"},
	"sup": {"arm_l": [Vector3(0.06, 0.1, 0.24), Vector3(-0.3, 0.3, 0.9), Vector3(-0.8, 0.4, 0)], "arm_r": [Vector3(-0.06, 0.1, 0.24), Vector3(0.3, 0.3, 0.9), Vector3(0.8, 0.4, 0)], "pose": {"head": Vector3(-6, 0, 0), "curl": 0.5}, "move": "chew", "hold": "bowl"},
	"offer": {"arm_r": [Vector3(-0.09, -0.16, 0.48), Vector3(0.05, 0.1, 1), UP], "pose": {"spine": Vector3(16, 0, 0), "head": Vector3(8, 0, 0), "curl": 0.4}, "hold": "bread"},
	"putback": {"arm_r": [Vector3(-0.09, -0.16, 0.48), Vector3(0.05, 0.1, 1), UP], "pose": {"spine": Vector3(12, 0, 0), "head": Vector3(12, 0, 0), "curl": 0.4}, "hold": "bowl"},
	"reach": {"arm_r": [Vector3(-0.08, -0.12, 0.52), Vector3(0, -0.4, 0.9), Vector3(0.5, -0.8, 0)], "pose": {"spine": Vector3(24, 0, 0), "head": Vector3(6, 0, 0), "curl": 0.5}, "move": "back"},
	"crouch": {"low": {"body": 1.0, "hips": Vector3(0, 0.5, -0.05), "leg_l": 1.0, "leg_r": 1.0, "foot_l": Vector3(0.14, 0.09, 0.32), "foot_r": Vector3(-0.14, 0.09, -0.48)}, "arm_r": [Vector3(-0.08, -0.14, 0.5), Vector3(0, -0.4, 0.9), Vector3(0.5, -0.8, 0)], "pose": {"spine": Vector3(30, 0, 0), "head": Vector3(0, 0, 0), "curl": 0.5}, "move": "back"},
	"sit": {"low": {"body": 1.0, "hips": Vector3(0, 0.15, 0), "leg_l": 1.0, "leg_r": 1.0, "foot_l": Vector3(0.17, 0.09, 0.56), "foot_r": Vector3(-0.17, 0.09, 0.5), "knee_l": Vector3(0.3, 1, 0.3), "knee_r": Vector3(-0.3, 1, 0.3)},
		"arm_l": [Vector3(0.14, -0.2, 0.36), Vector3(-0.5, 0, 0.8), Vector3(0, -1, 0)], "arm_r": [Vector3(-0.14, -0.22, 0.36), Vector3(0.5, 0, 0.8), Vector3(0, -1, 0)], "pose": {"spine": Vector3(18, 0, 0), "head": Vector3(-4, 0, 0), "curl": 0.4}, "move": "small", "turned": true},
	"knock": {"arm_r": [Vector3(-0.13, 0.12, 0.42), Vector3(0.1, 0.9, 0.35), Vector3(0.1, 0, 1)], "pose": {"curl": 1.0, "head": Vector3(2, 0, 0)}, "move": "knock"},
	"hum": {"pose": {"head": Vector3(3, 0, 6)}, "move": "hum"},
	"listen": {"arm_l": [Vector3(0.18, 0.08, 0.34), Vector3(0.1, 0.95, 0.1), Vector3(0, 0, 1)], "pose": {"spine": Vector3(15, 16, 0), "head": Vector3(4, 52, -8), "curl": 0.05}},
	"peek": {"low": {"body": 1.0, "hips": Vector3(0, 0.84, -0.14)}, "arm_l": [Vector3(0.2, 0.06, 0.38), Vector3(0.1, 0.95, 0.1), Vector3(0, 0, 1)], "arm_r": [Vector3(-0.2, 0.0, 0.38), Vector3(-0.1, 0.95, 0.1), Vector3(0, 0, 1)], "pose": {"spine": Vector3(26, 0, 0), "head": Vector3(-12, 0, 6), "curl": 0.05}},
	"hammer": {"arm_l": [Vector3(0.05, -0.1, 0.42), Vector3(-0.4, 0.2, 0.8), Vector3(-0.4, -0.8, 0)], "arm_r": [Vector3(-0.1, 0.06, 0.4), Vector3(0.2, 0.3, 0.9), Vector3(1, 0, 0)], "pose": {"spine": Vector3(12, 0, 0), "head": Vector3(10, 0, 0), "curl": 0.9}, "move": "hammer", "hold": "stone"},
	"pull": {"arm_l": [Vector3(0.05, -0.12, 0.4), Vector3(-0.4, 0, 0.9), Vector3(-0.3, -0.9, 0)], "arm_r": [Vector3(-0.05, -0.08, 0.4), Vector3(0.4, 0, 0.9), Vector3(0.3, -0.9, 0)], "pose": {"head": Vector3(12, 0, 0), "curl": 1.0}, "move": "pull", "feel": ["anger", 0.6]},
	"cloak": {"arm_l": [Vector3(0.17, 0.1, 0.1), Vector3(-0.7, 0.2, -0.3), Vector3(0, -0.6, -0.8)], "arm_r": [Vector3(-0.17, 0.1, 0.1), Vector3(0.7, 0.2, -0.3), Vector3(0, -0.6, -0.8)], "pose": {"head": Vector3(14, 0, 0), "curl": 0.8}, "move": "wrap"},
	"blade": {"arm_r": [Vector3(0.12, -0.42, 0.13), Vector3(0.6, -0.6, 0.2), Vector3(0.2, 0, -1)], "pose": {"spine": Vector3(5, -8, 0), "head": Vector3(6, 6, 0), "curl": 0.9}, "feel": ["anger", 1.0]},
	"ear": {"arm_l": [Vector3(0.16, 0.23, 0.1), Vector3(-0.2, 0.9, 0.2), Vector3(-1, 0, 0)], "arm_r": [Vector3(-0.02, 0.1, 0.24), Vector3(0.6, 0.4, 0), Vector3(0.4, 0, -1)], "pose": {"head": Vector3(8, -14, -12), "curl": 0.6}, "move": "small"},
	"silent": {"pose": {"head": Vector3(3, 0, 0)}, "feel": ["sadness", 0.2]},
}
## These get a moment of their own, in silence, when they answer what the player just said or did.
const STRONG := ["no", "away", "down", "laugh", "joy", "stop", "plead", "heart", "fist", "glare", "startle", "flinch", "tremble", "mouth", "sob", "horns", "hug", "hands", "cross", "smirk", "flirty", "brave"]
const FACE := {
	"joy": {"Mouth_Wide": 0.8, "Cheeks_Full": 0.5, "Eyes_Large": -0.2, "Eyes_Upturned": 0.3},
	"sadness": {"Eyes_Upturned": -0.7, "Mouth_Wide": -0.4, "Brow_Heavy": -0.3},
	"anger": {"Brow_Heavy": 0.9, "Eyes_Large": -0.4},
	"fear": {"Eyes_Large": 0.8, "Brow_Heavy": -0.6},
	"surprise": {"Eyes_Large": 0.9, "Brow_Heavy": -0.7},
	"disgust": {"Brow_Heavy": 0.5, "Nose_Upturned": 0.5, "Eyes_Large": -0.3},
	"contempt": {"Brow_Heavy": 0.4, "Eyes_Large": -0.3},
	"flirty": {"Eyes_Large": -0.35, "Eyes_Upturned": 0.6, "Lips_Full": 0.5, "Mouth_Wide": 0.35, "Brow_Heavy": -0.3},
	"brave": {"Brow_Heavy": 0.5, "Chin_Prominent": 0.4, "Mouth_Wide": 0.15},
	"smirk": {"Mouth_Wide": 0.55, "Cheekbones_High": 0.4, "Eyes_Large": -0.35, "Eyes_Upturned": 0.4},
}

static var _notes := {}


# ---------------- playing a mood ----------------
## Lays a mood over how someone stands. Call after Actor.behave(), before TalkCam adds a gaze.
## at_once: no blending, for a cut.
static func play(a: Actor, mood: String, at_once: bool = false) -> void:
	if a == null or a.layer == null:
		return
	var m: Dictionary = MOODS.get(mood, {})
	a.hold(m.get("hold", ""))
	var p := PoseLayer.make("cup" if a.sipping else a.stance)
	var busy_r: bool = a.sipping or p["tool"] > 0.0
	var busy_l: bool = a.busy_l or p["two"] > 0.0
	if m.has("low"):
		p.merge(m["low"], true)
	if m.has("cross") and not busy_r and not busy_l:
		p.merge(PoseLayer.POSES["arms_crossed"], true)
	for s in ["l", "r"]:
		if not m.has("arm_" + s) or (busy_l if s == "l" else busy_r):
			continue
		p["arm_" + s] = 1.0
		p["hand_" + s] = m["arm_" + s][0]
		p["point_" + s] = m["arm_" + s][1]
		p["palm_" + s] = m["arm_" + s][2]
		p["elbow_" + s] = Vector3(0.75 if s == "l" else -0.75, -1.0, -0.25)
	for k in m.get("pose", {}):
		var v = m["pose"][k]
		if k in ["head", "spine"]:
			p[k] = (p[k] as Vector3) * 0.4 + v
		elif not (k == "curl" and busy_r):
			p[k] = maxf(p[k], v)
	a.layer.to(p, 0.0 if at_once else (0.22 if m.get("quick", false) else 0.5))
	var f: Array = m.get("feel", ["calm", 0.0])
	a.feel(f[0], f[1])
	a.acting = mood
	if m.has("move"):
		_move(a, m["move"], busy_r)


## Back to how they stood before.
static func rest(a: Actor, time: float = 0.6) -> void:
	if a == null or a.layer == null or a.acting == "":
		return
	a.acting = ""
	a.hold("")
	a.feel("calm", 0.0)
	a.layer.to("cup" if a.sipping else a.stance, time)


static func _move(a: Actor, how: String, busy_r: bool) -> void:
	var base := a.layer.overlay
	var from := a.layer.clock
	var own := a.meta_head() != null and how in ["small", "beat"]   # that face nods along by itself
	a.layer.overlay = func(p, t):
		if base.is_valid():
			base.call(p, t)
		var head: Vector3 = p["head"]
		_step(p, t - from, how, busy_r)
		if own:
			p["head"] = head


static func _turn(p: Dictionary, key: String, by: Vector3) -> void:
	p[key] = p[key] + by


## What a movement adds to the pose, `t` seconds in.
static func _step(p: Dictionary, t: float, how: String, busy_r: bool) -> void:
	var fade := exp(-t * 0.8)
	match how:
		"nod":
			_turn(p, "head", Vector3(9.0 * maxf(0.0, sin(t * 6.5)) * exp(-t * 0.9), 0, 0))
		"no":
			_turn(p, "head", Vector3(3, 15.0 * sin(t * 6.0) * exp(-t * 0.7), 0))
		"small":
			_turn(p, "head", Vector3(2.5 * sin(t * 2.1), 2.0 * sin(t * 1.3), 0))
		"beat":   # hands that keep time with the words
			var b := pow(absf(sin(t * 2.6)), 3.0) * (0.55 + 0.45 * sin(t * 0.9))
			if not busy_r:
				_turn(p, "hand_r", Vector3(-0.02 * b, -0.07 * b, 0.03 * b))
			if p["arm_l"] > 0.5:
				_turn(p, "hand_l", Vector3(0.02 * b, -0.055 * b, 0.02 * b))
			_turn(p, "head", Vector3(3.5 * b, 0, 0))
		"shrug":
			var s := smoothstep(0.0, 0.35, t) * (1.0 - smoothstep(0.9, 1.7, t))
			_turn(p, "hand_l", Vector3(0.02, 0.09 * s, 0))
			if not busy_r:
				_turn(p, "hand_r", Vector3(-0.02, 0.09 * s, 0))
			_turn(p, "spine", Vector3(-3.0 * s, 0, 0))
		"laugh":
			var l := (0.35 + 0.65 * fade) * sin(t * 17.0)
			_turn(p, "spine", Vector3(2.2 * l, 0, 0))
			_turn(p, "head", Vector3(-3.0 * l, 0, 0))
		"sob":
			var h := pow(maxf(0.0, sin(t * 3.6)), 2.0)
			_turn(p, "spine", Vector3(5.0 * h + sin(t * 23.0) * 0.8 * h, 0, 0))
			_turn(p, "head", Vector3(4.0 * h, 0, 0))
		"count":
			if not busy_r:
				_turn(p, "hand_r", Vector3(0, -0.05 * pow(absf(sin(t * 3.4)), 4.0), 0.02))
		"back":   # out, and then to oneself
			var e := smoothstep(0.7, 1.5, t)
			if not busy_r:
				p["hand_r"] = (p["hand_r"] as Vector3).lerp(Vector3(-0.07, -0.18, 0.24), e)
			p["spine"] = (p["spine"] as Vector3) * (1.0 - 0.6 * e)
		"chew":
			var lift := smoothstep(-0.5, 0.2, sin(t * 1.9 + 0.9))
			for s in ["hand_l", "hand_r"]:
				if p["arm_" + s[-1]] > 0.5:
					_turn(p, s, Vector3(0, -0.24, 0.06) * (1.0 - lift))
			_turn(p, "head", Vector3(1.6 * sin(t * 9.0) * (1.0 - lift), 0, 0))
		"knock":   # three blows, in time with village_knock in Village._door
			var u := fmod(t - 0.02, 0.95)
			if t < 2.85:
				_turn(p, "hand_r", Vector3(0, 0, -0.12 * smoothstep(0.12, 0.6, u)))
		"hum":
			_turn(p, "head", Vector3(0, 0, 6.0 * sin(t * 1.7)))
			_turn(p, "spine", Vector3(0, 0, 2.5 * sin(t * 1.7)))
		"hammer":
			var v := fmod(t, 0.95) / 0.95
			var up := smoothstep(0.1, 0.62, v) * (1.0 - smoothstep(0.84, 0.95, v))
			if t < 2.85:
				_turn(p, "hand_r", Vector3(-0.08 * up, 0.2 * up, -0.2 * up))
		"pull":
			var g := (0.5 + 0.5 * sin(t * 2.4)) * (1.0 - smoothstep(2.6, 2.75, t))
			_turn(p, "spine", Vector3(-16.0 * g, 0, 0))
			for s in ["hand_l", "hand_r"]:
				_turn(p, s, Vector3(0, 0, -0.16 * smoothstep(2.6, 2.75, t)))
			p["shake"] = 0.25 * g
		"wrap":
			var c := smoothstep(0.7, 1.6, t)
			p["hand_l"] = (p["hand_l"] as Vector3).lerp(Vector3(0.03, -0.02, 0.19), c)
			p["hand_r"] = (p["hand_r"] as Vector3).lerp(Vector3(-0.03, -0.05, 0.2), c)
		"fiddle":
			_turn(p, "hand_l", Vector3(0.015 * sin(t * 5.0), 0.01 * sin(t * 7.0), 0))
			if not busy_r:
				_turn(p, "hand_r", Vector3(0.015 * sin(t * 6.0 + 1.0), 0.015 * sin(t * 4.0), 0.01 * sin(t * 5.0)))


# ---------------- notes ----------------
## Puts the notes of assets/data/acting.json on a tale read from `file` (its name without .json), once.
## The notes: {file: {"people.oswin.topics.1.lines": [note for line 0, note for line 1, ...]}}, and
## "people.x.topics.1.choose.0": "deed" for what the player does when that answer is not spoken.
static func mark(tale: Dictionary, file: String) -> void:
	if _notes.is_empty():
		_notes = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/acting.json"))
	for path in _notes.get(file, {}):
		var note = _notes[file][path]
		var at = _find(tale, path)
		if note is String and at is Dictionary:
			at["act"] = note
		elif note is Array and at is Array:
			for i in mini(note.size(), at.size()):
				if note[i] != "" and at[i] is Array and at[i].size() == 2:
					at[i].append(note[i])


static func _find(o, path: String):
	for k in path.split("."):
		if o is Array and k.is_valid_int() and int(k) < o.size():
			o = o[int(k)]
		elif o is Dictionary and o.has(k):
			o = o[k]
		else:
			return null
	return o


## The note of a line taken apart: who -> mood. The one who speaks is "".
static func read(l: Array) -> Dictionary:
	var out := {}
	if l.size() > 2:
		for w in String(l[2]).split(" ", false):
			var i := w.find(":")
			out[w.substr(0, i) if i > 0 else ""] = w.substr(i + 1)
	return out


## A mood for words nobody has made a note on.
static func guess(text: String) -> String:
	var s := " " + text.to_lower().replace("\"", "").replace("’", "'").replace(",", " ").replace(".", " . ").replace("!", " !").replace("?", " ?") + " "
	var has := func(ws: String) -> bool: return Array(ws.split("|")).any(func(x): return s.contains(" " + x + " "))
	var starts := func(ws: String) -> bool: return Array(ws.split("|")).any(func(x): return s.begins_with(" " + x + " "))
	if has.call("sorry|forgive"):
		return "heart"
	if has.call("please|i beg"):
		return "plead"
	if starts.call("no|never|don't|stop|can't"):
		return "stop" if s.contains("!") else "no"
	if has.call("dead|died|buried|grave|graves|killed|funeral|drowned"):
		return "down"
	if has.call("joking|joke|laugh|laughed|funny"):
		return "laugh"
	if has.call("handsome|pretty|beautiful|kiss|your eyes|charming"):
		return "flirty"
	if has.call("i'm not afraid|i'll stand|i'll protect|i'll go|let me try|i'll take the watch|i'll find|i'll get you out"):
		return "brave"
	if has.call("spoons|sure you|clever|nice try|do i look"):
		return "smirk"
	if has.call("kill|fight|burn|hate|liar"):
		return "fist"
	if starts.call("yes|right|good|fine|all right|of course|understood|agreed|thank you|thanks|suits me"):
		return "smile" if s.contains("!") or s.contains("thank") else "nod"
	if has.call("i don't know|maybe|perhaps|i suppose|who knows|doesn't matter|it's nothing|well"):
		return "shrug"
	if has.call("remember|i think|i thought|i wonder|used to"):
		return "think"
	if has.call("over there|out there|up there|up north|down there|behind"):
		return "there"
	if has.call("two|three|four|five|six|seven|eight|nine|ten|forty|sixty|how many"):
		return "count"
	if s.contains(" ?"):
		return "tilt" if s.length() < 60 else "open"
	if s.contains(" !"):
		return "open"
	return ["explain", "calm", "explain", "tilt", "calm", "lean"][absi(text.hash()) % 6]


## What the body does for an answer that is not spoken: "[Eat it.]", "Hammer it in for him."
## "" when there is nothing to see (leaving, waiting).
static func deed(say: String) -> String:
	var s := say.to_lower().trim_prefix("[")
	for o in [["say nothing", "silent"], ["to your ear", "ear"], ["your ear", "listen"], ["eat from", "sup"], ["put it back", "reach"], ["put the bowl", "putback"], ["give it back", "give"], ["hold out", "offer"], ["blade", "blade"], ["weapon", "blade"],
			["eat", "eat"], ["drink", "sup"], ["knock", "knock"], ["hum", "hum"], ["cloak", "cloak"], ["hammer", "hammer"], ["pull", "pull"], ["sit ", "sit"], ["tip ", "pull"], ["look through", "peek"],
			["reach", "crouch"], ["grab", "reach"], ["take", "take"], ["pay", "give"], ["give", "give"], ["tell", "explain"]]:
		if s.contains(o[0]):
			return o[1]
	return ""
