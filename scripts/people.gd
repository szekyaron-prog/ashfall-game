class_name People
extends RefCounted
## What makes one body different from the next: the build of every ancestry, the skin it wears,
## what grows on it, and what clothes are made of. HeroModel does the dressing.

## Lengths and girths against the human body. h: everything; legs, arms, torso, neck: lengths;
## wide: hips and trunk; deep: trunk front to back; belly; shoulders: how far apart; limb: thickness
## of arms and legs; head, hands, feet: sizes. A person's own build can also have muscle (0 to 1): stronger
## shoulders, arms, back and legs, a flat waist, and muscles that show on bare skin.
const BUILD := {
	"clank": {"h": 1.03, "shoulders": 1.12, "limb": 0.94, "deep": 1.06},
	"drakona": {"h": 1.08, "shoulders": 1.10, "limb": 1.10, "deep": 1.08, "neck": 1.12, "hands": 1.08},
	"dwarf": {"h": 0.86, "legs": 0.74, "arms": 0.92, "wide": 1.24, "deep": 1.20, "belly": 1.10, "shoulders": 1.16, "limb": 1.30, "head": 1.13, "hands": 1.22, "feet": 1.18, "neck": 0.8},
	"elf": {"h": 1.05, "legs": 1.04, "wide": 0.92, "deep": 0.92, "shoulders": 0.95, "limb": 0.90, "neck": 1.12, "head": 0.97},
	"faerie": {"h": 0.86, "legs": 1.04, "wide": 0.84, "deep": 0.86, "shoulders": 0.86, "limb": 0.82, "head": 1.06, "neck": 1.05},
	"faun": {"h": 0.97, "wide": 0.96, "limb": 0.97, "legs": 0.98},
	"firbolg": {"h": 1.17, "wide": 1.10, "deep": 1.12, "belly": 1.05, "shoulders": 1.14, "limb": 1.16, "hands": 1.12, "head": 0.98, "neck": 1.05},
	"fungril": {"h": 0.95, "wide": 0.96, "deep": 0.98, "limb": 0.90, "head": 1.06, "belly": 1.05},
	"galapa": {"h": 0.93, "legs": 0.86, "wide": 1.18, "deep": 1.14, "shoulders": 1.02, "limb": 1.16, "neck": 1.25, "hands": 1.12, "head": 0.98},
	"giant": {"h": 1.28, "wide": 1.12, "deep": 1.12, "belly": 1.06, "shoulders": 1.14, "limb": 1.15, "head": 0.86, "hands": 1.14, "feet": 1.08},
	"goblin": {"h": 0.72, "legs": 0.90, "arms": 1.10, "wide": 0.94, "deep": 0.98, "belly": 1.08, "shoulders": 0.92, "limb": 0.90, "head": 1.30, "hands": 1.28, "feet": 1.22, "neck": 0.8},
	"halfling": {"h": 0.72, "legs": 0.92, "wide": 1.08, "deep": 1.08, "belly": 1.08, "limb": 1.06, "head": 1.24, "hands": 1.10, "feet": 1.28},
	"human": {},
	"infernis": {"h": 1.03, "wide": 0.96, "limb": 0.98, "neck": 1.05},
	"katari": {"h": 0.97, "wide": 0.92, "deep": 0.94, "shoulders": 0.94, "limb": 0.92, "legs": 1.03, "head": 1.05},
	"orc": {"h": 1.09, "wide": 1.10, "deep": 1.14, "shoulders": 1.16, "limb": 1.24, "neck": 0.84, "arms": 1.05, "hands": 1.16, "head": 1.02},
	"ribbet": {"h": 0.80, "legs": 0.94, "wide": 1.12, "deep": 1.12, "belly": 1.18, "shoulders": 0.92, "limb": 0.96, "head": 1.18, "hands": 1.26, "feet": 1.34, "neck": 0.7},
	"simiah": {"h": 0.95, "legs": 0.88, "arms": 1.16, "wide": 1.0, "deep": 1.06, "shoulders": 1.06, "limb": 1.03, "hands": 1.16, "head": 1.02, "neck": 0.85},
	"gnome": {"h": 0.66, "legs": 0.88, "wide": 1.0, "deep": 1.02, "limb": 0.98, "head": 1.34, "hands": 1.14, "feet": 1.14},
	"aetheris": {"h": 1.05, "wide": 0.95, "limb": 0.95, "neck": 1.08},
	"earthkin": {"h": 1.05, "wide": 1.16, "deep": 1.16, "shoulders": 1.16, "limb": 1.24, "neck": 0.8, "hands": 1.18, "feet": 1.12},
	"emberkin": {"h": 1.01, "limb": 1.0},
	"skykin": {"h": 1.03, "wide": 0.90, "deep": 0.92, "limb": 0.88, "neck": 1.08},
	"tidekin": {"h": 1.01, "wide": 0.98, "limb": 0.98, "neck": 1.06},
}

