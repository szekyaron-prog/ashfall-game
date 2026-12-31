class_name PoseLayer
extends SkeletonModifier3D
## Procedural acting on top of the baked animations: body placement, spine and head turns,
## two-bone IK for hands and feet, trembling and finger curl. Poses are dictionaries that
## blend into each other, so an actor can kneel, choke, crawl or collapse without new clips.
##
## Units are metres on a 1.8 m human (scaled to each body). Model space: +Y up, +Z forward, +X left.
## Hands are given in the chest's own frame, feet in model space.

const P := "mixamorig_"
const BASE := {
	"body": 0.0, "hips": Vector3(0, 1.0, 0), "rot": Vector3.ZERO,
	"spine": Vector3.ZERO, "head": Vector3.ZERO,
	"arm_l": 0.0, "arm_r": 0.0, "hand_l": Vector3(0.25, -0.35, 0.1), "hand_r": Vector3(-0.25, -0.35, 0.1),
	"elbow_l": Vector3(0.7, -0.7, -0.5), "elbow_r": Vector3(-0.7, -0.7, -0.5),
	"leg_l": 0.0, "leg_r": 0.0, "foot_l": Vector3(0.12, 0.09, 0), "foot_r": Vector3(-0.12, 0.09, 0),
	"knee_l": Vector3(0.15, 0, 1), "knee_r": Vector3(-0.15, 0, 1), "toe": 0.0,
	"curl": 0.0, "shake": 0.0,
	# which way the fingers point and the palm faces (chest frame); left alone while they are zero
	"point_l": Vector3.ZERO, "point_r": Vector3.ZERO, "palm_l": Vector3.ZERO, "palm_r": Vector3.ZERO,
	# a weapon in the right hand, held by its handle: where the right hand closes on it (chest frame),
	# which way its tip points, how far up the handle the left hand sits, and, for a weapon stood on
	# the deck, the length from hand to tip
	"tool": 0.0, "grip": Vector3(-0.1, -0.2, 0.3), "haft": Vector3(0, 1, 0), "two": 0.0, "reach": 0.26, "plant": 0.0,
	# what a hand carries while its arm does what the clip says: only the wrist turns, so that it points this way (model space)
	"carry_l": 0.0, "carry_r": 0.0, "tip_l": Vector3(0, -0.4, 0.9), "tip_r": Vector3(0, -0.4, 0.9),
}
## The handle of every weapon model as it lies in the right hand (the left hand is its mirror).
const HAFT_AT := Vector3(0.012, 0.082, 0.0)
const HAFT_DIR := Vector3(0.448, 0.135, 0.884)
const POSES := {
	"stand": {},
	"kneel": {"body": 1.0, "hips": Vector3(0, 0.5, -0.06), "leg_l": 1.0, "leg_r": 1.0, "foot_l": Vector3(0.14, 0.09, -0.46),
		"foot_r": Vector3(-0.14, 0.09, -0.46), "toe": 60.0, "arm_l": 1.0, "arm_r": 1.0, "hand_l": Vector3(0.17, -0.42, 0.24), "hand_r": Vector3(-0.17, -0.42, 0.24)},
	"kneel_bound": {"body": 1.0, "hips": Vector3(0, 0.42, -0.14), "spine": Vector3(26, 0, 0), "head": Vector3(12, 0, 0), "leg_l": 1.0, "leg_r": 1.0,
		"foot_l": Vector3(0.16, 0.09, -0.46), "foot_r": Vector3(-0.16, 0.09, -0.46), "toe": 60.0, "arm_l": 1.0, "arm_r": 1.0,
		"hand_l": Vector3(0.06, -0.36, -0.2), "hand_r": Vector3(-0.06, -0.36, -0.2), "elbow_l": Vector3(1, -0.2, -0.6), "elbow_r": Vector3(-1, -0.2, -0.6), "curl": 0.7},
	"choke": {"body": 0.7, "hips": Vector3(0, 0.95, -0.03), "spine": Vector3(-14, 0, 0), "head": Vector3(-26, 0, 0), "arm_l": 1.0, "arm_r": 1.0,
		"hand_l": Vector3(0.07, 0.12, 0.13), "hand_r": Vector3(-0.07, 0.15, 0.13), "elbow_l": Vector3(1, -0.4, 0.3), "elbow_r": Vector3(-1, -0.4, 0.3),
		"leg_l": 1.0, "leg_r": 1.0, "foot_l": Vector3(0.2, 0.09, 0.12), "foot_r": Vector3(-0.19, 0.09, -0.16), "curl": 1.0, "shake": 0.8},
	"choke_kneel": {"body": 1.0, "hips": Vector3(0, 0.49, -0.1), "spine": Vector3(20, 0, 8), "head": Vector3(-30, 14, 0), "arm_l": 1.0, "arm_r": 1.0,
		"hand_l": Vector3(0.07, 0.12, 0.13), "hand_r": Vector3(-0.07, 0.15, 0.13), "elbow_l": Vector3(1, -0.4, 0.3), "elbow_r": Vector3(-1, -0.4, 0.3),
		"leg_l": 1.0, "leg_r": 1.0, "foot_l": Vector3(0.17, 0.09, -0.46), "foot_r": Vector3(-0.17, 0.09, -0.46), "toe": 60.0, "curl": 1.0, "shake": 1.0},
	"dead_side": {"body": 1.0, "hips": Vector3(0, 0.2, 0), "rot": Vector3(0, 0, -86), "spine": Vector3(22, 0, 0), "head": Vector3(-12, 0, -14), "arm_l": 1.0, "arm_r": 1.0,
		"hand_l": Vector3(0.05, 0.02, 0.36), "hand_r": Vector3(-0.1, 0.3, 0.38), "leg_l": 1.0, "leg_r": 1.0, "foot_l": Vector3(-0.7, 0.2, 0.06), "foot_r": Vector3(-0.62, 0.09, -0.26), "curl": 0.4},
	"dead_sit": {"body": 1.0, "hips": Vector3(0, 0.12, 0), "rot": Vector3(-14, 0, 5), "spine": Vector3(12, 0, 6), "head": Vector3(34, 0, 12), "arm_l": 1.0, "arm_r": 1.0,
		"hand_l": Vector3(0.24, -0.42, 0.2), "hand_r": Vector3(-0.3, -0.44, 0.1), "elbow_l": Vector3(1, -0.3, -0.3), "elbow_r": Vector3(-1, -0.3, -0.3),
		"leg_l": 1.0, "leg_r": 1.0, "foot_l": Vector3(0.24, 0.1, 0.8), "foot_r": Vector3(-0.2, 0.09, 0.5), "knee_l": Vector3(0.4, 1, 0.2), "knee_r": Vector3(-0.4, 1, 0.3), "curl": 0.45},
	"supine": {"body": 1.0, "hips": Vector3(0, 0.13, 0), "rot": Vector3(-88, 0, 0), "head": Vector3(6, 22, 0), "arm_l": 1.0, "arm_r": 1.0,
		"hand_l": Vector3(0.52, -0.12, -0.03), "hand_r": Vector3(-0.45, 0.2, -0.03), "elbow_l": Vector3(0.6, -1, 0), "elbow_r": Vector3(-0.6, -1, 0),
		"leg_l": 1.0, "leg_r": 1.0, "foot_l": Vector3(0.2, 0.1, 0.84), "foot_r": Vector3(-0.22, 0.1, 0.74), "knee_l": Vector3(0.4, 1, 0), "knee_r": Vector3(-0.5, 1, 0), "curl": 0.4},
	"prone": {"body": 1.0, "hips": Vector3(0, 0.14, 0), "rot": Vector3(88, 0, 0), "head": Vector3(-14, 38, 0), "arm_l": 1.0, "arm_r": 1.0,
		"hand_l": Vector3(0.36, 0.3, 0.07), "hand_r": Vector3(-0.42, -0.1, 0.07), "elbow_l": Vector3(1, -0.3, 0.1), "elbow_r": Vector3(-1, -0.2, 0.1),
		"leg_l": 1.0, "leg_r": 1.0, "foot_l": Vector3(0.17, 0.1, -0.86), "foot_r": Vector3(-0.24, 0.1, -0.76), "knee_l": Vector3(0.5, -1, 0), "knee_r": Vector3(-0.8, -0.6, 0), "toe": 70.0, "curl": 0.5},
	"push_up": {"body": 1.0, "hips": Vector3(0, 0.27, -0.04), "rot": Vector3(66, 0, 0), "spine": Vector3(-12, 0, 0), "head": Vector3(-14, 0, 0), "arm_l": 1.0, "arm_r": 1.0,
		"hand_l": Vector3(0.24, 0.02, 0.44), "hand_r": Vector3(-0.24, 0.02, 0.44), "elbow_l": Vector3(1, -0.6, 0), "elbow_r": Vector3(-1, -0.6, 0),
		"leg_l": 1.0, "leg_r": 1.0, "foot_l": Vector3(0.17, 0.1, -0.72), "foot_r": Vector3(-0.2, 0.1, -0.76), "knee_l": Vector3(0.2, -1, 0.3), "knee_r": Vector3(-0.2, -1, 0.3), "toe": 60.0, "shake": 0.5},
	"all_fours": {"body": 1.0, "hips": Vector3(0, 0.52, -0.16), "rot": Vector3(74, 0, 0), "head": Vector3(6, 0, 0), "arm_l": 1.0, "arm_r": 1.0,
		"hand_l": Vector3(0.2, 0.05, 0.52), "hand_r": Vector3(-0.2, 0.05, 0.52), "elbow_l": Vector3(1, -0.6, 0), "elbow_r": Vector3(-1, -0.6, 0),
		"leg_l": 1.0, "leg_r": 1.0, "foot_l": Vector3(0.15, 0.09, -0.58), "foot_r": Vector3(-0.15, 0.09, -0.58), "toe": 60.0, "shake": 0.35},
	"half_kneel": {"body": 1.0, "hips": Vector3(0, 0.5, -0.05), "spine": Vector3(20, 0, 0), "head": Vector3(8, 0, 0), "leg_l": 1.0, "leg_r": 1.0,
		"foot_l": Vector3(0.14, 0.09, 0.32), "foot_r": Vector3(-0.14, 0.09, -0.48), "arm_l": 1.0, "arm_r": 1.0, "hand_l": Vector3(0.15, -0.26, 0.36), "hand_r": Vector3(-0.24, -0.4, 0.14), "shake": 0.3},
	"weary": {"spine": Vector3(8, 0, 0), "head": Vector3(13, 0, 0), "arm_l": 1.0, "arm_r": 1.0,
		"hand_l": Vector3(0.095, -0.36, 0.185), "hand_r": Vector3(-0.085, -0.34, 0.215), "elbow_l": Vector3(1, -0.3, -0.7), "elbow_r": Vector3(-1, -0.3, -0.7), "curl": 0.25,
		"point_l": Vector3(-0.85, -0.5, 0.1), "palm_l": Vector3(0, 0.1, -1), "point_r": Vector3(0.85, -0.5, 0.1), "palm_r": Vector3(0, 0.1, -1)},
	"shade_eyes": {"spine": Vector3(-4, 0, 0), "head": Vector3(-6, 0, 0), "arm_r": 1.0, "hand_r": Vector3(-0.08, 0.36, 0.17), "elbow_r": Vector3(-1, -0.1, 0.4)},
	"jeer": {"arm_r": 1.0, "hand_r": Vector3(-0.3, 0.55, 0.12), "elbow_r": Vector3(-1, 0, 0.2), "head": Vector3(-8, 0, 0), "curl": 1.0},
	"jeer_two": {"arm_l": 1.0, "arm_r": 1.0, "hand_l": Vector3(0.3, 0.5, 0.14), "hand_r": Vector3(-0.3, 0.55, 0.14), "elbow_l": Vector3(1, 0, 0.2), "elbow_r": Vector3(-1, 0, 0.2), "curl": 1.0, "head": Vector3(-8, 0, 0)},
	"arms_crossed": {"arm_l": 1.0, "arm_r": 1.0, "hand_l": Vector3(-0.03, -0.13, 0.2), "hand_r": Vector3(0.03, -0.09, 0.25), "elbow_l": Vector3(0.8, -1, 0.0), "elbow_r": Vector3(-0.8, -1, 0.0), "curl": 0.3,
		"point_l": Vector3(-0.95, 0.1, -0.25), "palm_l": Vector3(-0.2, 0, -1), "point_r": Vector3(0.9, 0.3, -0.3), "palm_r": Vector3(0.3, 0, -1)},
	"proud": {"spine": Vector3(-3, 0, 0), "head": Vector3(4, 0, 0), "arm_l": 1.0, "arm_r": 1.0, "hand_l": Vector3(0.08, -0.33, -0.2), "hand_r": Vector3(-0.07, -0.31, -0.225), "elbow_l": Vector3(1, -0.2, -0.5), "elbow_r": Vector3(-1, -0.2, -0.5), "curl": 0.35,
		"point_l": Vector3(-0.9, -0.4, 0.0), "palm_l": Vector3(0, 0, -1), "point_r": Vector3(0.9, -0.4, 0.0), "palm_r": Vector3(0, 0, -1)},
	"point": {"arm_r": 1.0, "hand_r": Vector3(-0.12, 0.02, 0.62), "elbow_r": Vector3(-0.8, -0.8, 0), "spine": Vector3(6, 8, 0), "curl": 0.6},
	"oratory": {"arm_l": 1.0, "arm_r": 1.0, "hand_l": Vector3(0.42, 0.06, 0.34), "hand_r": Vector3(-0.42, 0.06, 0.34), "elbow_l": Vector3(0.9, -0.8, 0), "elbow_r": Vector3(-0.9, -0.8, 0), "head": Vector3(-6, 0, 0)},
	# the executioner: axe stood on its head, across the chest, over the head, and down
	"axe_rest": {"body": 0.8, "hips": Vector3(0, 0.98, -0.02), "spine": Vector3(8, 0, 0), "head": Vector3(6, 0, 0), "leg_l": 1.0, "leg_r": 1.0, "foot_l": Vector3(0.23, 0.09, 0.02), "foot_r": Vector3(-0.23, 0.09, 0.0),
		"tool": 1.0, "grip": Vector3(-0.01, -0.36, 0.33), "haft": Vector3(0.0, -1.0, 0.1), "two": 1.0, "reach": -0.085, "plant": 0.85, "elbow_l": Vector3(1, -0.5, -0.1), "elbow_r": Vector3(-1, -0.5, -0.1)},
	"axe_ready": {"body": 0.8, "hips": Vector3(0, 0.97, -0.02), "head": Vector3(10, 0, 0), "leg_l": 1.0, "leg_r": 1.0, "foot_l": Vector3(0.24, 0.09, 0.1), "foot_r": Vector3(-0.22, 0.09, -0.1),
		"tool": 1.0, "grip": Vector3(-0.17, -0.27, 0.24), "haft": Vector3(0.62, 0.76, 0.2), "two": 1.0, "reach": 0.34, "elbow_l": Vector3(1, -0.7, 0), "elbow_r": Vector3(-1, -0.6, -0.2)},
	"axe_raise": {"body": 0.8, "hips": Vector3(0, 0.98, -0.02), "spine": Vector3(-12, 0, 0), "head": Vector3(24, 0, 0), "leg_l": 1.0, "leg_r": 1.0, "foot_l": Vector3(0.24, 0.09, 0.14), "foot_r": Vector3(-0.24, 0.09, -0.14),
		"tool": 1.0, "grip": Vector3(-0.05, 0.43, 0.17), "haft": Vector3(0.12, 0.84, -0.5), "two": 1.0, "reach": 0.2, "elbow_l": Vector3(1, 0.1, 0.5), "elbow_r": Vector3(-1, 0.1, 0.5)},
	"axe_down": {"body": 0.9, "hips": Vector3(0, 0.84, -0.1), "spine": Vector3(40, 0, 0), "head": Vector3(-6, 0, 0), "leg_l": 1.0, "leg_r": 1.0, "foot_l": Vector3(0.26, 0.09, 0.2), "foot_r": Vector3(-0.24, 0.09, -0.2),
		"tool": 1.0, "grip": Vector3(-0.04, -0.12, 0.44), "haft": Vector3(0.05, 0.25, 1.0), "two": 1.0, "reach": 0.22},
	# armed men waiting
	"sword_plant": {"spine": Vector3(3, 0, 0), "head": Vector3(8, 0, 0), "body": 0.7, "hips": Vector3(0, 0.99, 0), "leg_l": 1.0, "leg_r": 1.0, "foot_l": Vector3(0.2, 0.09, 0.03), "foot_r": Vector3(-0.2, 0.09, 0.0),
		"tool": 1.0, "grip": Vector3(-0.01, -0.34, 0.3), "haft": Vector3(0, -1.0, 0.06), "two": 1.0, "reach": -0.08, "plant": 0.9, "elbow_l": Vector3(1, -0.5, -0.1), "elbow_r": Vector3(-1, -0.5, -0.1)},
	"sword_shoulder": {"body": 0.7, "hips": Vector3(0.05, 0.98, 0), "rot": Vector3(0, 0, -4), "spine": Vector3(0, 0, 6), "head": Vector3(4, 6, -4), "leg_l": 1.0, "leg_r": 1.0, "foot_l": Vector3(0.12, 0.09, 0.0), "foot_r": Vector3(-0.24, 0.09, 0.12),
		"tool": 1.0, "grip": Vector3(-0.23, -0.12, 0.24), "haft": Vector3(-0.02, 0.8, -0.6), "arm_l": 1.0, "hand_l": Vector3(0.25, -0.33, 0.04), "elbow_l": Vector3(1, -0.1, -0.5), "elbow_r": Vector3(-1, -0.7, -0.2)},
	"sword_low": {"spine": Vector3(6, 0, 0), "head": Vector3(8, 0, 0), "tool": 1.0, "grip": Vector3(-0.2, -0.24, 0.32), "haft": Vector3(0.12, -0.28, 1.0), "elbow_r": Vector3(-1, -0.7, -0.4)},
	# a long staff stood beside one, and swung up to be looked at
	"staff": {"spine": Vector3(5, 0, 0), "head": Vector3(6, 0, 0), "tool": 1.0, "grip": Vector3(-0.34, 0.0, 0.26), "haft": Vector3(-0.05, 1.0, 0.04), "elbow_r": Vector3(-1, -0.7, -0.2)},
	# hands through the bars; arms round oneself; down on the floor with the face hidden
	"bars": {"spine": Vector3(10, 0, 0), "head": Vector3(-8, 0, 0), "arm_l": 1.0, "arm_r": 1.0, "hand_l": Vector3(0.14, 0.06, 0.34), "hand_r": Vector3(-0.15, 0.02, 0.34), "elbow_l": Vector3(1, -0.9, 0), "elbow_r": Vector3(-1, -0.9, 0), "curl": 0.9},
	"beg": {"spine": Vector3(14, 0, 0), "head": Vector3(-12, 0, 0), "arm_l": 1.0, "arm_r": 1.0, "hand_l": Vector3(0.14, 0.06, 0.34), "hand_r": Vector3(-0.1, -0.06, 0.6), "elbow_l": Vector3(1, -0.9, 0), "elbow_r": Vector3(-0.8, -1, 0), "curl": 0.35},
	"huddle": {"spine": Vector3(17, 0, 0), "head": Vector3(8, 0, 0), "arm_l": 1.0, "arm_r": 1.0, "hand_l": Vector3(-0.1, -0.02, 0.2), "hand_r": Vector3(0.1, -0.07, 0.235), "elbow_l": Vector3(0.7, -1, 0.1), "elbow_r": Vector3(-0.7, -1, 0.1), "curl": 0.6, "shake": 0.35,
		"point_l": Vector3(-0.9, 0.3, -0.2), "palm_l": Vector3(0, 0, -1), "point_r": Vector3(0.9, 0.3, -0.2), "palm_r": Vector3(0, 0, -1)},
	"bow_down": {"body": 1.0, "hips": Vector3(0, 0.36, -0.22), "rot": Vector3(58, 0, 0), "spine": Vector3(32, 0, 0), "head": Vector3(18, 0, 0), "arm_l": 1.0, "arm_r": 1.0, "hand_l": Vector3(0.24, 0.42, 0.2), "hand_r": Vector3(-0.24, 0.42, 0.2), "elbow_l": Vector3(1, 0, -0.4), "elbow_r": Vector3(-1, 0, -0.4),
		"leg_l": 1.0, "leg_r": 1.0, "foot_l": Vector3(0.15, 0.09, -0.52), "foot_r": Vector3(-0.15, 0.09, -0.52), "toe": 60.0, "curl": 0.1},
	# sailors at their places: sat on a crate, hung in the shrouds, on the end of a rope, with the lamp
	"sit": {"body": 1.0, "hips": Vector3(0, 0.64, 0), "spine": Vector3(30, 0, 0), "head": Vector3(-16, 0, 0), "leg_l": 1.0, "leg_r": 1.0, "foot_l": Vector3(0.2, 0.09, 0.4), "foot_r": Vector3(-0.17, 0.09, 0.52),
		"knee_l": Vector3(0.3, 0.3, 1), "knee_r": Vector3(-0.25, 0.3, 1), "arm_l": 1.0, "arm_r": 1.0, "hand_l": Vector3(0.04, -0.27, 0.36), "hand_r": Vector3(-0.05, -0.3, 0.34), "elbow_l": Vector3(1, -0.7, 0), "elbow_r": Vector3(-1, -0.7, 0), "curl": 0.6},
	"sit_shout": {"body": 1.0, "hips": Vector3(0, 0.64, 0), "spine": Vector3(16, 0, 0), "head": Vector3(-12, 0, 0), "leg_l": 1.0, "leg_r": 1.0, "foot_l": Vector3(0.2, 0.09, 0.4), "foot_r": Vector3(-0.17, 0.09, 0.52),
		"knee_l": Vector3(0.3, 0.3, 1), "knee_r": Vector3(-0.25, 0.3, 1), "arm_l": 1.0, "arm_r": 1.0, "hand_l": Vector3(0.18, -0.34, 0.3), "hand_r": Vector3(-0.3, 0.5, 0.16), "elbow_l": Vector3(1, -0.7, 0), "elbow_r": Vector3(-1, 0, 0.2), "curl": 0.9},
	"shroud": {"body": 1.0, "hips": Vector3(0.02, 0.92, 0.06), "rot": Vector3(9, 0, 5), "spine": Vector3(10, 0, 0), "head": Vector3(8, 0, 0), "leg_l": 1.0, "leg_r": 1.0, "foot_l": Vector3(0.18, 0.09, 0.02), "foot_r": Vector3(-0.12, 0.36, -0.02),
		"knee_r": Vector3(-0.5, 0.2, 1), "arm_l": 1.0, "arm_r": 1.0, "hand_l": Vector3(0.27, 0.42, -0.1), "hand_r": Vector3(-0.16, -0.3, 0.26), "elbow_l": Vector3(1, -0.1, 0.2), "elbow_r": Vector3(-1, -0.7, 0), "curl": 0.9},
	"shroud_shout": {"body": 1.0, "hips": Vector3(0.02, 0.92, 0.1), "rot": Vector3(13, 0, 5), "spine": Vector3(10, 0, 0), "head": Vector3(4, 0, 0), "leg_l": 1.0, "leg_r": 1.0, "foot_l": Vector3(0.18, 0.09, 0.02), "foot_r": Vector3(-0.12, 0.36, -0.02),
		"knee_r": Vector3(-0.5, 0.2, 1), "arm_l": 1.0, "arm_r": 1.0, "hand_l": Vector3(0.27, 0.42, -0.13), "hand_r": Vector3(-0.4, 0.5, 0.24), "elbow_l": Vector3(1, -0.1, 0.2), "elbow_r": Vector3(-1, -0.2, 0.0), "curl": 1.0},
	"haul": {"body": 1.0, "hips": Vector3(0, 0.86, -0.14), "rot": Vector3(-13, 0, 0), "spine": Vector3(8, 0, 0), "head": Vector3(8, -16, 0), "leg_l": 1.0, "leg_r": 1.0, "foot_l": Vector3(0.13, 0.09, 0.32), "foot_r": Vector3(-0.17, 0.09, -0.12),
		"arm_l": 1.0, "arm_r": 1.0, "hand_l": Vector3(0.03, 0.3, 0.36), "hand_r": Vector3(-0.03, 0.02, 0.36), "elbow_l": Vector3(1, -0.7, 0), "elbow_r": Vector3(-1, -0.7, 0), "curl": 1.0},
	"lamp_up": {"spine": Vector3(10, 0, 0), "head": Vector3(6, 0, 0), "arm_l": 1.0, "hand_l": Vector3(0.24, 0.26, 0.4), "elbow_l": Vector3(1, -0.6, 0), "arm_r": 1.0, "hand_r": Vector3(-0.17, -0.38, 0.16), "elbow_r": Vector3(-1, -0.4, -0.3), "curl": 0.9},
	"grip": {"spine": Vector3(16, 0, 0), "arm_l": 1.0, "arm_r": 1.0, "hand_l": Vector3(0.12, -0.2, 0.44), "hand_r": Vector3(-0.12, -0.2, 0.44), "curl": 1.0},
	"demon": {"spine": Vector3(-8, 0, 0), "head": Vector3(12, 0, 0), "arm_l": 1.0, "arm_r": 1.0, "hand_l": Vector3(0.58, 0.02, 0.32), "hand_r": Vector3(-0.58, 0.02, 0.32), "elbow_l": Vector3(1, -0.4, -0.4), "elbow_r": Vector3(-1, -0.4, -0.4), "curl": 0.45},
	"demon_clench": {"spine": Vector3(-14, 0, 0), "head": Vector3(8, 0, 0), "arm_l": 1.0, "arm_r": 1.0, "hand_l": Vector3(0.44, 0.34, 0.36), "hand_r": Vector3(-0.44, 0.34, 0.36), "elbow_l": Vector3(1, -0.3, -0.2), "elbow_r": Vector3(-1, -0.3, -0.2), "curl": 1.0},
	"reach_down": {"body": 0.9, "hips": Vector3(0, 0.66, -0.16), "spine": Vector3(44, 0, 0), "head": Vector3(-8, 0, 0), "arm_r": 1.0, "hand_r": Vector3(-0.08, -0.12, 0.52), "leg_l": 1.0, "leg_r": 1.0,
		"foot_l": Vector3(0.15, 0.09, 0.16), "foot_r": Vector3(-0.15, 0.09, -0.24), "curl": 0.6},
	"touch": {"arm_r": 1.0, "hand_r": Vector3(-0.1, 0.02, 0.52), "elbow_r": Vector3(-0.8, -0.8, 0), "spine": Vector3(5, 0, 0)},
	# a cup held before the chest, and at the mouth
	"cup": {"head": Vector3(4, 0, 0), "arm_r": 1.0, "hand_r": Vector3(-0.13, -0.12, 0.27), "elbow_r": Vector3(-0.8, -1, -0.1), "curl": 0.75,
		"point_r": Vector3(0.62, 0.12, 0.78), "palm_r": Vector3(0.75, 0.0, -0.6)},
	"drink": {"head": Vector3(-14, 0, 0), "arm_r": 1.0, "hand_r": Vector3(-0.11, 0.2, 0.225), "elbow_r": Vector3(-1, -0.7, 0.2), "curl": 0.75,
		"point_r": Vector3(0.72, 0.42, 0.5), "palm_r": Vector3(0.45, 0.1, -0.9)},
	# hands held out to a fire
	"warm_hands": {"spine": Vector3(7, 0, 0), "head": Vector3(8, 0, 0), "arm_l": 1.0, "arm_r": 1.0, "hand_l": Vector3(0.11, -0.2, 0.33), "hand_r": Vector3(-0.12, -0.18, 0.31), "elbow_l": Vector3(0.7, -1, -0.2), "elbow_r": Vector3(-0.7, -1, -0.2), "curl": 0.15,
		"point_l": Vector3(-0.1, 0.45, 0.9), "palm_l": Vector3(0, -0.8, 0.5), "point_r": Vector3(0.1, 0.4, 0.9), "palm_r": Vector3(0, -0.8, 0.5)},
	"guard": {"body": 0.7, "hips": Vector3(0, 0.95, -0.02), "spine": Vector3(10, 0, 0), "leg_l": 1.0, "leg_r": 1.0, "foot_l": Vector3(0.17, 0.09, 0.2), "foot_r": Vector3(-0.17, 0.09, -0.2),
		"arm_l": 1.0, "hand_l": Vector3(0.2, -0.06, 0.36), "curl": 0.8},
	"flinch": {"body": 0.7, "hips": Vector3(0, 0.93, -0.1), "spine": Vector3(-16, 14, 0), "head": Vector3(10, 24, 0), "arm_l": 1.0, "hand_l": Vector3(0.12, 0.18, 0.32), "leg_l": 1.0, "leg_r": 1.0,
		"foot_l": Vector3(0.15, 0.09, 0.05), "foot_r": Vector3(-0.17, 0.09, -0.32)},
}

