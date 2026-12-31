class_name Cast
extends RefCounted
## Everyone the player meets, one entry each: who they are to look at, down to the shape of the nose.
## The words are those of character creation, plus outfit, complexion and build (see People).

const VILLAGE := {
	# the reeve: heavy, grey, a good coat gone thin
	"godric": {"stance": {"clips": ["Stand_Hips", "Stand_Plain", "Stand_Straight"], "walk": "Walk_Proud"}, "body": "male", "hairStyle": "Balding", "beard": "Full", "hair": "#8a8478", "skin": "#d9a77f", "eyes": "grey", "complexion": "Old",
		"face": {"Jaw_Wide": 0.9, "Cheeks_Full": 0.7, "Nose_Wide": 0.9, "Brow_Heavy": 0.8, "Face_Aged": 0.7},
		"build": {"wide": 1.14, "deep": 1.16, "belly": 1.18, "shoulders": 1.05, "limb": 1.08},
		"outfit": [["Peasant/Body", 3, "#8f8378"], ["Peasant/Arms", 3, "#8f8378"], ["Peasant/Legs", 2, "#8c8278"], ["Peasant/Feet", 1, "#7a6a5a"], ["Gear/Belt", 1, "#4c3a2c"], ["Gear/Cloak", 1, "#332a24"], ["Gear/HatFelt", 1, "#2c2622"]]},
	# the priest: a thin faun who drinks
	"oswin": {"stance": {"clips": ["Stand_Plain", "Stand_Drunk", "Stand_Easy"], "walk": "Walk_Slow"}, "ancestry": "faun", "body": "male", "hairStyle": "Swept", "beard": "Goatee", "hair": "#5a4632", "skin": "#d9a77f", "complexion": "Weathered",
		"face": {"Cheeks_Hollow": 0.6, "Nose_Long": 0.8, "Jaw_Wide": -0.4, "Eyes_Large": 0.4, "Ears_Large": 0.3},
		"build": {"wide": 0.92, "limb": 0.88, "shoulders": 0.93},
		"outfit": [["Peasant/Feet", 1, "#6c6054"], ["Gear/Robe", 1, "#1d1b1a"], ["Gear/Mantle", 1, "#24211f"], ["Gear/Sash", 1, "#5d5648"]]},
	# the shepherd's wife: worn out, hair falling from its knot
	"ismay": {"stance": {"clips": ["Stand_Cold", "Stand_Easy"], "walk": "Walk_Easy", "heavy": [["Stand_Easy", "across"], ["Stand_Strong", "shoulder"]]}, "body": "female", "hairStyle": "Bun", "hair": "#6b4a2a", "skin": "#d9a77f", "eyes": "green", "complexion": "",
		"face": {"Cheeks_Hollow": 0.5, "Eyes_Large": 0.6, "Nose_Long": 0.4, "Lips_Full": -0.3, "Cheekbones_High": 0.6},
		"build": {"wide": 0.94, "limb": 0.92},
		"outfit": [["Peasant/Body", 1, "#8c8478"], ["Peasant/Arms", 1, "#8c8478"], ["Peasant/Feet", 1, "#6c6054"], ["Gear/Skirt", 1, "#3e4038"], ["Gear/ApronWide", 1, "#6d6250"], ["Gear/Scarf", 1, "#4a3a34"]]},
	# the wolf hunter: an orc in furs
	"marta": {"stance": {"clips": ["Stand_Straight", "Stand_Proud"], "walk": "Walk_Plain"}, "ancestry": "orc", "body": "female", "hairStyle": "Braid", "hair": "#2a211a", "skin": "#7a8a5a", "eyes": "amber",
		"face": {"Nose_Hump": 0.7, "Jaw_Wide": 0.4, "Cheekbones_High": 0.7},
		"outfit": [["Ranger/Body", 3, "#8a8272"], ["Ranger/Arms", 3, "#8f877a"], ["Ranger/Bracer", 1, "#7a6a5a"], ["Ranger/Legs", 2, "#8c8478"], ["Ranger/Feet", 1, "#7a6a5a"], ["Ranger/Belt", 1, "#7a6a5a"], ["Gear/FurMantle", 1, "#4c4036"]]},
	# the alewife: a round halfling
	"bett": {"stance": {"clips": ["Stand_Strong", "Stand_Hip", "Stand_Wait"], "walk": "Walk_Easy"}, "ancestry": "halfling", "body": "female", "hairStyle": "Tied Back", "hair": "#a89a86", "skin": "#d9a77f", "eyes": "hazel", "complexion": "Weathered",
		"face": {"Cheeks_Full": 0.35, "Nose_Upturned": 0.8, "Nose_Wide": 0.6, "Mouth_Wide": 0.6},
		"build": {"wide": 1.16, "deep": 1.14, "belly": 1.14, "limb": 1.14},
		"outfit": [["Peasant/Body", 3, "#8c7468"], ["Peasant/Arms", 1, "#a09684"], ["Peasant/Feet", 1, "#6c6054"], ["Gear/Skirt", 1, "#4a2c24"], ["Gear/ApronWide", 1, "#857a66"], ["Gear/Scarf", 1, "#5a4436"]]},
	# the gravedigger: an old, slow tortoise
	"mosk": {"stance": {"clips": ["Stand_Old", "Stand_Plain"], "walk": "Walk_Old"}, "ancestry": "galapa", "body": "male", "skin": "#6a5a3a", "eyes": "amber", "build": {"wide": 1.06, "neck": 1.08},
		"outfit": [["Peasant/Body", 2, "#8c8272"], ["Peasant/Arms", 2, "#8c8272"], ["Peasant/Legs", 1, "#7a6c58"], ["Gear/Belt", 1, "#4c3a2c"], ["Gear/Scarf", 1, "#4d463a"], ["Gear/HatStraw", 1, "#8a7a58"]]},
	# the reeve's grandchild, nine years old
	"tibb": {"stance": {"clips": ["Stand_Shift", "Stand_Wait"], "walk": "Walk_Plain"}, "body": "female", "hairStyle": "Rough", "hair": "#8d6f45", "skin": "#f1d0b4", "eyes": "blue",
		"face": {"Eyes_Large": 1.0, "Cheeks_Full": 0.7, "Nose_Upturned": 0.8, "Jaw_Wide": -0.5, "Nose_Long": -0.6, "Chin_Prominent": -0.4},
		"build": {"h": 0.68, "head": 1.24, "shoulders": 0.86, "limb": 0.92, "wide": 0.94, "legs": 0.95, "neck": 0.9},
		"outfit": [["Gear/Tunic", 1, "#5d5444"], ["Peasant/Arms", 1, "#8c8272"], ["Peasant/Legs", 1, "#7a6c58"], ["Peasant/Feet", 1, "#6c6054"], ["Gear/Belt", 1, "#4c3a2c"], ["Gear/Scarf", 1, "#5c2a22"]]},
}

