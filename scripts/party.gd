class_name Party
## Who has joined the player and who walks along. Who they are is in assets/data/companions.json
## and hearts.json; how they
## are doing is in the save: state.party holds the ids walking along, in order, and state.companions
## holds {id: {hp, stress, hope, armor, weapon, worn, nights}} with the same meaning as the player's own
## keys (hp and armor are what is left). A missing key means full, or fresh.

const IDS := ["marta", "oswin", "ismay", "nettle", "nine", "cael", "ilka", "sabeth"]
const WALKING := 3           # besides the player
const FEAR_MAX := 6          # rests hand the enemy no more than this for the next fight
const SHORT_RESTS := 3       # between two long ones

static var _all := {}


static func data() -> Dictionary:
	if _all.is_empty():
		_all = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/companions.json"))
		Acting.mark(_all, "companions")
		var two := Hearts.data()        # those who can be loved have a file of their own
		for id in Hearts.IDS:
			_all[id] = two[id]
		_all["nights"] = two["nights"] + _all["nights"]
	return _all


static func sheet(id: String) -> Dictionary:
	return data().get(id, {}) if id in IDS else {}


static func character(id: String) -> Dictionary:
	return sheet(id).get("character", {})


## What people call them.
static func called(id: String) -> String:
	return String(character(id).get("name", id.capitalize())).trim_prefix("Brother ").split(" ")[0]


## What someone does, in one word: their class, or what they call it themselves.
static func calling(id: String, s: Dictionary) -> String:
	return sheet(id).get("calling", String(s["cls"]["name"]) if s["cls"] else "")


# ---------------- who is here ----------------
static func active(state: Dictionary) -> Array:
	return state.get("party", [])


## Everyone who has joined and not left again, in the order of IDS.
static func joined(state: Dictionary) -> Array:
	return IDS.filter(func(id): return has(state, id))


static func has(state: Dictionary, id: String) -> bool:
	var f: Dictionary = state.get("flags", {})
	return f.get("joined_" + id, false) and not f.get("left_" + id, false)


static func full(state: Dictionary) -> bool:
	return active(state).size() >= WALKING


## Takes someone in. Returns false if there was no room beside the player, and they wait at the camp.
static func join(state: Dictionary, id: String) -> bool:
	state["flags"]["joined_" + id] = true
	record(state, id)
	return walk(state, id)


static func walk(state: Dictionary, id: String) -> bool:
	var p: Array = state.get_or_add("party", [])
	if not id in p:
		if p.size() >= WALKING:
			return false
		p.append(id)
	return true


static func stay(state: Dictionary, id: String) -> void:
	(state.get_or_add("party", []) as Array).erase(id)


static func leave(state: Dictionary, id: String) -> void:
	stay(state, id)
	state["flags"]["left_" + id] = true


# ---------------- how they are ----------------
## What the save knows about someone, filled up with what a fresh one has.
static func record(state: Dictionary, id: String) -> Dictionary:
	var r: Dictionary = (state.get_or_add("companions", {}) as Dictionary).get_or_add(id, {})
	if not r.has("weapon"):
		r["weapon"] = sheet(id)["weapon"]
	if not r.has("worn"):
		r["worn"] = {"offhand": sheet(id)["offhand"]} if sheet(id).has("offhand") and Items.info(sheet(id)["offhand"]).get("slot", "") == "offhand" else {}
	var s := stats(state, id)
	r.merge({"hp": s["hp"], "stress": 0, "hope": 2, "armor": s["score"], "nights": 0})
	return r


## The numbers of someone as Game.derive gives them, with what they wear.
static func stats(state: Dictionary, id: String) -> Dictionary:
	var o := sheet(id)
	var s := Game.derive(o["character"], not o.get("class_armor", true))
	var r: Dictionary = state.get("companions", {}).get(id, {})
	var worn: Dictionary = (r.get("worn", {}) as Dictionary).duplicate()
	if o.get("offhand", "") == "roundShield" and o.get("class_armor", true):   # derive has counted it already
		if worn.get("offhand", "") == "roundShield" or not r.has("worn"):
			worn.erase("offhand")
		else:
			s["score"] = int(s["score"]) - 1
	return Items.dress(s, {"worn": worn, "weapon": r.get("weapon", ""), "pack": {}, "flags": {}})


## What someone has on or in hand in a slot, "" for nothing of note.
static func worn(state: Dictionary, id: String, slot: String) -> String:
	var r := record(state, id)
	return String(r["weapon"]) if slot == "weapon" else String(r["worn"].get(slot, ""))


## The entry for Actor.person: their looks, with what they have been given to wear over their own clothes.
static func look(state: Dictionary, id: String) -> Dictionary:
	var o := sheet(id)
	var c: Dictionary = (Cast.VILLAGE[id] if o.has("cast") else o["character"]).duplicate()
	c["ancestry"] = o["character"]["ancestry"]
	var on := []
	var hidden := []
	if has(state, id):
		for s in ["legs", "feet", "body", "hands", "shoulders", "cloak", "head"]:
			for g in Items.info(worn(state, id, s)).get("wear", []) if worn(state, id, s) != "" else []:
				on.append(g)
				hidden.append_array(People.COVERS.get(g[0], []))
		if worn(state, id, "body") == "":
			on = o.get("armor_look", []) + on
	c["outfit"] = (c["outfit"] as Array).filter(func(g): return not People.COVERS.get(g[0], []).any(func(k): return k in hidden)) + on
	return c


