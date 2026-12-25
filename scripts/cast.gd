class_name Cast
extends RefCounted
## Everyone the player meets, one entry each: who they are to look at, down to the shape of the nose.
## The words are those of character creation, plus outfit, complexion and build (see People).

const VILLAGE := {
	# the reeve: heavy, grey, a good coat gone thin
	"godric": {"body": "male", "hairStyle": "Balding", "beard": "Full", "hair": "#8a8478", "skin": "#d9a77f", "eyes": "grey", "complexion": "Old",
		"face": {"Jaw_Wide": 0.9, "Cheeks_Full": 0.7, "Nose_Wide": 0.9, "Brow_Heavy": 0.8, "Face_Aged": 0.7},
		"build": {"wide": 1.14, "deep": 1.16, "belly": 1.18, "shoulders": 1.05, "limb": 1.08},
		"outfit": [["Peasant/Body", 3, "#8f8378"], ["Peasant/Arms", 3, "#8f8378"], ["Peasant/Legs", 2, "#8c8278"], ["Peasant/Feet", 1, "#7a6a5a"], ["Gear/Belt", 1, "#4c3a2c"], ["Gear/Cloak", 1, "#332a24"], ["Gear/HatFelt", 1, "#2c2622"]]},
	# the priest: a thin faun who drinks
	"oswin": {"ancestry": "faun", "body": "male", "hairStyle": "Swept", "beard": "Goatee", "hair": "#5a4632", "skin": "#d9a77f", "complexion": "Weathered",
		"face": {"Cheeks_Hollow": 0.6, "Nose_Long": 0.8, "Jaw_Wide": -0.4, "Eyes_Large": 0.4, "Ears_Large": 0.3},
		"build": {"wide": 0.92, "limb": 0.88, "shoulders": 0.93},
		"outfit": [["Peasant/Feet", 1, "#6c6054"], ["Gear/Robe", 1, "#1d1b1a"], ["Gear/Mantle", 1, "#24211f"], ["Gear/Sash", 1, "#5d5648"]]},
	# the shepherd's wife: worn out, hair falling from its knot
	"ismay": {"body": "female", "hairStyle": "Bun", "hair": "#6b4a2a", "skin": "#d9a77f", "eyes": "green", "complexion": "",
		"face": {"Cheeks_Hollow": 0.5, "Eyes_Large": 0.6, "Nose_Long": 0.4, "Lips_Full": -0.3, "Cheekbones_High": 0.6},
		"build": {"wide": 0.94, "limb": 0.92},
		"outfit": [["Peasant/Body", 1, "#8c8478"], ["Peasant/Arms", 1, "#8c8478"], ["Peasant/Feet", 1, "#6c6054"], ["Gear/Skirt", 1, "#3e4038"], ["Gear/ApronWide", 1, "#6d6250"], ["Gear/Scarf", 1, "#4a3a34"]]},
	# the wolf hunter: an orc in furs
	"marta": {"ancestry": "orc", "body": "female", "hairStyle": "Braid", "hair": "#2a211a", "skin": "#7a8a5a", "eyes": "amber",
		"face": {"Nose_Hump": 0.7, "Jaw_Wide": 0.4, "Cheekbones_High": 0.7},
		"outfit": [["Ranger/Body", 3, "#8a8272"], ["Ranger/Arms", 3, "#8f877a"], ["Ranger/Bracer", 1, "#7a6a5a"], ["Ranger/Legs", 2, "#8c8478"], ["Ranger/Feet", 1, "#7a6a5a"], ["Ranger/Belt", 1, "#7a6a5a"], ["Gear/FurMantle", 1, "#4c4036"]]},
	# the alewife: a round halfling
	"bett": {"ancestry": "halfling", "body": "female", "hairStyle": "Tied Back", "hair": "#a89a86", "skin": "#d9a77f", "eyes": "hazel", "complexion": "Weathered",
		"face": {"Cheeks_Full": 0.35, "Nose_Upturned": 0.8, "Nose_Wide": 0.6, "Mouth_Wide": 0.6},
		"build": {"wide": 1.16, "deep": 1.14, "belly": 1.14, "limb": 1.14},
		"outfit": [["Peasant/Body", 3, "#8c7468"], ["Peasant/Arms", 1, "#a09684"], ["Peasant/Feet", 1, "#6c6054"], ["Gear/Skirt", 1, "#4a2c24"], ["Gear/ApronWide", 1, "#857a66"], ["Gear/Scarf", 1, "#5a4436"]]},
	# the gravedigger: an old, slow tortoise
	"mosk": {"ancestry": "galapa", "body": "male", "skin": "#6a5a3a", "eyes": "amber", "build": {"wide": 1.06, "neck": 1.08},
		"outfit": [["Peasant/Body", 2, "#8c8272"], ["Peasant/Arms", 2, "#8c8272"], ["Peasant/Legs", 1, "#7a6c58"], ["Gear/Belt", 1, "#4c3a2c"], ["Gear/Scarf", 1, "#4d463a"], ["Gear/HatStraw", 1, "#8a7a58"]]},
	# the reeve's grandchild, nine years old
	"tibb": {"body": "female", "hairStyle": "Rough", "hair": "#8d6f45", "skin": "#f1d0b4", "eyes": "blue",
		"face": {"Eyes_Large": 1.0, "Cheeks_Full": 0.7, "Nose_Upturned": 0.8, "Jaw_Wide": -0.5, "Nose_Long": -0.6, "Chin_Prominent": -0.4},
		"build": {"h": 0.68, "head": 1.24, "shoulders": 0.86, "limb": 0.92, "wide": 0.94, "legs": 0.95, "neck": 0.9},
		"outfit": [["Gear/Tunic", 1, "#5d5444"], ["Peasant/Arms", 1, "#8c8272"], ["Peasant/Legs", 1, "#7a6c58"], ["Peasant/Feet", 1, "#6c6054"], ["Gear/Belt", 1, "#4c3a2c"], ["Gear/Scarf", 1, "#5c2a22"]]},
}