## Ancestries whose women have a fuller figure than the plain body: how far it is pushed out, in metres (Figure).
const FULLER := {"infernis": {"chest": 0.036, "seat": 0.032, "hips": 0.012}}
## Painted skins that show the muscles of a strong build; fur, scale and stone hide them.
const BARE_SKIN := ["Human", "Old", "Weathered", "Infernal", "Orcish", "Sky", "Tide"]

## skin: which painted skin; eyes: iris; brows, hair: false where none grow.
const KIND := {
	"clank": {"skin": "Clank", "eyes": "amber", "brows": false, "hair": false}, "drakona": {"skin": "Scales", "eyes": "lizard", "brows": false, "hair": false},
	"dwarf": {"eyes": "grey"}, "elf": {"eyes": "green"}, "faerie": {"eyes": "violet"}, "faun": {"eyes": "goat"},
	"firbolg": {"skin": "Fur", "eyes": "brown", "brows": false}, "fungril": {"skin": "Fungus", "eyes": "black", "brows": false, "hair": false},
	"galapa": {"skin": "Turtle", "eyes": "amber", "brows": false, "hair": false}, "giant": {"eyes": "blue"},
	"goblin": {"skin": "Orcish", "eyes": "amber"}, "halfling": {"eyes": "hazel"}, "human": {}, "infernis": {"skin": "Infernal", "eyes": "red"},
	"katari": {"skin": "Fur", "eyes": "cat", "brows": false, "hair": false}, "orc": {"skin": "Orcish", "eyes": "red"},
	"ribbet": {"skin": "Frog", "eyes": "frog", "brows": false, "hair": false}, "simiah": {"skin": "Fur", "eyes": "brown", "brows": false, "hair": false},
	"gnome": {"eyes": "brown"}, "aetheris": {"eyes": "pale"}, "earthkin": {"skin": "Stone", "eyes": "amber", "brows": false},
	"emberkin": {"skin": "Ember", "eyes": "amber"}, "skykin": {"skin": "Sky", "eyes": "pale"}, "tidekin": {"skin": "Tide", "eyes": "blue", "brows": false},
}
const EYES := ["brown", "hazel", "green", "blue", "grey", "amber", "black", "pale"]

## The swatch every painted skin was painted for: tones are worked out against it (hides.py).
const PAINT := {
	"Human": Color(0.85, 0.655, 0.498), "Scales": Color(0.62, 0.56, 0.48), "Frog": Color(0.60, 0.70, 0.42), "Turtle": Color(0.58, 0.60, 0.44),
	"Fungus": Color(0.80, 0.72, 0.64), "Fur": Color(0.62, 0.54, 0.46), "Stone": Color(0.62, 0.58, 0.51), "Ember": Color(0.80, 0.54, 0.40),
	"Infernal": Color(0.72, 0.40, 0.38), "Orcish": Color(0.56, 0.62, 0.42), "Sky": Color(0.76, 0.80, 0.86), "Tide": Color(0.52, 0.67, 0.71),
	"Clank": Color(0.72, 0.62, 0.48),
}