var attend := 0.0         # how far the head is kept forward (HeroModel.attend)
var attend_to := 0.0
var pose := BASE.duplicate()      # what is applied this frame
var _from := BASE.duplicate()
var _to := BASE.duplicate()
var _t := 1.0
var _dur := 1.0
var overlay := Callable()         # func(pose, time): tweaks the blended pose every frame
var clock := 0.0
var k := 1.0                      # body scale against the 1.8 m human
var b := {}
var seed_f := randf() * 50.0
var hand_xf := {}                 # side -> where the hand ended up this frame, in skeleton space
var held := {}                    # first person: side -> {pos, dir, axis, w}, world space


static func make(name_or_dict) -> Dictionary:
	var d := BASE.duplicate()
	d.merge(POSES[name_or_dict] if name_or_dict is String else name_or_dict, true)
	return d


func to(target, time: float = 0.5) -> void:
	_from = pose.duplicate()
	_to = make(target)
	# limbs that were free take the new target at once, so only their weight fades in
	for pair in [["arm_l", ["hand_l", "elbow_l", "point_l", "palm_l"]], ["arm_r", ["hand_r", "elbow_r", "point_r", "palm_r"]], ["leg_l", ["foot_l", "knee_l"]], ["leg_r", ["foot_r", "knee_r"]], ["body", ["hips", "rot"]], ["tool", ["grip", "haft", "reach", "plant"]], ["carry_l", ["tip_l"]], ["carry_r", ["tip_r"]]]:
		if _from[pair[0]] <= 0.01:
			for key in pair[1]:
				_from[key] = _to[key]
		elif _to[pair[0]] <= 0.01:
			for key in pair[1]:
				_to[key] = _from[key]
	_dur = maxf(0.001, time)
	_t = 0.0 if time > 0.0 else 1.0


