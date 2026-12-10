class_name CharacterModel
## Procedural placeholder hero, rebuilt from the creation choices.
## Real character models replace this later; it shows ancestry and class at a glance.

const SKIN_TONES := {
	"default": ["#f1d0b4", "#d9a77f", "#b07a52", "#7d5136", "#4a2e22", "#2b1a14"],
	"clank": ["#8a8f96", "#b08d57", "#6b4b2f", "#5a6a60", "#3c3c42", "#a47a5a"],
	"drakona": ["#5b2c2a", "#2f4a3a", "#2a3c5a", "#6b5a2a", "#1f1f24", "#7a2018"],
	"faerie": ["#b9d7c9", "#c6b5e0", "#e0c3a8", "#9fc0de", "#d7a7b8", "#8fb59a"],
	"firbolg": ["#6a4a35", "#7a8494", "#8b6a4c", "#a9a39a", "#2a2420", "#5a3b2d"],
	"fungril": ["#c9b9a3", "#8a5a44", "#6a7a4a", "#a35a5a", "#5a4a6a", "#d8d0c0"],
	"galapa": ["#5a6a3a", "#4a5a44", "#7a7a4a", "#3a4a3a", "#6a5a3a", "#8a8a6a"],
	"goblin": ["#6f8a4a", "#8aa05a", "#5a6a4a", "#9a8a5a", "#4a6a5a", "#7a5a4a"],
	"infernis": ["#8a2a22", "#9a86a8", "#3a2a4a", "#a04030", "#2a1a1a", "#c9a08a"],
	"katari": ["#c9a06a", "#3a3030", "#e0d6c8", "#8a5a3a", "#6a6a6a", "#d08a3a"],
	"orc": ["#5a7a4a", "#7a8a5a", "#8a7a6a", "#4a5a4a", "#6a5a4a", "#9a8a7a"],
	"ribbet": ["#4a7a3a", "#7aa04a", "#3a5a6a", "#a07a2a", "#7a3a3a", "#2a4a3a"],
	"aetheris": ["#f1d0b4", "#e0c4a8", "#b07a52", "#7d5136", "#c9b6d8", "#f0e2c0"],
	"earthkin": ["#6a6a5a", "#8a7f70", "#5a6a4a", "#a09080", "#4a4a44", "#7a6a5a"],
	"emberkin": ["#d08a5a", "#b5603a", "#8a3a2a", "#e0a070", "#5a2a20", "#c9743a"],
	"skykin": ["#d0dce8", "#b8c4d4", "#e8e4dc", "#9aaac0", "#c0b8d0", "#a0b4c4"],
	"tidekin": ["#8ab4c0", "#6f9aa8", "#4a7a8a", "#a0c8c0", "#3a5a6a", "#7aa098"],
	"simiah": ["#5a4030", "#3a2a22", "#8a6a4a", "#2a2a2a", "#a08060", "#6a5a5a"],
}
const HAIR_COLORS := ["#141010", "#3a2418", "#6b3e22", "#a0662f", "#d9c08a", "#e6e1d6", "#7a1414", "#2a2a3a"]
const HAIR_STYLES := ["Shaved", "Cropped", "Long", "Topknot", "Braided"]

const SHAPE := {
	"clank": [1.0, 1.05], "drakona": [1.12, 1.1], "dwarf": [0.76, 1.3], "elf": [1.1, 0.88], "faerie": [0.85, 0.82],
	"faun": [0.98, 0.95], "firbolg": [1.2, 1.3], "fungril": [0.95, 0.95], "galapa": [0.92, 1.2], "giant": [1.38, 1.32],
	"goblin": [0.62, 0.9], "halfling": [0.64, 0.98], "human": [1.0, 1.0], "infernis": [1.06, 1.0], "katari": [0.98, 0.92],
	"orc": [1.05, 1.22], "ribbet": [0.7, 1.05], "simiah": [0.95, 0.95],
	"gnome": [0.6, 0.95], "aetheris": [1.02, 1.0], "earthkin": [1.08, 1.25], "emberkin": [1.0, 1.0], "skykin": [1.0, 0.92], "tidekin": [1.0, 1.0],
}
# cloth, trim, armor, robe, cape, hood
const LOOK := {
	"bard": ["#5a1420", "#b08a3a", "cloth", false, true, false],
	"druid": ["#2f3a22", "#6a5a3a", "leather", true, false, false],
	"guardian": ["#3a3a40", "#7a1414", "heavy", false, true, false],
	"ranger": ["#2a3328", "#5a4430", "leather", false, true, true],
	"rogue": ["#1a1a1e", "#4a3a30", "cloth", false, true, true],
	"seraph": ["#d9cfbd", "#b08a3a", "heavy", false, true, false],
	"sorcerer": ["#2a1030", "#8a2a5a", "cloth", true, false, false],
	"warrior": ["#4a2a20", "#6a6a70", "heavy", false, false, false],
	"wizard": ["#1c2238", "#a08a50", "cloth", true, false, true],
	"none": ["#4a3e34", "#6a5a3a", "cloth", false, false, false],
}
const SHORT := ["dwarf", "halfling", "goblin", "ribbet"]