static func kind(anc: String, what: String, other: Variant) -> Variant:
	return (KIND.get(anc, {}) as Dictionary).get(what, other)


const P := "mixamorig_"

## What Figure does to everything this person wears and is: a fuller figure, muscles, or nothing.
static func curves(anc: String, sex: String, own: Dictionary) -> Dictionary:
	var how: Dictionary = FULLER.get(anc, {}).duplicate() if sex == "female" else {}
	var strong := clampf(float(own.get("muscle", 0.0)), 0.0, 1.0)
	if strong > 0.0:
		how["muscle"] = snappedf(strong, 0.05)
		how["sex"] = sex
	return how


## Character creation's sliders (0 to 1, the middle is the ancestry's own) as a build.
static func figure(shape: Dictionary) -> Dictionary:
	if shape.is_empty():
		return {}
	var at := func(k: String, a: float, z: float) -> float:
		var v := float(shape.get(k, 0.5))
		return lerpf(a, 1.0, v * 2.0) if v < 0.5 else lerpf(1.0, z, v * 2.0 - 1.0)
	return {"h": at.call("height", 0.93, 1.07), "shoulders": at.call("shoulders", 0.90, 1.10), "limb": at.call("muscle", 0.84, 1.16),
		"wide": at.call("weight", 0.92, 1.14), "deep": at.call("weight", 0.92, 1.12), "belly": at.call("weight", 0.95, 1.14)}


## What can be chosen for skin that is plain human skin.
const COMPLEXIONS := [{"id": "", "name": "Smooth"}, {"id": "Weathered", "name": "Weathered"}, {"id": "Old", "name": "Old"}]
const EYE_COLORS := {"brown": "#5a3a20", "hazel": "#7a6a34", "green": "#4f7a4a", "blue": "#4a7aa0", "grey": "#8a969c", "amber": "#c07a24", "black": "#1a1614", "pale": "#d4dee4",
	"violet": "#7a5a9a", "red": "#a02a1e", "cat": "#a8a03a", "goat": "#b08a3a", "lizard": "#c0641e", "frog": "#b0902a"}


## Bone scales for an ancestry's build with a person's own on top.
static func bones(anc: String, sex: String, own: Dictionary) -> Dictionary:
	var b := {}
	var race: Dictionary = BUILD.get(anc, {})
	for k in ["h", "legs", "arms", "torso", "neck", "wide", "deep", "belly", "shoulders", "limb", "head", "hands", "feet"]:
		b[k] = float(race.get(k, 1.0)) * float(own.get(k, 1.0))
	var strong := clampf(float(own.get("muscle", 0.0)), 0.0, 1.0)
	b["shoulders"] *= 1.0 + 0.04 * strong
	b["limb"] *= 1.0 + 0.05 * strong
	b["neck"] *= 1.0 - 0.02 * strong
	b["belly"] *= 1.0 - 0.02 * strong
	var h: float = b["h"]
	var s := {}
	var put := func(n: String, v: Vector3) -> void: s[P + n] = v * h
	put.call("Hips", Vector3(b["wide"], b["torso"], b["deep"]))
	put.call("Spine", Vector3(b["wide"] * b["belly"], b["torso"], b["deep"] * b["belly"] * b["belly"]))
	put.call("Spine1", Vector3(b["wide"] * sqrt(b["belly"]), b["torso"], b["deep"] * b["belly"]))
	put.call("Spine2", Vector3(lerpf(b["wide"], b["shoulders"], 0.5), b["torso"], b["deep"]))
	var girth: float = lerpf(1.0, b["limb"], 0.55)
	put.call("Neck", Vector3(girth, b["neck"], girth))
	put.call("Head", Vector3.ONE * b["head"])
	for side in ["Left", "Right"]:
		put.call(side + "Shoulder", Vector3(girth, b["shoulders"], girth))
		put.call(side + "Arm", Vector3(b["limb"], b["arms"], b["limb"]))
		put.call(side + "ForeArm", Vector3(b["limb"], b["arms"], b["limb"]))
		put.call(side + "Hand", Vector3.ONE * b["hands"])
		for f in ["Thumb", "Index", "Middle", "Ring", "Pinky"]:
			for j in 3:
				put.call("%sHand%s%d" % [side, f, j + 1], Vector3.ONE * b["hands"])
		put.call(side + "UpLeg", Vector3(b["limb"], b["legs"], b["limb"]))
		put.call(side + "Leg", Vector3(b["limb"], b["legs"], b["limb"]))
		put.call(side + "Foot", Vector3.ONE * b["feet"])
		put.call(side + "ToeBase", Vector3.ONE * b["feet"])
	return s