const FOLK := [
	# a drover with a bad eye
	{"stance": {"clips": ["Stand_Easy", "Stand_Hips"], "walk": "Walk_Easy"}, "body": "male", "hairStyle": "Cropped", "beard": "Short", "hair": "#3a2418", "skin": "#b07a52", "complexion": "Weathered",
		"face": {"Nose_Hump": 1.0, "Jaw_Wide": 0.8, "Brow_Heavy": 0.9}, "build": {"shoulders": 1.08, "limb": 1.10, "h": 1.03},
		"outfit": [["Gear/Tunic", 1, "#4a4436"], ["Peasant/Arms", 2, "#94897a"], ["Ranger/Legs", 2, "#8c8478"], ["Peasant/Feet", 1, "#6c6054"], ["Gear/Belt", 1, "#4c3a2c"], ["Gear/Eyepatch", 1, "#2a2320"], ["Gear/HalfCloak", 1, "#3a3630"]]},
	# an old widow in black
	{"stance": {"clips": ["Stand_Old", "Stand_Cold"], "walk": "Walk_Old"}, "body": "female", "hairStyle": "Bun", "hair": "#9a948c", "skin": "#d9a77f", "eyes": "grey", "complexion": "Old",
		"face": {"Face_Aged": 1.0, "Cheeks_Hollow": 0.6, "Nose_Long": 0.8, "Lips_Full": -0.6}, "build": {"h": 0.92, "wide": 1.04, "limb": 0.92, "shoulders": 0.92},
		"outfit": [["Peasant/Feet", 2, "#6c6054"], ["Gear/Robe", 1, "#201e1e"], ["Gear/Shawl", 1, "#2e2a28"], ["Gear/Kerchief", 1, "#26231f"]]},
	# a long thin ploughman
	{"stance": {"clips": ["Stand_Old", "Stand_Plain"], "walk": "Walk_Slow"}, "body": "male", "hairStyle": "Long", "beard": "Long", "hair": "#77726a", "skin": "#f1d0b4", "eyes": "blue", "complexion": "Old",
		"face": {"Cheeks_Hollow": 0.6, "Nose_Long": 1.0, "Ears_Large": 0.9, "Chin_Prominent": 0.5}, "build": {"h": 1.06, "wide": 0.90, "limb": 0.88, "shoulders": 0.94},
		"outfit": [["Peasant/Body", 1, "#8a8068"], ["Peasant/Arms", 1, "#8a8068"], ["Peasant/Legs", 2, "#8c8278"], ["Gear/HatStraw", 1, "#8a7a58"]]},
	# a young dwarf woman from the forge
	{"ancestry": "dwarf", "body": "female", "hairStyle": "Braid", "hair": "#7a2f1a", "skin": "#d9a77f", "complexion": "",
		"face": {"Cheeks_Full": 0.7, "Nose_Wide": 0.7, "Jaw_Wide": 0.5},
		"outfit": [["Peasant/Body", 2, "#94897a"], ["Peasant/Arms", 2, "#94897a"], ["Peasant/Legs", 2, "#8c8278"], ["Peasant/Feet", 1, "#6c6054"], ["Gear/Apron", 1, "#5a4636"], ["Gear/Gloves", 1, "#4a3a2e"]]},
	# a woodcutter, dark and broad, with a bandaged head
	{"stance": {"clips": ["Stand_Strong", "Stand_Hips"], "walk": "Walk_Plain"}, "body": "male", "hairStyle": "Wild", "beard": "Full", "hair": "#1a1412", "skin": "#7d5136", "eyes": "brown", "complexion": "",
		"face": {"Nose_Wide": 1.0, "Lips_Full": 0.8, "Jaw_Wide": 0.5}, "build": {"h": 1.05, "shoulders": 1.12, "limb": 1.16, "deep": 1.06},
		"outfit": [["Gear/Tunic", 1, "#4e3a2a"], ["Peasant/Arms", 3, "#8f8378"], ["Peasant/Legs", 1, "#7a6c58"], ["Ranger/Feet", 1, "#7a6a5a"], ["Gear/Belt", 1, "#4c3a2c"], ["Gear/FurMantle", 1, "#3c332b"], ["Gear/Bandage", 1, "#8f8672"]]},
	# the miller's daughter
	{"stance": {"clips": ["Stand_Wait", "Stand_Graceful", "Stand_Hip"], "walk": "Walk_Graceful"}, "body": "female", "hairStyle": "Long", "hair": "#d9c08a", "skin": "#f1d0b4", "eyes": "blue", "complexion": "",
		"face": {"Nose_Upturned": 0.6, "Lips_Full": 0.5, "Cheeks_Full": 0.5}, "build": {"h": 0.98},
		"outfit": [["Peasant/Body", 1, "#8c8478"], ["Peasant/Arms", 1, "#a09684"], ["Peasant/Feet", 1, "#6c6054"], ["Gear/Skirt", 1, "#4b4636"], ["Gear/Sash", 1, "#5c4a30"], ["Gear/HalfCloak", 1, "#3b2a26"]]},
]