func busy() -> bool:
	return _t < 1.0


func _bone(n: String) -> int:
	if not b.has(n):
		b[n] = get_skeleton().find_bone(P + n)
	return b[n]


func _process_modification_with_delta(dt: float) -> void:
	var s := get_skeleton()
	if s == null:
		return
	clock += dt
	_t = minf(1.0, _t + dt / _dur)
	var e := _t * _t * (3.0 - 2.0 * _t)
	for key in BASE:
		pose[key] = lerp(_from[key], _to[key], e)
	var p := pose
	if overlay.is_valid():
		p = pose.duplicate()
		overlay.call(p, clock)
	attend = move_toward(attend, attend_to, dt * 1.6)
	if attend > 0.0:
		_level(s, attend * attend * (3.0 - 2.0 * attend) * 0.85)
	if held.is_empty() and p["body"] + p["arm_l"] + p["arm_r"] + p["leg_l"] + p["leg_r"] + p["tool"] + p["carry_l"] + p["carry_r"] < 0.01 and (p["spine"] as Vector3).length() + (p["head"] as Vector3).length() + p["shake"] < 0.01:
		return
	var hips := _bone("Hips")
	if hips < 0:
		return
	k = s.get_bone_global_rest(hips).origin.y / 1.027
	var sh: float = p["shake"]
	var jit := func(q: float) -> float: return sin(clock * 31.0 + q * 7.1 + seed_f) * 0.6 + sin(clock * 47.0 + q * 3.7) * 0.4

	# feet as the clip has them, before the hips move
	var foot0 := {}
	for side in ["Left", "Right"]:
		foot0[side] = s.get_bone_global_pose(_bone(side + "Foot"))

	# hips
	var w: float = p["body"]
	var R := Basis.IDENTITY
	if w > 0.0:
		var rot: Vector3 = p["rot"] * w
		R = Basis.from_euler(Vector3(deg_to_rad(rot.x), deg_to_rad(rot.y), deg_to_rad(rot.z)))
		var g := s.get_bone_global_pose(hips)
		g.basis = R * g.basis
		g.origin = g.origin.lerp((p["hips"] as Vector3) * k, w)
		s.set_bone_global_pose(hips, g)
	# spine and head turn in the body's own frame
	var sp: Vector3 = p["spine"] + Vector3(jit.call(1.0), jit.call(2.0), jit.call(3.0)) * sh * 1.6
	for n in ["Spine", "Spine1", "Spine2"]:
		_turn(s, _bone(n), sp / 3.0, R)
	var chest_i := _bone("Spine2")
	var chest := s.get_bone_global_pose(chest_i)
	var cb := (chest.basis * s.get_bone_global_rest(chest_i).basis.inverse()).orthonormalized()
	var hd: Vector3 = p["head"] + Vector3(jit.call(4.0), jit.call(5.0), jit.call(6.0)) * sh * 3.0
	_turn(s, _bone("Neck"), hd * 0.4, cb)
	_turn(s, _bone("Head"), hd * 0.6, cb)

	for side in ["Left", "Right"]:
		var l: String = "_l" if side == "Left" else "_r"
		var wa: float = p["arm" + l]
		if wa > 0.0:
			var tgt: Vector3 = chest.origin + cb * ((p["hand" + l] as Vector3) * k + Vector3(jit.call(7.0), jit.call(8.0), jit.call(9.0)) * sh * 0.012)
			_ik(s, _bone(side + "Arm"), _bone(side + "ForeArm"), _bone(side + "Hand"), tgt, cb * (p["elbow" + l] as Vector3), wa)
			_palm(s, side, cb * (p["point" + l] as Vector3), cb * (p["palm" + l] as Vector3), wa)
		var wl: float = p["leg" + l]
		var foot := _bone(side + "Foot")
		if wl > 0.0 or w > 0.0:
			# a lowered body keeps its feet where the clip had them unless told otherwise
			var goal: Vector3 = (foot0[side] as Transform3D).origin.lerp((p["foot" + l] as Vector3) * k, wl)
			_ik(s, _bone(side + "UpLeg"), _bone(side + "Leg"), foot, goal, p["knee" + l], 1.0)
			var g := s.get_bone_global_pose(foot)
			if float(p["toe"]) < 1.0 and (p["rot"] as Vector3).length() * w < 30.0:
				g.basis = (foot0[side] as Transform3D).basis
			elif float(p["toe"]) > 0.0:
				g.basis = Basis(R.x.normalized(), deg_to_rad(float(p["toe"]) * wl)) * g.basis
			s.set_bone_global_pose(foot, g)
	for side in held:
		_hold(s, side, cb)
	if p["tool"] > 0.01:
		_wield(s, p, chest.origin, cb)
	for side in ["Left", "Right"]:
		var c: String = "_l" if side == "Left" else "_r"
		if p["carry" + c] > 0.01:
			_carry(s, side, p["tip" + c], p["carry" + c])
	for side in ["Left", "Right"]:
		hand_xf[side] = s.get_bone_global_pose(_bone(side + "Hand"))
	var curl: float = maxf(p["curl"], p["tool"])
	if maxf(curl, maxf(p["carry_l"], p["carry_r"])) > 0.01:
		for side in ["Left", "Right"]:
			var carried: float = p["carry_l" if side == "Left" else "carry_r"]
			if carried > 0.01:
				_grip(s, side, carried)
				continue
			if held.has(side) and (held[side] as Dictionary).has("dir"):
				_grip(s, side, held[side].get("w", 1.0))
				continue
			if p["tool"] > 0.5 and (side == "Right" or p["two"] > 0.5):
				_grip(s, side, 1.0)
				continue
			if p["arm_l" if side == "Left" else "arm_r"] < 0.05 and not held.has(side):
				continue
			for f in ["Index", "Middle", "Ring", "Pinky"]:
				for j in 3:
					var i := _bone("%sHand%s%d" % [side, f, j + 1])
					if i >= 0:
						s.set_bone_pose_rotation(i, s.get_bone_pose_rotation(i) * Quaternion(Vector3.RIGHT, curl * (0.5 if j == 0 else 0.85)))