# ------------------------------------------------------------------ clothes
## The body under the clothes, in pieces; every garment says which of them it covers.
const BODY := ["Chest", "Arm", "Fore", "Hand", "Trunk", "Leg", "Foot"]

## Garments: file, piece, what it covers. A garment file also has the skin each piece leaves bare (Body_Skin...).
const COVERS := {
	"Peasant/Body": ["Trunk", "Chest"], "Peasant/Arms": ["Arm", "Fore"], "Peasant/Legs": ["Leg"], "Peasant/Feet": ["Foot"],
	"Ranger/Body": ["Trunk", "Chest"], "Ranger/Arms": ["Arm", "Fore"], "Ranger/Legs": ["Leg"], "Ranger/Feet": ["Foot"],
	"Gear/Robe": ["Trunk", "Arm", "Fore", "Leg"], "Gear/Skirt": ["Leg"], "Gear/Tunic": ["Trunk"], "Gear/Mail": ["Trunk"], "Gear/Gloves": ["Hand"], "War/RobeTorn": ["Trunk", "Arm", "Fore"],
	"Hearts/Bodice": ["Trunk"], "Hearts/Gown": ["Leg"], "Hearts/LongGloves": ["Fore", "Hand"], "Hearts/Jerkin": ["Trunk", "Chest"],
}
## What hides hair: a hat wants it flat, a hood or coif wants none.
const HATS := ["Gear/HatKettle", "Gear/HatBrim", "Gear/HatStraw", "Gear/HatFelt", "Gear/Kerchief", "Gear/Coif", "Ranger/Hood", "War/DeepHood", "War/Mask", "War/HelmHorned", "War/HelmCrown", "War/HelmBarbute", "War/HelmGilt", "Cult/GoatSkull", "Cult/GoatSkullOld", "Cult/RagHood"]