const SHIP := {
	# Captain Hasp: long, lean, everything about him sharp
	"captain": {"stance": {"clips": ["Stand_Proud", "Stand_Hip", "Stand_Straight"], "walk": "Walk_Stern"}, "body": "male", "hairStyle": "Tied Back", "beard": "Goatee", "hair": "#141010", "skin": "#d9a77f", "eyes": "pale", "complexion": "Weathered",
		"face": {"Cheeks_Hollow": 0.7, "Cheekbones_High": 1.0, "Nose_Long": 0.9, "Nose_Hump": 0.7, "Chin_Prominent": 0.6, "Jaw_Wide": -0.3, "Brow_Heavy": 0.4}, "build": {"h": 1.05, "wide": 0.94, "limb": 0.94},
		"outfit": [["Peasant/Body", 3, "#6c5c5a"], ["Peasant/Arms", 3, "#6c5c5a"], ["Peasant/Legs", 2, "#7c7470"], ["Peasant/Feet", 2, "#7c7470"], ["Gear/Sash", 1, "#5c1814"], ["Gear/Collar", 1, "#1e1618"], ["Gear/Cloak", 1, "#1c1719"], ["Gear/HatBrim", 1, "#241c18"]]},
	"headsman": {"stance": {"clips": ["Stand_Strong", "Stand_Straight"], "walk": "Walk_Proud"}, "body": "male", "hairStyle": "none", "skin": "#7d5136", "eyes": "brown", "complexion": "",
		"face": {"Jaw_Wide": 1.2, "Brow_Heavy": 1.2, "Nose_Wide": 1.0, "Nose_Hump": 0.6}, "build": {"h": 1.12, "wide": 1.10, "deep": 1.14, "belly": 1.08, "shoulders": 1.16, "limb": 1.24, "neck": 0.88, "hands": 1.08},
		"outfit": [["Ranger/Legs", 2, "#8c8478"], ["Ranger/Feet", 2, "#8c8478"], ["Gear/Apron", 1, "#3a2620"], ["Ranger/Bracer", 2, "#8c8478"], ["Gear/Coif", 1, "#6a6864"]]},
	"guard": {"stance": {"clips": ["Stand_Straight", "Stand_Easy"], "walk": "Walk_Stern"}, "body": "male", "hairStyle": "Cropped", "beard": "Moustache", "hair": "#141010", "skin": "#d9a77f", "complexion": "Weathered",
		"face": {"Nose_Hump": 1.0, "Jaw_Wide": 0.6}, "build": {"shoulders": 1.06, "limb": 1.06},
		"outfit": [["Ranger/Arms", 2, "#8c8478"], ["Ranger/Legs", 2, "#8c8478"], ["Ranger/Feet", 2, "#8c8478"], ["Gear/Mail", 1, "#7a7874"], ["Gear/Cuirass", 1, "#827f79"], ["Gear/Vambraces", 1, "#827f79"], ["Gear/Gloves", 1, "#3a2e26"], ["Gear/HatKettle", 1, "#7a776f"]]},
	"gaoler": {"stance": {"clips": ["Stand_Old", "Stand_Drunk"], "walk": "Walk_Drunk"}, "body": "male", "hairStyle": "Balding", "beard": "Long", "hair": "#e6e1d6", "skin": "#d9a77f", "eyes": "blue", "complexion": "Old",
		"face": {"Face_Aged": 1.0, "Nose_Wide": 0.9, "Cheeks_Hollow": 0.4, "Ears_Large": 0.9}, "build": {"h": 0.95, "belly": 1.14, "wide": 1.06, "shoulders": 0.95},
		"outfit": [["Peasant/Body", 2, "#8c8272"], ["Peasant/Arms", 2, "#8c8272"], ["Peasant/Legs", 1, "#7a6c58"], ["Peasant/Feet", 1, "#6c6054"], ["Gear/Belt", 1, "#4c3a2c"], ["Gear/Mantle", 1, "#3a342c"]]},
}

