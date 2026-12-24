class_name Trade
## Buying and selling (assets/data/traders.json, described there). What a trader has left lies in
## state.traders as {id: {goods, coin, haggled, came}}.

const HAGGLE := 12            # the Difficulty of talking a price down

static var _all := {}


static func info(id: String) -> Dictionary:
	if _all.is_empty():
		_all = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/traders.json"))
	return _all.get(id, {})


static func stall(state: Dictionary, id: String) -> Dictionary:
	var all: Dictionary = state.get_or_add("traders", {})
	if not all.has(id):
		all[id] = {"goods": info(id)["goods"].duplicate(), "coin": int(info(id)["coin"]), "haggled": 0}
	var mine: Dictionary = all[id]
	for flag in info(id).get("later", {}):   # what comes in as the story goes on, once
		var came: Array = mine.get_or_add("came", [])
		if state.get("flags", {}).get(flag, false) and not flag in came:
			came.append(flag)
			for thing in info(id)["later"][flag]:
				mine["goods"][thing] = int(mine["goods"].get(thing, 0)) + int(info(id)["later"][flag][thing])
	return mine


static func _is(thing: String, words: Array) -> bool:
	var o := Items.info(thing)
	return words.any(func(t): return t == o["kind"] or t in o.get("tags", []))


## Why a thing of the player's can't be sold to this one; "" when it can.
static func refuse(state: Dictionary, id: String, thing: String) -> String:
	var o := Items.info(thing)
	if o.get("keep", false) or o["kind"] == "paper":
		return "You need this"
	if int(o.get("value", 0)) <= 0 or _is(thing, info(id).get("wont", [])):
		return "%s has no use for this" % info(id)["name"]
	return ""


## What one of a thing costs the player, or brings when selling. Presence helps, a worried village doesn't.
static func price(state: Dictionary, hero: Dictionary, id: String, thing: String, selling: bool) -> int:
	var worth := float(Items.info(thing).get("value", 0))
	var charm := clampi(Game.trait_mod(hero, "presence"), -1, 3)
	var worry := mini(int(state.get("unease", 0)), 4)
	var talked := int(stall(state, id)["haggled"])      # 1 went well, -1 didn't
	if thing == "coin":
		return 1
	if selling:
		var k := 0.5 + 0.03 * charm - 0.04 * worry + 0.08 * talked + (0.25 if _is(thing, info(id).get("likes", [])) else 0.0)
		return maxi(1, floori(worth * clampf(k, 0.2, 0.9)))
	return maxi(1, ceili(worth * maxf(1.05, 1.3 - 0.05 * charm + 0.12 * worry - 0.15 * talked)))