## Turns a hand so the fingers point along `point` with the palm facing `palm`; the forearm takes
## half of the twist, the way a real one does.
func _palm(s: Skeleton3D, side: String, point: Vector3, palm: Vector3, w: float) -> void:
	w *= clampf(point.length(), 0.0, 1.0) * clampf(palm.length(), 0.0, 1.0)
	if w < 0.01:
		return
	var y := point.normalized()
	var z := palm - y * palm.dot(y)
	if z.length() < 0.05:
		return
	z = z.normalized()
	var goal := Basis(y.cross(z), y, z).get_rotation_quaternion()
	var hd := _bone(side + "Hand")
	var lo := _bone(side + "ForeArm")
	var g := s.get_bone_global_pose(hd)
	var turn := goal * g.basis.get_rotation_quaternion().inverse()
	var axis := (g.origin - s.get_bone_global_pose(lo).origin).normalized()
	var twist := 2.0 * atan2(Vector3(turn.x, turn.y, turn.z).dot(axis), turn.w)
	twist = wrapf(twist, -PI, PI)
	var f := s.get_bone_global_pose(lo)
	f.basis = Basis(axis, twist * 0.5 * w) * f.basis
	s.set_bone_global_pose(lo, f)
	g = s.get_bone_global_pose(hd)
	g.basis = Basis(g.basis.get_rotation_quaternion().slerp(goal, w))
	s.set_bone_global_pose(hd, g)