## Two soldiers of the Last Vigil who went into the Hollow Wood: the one it swallowed, and his friend.
const HOB := {"body": "male", "hairStyle": "Rough", "hair": "#6b4a2a", "skin": "#d9a77f", "complexion": "Weathered",
	"face": {"Cheeks_Hollow": 1.0, "Cheekbones_High": 0.8, "Ears_Large": 0.7}, "build": {"limb": 0.88, "wide": 0.92},
	"outfit": [["Peasant/Body", 2, "#8a7c68"], ["Peasant/Arms", 2, "#8a7c68"], ["Ranger/Legs", 2, "#8c8478"]]}
const ANSEL := {"body": "male", "hairStyle": "Cropped", "beard": "Short", "hair": "#5a5048", "skin": "#8d8474", "complexion": "Old",
	"face": {"Cheeks_Hollow": 0.9, "Nose_Long": 0.5, "Brow_Heavy": 0.4}, "build": {"shoulders": 1.05},
	"outfit": [["Ranger/Arms", 2, "#6a6662"], ["Ranger/Legs", 2, "#6a6662"], ["Ranger/Feet", 2, "#5c5854"], ["Gear/Mail", 1, "#5e5e60"], ["War/Strips", 1, "#2a2624"], ["Gear/Belt", 1, "#4c3a2c"]]}