## An outfit: [garment, look, dye] in the order it is put on. Looks: 1 to 3 for the pack's cloth.
## Peasant: 1 pale linen and brown, 2 dark grey, 3 blue and buff. Ranger: 1 green and brown, 2 black, 3 olive and grey.
const OUTFITS := {
	"warrior": [["Ranger/Arms", 3, "#7d7468"], ["Ranger/Legs", 2, "#a89c90"], ["Ranger/Feet", 1, "#857666"], ["Gear/Mail", 1, "#a8a6a2"], ["Gear/Tabard", 1, "#4e2320"],
		["Gear/Belt", 1, "#5a4433"], ["Ranger/Bracer", 1, "#85766a"], ["Ranger/Pauldron", 1, "#8c8078"]],
	"guardian": [["Ranger/Arms", 2, "#a09a94"], ["Ranger/Legs", 2, "#a09a94"], ["Ranger/Feet", 2, "#9a948c"], ["Gear/Mail", 1, "#8e8c88"], ["Gear/Cuirass", 1, "#a6a39d"], ["Gear/Pauldrons", 1, "#a6a39d"],
		["Gear/Vambraces", 1, "#a6a39d"], ["Gear/Cuisses", 1, "#a6a39d"], ["Gear/Greaves", 1, "#a6a39d"], ["Gear/Gloves", 1, "#4a3b30"], ["Gear/Cloak", 1, "#4a1714"]],
	"ranger": [["Ranger/Body", 3, "#a09478"], ["Ranger/Arms", 2, "#a8a088"], ["Ranger/Bracer", 1, "#8a7a68"], ["Ranger/Legs", 3, "#6a6050"], ["Ranger/Feet", 1, "#8a7a68"], ["Ranger/Belt", 1, "#8a7a68"],
		["Ranger/Belt2", 1, "#8a7a68"], ["Ranger/Pauldron", 1, "#84766a"], ["Ranger/Hood", 3, "#8f8a68"], ["Gear/HalfCloak", 1, "#353c28"]],
	"rogue": [["Ranger/Body", 2, "#b0a69c"], ["Ranger/Arms", 2, "#a09890"], ["Ranger/Bracer", 2, "#a89c90"], ["Ranger/Legs", 2, "#94908c"], ["Ranger/Feet", 2, "#a89c90"], ["Ranger/Belt", 1, "#7c6a5a"],
		["Ranger/Belt2", 1, "#7c6a5a"], ["Ranger/Hood", 2, "#a09a98"], ["Gear/Scarf", 1, "#3a1c1c"]],
	"bard": [["Peasant/Body", 3, "#8a5a58"], ["Peasant/Arms", 3, "#a08c7c"], ["Peasant/Legs", 2, "#b0a498"], ["Peasant/Feet", 1, "#8f8070"], ["Gear/Sash", 1, "#7a5a24"], ["Gear/HalfCloak", 1, "#44161c"], ["Gear/HatBrim", 1, "#3a2a22"]],
	"druid": [["Peasant/Body", 2, "#a0a080"], ["Peasant/Arms", 1, "#7a7256"], ["Peasant/Feet", 1, "#7c6c58"], ["Gear/Skirt", 1, "#3c3f28"], ["Gear/Belt", 1, "#5a4431"], ["Gear/FurMantle", 1, "#57483a"]],
	"seraph": [["Ranger/Arms", 3, "#8f8878"], ["Ranger/Feet", 1, "#8a7e70"], ["Gear/Skirt", 1, "#7d745f"], ["Gear/Cuirass", 1, "#b5aa90"], ["Gear/Pauldrons", 1, "#b5aa90"],
		["Gear/Vambraces", 1, "#b5aa90"], ["Gear/Sash", 1, "#5c1d1a"], ["Gear/Cloak", 1, "#6a6252"]],
	"sorcerer": [["Peasant/Feet", 2, "#8a8078"], ["Gear/Robe", 1, "#33192f"], ["Gear/Collar", 1, "#4a2036"], ["Gear/Sash", 1, "#6a2418"], ["Gear/Belt", 1, "#4a3628"]],
	"wizard": [["Peasant/Feet", 1, "#80705e"], ["Gear/Robe", 1, "#2a3140"], ["Gear/Belt", 1, "#5a4431"], ["Gear/Scarf", 1, "#3b3a34"], ["Gear/Shawl", 1, "#262a33"]],
	"ragged": [["Peasant/Body", 1, "#8a7c68"], ["Peasant/Arms", 1, "#8a7c68"], ["Peasant/Legs", 1, "#c0b098"]],
}


## A muzzle or horns don't go into a full helm or a mask: these wear a hood instead. A mushroom's cap is its own hat.
const HOODED := ["drakona", "firbolg", "katari", "infernis", "faun"]
const TIGHT := ["War/HelmHorned", "War/HelmCrown", "War/HelmBarbute", "War/HelmGilt", "War/Mask", "Cult/GoatSkull", "Cult/GoatSkullOld"]


## What this ancestry really puts on when it is handed these garments.
static func fitted(worn: Array, anc: String) -> Array:
	if not anc in HOODED and anc != "fungril":
		return worn
	var hood := [["War/DeepHood", 1, "#2a2624"]] if anc in HOODED else []
	return worn.reduce(func(on, g): return on + (hood if g[0] in TIGHT else [g]), [])