## Both hands on one handle: the right hand is led to the grip and turned until the weapon points
## along the haft, then the left hand closes on the same line further along.
func _wield(s: Skeleton3D, p: Dictionary, chest: Vector3, cb: Basis) -> void:
	var haft: Vector3 = (cb * (p["haft"] as Vector3)).normalized()
	var at: Vector3 = chest + cb * ((p["grip"] as Vector3) * k)
	var plant: float = p["plant"]
	if plant > 0.01:   # stood on the deck, whatever the body does
		haft = haft.lerp((p["haft"] as Vector3).normalized(), minf(1.0, plant * 1.5)).normalized()
		at.y = lerpf(at.y, plant * -haft.y * clampf(k, 0.72, 1.12) + 0.02, minf(1.0, plant * 1.5))
	_clasp(s, "Right", at, haft, cb * (p["elbow_r"] as Vector3), p["tool"])
	if p["two"] > 0.01:
		_clasp(s, "Left", at + haft * float(p["reach"]), haft, cb * (p["elbow_l"] as Vector3), p["tool"] * p["two"])


## A hand that hangs or swings with something in it: turned at the wrist, half of the twist in the forearm.
func _carry(s: Skeleton3D, side: String, tip: Vector3, w: float) -> void:
	var axis := (HAFT_DIR * (Vector3(1, 1, 1) if side == "Right" else Vector3(-1, 1, 1))).normalized()
	var lx := (Vector3.UP - axis * axis.y).normalized()
	var hd := _bone(side + "Hand")
	var lo := _bone(side + "ForeArm")
	var g := s.get_bone_global_pose(hd)
	var arm := (g.origin - s.get_bone_global_pose(lo).origin).normalized()
	var haft := tip.normalized()
	var x := arm - haft * arm.dot(haft)
	if x.length() < 0.05:
		return
	x = x.normalized()
	var goal := (Basis(x, haft, x.cross(haft)) * Basis(lx, axis, lx.cross(axis)).inverse()).get_rotation_quaternion()
	var turn := goal * g.basis.get_rotation_quaternion().inverse()
	var twist := wrapf(2.0 * atan2(Vector3(turn.x, turn.y, turn.z).dot(arm), turn.w), -PI, PI)
	var f := s.get_bone_global_pose(lo)
	f.basis = Basis(arm, twist * 0.5 * w) * f.basis
	s.set_bone_global_pose(lo, f)
	g = s.get_bone_global_pose(hd)
	g.basis = Basis(g.basis.get_rotation_quaternion().slerp(goal, w))
	s.set_bone_global_pose(hd, g)