## The people of the Table, under the hollow hill. Goat skulls, so that nobody has to see who is eating.
const CULT := {
	# the one at the door, who asks everybody the same thing
	"porter": {"body": "male", "hairStyle": "none", "skin": "#b98f70", "complexion": "Weathered", "build": {"h": 1.02, "wide": 0.94, "limb": 0.92},
		"outfit": [["Ranger/Legs", 2, "#6e675e"], ["Peasant/Feet", 1, "#5c5044"], ["War/RobeTorn", 1, "#6a5a42"], ["War/Strips", 1, "#4e4330"], ["War/Rope", 1, "#7a6a4a"], ["War/Relics", 1, "#4a3a2c"], ["Ranger/Bracer", 1, "#5a4a3c"], ["Cult/RagHood", 1, "#3a3f41"], ["Cult/GoatSkull", 1, "#ffffff"]]},
	# the biggest of them, who carries what has to be carried
	"carver": {"body": "male", "hairStyle": "none", "skin": "#a97c5c", "complexion": "Weathered", "build": {"h": 1.10, "wide": 1.12, "deep": 1.12, "shoulders": 1.14, "limb": 1.18, "belly": 1.08},
		"outfit": [["Ranger/Legs", 2, "#6e675e"], ["Ranger/Feet", 2, "#5c5044"], ["Peasant/Body", 2, "#6a5c4c"], ["Peasant/Arms", 2, "#6a5c4c"], ["War/Strips", 1, "#5a4a34"], ["Gear/Apron", 1, "#3c2219"], ["Gear/FurMantle", 1, "#3a322a"], ["Ranger/Bracer", 2, "#5a4a3c"], ["Gear/Gloves", 1, "#3a241c"], ["War/Relics", 1, "#4a3a2c"], ["Cult/RagHood", 1, "#33302c"], ["Cult/GoatSkullOld", 1, "#ffffff"]]},
	# a small quick one who carries bowls
	"server": {"body": "female", "hairStyle": "none", "skin": "#d9a77f", "build": {"h": 0.96, "limb": 0.92},
		"outfit": [["Ranger/Legs", 2, "#6e675e"], ["Peasant/Feet", 1, "#5c5044"], ["War/RobeTorn", 1, "#5c5240"], ["War/Strips", 1, "#453a2a"], ["War/Rope", 1, "#7a6a4a"], ["Gear/ApronWide", 1, "#6b5a44"], ["Cult/RagHood", 1, "#46433a"], ["Cult/GoatSkull", 1, "#ffffff"]]},
	"singer": {"body": "female", "hairStyle": "none", "skin": "#7d5136", "build": {"h": 1.02},
		"outfit": [["Ranger/Legs", 2, "#6e675e"], ["Peasant/Feet", 1, "#5c5044"], ["War/RobeTorn", 1, "#4c4a42"], ["War/Strips", 1, "#6a5a42"], ["War/Rope", 1, "#7a6a4a"], ["War/Relics", 1, "#4a3a2c"], ["Cult/RagHood", 1, "#303638"], ["Cult/GoatSkullOld", 1, "#ffffff"]]},
	"keeper": {"body": "male", "hairStyle": "none", "skin": "#d9a77f", "build": {"limb": 0.96, "h": 0.98},
		"outfit": [["Ranger/Legs", 2, "#6e675e"], ["Peasant/Feet", 1, "#5c5044"], ["War/RobeTorn", 1, "#544632"], ["War/Strips", 1, "#5e5038"], ["War/Rope", 1, "#7a6a4a"], ["War/Chains", 1, "#6a665e"], ["Ranger/Bracer", 1, "#5a4a3c"], ["Cult/RagHood", 1, "#3a3f41"], ["Cult/GoatSkull", 1, "#ffffff"]]},
	# the Host. He was the miller's brother once, and somebody's father.
	"host": {"body": "male", "hairStyle": "Long", "beard": "Long", "hair": "#8a8478", "skin": "#d9a77f", "eyes": "grey", "complexion": "Old",
		"face": {"Cheeks_Hollow": 1.0, "Face_Aged": 0.8, "Nose_Long": 0.7, "Eyes_Large": 0.3}, "build": {"h": 1.09, "wide": 0.96, "shoulders": 1.06, "limb": 0.94},
		"outfit": [["Ranger/Legs", 2, "#6e675e"], ["Ranger/Feet", 1, "#5c5044"], ["War/RobeTorn", 1, "#7a6748"], ["War/Strips", 1, "#8a7550"], ["War/StrapCross", 1, "#4a3526"], ["War/Relics", 1, "#4a3a2c"], ["War/Rope", 1, "#7a6a4a"], ["Gear/FurMantle", 1, "#4c4338"], ["Ranger/Bracer", 1, "#5a4a3c"], ["War/CapeTorn", 1, "#2f3539"], ["Cult/RagHood", 1, "#363d41"], ["Cult/GoatSkull", 1, "#ffffff"]]},
}

## The woman who walked out of there, and the people who can't.
const LINNET := {"stance": {"clips": ["Stand_Cold", "Stand_Wait"], "walk": "Walk_Easy"}, "body": "female", "hairStyle": "Long", "hair": "#5a4636", "skin": "#e6c3a6", "eyes": "grey", "complexion": "Weathered",
	"face": {"Eyes_Large": 0.8, "Cheeks_Hollow": 0.7, "Cheekbones_High": 0.5, "Nose_Upturned": 0.3, "Lips_Full": -0.2, "Brow_Heavy": -0.4}, "build": {"wide": 0.92, "limb": 0.9, "h": 0.99},
	"outfit": [["Gear/Robe", 1, "#8d8778"], ["War/Rope", 1, "#6a5a40"], ["Gear/Shawl", 1, "#4d4a42"]]}
