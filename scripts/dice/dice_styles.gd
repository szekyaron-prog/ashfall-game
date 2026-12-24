class_name DiceStyles
## The dice the player can choose from. Hope and Fear are picked separately and saved with
## the options. New styles go at the end: the options remember a style by its place here.
## surf = [roughness, metal]. Reliefs come from tools/dice/bake_dice.py.

const ALL := [
	{"name": "Harvest", "note": "Yellow enamel over black. They used these to settle who got the good field.", "relief": "filigree",
		"body": "0c0a08", "body_surf": [0.42, 0.0], "ink": "e0a516", "ink_surf": [0.36, 0.0], "num": "f0b92a", "num_surf": [0.32, 0.0], "wear": 0.55},
	{"name": "Nightshade", "note": "Violet enamel in a ring of briars. Do not lick your fingers.", "relief": "thorns",
		"body": "0b070f", "body_surf": [0.38, 0.0], "ink": "7a2fa8", "ink_surf": [0.34, 0.0], "num": "c58af0", "num_surf": [0.32, 0.0], "wear": 0.45},
	{"name": "Butcher's Red", "note": "Red enamel over black. The red was there before the paint.", "relief": "filigree",
		"body": "0d0707", "body_surf": [0.42, 0.0], "ink": "c01a1c", "ink_surf": [0.34, 0.0], "num": "e02a26", "num_surf": [0.32, 0.0], "wear": 0.55},
	{"name": "Bog Green", "note": "Green enamel over black. Found in a peat cutter's pocket, with the peat cutter.", "relief": "filigree",
		"body": "080b07", "body_surf": [0.42, 0.0], "ink": "3f9c25", "ink_surf": [0.36, 0.0], "num": "62c23c", "num_surf": [0.34, 0.0], "wear": 0.55},
	{"name": "Drowned Blue", "note": "Blue enamel over black. A sailor's pair, and he was winning.", "relief": "filigree",
		"body": "07090e", "body_surf": [0.40, 0.0], "ink": "1c62c4", "ink_surf": [0.34, 0.0], "num": "3f8cf0", "num_surf": [0.32, 0.0], "wear": 0.55},
	{"name": "Chapel White", "note": "White enamel over black. Priests do not gamble. These are for counting.", "relief": "filigree",
		"body": "0a0a0b", "body_surf": [0.40, 0.0], "ink": "dcd8cc", "ink_surf": [0.40, 0.0], "num": "f0ece0", "num_surf": [0.36, 0.0], "wear": 0.6},
	{"name": "Old Bone", "note": "Carved bone, stained in the cuts. Better not to ask whose.", "relief": "runes",
		"body": "c2ae86", "body_surf": [0.58, 0.0], "veins": "8a6d43", "swirl": 0.55, "ink": "2a170c", "ink_surf": [0.75, 0.0], "num": "1e0f08", "num_surf": [0.7, 0.0], "wear": 0.5},
	{"name": "Reeve's Gold", "note": "Solid gold, blackened in the grooves. Heavier than luck should be.", "relief": "thorns",
		"body": "8a5a1e", "body_surf": [0.42, 1.0], "ink": "e8ac48", "ink_surf": [0.24, 1.0], "num": "ffd27a", "num_surf": [0.2, 1.0], "wear": 0.35},
	{"name": "Gaol Iron", "note": "Cast from a pair of manacles. Steel numbers, rust in the corners.", "relief": "runes",
		"body": "2b2625", "body_surf": [0.62, 0.85], "veins": "5a2a14", "swirl": 0.6, "ink": "a8a9ad", "ink_surf": [0.32, 1.0], "num": "e4e6ea", "num_surf": [0.26, 1.0], "wear": 0.7},
	{"name": "Blood Garnet", "note": "Cut from one dark red stone. Something in it moves when you look away.", "relief": "plain",
		"body": "2c0206", "body_surf": [0.08, 0.0], "veins": "960a14", "swirl": 0.25, "glass": 1.0, "ink": "e0a850", "ink_surf": [0.25, 1.0], "num": "ffd68a", "num_surf": [0.22, 1.0], "wear": 0.1},
	{"name": "Black Glass", "note": "Volcanic glass with gold laid into the numbers. The edges still cut.", "relief": "thorns",
		"body": "050506", "body_surf": [0.07, 0.0], "veins": "3a2c55", "swirl": 0.2, "glass": 0.45, "ink": "8d6426", "ink_surf": [0.3, 1.0], "num": "ffcf74", "num_surf": [0.2, 1.0], "wear": 0.1},
	{"name": "Drowned Star", "note": "Deep blue crystal and silver. It fell in the lake and came back colder.", "relief": "plain",
		"body": "03101f", "body_surf": [0.08, 0.0], "veins": "15589c", "swirl": 0.25, "glass": 1.0, "ink": "c4ccd6", "ink_surf": [0.24, 1.0], "num": "f0f6ff", "num_surf": [0.2, 1.0], "wear": 0.1},
]
const NUM_RADIUS := {"filigree": 0.43, "thorns": 0.47, "runes": 0.47, "plain": 0.62}
const HOPE_GLOW := Color(1.0, 0.66, 0.22)
const FEAR_GLOW := Color(0.68, 0.26, 1.0)


static func chosen(fear: bool) -> int:
	return clampi(int(Game.settings.get("diceFear" if fear else "diceHope", 0)), 0, ALL.size() - 1)


static func choose(fear: bool, i: int) -> void:
	Game.settings["diceFear" if fear else "diceHope"] = i
	Game.write_store()


static func material(i: int, glow: Color = HOPE_GLOW) -> ShaderMaterial:
	var s: Dictionary = ALL[i]
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/dice.gdshader")
	m.set_shader_parameter("relief", load("res://assets/dice/relief_%s.png" % s["relief"]))
	m.set_shader_parameter("num_radius", NUM_RADIUS[s["relief"]])
	for k in ["body", "ink", "num"]:
		m.set_shader_parameter(k, Color(s[k]))
		m.set_shader_parameter(k + "_surf", Vector2(s[k + "_surf"][0], s[k + "_surf"][1]))
	m.set_shader_parameter("veins", Color(s.get("veins", s["body"])))
	for k in ["swirl", "glass", "wear"]:
		m.set_shader_parameter(k, float(s.get(k, 0.0)))
	m.set_shader_parameter("glow", glow)
	return m