func _clasp(s: Skeleton3D, side: String, at: Vector3, haft: Vector3, hint: Vector3, w: float) -> void:
	var m := Vector3(1, 1, 1) if side == "Right" else Vector3(-1, 1, 1)
	var axis := (HAFT_DIR * m).normalized()
	var off := HAFT_AT * m
	var up := _bone(side + "Arm")
	var lo := _bone(side + "ForeArm")
	var hd := _bone(side + "Hand")
	var from := s.get_bone_global_pose(hd)
	var lx := (Vector3.UP - axis * axis.y).normalized()   # along the fingers, square to the handle
	var frame := Basis(lx, axis, lx.cross(axis))
	var b2 := from.basis
	var wrist := at
	for i in 3:
		var arm := (at - s.get_bone_global_pose(lo).origin).normalized()
		var x := arm - haft * arm.dot(haft)
		x = x.normalized() if x.length() > 0.05 else (from.basis.y - haft * from.basis.y.dot(haft)).normalized()
		b2 = Basis(x, haft, x.cross(haft)) * frame.inverse()
		wrist = at - b2 * off
		_ik(s, up, lo, hd, wrist, hint, w)
	var g := s.get_bone_global_pose(hd)
	g.basis = Basis(g.basis.get_rotation_quaternion().slerp(b2.get_rotation_quaternion(), w))
	s.set_bone_global_pose(hd, g)


