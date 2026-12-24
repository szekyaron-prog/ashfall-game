class_name Loot
## What bodies, chests and sacks hold (assets/data/loot.json, described there). What is left in each
## lies in state.loot as {id: {thing: how many}}, from the moment it is first opened.

static var _all := {}


static func info(id: String) -> Dictionary:
	if _all.is_empty():
		_all = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/loot.json"))
	return _all.get(id, {"name": id.capitalize(), "kind": "sack", "items": {}})


static func opened(state: Dictionary, id: String) -> bool:
	return state.get("loot", {}).has(id)


static func empty(state: Dictionary, id: String) -> bool:
	return opened(state, id) and (state["loot"][id] as Dictionary).is_empty()


## What is in there now. The first look decides what chance put there, the same for the whole game (run).
static func left(state: Dictionary, id: String, run: String = "") -> Dictionary:
	if not opened(state, id):
		var o := info(id)
		var r := RandomNumberGenerator.new()
		r.seed = hash(run + id)
		var got := {}
		for k in o["items"]:
			var n = o["items"][k]
			got[k] = r.randi_range(int(n[0]), int(n[1])) if n is Array else int(n)
		for m in o.get("maybe", []):
			if r.randf() < float(m[2]):
				got[m[0]] = int(got.get(m[0], 0)) + int(m[1])
		(state.get_or_add("loot", {}) as Dictionary)[id] = got
	return state["loot"][id]


## The things in order: pennies last, the rare ones first.
static func rows(state: Dictionary, id: String) -> Array:
	var ids: Array = left(state, id).keys()
	var place := func(k): return 99 if k == "coin" else -int(Items.info(k).get("rank", 1))
	ids.sort_custom(func(a, b): return [place.call(a), Items.info(a)["name"]] < [place.call(b), Items.info(b)["name"]])
	return ids.map(func(k): return [k, int(state["loot"][id][k])])


## Moves n of a thing (all that fits when n is 0) to the pack. Returns how many went.
static func take(state: Dictionary, id: String, thing: String, n: int = 0) -> int:
	var there: Dictionary = state["loot"][id]
	var has := int(there.get(thing, 0))
	n = mini(has if n <= 0 else mini(n, has), Items.room(state, thing))
	if n <= 0:
		return 0
	Items.gain(state, thing, n)
	if n == has:
		there.erase(thing)
	else:
		there[thing] = has - n
	return n