const PRISONERS := {
	"jory": {"body": "male", "hairStyle": "Swept", "beard": "Goatee", "hair": "#7a4a28", "skin": "#e0b290", "eyes": "green", "complexion": "Weathered",
		"face": {"Nose_Long": 0.9, "Ears_Large": 0.8, "Mouth_Wide": 0.6, "Cheeks_Hollow": 0.3}, "build": {"h": 0.97, "limb": 0.92, "belly": 1.05},
		"outfit": [["Peasant/Body", 3, "#7a6454"], ["Peasant/Arms", 1, "#8a7f6c"], ["Peasant/Legs", 2, "#8c8278"], ["Gear/Scarf", 1, "#6a4a24"], ["Gear/Belt", 1, "#4c3a2c"]]},
	"aldith": {"stance": {"clips": ["Stand_Cold", "Stand_Hip"], "walk": "Walk_Sad"}, "body": "female", "hairStyle": "Tied Back", "hair": "#2a211a", "skin": "#b07a52", "eyes": "brown", "complexion": "Weathered",
		"face": {"Jaw_Wide": 0.6, "Nose_Hump": 0.5, "Cheeks_Hollow": 0.5, "Brow_Heavy": 0.3}, "build": {"shoulders": 1.06, "limb": 1.06},
		"outfit": [["Peasant/Body", 2, "#4c463e"], ["Peasant/Arms", 2, "#4c463e"], ["Peasant/Legs", 2, "#5a544c"], ["Peasant/Feet", 1, "#4c443a"], ["Gear/Apron", 1, "#2e2620"], ["Gear/Kerchief", 1, "#3a2a26"]]},
	"osbert": {"stance": {"clips": ["Stand_Old", "Stand_Cold"], "walk": "Walk_Old"}, "body": "male", "hairStyle": "Balding", "beard": "Full", "hair": "#b0a898", "skin": "#e0b290", "eyes": "blue", "complexion": "Old",
		"face": {"Face_Aged": 0.9, "Nose_Wide": 0.6, "Cheeks_Hollow": 0.8, "Ears_Large": 0.6}, "build": {"h": 0.96, "wide": 0.92, "limb": 0.86},
		"outfit": [["Peasant/Body", 1, "#8a8068"], ["Peasant/Arms", 1, "#8a8068"], ["Peasant/Legs", 1, "#7a6c58"], ["Gear/Shawl", 1, "#4a453c"]]},
}