## Fingers closed around a handle, whatever the clip does with them.
func _grip(s: Skeleton3D, side: String, w: float) -> void:
	for f in ["Index", "Middle", "Ring", "Pinky", "Thumb"]:
		for j in 3:
			var i := _bone("%sHand%s%d" % [side, f, j + 1])
			if i < 0:
				continue
			var rest := s.get_bone_rest(i).basis.get_rotation_quaternion()
			var a: float = [0.25, 0.45, 0.55][j] if f == "Thumb" else [1.05, 1.45, 0.95][j]
			s.set_bone_pose_rotation(i, s.get_bone_pose_rotation(i).slerp(rest * Quaternion(Vector3.RIGHT, a), w))


## Brings a hand to a point in the world and turns it so what it holds points along `dir`.
func _hold(s: Skeleton3D, side: String, cb: Basis) -> void:
	if not held.has(side):
		return
	var h: Dictionary = held[side]
	var inv := s.global_transform.affine_inverse()
	var hint := cb * Vector3(0.75 if side == "Left" else -0.75, -0.9, -0.25)
	_ik(s, _bone(side + "Arm"), _bone(side + "ForeArm"), _bone(side + "Hand"), inv * (h["pos"] as Vector3), hint, h.get("w", 1.0))
	if h.has("dir"):
		var i := _bone(side + "Hand")
		var g := s.get_bone_global_pose(i)
		_aim(s, i, g.basis * (h["axis"] as Vector3), inv.basis * (h["dir"] as Vector3))