const GLOW := Color(3.2, 0.7, 0.35)
const METAL := Color(0.55, 0.55, 0.6)
const DARK_METAL := Color(0.22, 0.22, 0.25)
const LEATHER := Color(0.227, 0.149, 0.094)
const BONE := Color(0.847, 0.8, 0.706)

const MB = preload("res://scripts/mesh_builder.gd")


static func dim(c: Color, k: float) -> Color:
	return Color(c.r * k, c.g * k, c.b * k)


static func model_height(ancestry: String) -> float:
	return SHAPE.get(ancestry, [1.0, 1.0])[0]


static func skin_tones(ancestry: String) -> Array:
	return SKIN_TONES.get(ancestry, SKIN_TONES["default"])


# builder state (one build at a time)
static var m: MeshBuilder
static var head_y: float
static var hr: float
static var eye_col: Color
static var SK: Color


static func ball(r: float, c: Color, x: float, y: float, z: float, a: float = 1, b: float = 1, cc: float = 1, extra: Transform3D = Transform3D.IDENTITY) -> void:
	m.add(MB.sphere(r), c, MB.chain([MB.T(x, y, z), extra, MB.S(a, b, cc)]))


static func eyes(y: float = 0.01, spread: float = 0.042, size: float = 0.016, z: float = NAN) -> void:
	if is_nan(z):
		z = hr * 0.9
	for s in [-1, 1]:
		ball(size, eye_col, s * spread, y, z)


static func ears(length: float, out: float = 1.0) -> void:
	for s in [-1, 1]:
		m.add(MB.cone(0.025, length, 6), SK, MB.chain([MB.T(s * hr * 0.95, 0.01 + length * 0.2, -0.01), MB.RY(s * 0.3), MB.RZ(-s * (PI / 2 - 0.5 * out))]))


static func horn(c: Color, side: float, curl: float = 1.0, length: float = 0.18, r: float = 0.03, base: Vector3 = Vector3.ZERO, rot: Transform3D = Transform3D.IDENTITY) -> void:
	var pts = []
	for i in 9:
		var t = i / 8.0
		pts.append(Vector3(side * (t * 0.09 + sin(t * 2.2) * 0.05 * curl), t * length, -t * t * 0.12 * curl))
	m.push(MB.chain([MB.T(base.x, base.y, base.z), rot]))
	m.add(MB.tube(pts, r, 8, 0.85), c)
	m.pop()


static func tail(c: Color, r: float, length: float, droop: float, base: Vector3) -> void:
	var pts = [Vector3(0, 0, 0), Vector3(0, -0.1 * droop, -0.18), Vector3(0.05, -0.25 * droop, -length * 0.55),
		Vector3(0.12, -0.15 * droop, -length * 0.85), Vector3(0.15, 0.05, -length)]
	var sm = []
	for i in pts.size() - 1:
		for k in 4:
			sm.append((pts[i] as Vector3).lerp(pts[i + 1], k / 4.0))
	sm.append(pts[-1])
	m.pop()  # leave head space
	m.push(MB.T(base.x, base.y, base.z))
	m.add(MB.tube(sm, r, 8, 0.4), c)
	m.pop()
	m.push(MB.T(0, head_y, 0))


