class_name Items
## What the player carries. Things live in state.pack as {id: how many} and what is worn in state.worn as
## {slot: id}; the weapon in hand, the draughts, the oil and some story things keep their older places in
## the state, and are read from there.

const RANKS := [Color8(112, 104, 94), Color8(150, 142, 128), Color8(92, 138, 96), Color8(196, 152, 66)]   # worn, plain, fine, rare
const SLOTS := [["weapon", "Weapon"], ["offhand", "Off hand"], ["head", "Head"], ["body", "Body"], ["hands", "Hands"], ["feet", "Feet"], ["cloak", "Cloak"], ["charm", "Charm"]]
const KINDS := [["", "Everything"], ["weapon", "Weapons"], ["apparel", "Apparel"], ["supply", "Supplies"], ["paper", "Papers"], ["misc", "Odds and Ends"]]

static var _all := {}


static func info(id: String) -> Dictionary:
	if _all.is_empty():
		_all = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/items.json"))
		for w in Game.data["WEAPONS"]:
			var o: Dictionary = Game.data["WEAPONS"][w]
			_all[w] = {"name": o["name"], "kind": "weapon", "slot": "offhand" if w == "roundShield" else "weapon", "look": "weapon", "rank": 2,
				"effect": "%s damage" % String(o["damage"]).trim_suffix(" phy").trim_suffix(" mag"),
				"text": "%s, %s, %s.%s" % [o["trait"], o["range"], o["burden"], (" " + o["feature"]) if o["feature"] != "" else ""]}
	return _all.get(id, {"name": id.capitalize(), "kind": "misc", "look": "sack", "rank": 1, "text": ""})


static func count(state: Dictionary, id: String) -> int:
	match id:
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
		"draught": state["potions"] = int(state.get("potions", 0)) + n
		"oil": state["oil"] = int(state.get("oil", 0)) + n
		_:
			var p: Dictionary = state.get_or_add("pack", {})
			p[id] = maxi(0, int(p.get(id, 0)) + n)


## Everything carried, as [[id, how many], ...]: weapons first, then in the order of KINDS.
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
	return w.get(slot, "rags" if slot == "body" else "")


static func is_worn(state: Dictionary, id: String) -> bool:
	return worn(state, info(id).get("slot", "-")) == id


## Adds what is worn to the character's numbers.
static func dress(stats: Dictionary, state: Dictionary) -> Dictionary:
	for s in SLOTS.slice(1):
		var b: Dictionary = info(worn(state, s[0])).get("bonus", {}) if worn(state, s[0]) != "" else {}
		stats["evasion"] += int(b.get("evasion", 0))
		stats["score"] += int(b.get("score", 0))
		if stats["thr"]:
			stats["thr"] = stats["thr"].map(func(t): return t + int(b.get("thresholds", 0)))
	return stats