## Brings a head that looks aside back over the chest's front, the neck taking its part.
func _level(s: Skeleton3D, w: float) -> void:
	for part in [["Neck", 0.45], ["Head", 1.0]]:
		var h := _bone("Head")
		var i := _bone(part[0])
		if h < 0 or i < 0:
			return
		var see := (s.get_bone_global_pose(h).basis * s.get_bone_global_rest(h).basis.inverse()).z
		var g := s.get_bone_global_pose(i)
		g.basis = Basis(Vector3.UP, -atan2(see.x, see.z) * w * float(part[1])) * g.basis
		s.set_bone_global_pose(i, g)


static func _turn(s: Skeleton3D, i: int, deg: Vector3, frame: Basis) -> void:
	if i < 0 or deg.length_squared() < 0.0001:
		return
	var g := s.get_bone_global_pose(i)
	g.basis = frame * Basis.from_euler(Vector3(deg_to_rad(deg.x), deg_to_rad(deg.y), deg_to_rad(deg.z))) * frame.inverse() * g.basis
	s.set_bone_global_pose(i, g)


static func _aim(s: Skeleton3D, i: int, from: Vector3, to_dir: Vector3) -> void:
	if from.length_squared() < 1e-8 or to_dir.length_squared() < 1e-8:
		return
	var g := s.get_bone_global_pose(i)
	g.basis = Basis(Quaternion(from.normalized(), to_dir.normalized())) * g.basis
	s.set_bone_global_pose(i, g)


## Two-bone IK: bends a -> m -> e so that e reaches the target, the joint pointing along the hint.
static func _ik(s: Skeleton3D, a: int, m: int, e: int, target: Vector3, hint: Vector3, w: float) -> void:
	if a < 0 or m < 0 or e < 0:
		return
	var pa := s.get_bone_global_pose(a).origin
	var pm := s.get_bone_global_pose(m).origin
	var pe := s.get_bone_global_pose(e).origin
	var l1 := pa.distance_to(pm)
	var l2 := pm.distance_to(pe)
	var goal := pe.lerp(target, w)
	var d := goal - pa
	var dist := clampf(d.length(), absf(l1 - l2) + 0.02, l1 + l2 - 0.004)
	var dir := d.normalized()
	var h := (pm - pa - dir * (pm - pa).dot(dir)).normalized().lerp(hint.normalized(), w)
	h = h - dir * h.dot(dir)
	if h.length() < 0.001:
		h = Vector3.FORWARD
	h = h.normalized()
	var x := (l1 * l1 - l2 * l2 + dist * dist) / (2.0 * dist)
	var y := sqrt(maxf(0.0, l1 * l1 - x * x))
	_aim(s, a, pm - pa, dir * x + h * y)
	pm = s.get_bone_global_pose(m).origin
	pe = s.get_bone_global_pose(e).origin
	_aim(s, m, pe - pm, pa + dir * dist - pm)