static func build(ancestry: String = "human", cls: String = "none", skin: String = "#d9a77f", hair: String = "#3a2418", hair_style: String = "Cropped") -> ArrayMesh:
	var shp: Array = SHAPE.get(ancestry, [1.0, 1.0])
	var h_scale: float = shp[0]
	var w: float = shp[1]
	var look: Array = LOOK.get(cls, LOOK["none"])
	var armor: String = look[2]
	var robe: bool = look[3]
	var cape: bool = look[4]
	var hood: bool = look[5]
	m = MeshBuilder.new()
	var short = ancestry in SHORT
	m.push(MB.S(h_scale * (1.18 if short else 1.0)))

	var clank = ancestry == "clank"
	SK = Color.html(skin)
	if clank:
		SK = Color(minf(1, SK.r * 1.15), minf(1, SK.g * 1.15), minf(1, SK.b * 1.15))
	var SKD = dim(SK, 0.6)
	var HR = Color.html(hair)
	var CL = Color.html(look[0])
	var TR = Color.html(look[1])

	var hip = 0.78 if short else 0.95
	var chest = 1.42
	var shoulder_y = 1.45
	var neck_y = 1.52
	hr = 0.14 if short else 0.115
	head_y = neck_y + hr * 1.25
	var sx = 0.2 * w
	var arm_len = 1.25 if ancestry == "simiah" else 1.0

	# legs
	var leg_c = CL if robe else LEATHER
	for s in [-1, 1]:
		var hipP = Vector3(s * 0.09 * w, hip, 0)
		if ancestry == "faun":
			var knee = Vector3(s * 0.1 * w, hip * 0.6, 0.09)
			var hock = Vector3(s * 0.1 * w, hip * 0.25, -0.08)
			m.limb(hipP, knee, 0.075 * w, HR)
			m.limb(knee, hock, 0.05, HR)
			m.limb(hock, Vector3(s * 0.1 * w, 0.05, 0.02), 0.035, HR)
			ball(0.05, DARK_METAL, s * 0.1 * w, 0.04, 0.03, 1, 0.8, 1.2)
		else:
			var knee = Vector3(s * 0.1 * w, hip * 0.52, 0.02)
			var ankle = Vector3(s * 0.1 * w, 0.08, 0)
			m.limb(hipP, knee, 0.07 * w, leg_c)
			m.limb(knee, ankle, 0.055 * w, leg_c)
			if clank:
				ball(0.06 * w, DARK_METAL, knee.x, knee.y, knee.z)
			var foot = SK if ancestry in ["halfling", "ribbet"] else LEATHER
			ball(0.07, foot, s * 0.1 * w, 0.05, 0.05, w, 0.7, 2.4 if ancestry == "ribbet" else 1.8)
			if not robe and armor != "cloth":
				m.limb(Vector3(s * 0.1 * w, 0.12, 0.01), Vector3(s * 0.1 * w, 0.32, 0.03), 0.065 * w, LEATHER)

	# torso
	var torso_c = METAL if armor == "heavy" else (LEATHER if armor == "leather" else CL)
	ball(0.17 * w, CL, 0, hip + 0.04, 0, 1, 0.7, 0.75)
	m.limb(Vector3(0, hip + 0.12, 0), Vector3(0, chest, 0), 0.17 * w, torso_c, 0.72)
	if armor == "heavy":
		m.add(MB.box(0.2 * w, 0.62, 0.02), CL, MB.T(0, hip + 0.06, 0.13 * w))
		for s in [-1, 1]:
			ball(0.1 * w, METAL, s * sx, shoulder_y + 0.02, 0, 1.2, 0.8, 1.1)
			ball(0.085 * w, DARK_METAL, s * sx * 1.05, shoulder_y - 0.04, 0, 1.25, 0.6, 1.15)
	elif armor == "leather":
		for s in [-1, 1]:
			ball(0.075 * w, LEATHER, s * sx, shoulder_y, 0, 1.2, 0.7, 1.1)
	m.add(MB.torus(0.155 * w, 0.022, 24, 6), LEATHER, MB.chain([MB.T(0, hip + 0.12, 0), MB.S(1, 1, 0.78), MB.RX(PI / 2)]))
	m.add(MB.box(0.05, 0.045, 0.02), TR, MB.T(0, hip + 0.12, 0.125 * w))
	if robe:
		var hh = hip - 0.05
		m.add(MB.cylinder(0.3 * w, 0.16 * w, hh, 18, false), CL, MB.chain([MB.T(0, hh / 2 + 0.05, 0), MB.S(1, 1, 0.8)]))
		m.add(MB.torus(0.3 * w, 0.012, 32, 5), TR, MB.chain([MB.T(0, 0.06, 0), MB.S(1, 1, 0.8), MB.RX(PI / 2)]))
	else:
		m.add(MB.cylinder(0.21 * w, 0.17 * w, 0.24, 14, false), DARK_METAL if armor == "heavy" else CL, MB.chain([MB.T(0, hip - 0.04, 0), MB.S(1, 1, 0.8)]))
	if cape:
		var ch = shoulder_y - 0.1
		m.add(MB.cylinder(0.34 * w, 0.2 * w, ch, 16, false, PI * 0.76, PI * 1.12), dim(CL, 0.7), MB.T(0, ch / 2 + 0.12, -0.02))

	# arms
	var hands = {}
	for s in [-1, 1]:
		var sh = Vector3(s * sx, shoulder_y - 0.02, 0)
		var el = Vector3(s * (sx + 0.06), shoulder_y - 0.3 * arm_len, 0.05 if s == 1 else 0.0)
		var wr = Vector3(s * (sx + 0.05), shoulder_y - 0.56 * arm_len, 0.16 if s == 1 else 0.08)
		var sleeve = METAL if armor == "heavy" else (CL if robe else (LEATHER if armor == "leather" else CL))
		m.limb(sh, el, 0.05 * w, sleeve)
		m.limb(el, wr, 0.043 * w, DARK_METAL if armor == "heavy" else SK)
		if clank:
			ball(0.05 * w, DARK_METAL, el.x, el.y, el.z)
		ball(0.045 * w, HR if ancestry in ["katari", "firbolg"] else SK, wr.x, wr.y - 0.03, wr.z, 1, 1.2, 1)
		hands[s] = Vector3(wr.x, wr.y - 0.04, wr.z)

	# head
	m.limb(Vector3(0, neck_y - 0.06, 0), Vector3(0, neck_y + 0.04, 0), 0.05 * w, SK)
	m.push(MB.T(0, head_y, 0))
	var skull_col = SK
	var skull_scale = Vector3(0.92, 1.05, 1.0)
	if ancestry in ["clank", "infernis"]:
		eye_col = GLOW
	elif ancestry == "katari":
		eye_col = Color.html("#c9a020")
	else:
		eye_col = Color(0.08, 0.06, 0.05)

	var show_hair = true
	match ancestry:
		"elf":
			ears(0.13)
			eyes()
		"infernis":
			eyes()
			ears(0.08)
			for s in [-1, 1]:
				horn(SKD, s, 1.2, 0.22, 0.028, Vector3(s * 0.05, hr * 0.7, 0.03))
			tail(SK, 0.02, 0.5, 1.0, Vector3(0, hip, -0.12))
		"drakona":
			show_hair = false
			eyes(0.02, 0.05, 0.016, hr * 0.8)
			ball(hr * 0.6, SK, 0, -0.03, hr * 0.75, 0.9, 0.7, 1.3)
			for s in [-1, 1]:
				horn(BONE, s, 0.4, 0.26, 0.03, Vector3(s * 0.06, hr * 0.5, -0.03), MB.RX(-0.9))
			for i in 6:
				m.add(MB.cone(0.025, 0.08, 4), SKD, MB.chain([MB.T(0, hr * 0.9 - i * 0.04, -hr * 0.6 - i * 0.02), MB.RX(-0.8)]))
			tail(SK, 0.05, 0.9, 1.6, Vector3(0, hip - 0.05, -0.1))
		"dwarf":
			eyes()
			ball(hr * 0.32, SK, 0, -0.01, hr, 0.8, 1, 0.9)
			m.add(MB.cone(hr * 0.85, hr * 2.2, 10), HR, MB.chain([MB.T(0, -hr * 1.2, hr * 0.5), MB.RX(PI + 0.25)]))
		"faerie":
			eyes(0.01, 0.045, 0.022)
			ears(0.1)
			var wing = Color(0.55, 0.75, 0.85)
			m.pop()
			for s in [-1, 1]:
				for wd in [[0.55, 0.32, 0.25], [0.32, 0.22, -0.55]]:
					m.add(MB.ellipse_plane(wd[0], wd[1]), wing, MB.chain([MB.T(s * (0.06 + wd[0] * 0.45), chest + wd[2] * 0.3, -0.16), MB.RY(s * -0.5), MB.RZ(s * wd[2])]))
			m.push(MB.T(0, head_y, 0))
		"faun":
			eyes()
			ears(0.09)
			for s in [-1, 1]:
				horn(BONE, s, 2.2, 0.16, 0.03, Vector3(s * 0.05, hr * 0.6, 0))
		"firbolg":
			show_hair = false
			skull_col = HR
			eyes(0.03, 0.05, 0.015)
			ball(hr * 0.55, SK, 0, -0.04, hr * 0.78, 1.1, 0.8, 1)
			for s in [-1, 1]:
				horn(BONE, s, -0.3, 0.2, 0.03, Vector3(s * 0.09, hr * 0.5, 0), MB.RZ(-s * 1.1))
				ball(0.035, HR, s * hr * 1.05, 0.02, -0.01, 1.6, 0.6, 0.9)
			m.add(MB.torus(0.025, 0.006, 12, 6), METAL, MB.T(0, -0.07, hr * 1.18))
		"fungril":
			show_hair = false
			eyes(-0.01, 0.04, 0.014)
			m.add(MB.sphere(hr * 2.3, 24, 8, TAU, PI / 2), HR, MB.chain([MB.T(0, hr * 0.55, 0), MB.S(1, 0.6, 1)]))
			m.add(MB.cylinder(hr * 2.3, hr * 2.3, 0.005, 24), Color.html("#e8dcc8"), MB.T(0, hr * 0.55, 0))
			for i in 7:
				var ang = i * 2.1
				ball(0.025, BONE, cos(ang) * hr * 1.3, hr * 1.55 - (i % 3) * 0.04, sin(ang) * hr * 1.3, 1, 0.5, 1)
		"galapa":
			show_hair = false
			eyes(0.02, 0.05, 0.018)
			ball(hr * 0.7, SK, 0, -0.03, hr * 0.55, 1, 0.75, 1)
			m.pop()
			m.add(MB.sphere(0.3 * w, 8, 4, TAU, PI / 2), Color.html("#4a3a22"), MB.chain([MB.T(0, (hip + chest) / 2 + 0.05, -0.08), MB.RX(-PI / 2), MB.S(1, 0.85, 1)]))
			m.push(MB.T(0, head_y, 0))
		"giant":
			eyes(0.01, 0.045, 0.017)
			ball(hr * 0.25, SK, 0, -0.02, hr * 0.98)
			ball(hr * 0.75, SK, 0, -hr * 0.45, hr * 0.25, 1.1, 0.6, 0.9)
		"goblin":
			eyes(0.015, 0.05, 0.03)
			for s in [-1, 1]:
				ball(0.09, SK, s * hr * 1.6, 0.03, -0.02, 1.6, 0.9, 0.12, MB.RY(s * 0.5))
			m.add(MB.cone(0.025, 0.08, 6), SK, MB.chain([MB.T(0, 0, hr), MB.RX(PI / 2)]))
		"halfling":
			eyes()
			for s in [-1, 1]:
				ball(0.03, SK, s * hr * 0.95, 0, 0)
		"katari":
			eyes(0.02, 0.045, 0.019)
			ball(hr * 0.42, SK, 0, -0.04, hr * 0.8, 1.1, 0.7, 0.8)
			for s in [-1, 1]:
				m.add(MB.cone(0.045, 0.1, 4), SK, MB.chain([MB.T(s * hr * 0.65, hr * 0.95, 0), MB.RZ(-s * 0.35)]))
			tail(SK, 0.03, 0.85, 0.5, Vector3(0, hip, -0.12))
		"orc":
			eyes(0.02)
			ball(hr * 0.65, SK, 0, -hr * 0.4, hr * 0.35, 1.1, 0.7, 0.9)
			for s in [-1, 1]:
				m.add(MB.cone(0.014, 0.065, 6), BONE, MB.chain([MB.T(s * 0.04, -hr * 0.35, hr * 0.85), MB.RX(-0.3)]))
			ears(0.06)
		"ribbet":
			show_hair = false
			skull_scale = Vector3(1.35, 0.75, 1.15)
			for s in [-1, 1]:
				ball(0.045, SK, s * 0.07, hr * 0.55, hr * 0.5)
				ball(0.03, Color.html("#d8b020"), s * 0.075, hr * 0.6, hr * 0.75)
		"simiah":
			eyes(0.02)
			skull_col = HR
			ball(hr * 0.55, SKD, 0, -hr * 0.35, hr * 0.65, 1.1, 0.7, 0.8)
			for s in [-1, 1]:
				ball(0.035, SKD, s * hr, 0.01, 0, 0.5, 1, 1)
			tail(HR, 0.025, 0.9, -1.2, Vector3(0, hip, -0.12))
		"clank":
			show_hair = false
			skull_scale = Vector3(0.95, 1.1, 0.95)
			m.add(MB.box(hr * 1.4, 0.022, 0.03), GLOW, MB.T(0, 0.01, hr * 0.88))
			m.add(MB.torus(hr * 0.98, 0.012, 24, 6), DARK_METAL, MB.RY(PI / 2))
			ball(0.025, DARK_METAL, 0, hr * 1.05, 0)
		_:
			eyes()
			for s in [-1, 1]:
				ball(0.025, SK, s * hr * 0.97, 0, 0, 0.6, 1, 1)
	ball(hr, skull_col, 0, 0, 0, skull_scale.x, skull_scale.y, skull_scale.z)

	if show_hair and hair_style != "Shaved":
		m.add(MB.sphere(hr * 1.07, 20, 8, TAU, PI * 0.55), HR, MB.chain([MB.T(0, 0.005, -0.01), MB.RX(-0.35)]))
		match hair_style:
			"Long":
				m.add(MB.capsule(hr * 0.82, hr * 2.2), HR, MB.chain([MB.T(0, -hr * 1.2, -hr * 0.55), MB.S(1, 1, 0.5)]))
			"Topknot":
				ball(hr * 0.38, HR, 0, hr * 1.15, -hr * 0.3)
			"Braided":
				for i in 6:
					ball(hr * 0.22 * (1 - i * 0.08), HR, 0, -hr * 0.4 - i * hr * 0.34, -hr * 0.95 - i * 0.012)
	if hood and not ancestry in ["fungril", "drakona", "firbolg"]:
		var hc = dim(CL, 0.8)
		ball(hr * 1.22, hc, 0, 0.025, -0.045, 1.02, 1.08, 1)
		m.add(MB.cone(hr * 1.5, hr * 2.2, 16), hc, MB.T(0, -hr * 1.0, -0.05))
	m.pop()  # head

	# weapons
	var R: Vector3 = hands[1]
	var L: Vector3 = hands[-1]
	match cls:
		"warrior":
			_sword(R, 0.85, 0.045, MB.RX(0.35), TR)
		"guardian":
			_axe(R, 0.9, MB.RX(0.3), METAL, true)
		"bard":
			_sword(R, 0.72, 0.018, MB.RX(0.5), TR)
			_sword(L, 0.2, 0.025, MB.RX(0.4), TR)
		"rogue":
			_sword(R, 0.28, 0.03, MB.RX(PI - 0.3), TR)
			_sword(L, 0.22, 0.025, MB.RX(PI - 0.3), TR)
		"seraph":
			_axe(R, 0.6, MB.RX(0.3), TR)
			_shield(L, 0.18)
		"druid":
			_staff(R, 1.2, MB.RX(0.06), false)
			_shield(L, 0.16)
		"wizard":
			_staff(R, 1.55, MB.RX(0.05))
		"sorcerer":
			_staff(R, 1.1, MB.RX(0.1))
			ball(0.05, GLOW, L.x, L.y + 0.08, L.z)
		"ranger":
			m.push(MB.chain([MB.T(L.x, L.y + 0.05, L.z), MB.RY(PI / 2)]))
			m.add(MB.torus(0.45, 0.012, 24, 5, PI * 0.75), Color.html("#3a2214"), MB.RZ(PI * 0.625 - PI))
			m.add(MB.cylinder(0.002, 0.002, 0.83, 4), BONE, MB.T(-0.18, 0, 0))
			m.pop()
			m.add(MB.cylinder(0.04, 0.05, 0.45, 10), LEATHER, MB.chain([MB.T(0.1, chest - 0.05, -0.16), MB.RZ(-0.4)]))
	m.pop()
	var out = m.to_mesh()
	m = null
	return out