## Beside the roads of the Harrow Wood (scripts/world/byways.gd).
const WAYSIDE := {
	# a cobbler who looks at feet
	"tobin": {"body": "male", "hairStyle": "Balding", "beard": "Moustache", "hair": "#8f8a80", "skin": "#c99872", "eyes": "brown", "complexion": "Old",
		"face": {"Nose_Long": 0.7, "Cheeks_Hollow": 0.4, "Ears_Large": 0.7, "Brow_Heavy": 0.4}, "build": {"h": 0.96, "wide": 0.98, "limb": 0.94, "shoulders": 0.95},
		"outfit": [["Peasant/Body", 2, "#6a5f50"], ["Peasant/Arms", 2, "#6a5f50"], ["Peasant/Legs", 2, "#5c5448"], ["Ranger/Feet", 2, "#5a4430"], ["Gear/Apron", 1, "#4a3424"], ["Gear/Belt", 1, "#3c2e24"], ["Gear/Mantle", 1, "#3a342c"]]},
	# a drover with one eye and a loud voice
	"gunn": {"body": "female", "hairStyle": "Bun", "hair": "#b0a898", "skin": "#b98560", "eyes": "blue", "complexion": "Old",
		"face": {"Face_Aged": 0.9, "Nose_Hump": 0.8, "Jaw_Wide": 0.7, "Brow_Heavy": 0.6}, "build": {"wide": 1.08, "shoulders": 1.08, "limb": 1.08, "h": 0.97},
		"outfit": [["Ranger/Body", 2, "#6d6252"], ["Peasant/Arms", 2, "#5c5448"], ["Gear/Skirt", 1, "#453a30"], ["Ranger/Feet", 1, "#4c4034"], ["Gear/Belt", 1, "#3c2e24"], ["Gear/HalfCloak", 1, "#3a3024"], ["Gear/Eyepatch", 1, "#1f1a17"]]},
	# a farmer who comes to sit by a stone
	"osk": {"body": "male", "hairStyle": "Swept", "beard": "Full", "hair": "#c4beb2", "skin": "#d2a582", "eyes": "blue", "complexion": "Old",
		"face": {"Face_Aged": 1.0, "Cheeks_Hollow": 0.5, "Nose_Wide": 0.5, "Eyes_Large": 0.3}, "build": {"h": 0.99, "wide": 0.95, "limb": 0.92, "shoulders": 0.96},
		"outfit": [["Peasant/Body", 1, "#77705f"], ["Peasant/Arms", 1, "#77705f"], ["Peasant/Legs", 2, "#5c5448"], ["Peasant/Feet", 1, "#4c4034"], ["Gear/Shawl", 1, "#46423a"], ["Gear/HatStraw", 1, "#7a6c4c"]]},
	# a pedlar's boy, fourteen or so
	"pim": {"body": "male", "hairStyle": "Rough", "hair": "#7a4a28", "skin": "#e6c3a6", "eyes": "green", "complexion": "",
		"face": {"Eyes_Large": 0.8, "Ears_Large": 0.9, "Jaw_Wide": -0.6, "Nose_Upturned": 0.4, "Chin_Prominent": -0.3}, "build": {"h": 0.86, "head": 1.1, "shoulders": 0.88, "limb": 0.86, "wide": 0.9},
		"outfit": [["Gear/Tunic", 1, "#4c5148"], ["Peasant/Arms", 1, "#77705f"], ["Peasant/Legs", 1, "#5c5448"], ["Peasant/Feet", 1, "#4c4034"], ["Gear/Belt", 1, "#3c2e24"], ["Gear/Scarf", 1, "#5a3a24"]]},
	# a thin man on a rock
	"dunstan": {"body": "male", "hairStyle": "Wild", "beard": "Short", "hair": "#3a2a1c", "skin": "#d9a77f", "eyes": "hazel", "complexion": "Weathered",
		"face": {"Eyes_Large": 1.0, "Cheeks_Hollow": 0.9, "Nose_Long": 0.6, "Chin_Prominent": -0.4}, "build": {"h": 1.03, "wide": 0.88, "limb": 0.85, "shoulders": 0.9},
		"outfit": [["Peasant/Body", 3, "#6a5648"], ["Peasant/Arms", 3, "#6a5648"], ["Peasant/Legs", 1, "#5c5448"], ["Peasant/Feet", 1, "#4c4034"], ["Gear/Bandage", 1, "#6d6552"]]},
	# she washes for whoever needs a shirt next
	"washer": {"body": "female", "hairStyle": "Long", "hair": "#20201f", "skin": "#c8b8a6", "eyes": "pale", "complexion": "",
		"face": {"Cheeks_Hollow": 0.8, "Cheekbones_High": 0.9, "Nose_Long": 0.5, "Eyes_Large": 0.4}, "build": {"wide": 0.92, "limb": 0.9, "h": 1.02},
		"outfit": [["Gear/Robe", 1, "#3e4644"], ["Gear/Shawl", 1, "#2b302f"]]},
	# two sisters with a door
	"una": {"body": "female", "hairStyle": "Tied Back", "hair": "#6b4a2a", "skin": "#c08a62", "eyes": "brown", "complexion": "Weathered",
		"face": {"Jaw_Wide": 0.6, "Nose_Hump": 0.6, "Brow_Heavy": 0.3}, "build": {"shoulders": 1.06, "limb": 1.06, "wide": 1.02},
		"outfit": [["Peasant/Body", 2, "#5d5548"], ["Peasant/Arms", 2, "#5d5548"], ["Peasant/Legs", 2, "#544c42"], ["Peasant/Feet", 1, "#4c4034"], ["Gear/Belt", 1, "#3c2e24"], ["Gear/Kerchief", 1, "#4a3a2c"]]},
	"ebba": {"body": "female", "hairStyle": "Braid", "hair": "#7c5a34", "skin": "#c08a62", "eyes": "brown", "complexion": "",
		"face": {"Cheeks_Full": 0.7, "Nose_Upturned": 0.5, "Eyes_Large": 0.4}, "build": {"h": 0.94, "wide": 1.08, "deep": 1.08, "limb": 1.05},
		"outfit": [["Peasant/Body", 1, "#6e5a4c"], ["Peasant/Arms", 1, "#77705f"], ["Gear/Skirt", 1, "#41392f"], ["Peasant/Feet", 1, "#4c4034"], ["Gear/Sash", 1, "#4e3324"], ["Gear/Shawl", 1, "#4d4438"]]},
}
## Three whom the wood covered with leaves.
const UNBURIED := {
	"alder": {"body": "male", "hairStyle": "Rough", "beard": "Full", "hair": "#4a3a2a", "skin": "#8f8474", "complexion": "Old", "face": {"Cheeks_Hollow": 1.0, "Nose_Wide": 0.6}, "build": {"shoulders": 1.1, "limb": 1.05},
		"outfit": [["Gear/Tunic", 1, "#40382c"], ["Peasant/Arms", 2, "#4c463c"], ["Peasant/Legs", 1, "#443e34"], ["Ranger/Feet", 1, "#3c342a"], ["Gear/FurMantle", 1, "#2e2822"]]},
	"maud": {"body": "female", "hairStyle": "Long", "hair": "#6a5a44", "skin": "#93897b", "complexion": "Old", "face": {"Cheeks_Hollow": 1.0},
		"outfit": [["Peasant/Body", 1, "#4a4438"], ["Peasant/Arms", 1, "#4a4438"], ["Peasant/Feet", 1, "#3c342a"], ["Gear/Skirt", 1, "#38322a"], ["Gear/HalfCloak", 1, "#3a2a26"]]},
	"edmund": {"body": "male", "hairStyle": "Cropped", "hair": "#a07a48", "skin": "#8d8474", "complexion": "", "face": {"Cheeks_Hollow": 0.9, "Jaw_Wide": -0.3}, "build": {"limb": 0.94},
		"outfit": [["Peasant/Body", 2, "#55503f"], ["Peasant/Arms", 2, "#55503f"], ["Peasant/Legs", 2, "#443e34"], ["Gear/Belt", 1, "#3c2e24"]]},
}

