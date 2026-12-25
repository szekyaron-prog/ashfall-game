class_name Items
## What the player carries. Things live in state.pack as {id: how many} and what is worn in state.worn as
## {slot: id}; the weapon in hand, the draughts, the oil and some story things keep their older places in
## the state, and are read from there.

const RANKS := [Color8(112, 104, 94), Color8(150, 142, 128), Color8(92, 138, 96), Color8(196, 152, 66), Color8(178, 74, 52)]   # worn, plain, fine, rare, storied
const SLOTS := [["weapon", "Weapon"], ["offhand", "Off hand"], ["charm", "Charm"], ["head", "Head"], ["shoulders", "Shoulders"], ["cloak", "Cloak"], ["body", "Body"], ["hands", "Hands"], ["legs", "Legs"], ["feet", "Feet"]]
const DRAUGHTS_MAX := 9
const WEAPON_WORTH := {"dagger": 18, "longsword": 60, "battleaxe": 70, "scythe": 110, "crook": 130, "grace": 120, "rapier": 55, "shortbow": 48, "roundShield": 26}
const KINDS := [["", "Everything"], ["weapon", "Weapons"], ["apparel", "Apparel"], ["supply", "Supplies"], ["paper", "Papers"], ["misc", "Odds and Ends"]]

static var _all := {}


static func info(id: String) -> Dictionary:
	if _all.is_empty():
		_all = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/items.json"))
		for w in Game.data["WEAPONS"]:
			var o: Dictionary = Game.data["WEAPONS"][w]
			_all[w] = {"name": o["name"], "kind": "weapon", "slot": "offhand" if w == "roundShield" else "weapon", "look": "weapon", "rank": 2, "value": WEAPON_WORTH.get(w, 40), "tags": ["weapon"],
				"effect": "%s damage" % String(o["damage"]).trim_suffix(" phy").trim_suffix(" mag"),
				"text": "%s, %s, %s.%s" % [o["trait"], o["range"], o["burden"], (" " + o["feature"]) if o["feature"] != "" else ""]}
		_all["roundShield"]["bonus"] = {"score": 1}
	return _all.get(id, {"name": id.capitalize(), "kind": "misc", "look": "sack", "rank": 1, "text": ""})


## Armor made of pieces: {name, pieces, bonus, effect} by set id.
static func set_of(id: String) -> Dictionary:
	var s: String = info(id).get("set", "")
	return {} if s == "" else _all["_sets"][s]


static func pieces_on(state: Dictionary, armor: Dictionary) -> int:
	return armor["pieces"].filter(func(p): return is_worn(state, p)).size()


static func count(state: Dictionary, id: String) -> int:
	match id:
		"coin": return int(state.get("coin", 0))
		"draught": return int(state.get("potions", 0))
		"oil": return int(state.get("oil", 0))
	var flags: Dictionary = state.get("flags", {})
	match id:
		"brass_key": return 1 if flags.get("key", false) and not flags.get("chest", false) else 0
		"writ": return 1 if flags.get("captain_body", false) else 0
		"cloak": return 1 if flags.get("v_buried", false) else 0
		"rags": return 1
	if info(id).has("gone") and flags.get(info(id)["gone"], false):
		return 0
	var n := int(state.get("pack", {}).get(id, 0))
	return maxi(n, 1) if id == state.get("weapon", "") else n   # saves from before the pack only know the weapon in hand


static func has(state: Dictionary, id: String) -> bool:
	return count(state, id) > 0


static func gain(state: Dictionary, id: String, n: int = 1) -> void:
	match id:
		"coin": state["coin"] = maxi(0, int(state.get("coin", 0)) + n)
		"draught": state["potions"] = clampi(int(state.get("potions", 0)) + n, 0, DRAUGHTS_MAX)
		"oil": state["oil"] = int(state.get("oil", 0)) + n
		"brass_key": state["flags"]["key"] = true
		"writ": state["flags"]["captain_body"] = true
		_:
			var p: Dictionary = state.get_or_add("pack", {})
			p[id] = maxi(0, int(p.get(id, 0)) + n)


## How many more of a thing can be taken.
static func room(state: Dictionary, id: String) -> int:
	return DRAUGHTS_MAX - count(state, id) if id == "draught" else 9999


## Everything carried, besides the pennies, as [[id, how many], ...]: weapons first, then in the order of KINDS.
static func held(state: Dictionary, kind: String = "") -> Array:
	var ids := {}
	for id in [state.get("weapon", "")] + state.get("pack", {}).keys() + ["rags", "cloak", "draught", "oil", "writ", "brass_key"]:
		if id != "" and has(state, id):
			ids[id] = true
	var out := []
	for k in KINDS.slice(1):
		for id in ids:
			if info(id)["kind"] == k[0] and (kind == "" or kind == k[0]):
				out.append([id, count(state, id)])
	return out


static func worn(state: Dictionary, slot: String) -> String:
	if slot == "weapon":
		return state.get("weapon", "")
	var w: Dictionary = state.get("worn", {})
	if slot == "cloak" and not w.has("cloak") and has(state, "cloak"):
		return "cloak"
	var id: String = w.get(slot, "")
	return "rags" if id == "" and slot == "body" else id


static func is_worn(state: Dictionary, id: String) -> bool:
	return worn(state, info(id).get("slot", "-")) == id


## Adds what is worn to the character's numbers.
static func dress(stats: Dictionary, state: Dictionary) -> Dictionary:
	var all := []
	var sets := {}
	for s in SLOTS.slice(1):
		var id := worn(state, s[0])
		if id == "":
			continue
		all.append(info(id).get("bonus", {}))
		if info(id).has("set"):
			sets[info(id)["set"]] = set_of(id)
	for k in sets:
		if pieces_on(state, sets[k]) == sets[k]["pieces"].size():
			all.append(sets[k]["bonus"])
	for b in all:
		for k in ["evasion", "score", "stress"]:
			stats[k] = int(stats[k]) + int(b.get(k, 0))
		if stats["thr"] and b.has("thresholds"):
			stats["thr"] = [stats["thr"][0] + int(b["thresholds"][0]), stats["thr"][1] + int(b["thresholds"][1])]
	return stats


## What a worn thing does, in words.
static func effect(id: String) -> String:
	var o := info(id)
	if o.has("effect"):
		return o["effect"]
	var b: Dictionary = o.get("bonus", {})
	var out := []
	if b.get("score", 0) != 0:
		out.append("%s Armor Slot" % UI.fmt(int(b["score"])))
	if b.has("thresholds"):
		out.append("Thresholds %s / %s" % [UI.fmt(int(b["thresholds"][0])), UI.fmt(int(b["thresholds"][1]))])
	if b.get("evasion", 0) != 0:
		out.append("%s Evasion" % UI.fmt(int(b["evasion"])))
	if b.get("stress", 0) != 0:
		out.append("%s Stress slot" % UI.fmt(int(b["stress"])))
	return ", ".join(out)


## The clothes the figure has on: the rags, with whatever covers the same part of the body in their
## place and the rest over them. skip: slots to leave out.
static func outfit(state: Dictionary, skip: Array = []) -> Array:
	var on := []
	var hidden := []
	for s in ["legs", "feet", "body", "hands", "shoulders", "cloak", "head"]:
		if s in skip:
			continue
		var id := worn(state, s)
		if id == "" or id == "rags":
			continue
		for g in info(id).get("wear", []):
			on.append(g)
			hidden.append_array(People.COVERS.get(g[0], []))
	var under: Array = People.OUTFITS["ragged"].filter(func(g): return not People.COVERS.get(g[0], []).any(func(c): return c in hidden))
	return under + on