static func _sword(at: Vector3, length: float, wid: float, rot: Transform3D, trim: Color, c: Color = METAL) -> void:
	m.push(MB.chain([MB.T(at.x, at.y, at.z), rot]))
	m.add(MB.box(wid, length, 0.01), c, MB.T(0, length / 2 + 0.06, 0))
	m.add(MB.cone(wid * 0.7, wid * 2, 4), c, MB.chain([MB.T(0, length + 0.06 + wid, 0), MB.S(1, 1, 0.2)]))
	m.add(MB.box(wid * 4.5, 0.02, 0.03), trim, MB.T(0, 0.05, 0))
	m.add(MB.cylinder(0.014, 0.014, 0.12, 8), LEATHER)
	m.add(MB.sphere(0.022, 10, 8), trim, MB.T(0, -0.07, 0))
	m.pop()


static func _staff(at: Vector3, length: float, rot: Transform3D, crystal: bool = true) -> void:
	m.push(MB.chain([MB.T(at.x, at.y, at.z), rot]))
	m.add(MB.cylinder(0.02, 0.016, length, 8), Color.html("#2a1a12"), MB.T(0, length * 0.35, 0))
	if crystal:
		m.add(MB.sphere(0.055, 4, 2), GLOW, MB.chain([MB.T(0, length * 0.85 + 0.06, 0), MB.S(1, 1.6, 1)]))
		m.add(MB.torus(0.06, 0.008, 12, 5, PI * 1.4), DARK_METAL, MB.chain([MB.T(0, length * 0.85 + 0.04, 0), MB.RZ(PI * 1.2)]))
	else:
		m.add(MB.sphere(0.07, 6, 4), Color.html("#4a6a2a"), MB.T(0, length * 0.82, 0))
	m.pop()