const FOLK := [
	# a drover with a bad eye
	{"body": "male", "hairStyle": "Cropped", "beard": "Short", "hair": "#3a2418", "skin": "#b07a52", "complexion": "Weathered",
		"face": {"Nose_Hump": 1.0, "Jaw_Wide": 0.8, "Brow_Heavy": 0.9}, "build": {"shoulders": 1.08, "limb": 1.10, "h": 1.03},
		"outfit": [["Gear/Tunic", 1, "#4a4436"], ["Peasant/Arms", 2, "#94897a"], ["Ranger/Legs", 2, "#8c8478"], ["Peasant/Feet", 1, "#6c6054"], ["Gear/Belt", 1, "#4c3a2c"], ["Gear/Eyepatch", 1, "#2a2320"], ["Gear/HalfCloak", 1, "#3a3630"]]},
	# an old widow in black
	{"body": "female", "hairStyle": "Bun", "hair": "#9a948c", "skin": "#d9a77f", "eyes": "grey", "complexion": "Old",
		"face": {"Face_Aged": 1.0, "Cheeks_Hollow": 0.6, "Nose_Long": 0.8, "Lips_Full": -0.6}, "build": {"h": 0.92, "wide": 1.04, "limb": 0.92, "shoulders": 0.92},
		"outfit": [["Peasant/Feet", 2, "#6c6054"], ["Gear/Robe", 1, "#201e1e"], ["Gear/Shawl", 1, "#2e2a28"], ["Gear/Kerchief", 1, "#26231f"]]},
	# a long thin ploughman
	{"body": "male", "hairStyle": "Long", "beard": "Long", "hair": "#77726a", "skin": "#f1d0b4", "eyes": "blue", "complexion": "Old",
		"face": {"Cheeks_Hollow": 0.6, "Nose_Long": 1.0, "Ears_Large": 0.9, "Chin_Prominent": 0.5}, "build": {"h": 1.06, "wide": 0.90, "limb": 0.88, "shoulders": 0.94},
		"outfit": [["Peasant/Body", 1, "#8a8068"], ["Peasant/Arms", 1, "#8a8068"], ["Peasant/Legs", 2, "#8c8278"], ["Gear/HatStraw", 1, "#8a7a58"]]},
	# a young dwarf woman from the forge
	{"ancestry": "dwarf", "body": "female", "hairStyle": "Braid", "hair": "#7a2f1a", "skin": "#d9a77f", "complexion": "",
		"face": {"Cheeks_Full": 0.7, "Nose_Wide": 0.7, "Jaw_Wide": 0.5},
		"outfit": [["Peasant/Body", 2, "#94897a"], ["Peasant/Arms", 2, "#94897a"], ["Peasant/Legs", 2, "#8c8278"], ["Peasant/Feet", 1, "#6c6054"], ["Gear/Apron", 1, "#5a4636"], ["Gear/Gloves", 1, "#4a3a2e"]]},
	# a woodcutter, dark and broad, with a bandaged head
	{"body": "male", "hairStyle": "Wild", "beard": "Full", "hair": "#1a1412", "skin": "#7d5136", "eyes": "brown", "complexion": "",
		"face": {"Nose_Wide": 1.0, "Lips_Full": 0.8, "Jaw_Wide": 0.5}, "build": {"h": 1.05, "shoulders": 1.12, "limb": 1.16, "deep": 1.06},
		"outfit": [["Gear/Tunic", 1, "#4e3a2a"], ["Peasant/Arms", 3, "#8f8378"], ["Peasant/Legs", 1, "#7a6c58"], ["Ranger/Feet", 1, "#7a6a5a"], ["Gear/Belt", 1, "#4c3a2c"], ["Gear/FurMantle", 1, "#3c332b"], ["Gear/Bandage", 1, "#8f8672"]]},
	# the miller's daughter
	{"body": "female", "hairStyle": "Long", "hair": "#d9c08a", "skin": "#f1d0b4", "eyes": "blue", "complexion": "",
		"face": {"Nose_Upturned": 0.6, "Lips_Full": 0.5, "Cheeks_Full": 0.5}, "build": {"h": 0.98},
		"outfit": [["Peasant/Body", 1, "#8c8478"], ["Peasant/Arms", 1, "#a09684"], ["Peasant/Feet", 1, "#6c6054"], ["Gear/Skirt", 1, "#4b4636"], ["Gear/Sash", 1, "#5c4a30"], ["Gear/HalfCloak", 1, "#3b2a26"]]},
]