## Hands someone a thing from the pack to wear, eat or drink, or takes back what they have on.
static func give(w, id: String, thing: String) -> bool:
	var r := record(w.state, id)
	var o := Items.info(thing)
	if o.has("use") or thing == "draught":
		var s := stats(w.state, id)
		var hurt := int(s["hp"]) - int(r["hp"])
		var heal: Array = o.get("heal", [1, 4] if thing == "draught" else [0, 0])
		var bent := int(s["score"]) - int(r["armor"])
		if not Items.has(w.state, thing) or not ((int(heal[1]) > 0 and hurt > 0) or (o.has("calm") and int(r["stress"]) > 0) or (o.has("mend") and bent > 0)):
			w.note("%s doesn't need it now" % called(id))
			return false
		Items.gain(w.state, thing, -1)
		r["hp"] = int(r["hp"]) + mini(hurt, randi_range(int(heal[0]), int(heal[1])))
		r["stress"] = maxi(0, int(r["stress"]) - int(o.get("calm", 0)))
		r["armor"] = int(r["armor"]) + mini(bent, int(o.get("mend", 0)))
		Sfx.play("pickup", -10.0, 0.8)
		return true
	var slot: String = o.get("slot", "")
	if slot == "" or o.get("fixed", false):
		return false
	var marked := int(stats(w.state, id)["score"]) - int(r["armor"])
	var was := worn(w.state, id, slot)
	if was == thing:
		if slot == "weapon":
			w.note("%s wants something to hold" % called(id))
			return false
		r["worn"].erase(slot)
		Items.gain(w.state, thing)
	else:
		if not Items.has(w.state, thing) or thing in ["cloak", "rags"]:
			return false
		if Items.is_worn(w.state, thing) and Items.count(w.state, thing) <= 1:
			w.wear(thing)   # the player takes it off first
		Items.gain(w.state, thing, -1)
		if was != "":
			Items.gain(w.state, was)
		if slot == "weapon":
			r["weapon"] = thing
		else:
			r["worn"][slot] = thing
	var s := stats(w.state, id)
	r["armor"] = maxi(0, int(s["score"]) - marked)
	r["stress"] = mini(int(r["stress"]), int(s["stress"]))
	Sfx.play("pickup", -9.0, 0.8)
	return true


## Everyone who fell gets up again.
static func after_fight(w) -> void:
	for id in active(w.state):
		var r := record(w.state, id)
		r["hp"] = maxi(1, int(r["hp"]))
	w.state["hp"] = maxi(1, int(w.state["hp"]))


# ---------------- rest ----------------
## "you" and the ids of everyone who rests along.
static func resting(state: Dictionary, long: bool) -> Array:
	return ["you"] + (joined(state) if long else active(state).duplicate())


static func can_rest_short(state: Dictionary) -> bool:
	return int(state.get("short_rests", 0)) < SHORT_RESTS


## The Hit Points, Stress and so on of "you" or a companion, and the most they can be.
static func _of(w, id: String) -> Array:
	return [w.state, w.stats] if id == "you" else [record(w.state, id), stats(w.state, id)]


## Is there any point in this now?
static func useful(w, id: String, move: String) -> bool:
	var q := _of(w, id)
	match move:
		"wounds": return int(q[0]["hp"]) < int(q[1]["hp"])
		"stress": return int(q[0]["stress"]) > 0
		"armor": return int(q[0]["armor"]) < int(q[1]["score"])
	return int(q[0]["hope"]) < 6


## One thing done during a rest. together: how many prepare. Returns how much it did.
static func tend(w, id: String, move: String, long: bool, together: int = 1) -> int:
	var q := _of(w, id)
	var r: Dictionary = q[0]
	var s: Dictionary = q[1]
	var n := 99 if long else randi_range(1, 4) + 1
	var was := int(r[{"wounds": "hp", "prepare": "hope"}.get(move, move)])
	match move:
		"wounds": r["hp"] = mini(int(s["hp"]), was + n)
		"stress": r["stress"] = maxi(0, was - n)
		"armor":
			r["armor"] = mini(int(s["score"]), was + n)
			if id == "you":
				r["dents"] = maxi(0, int(s["score"]) - int(r["armor"]))
		"prepare": r["hope"] = mini(6, was + (2 if together > 1 else 1))
	return absi(int(r[{"wounds": "hp", "prepare": "hope"}.get(move, move)]) - was)


## Time passes: the enemy gets some Fear for it, and everyone who came along gets to know the others.
static func rested(state: Dictionary, long: bool) -> void:
	var fear := randi_range(1, 4) + (1 + active(state).size() if long else 0)
	state["fear"] = mini(FEAR_MAX, int(state.get("fear", 0)) + fear)
	if long:
		state["short_rests"] = 0
		state["long_rests"] = int(state.get("long_rests", 0)) + 1
		for id in joined(state):
			record(state, id)["nights"] = int(record(state, id)["nights"]) + 1
	else:
		state["short_rests"] = int(state.get("short_rests", 0)) + 1