static func _axe(at: Vector3, length: float, rot: Transform3D, c: Color = METAL, double: bool = false) -> void:
	m.push(MB.chain([MB.T(at.x, at.y, at.z), rot]))
	m.add(MB.cylinder(0.016, 0.016, length, 8), LEATHER, MB.T(0, length * 0.3, 0))
	for d in ([1, -1] if double else [1]):
		m.add(MB.cylinder(0.12, 0.05, 0.02, 3), c, MB.chain([MB.T(d * 0.1, length * 0.75, 0), MB.RZ(d * PI / 2), MB.RY(PI / 6)]))
	m.pop()


static func _shield(at: Vector3, r: float) -> void:
	m.push(MB.chain([MB.T(at.x - 0.06, at.y, at.z), MB.RY(-PI / 2 + 0.2), MB.RX(PI / 2)]))
	m.add(MB.cylinder(r, r, 0.025, 24), Color.html("#3a2618"))
	m.add(MB.torus(r, 0.012, 24, 5), DARK_METAL, MB.RX(PI / 2))
	m.add(MB.sphere(0.04, 10, 8), METAL, MB.chain([MB.T(0, 0.02, 0), MB.S(1, 0.6, 1)]))
	m.pop()


## Stone pedestal with a glowing rune ring.
static func pedestal() -> ArrayMesh:
	var pm = MeshBuilder.new()
	var stone = Color.html("#1c1819")
	pm.add(MB.cylinder(0.82, 0.76, 0.16, 12), stone, MB.T(0, -0.08, 0))
	pm.add(MB.cylinder(1.0, 0.94, 0.12, 12), dim(stone, 0.8), MB.T(0, -0.22, 0))
	pm.add(MB.disc(0.66, 48, 0.635), Color(2.0, 0.22, 0.1), MB.T(0, 0.003, 0))
	for i in 12:
		var a = i / 12.0 * TAU
		pm.add(MB.box(0.045, 0.002, 0.08), Color(2.2, 0.3, 0.12), MB.chain([MB.T(cos(a) * 0.72, 0.004, sin(a) * 0.72), MB.RY(-a + PI / 2)]))
	return pm.to_mesh()