const SHIP := {
	# Captain Hasp: long, lean, everything about him sharp
	"captain": {"body": "male", "hairStyle": "Tied Back", "beard": "Goatee", "hair": "#141010", "skin": "#d9a77f", "eyes": "pale", "complexion": "Weathered",
		"face": {"Cheeks_Hollow": 0.7, "Cheekbones_High": 1.0, "Nose_Long": 0.9, "Nose_Hump": 0.7, "Chin_Prominent": 0.6, "Jaw_Wide": -0.3, "Brow_Heavy": 0.4}, "build": {"h": 1.05, "wide": 0.94, "limb": 0.94},
		"outfit": [["Peasant/Body", 3, "#6c5c5a"], ["Peasant/Arms", 3, "#6c5c5a"], ["Peasant/Legs", 2, "#7c7470"], ["Peasant/Feet", 2, "#7c7470"], ["Gear/Sash", 1, "#5c1814"], ["Gear/Collar", 1, "#1e1618"], ["Gear/Cloak", 1, "#1c1719"], ["Gear/HatBrim", 1, "#241c18"]]},
	"headsman": {"body": "male", "hairStyle": "none", "skin": "#7d5136", "eyes": "brown", "complexion": "",
		"face": {"Jaw_Wide": 1.2, "Brow_Heavy": 1.2, "Nose_Wide": 1.0, "Nose_Hump": 0.6}, "build": {"h": 1.12, "wide": 1.10, "deep": 1.14, "belly": 1.08, "shoulders": 1.16, "limb": 1.24, "neck": 0.88, "hands": 1.08},
		"outfit": [["Ranger/Legs", 2, "#8c8478"], ["Ranger/Feet", 2, "#8c8478"], ["Gear/Apron", 1, "#3a2620"], ["Ranger/Bracer", 2, "#8c8478"], ["Gear/Coif", 1, "#6a6864"]]},
	"guard": {"body": "male", "hairStyle": "Cropped", "beard": "Moustache", "hair": "#141010", "skin": "#d9a77f", "complexion": "Weathered",
		"face": {"Nose_Hump": 1.0, "Jaw_Wide": 0.6}, "build": {"shoulders": 1.06, "limb": 1.06},
		"outfit": [["Ranger/Arms", 2, "#8c8478"], ["Ranger/Legs", 2, "#8c8478"], ["Ranger/Feet", 2, "#8c8478"], ["Gear/Mail", 1, "#7a7874"], ["Gear/Cuirass", 1, "#827f79"], ["Gear/Vambraces", 1, "#827f79"], ["Gear/Gloves", 1, "#3a2e26"], ["Gear/HatKettle", 1, "#7a776f"]]},
	"gaoler": {"body": "male", "hairStyle": "Balding", "beard": "Long", "hair": "#e6e1d6", "skin": "#d9a77f", "eyes": "blue", "complexion": "Old",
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