const CREW := [
	{"body": "male", "hairStyle": "Rough", "beard": "Full", "hair": "#3a2418", "skin": "#b07a52", "complexion": "Weathered",
		"face": {"Nose_Wide": 0.8, "Cheeks_Full": 0.6, "Brow_Heavy": 0.7}, "build": {"wide": 1.06, "limb": 1.08},
		"outfit": [["Ranger/Arms", 3, "#847a6c"], ["Ranger/Legs", 2, "#8c8478"], ["Ranger/Feet", 1, "#7a6a5a"], ["Gear/Mail", 1, "#7a7874"], ["Gear/Tabard", 1, "#38201d"], ["Gear/Belt", 1, "#4c3a2c"]]},
	{"body": "female", "hairStyle": "Shaved", "hair": "#6b3e22", "skin": "#d9a77f", "eyes": "grey", "complexion": "Weathered",
		"face": {"Jaw_Wide": 0.8, "Nose_Hump": 0.7, "Cheekbones_High": 0.8}, "build": {"shoulders": 1.06, "limb": 1.10},
		"outfit": [["Ranger/Arms", 2, "#8c8478"], ["Ranger/Legs", 2, "#8c8478"], ["Ranger/Feet", 2, "#8c8478"], ["Gear/Mail", 1, "#7a7874"], ["Ranger/Pauldron", 1, "#7a6a5a"], ["Gear/Belt", 1, "#4c3a2c"], ["Gear/Scarf", 1, "#3a1f1c"]]},
	{"body": "male", "hairStyle": "Swept", "hair": "#a0662f", "skin": "#f1d0b4", "eyes": "green", "complexion": "",
		"face": {"Jaw_Wide": -0.7, "Nose_Long": 0.7, "Ears_Large": 1.0, "Cheeks_Hollow": 0.5}, "build": {"h": 0.97, "limb": 0.90, "wide": 0.94},
		"outfit": [["Peasant/Body", 1, "#8a7c68"], ["Peasant/Arms", 1, "#8a7c68"], ["Peasant/Legs", 2, "#8c8278"], ["Gear/Sash", 1, "#4e2a20"], ["Gear/Kerchief", 1, "#5a241c"]]},
	{"ancestry": "orc", "body": "male", "hairStyle": "Topknot", "hair": "#141010", "skin": "#8a7a6a",
		"face": {"Nose_Wide": 0.5}, "outfit": [["Peasant/Legs", 2, "#8c8278"], ["Peasant/Body", 2, "#8c8272"], ["Peasant/Feet", 2, "#7c7470"], ["Gear/Belt", 1, "#4c3a2c"], ["Ranger/Bracer", 1, "#7a6a5a"]]},
	{"body": "female", "hairStyle": "Braid", "hair": "#141010", "skin": "#7d5136", "eyes": "amber", "complexion": "",
		"face": {"Lips_Full": 0.7, "Cheekbones_High": 0.7, "Nose_Wide": 0.5}, "build": {"limb": 0.98},
		"outfit": [["Peasant/Body", 2, "#8c8272"], ["Peasant/Arms", 1, "#8a7c68"], ["Peasant/Legs", 1, "#7a6c58"], ["Peasant/Feet", 1, "#6c6054"], ["Gear/Sash", 1, "#33343c"], ["Gear/Bandage", 1, "#857c68"]]},
]


## All of them in a row, for pictures and checks.
static func everyone() -> Array:
	return VILLAGE.values() + FOLK + SHIP.values() + CREW
