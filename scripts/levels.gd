class_name Levels
## Levels and XP (assets/data/levels.json, described there). XP lies in state.xp, for the whole company. The
## level and what was chosen on the way are part of the character: c.level and c.growth, one entry
## {picks, traits, cards} for each level above 1. state.level repeats the level for whoever only knows
## the state: the companions, who are always of the player's level and choose for themselves.

static var _all := {}
static var _grown := {}      # companion and level -> their character at that level


static func data() -> Dictionary:
	if _all.is_empty():
		_all = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/levels.json"))
	return _all


## The highest level there is in the chapters so far.
static func top() -> int:
	return data()["xp"].size() + 1


static func of(c: Dictionary) -> int:
	return int(c.get("level", 1))


## XP in all at which a level begins.
static func needed(level: int) -> int:
	return 0 if level <= 1 else int(data()["xp"][mini(level, top()) - 2])


## The level that so much XP is good for.
static func reached(xp: int) -> int:
	var n := 1
	while n < top() and xp >= needed(n + 1):
		n += 1
	return n


## Is there a level to be taken?
static func waiting(c: Dictionary, state: Dictionary) -> bool:
	return of(c) < reached(int(state.get("xp", 0)))


## Adds XP, no further than the highest level needs. Returns how much it was.
static func add(state: Dictionary, n: int) -> int:
	var was := int(state.get("xp", 0))
	state["xp"] = clampi(was + n, was, maxi(was, needed(top())))
	return int(state["xp"]) - was


## Damage dice are rolled this many times over: Daggerheart's Proficiency.
static func proficiency(c: Dictionary) -> int:
	return 1 if of(c) < 2 else 2


## "d8+2" with one more d8 for each point of Proficiency above the first.
static func dice(spec: String, c: Dictionary) -> String:
	var s := spec.get_slice(" ", 0)
	var at := s.find("d")
	var more := proficiency(c) - 1
	if at < 0 or more <= 0:
		return s
	return "%d%s" % [maxi(1, int(s.left(at))) + more, s.substr(at)]


## How often an advancement has been taken.
static func times(c: Dictionary, id: String) -> int:
	var n := 0
	for g in c.get("growth", []):
		n += g["picks"].count(id)
	return n


## What a character's growth adds to a trait.
static func trait_plus(c: Dictionary, id: String) -> int:
	var n := 0
	for g in c.get("growth", []):
		n += 1 if id in g.get("traits", []) else 0
	return n


static func cards(c: Dictionary) -> Array:
	var out := []
	for g in c.get("growth", []):
		out.append_array(g.get("cards", []))
	return out


## Can this character use a card at all? Spells need a subclass that casts them.
static func can_use(c: Dictionary, id: String) -> bool:
	var o := Fight.card(id)
	var cls = Game.by_id(Game.data["CLASSES"], c.get("cls"))
	if cls == null or not o.get("domain", "-") in cls["domains"]:
		return false
	var sub = Game.by_id(cls["subclasses"], c.get("subclass"))
	return o.get("roll", "") != "spell" or (sub != null and sub.get("spell") != null)


## Cards that can be chosen when reaching a level.
static func choices(c: Dictionary, level: int) -> Array:
	Fight.card("")
	var have := cards(c)
	return Fight.cards.keys().filter(func(k): return Fight.cards[k] is Dictionary and int(Fight.cards[k].get("level", 1)) in range(2, level + 1) and not k in have and can_use(c, k))


## The character one level further on. choice: {picks, traits, cards}.
static func grown(c: Dictionary, choice: Dictionary) -> Dictionary:
	var out := c.duplicate(true)
	out["level"] = of(c) + 1
	(out.get_or_add("growth", []) as Array).append(choice.duplicate(true))
	return out


## A companion's character at a level.
static func companion(id: String, base: Dictionary, level: int) -> Dictionary:
	var key := "%s%d" % [id, level]
	if not _grown.has(key):
		var c := base
		for choice in data()["companions"].get(id, []).slice(0, level - 1):
			c = grown(c, choice)
		_grown[key] = c
	return _grown[key]


## What a choice brings, in a few words.
static func words(choice: Dictionary) -> String:
	var out := []
	for p in choice["picks"]:
		match p:
			"traits": out.append_array(choice.get("traits", []).map(func(t): return "+1 %s" % String(t).capitalize()))
			"hp": out.append("+1 Hit Point")
			"stress": out.append("+1 Stress slot")
			"evasion": out.append("+1 Evasion")
	for k in choice.get("cards", []):
		out.append(Fight.card(k)["name"])
	return ", ".join(out)


# ---------------- quests and older saves ----------------
## XP for quests that are done and not yet paid: [[amount, title], ...]. A quest is paid once.
static func owed(state: Dictionary) -> Array:
	var paid: Array = state.get_or_add("xp_quests", [])
	var out := []
	for q in Quests.all():
		if int(q.get("xp", 0)) > 0 and not q["id"] in paid and Quests.status(q, state["flags"]) == "done":
			paid.append(q["id"])
			out.append([int(q["xp"]), q["title"]])
	return out


## A game saved before there was XP gets it for what is already done. Returns whether there was any.
static func catch_up(state: Dictionary) -> bool:
	if state.has("xp"):
		return false
	state["xp"] = 0
	for o in data()["old"]:
		if state["flags"].get(o[0], false):
			add(state, int(o[1]))
	for q in owed(state):
		add(state, q[0])
	return int(state["xp"]) > 0


# ---------------- enemies ----------------
## An entry of foes.json at a level. What it says there is meant for its own "level" (1 if it has none).
## From level 2 on the party's dice are doubled, so thresholds jump there.
static func foe(entry: Dictionary, level: int) -> Dictionary:
	var o := entry.duplicate(true)
	var own := int(o.get("level", 1))
	level = clampi(level, 1, top())
	var up := level - own
	o["level"] = level
	o["xp"] = roundi(float(o.get("xp", 5 * own)) * level / own)
	if up == 0:
		return o
	o["hp"] = maxi(2, int(o.get("hp", 3)) + up)
	o["difficulty"] = int(o.get("difficulty", 11)) + up
	o["attack"] = int(o.get("attack", 0)) + up
	var t: Array = o.get("thresholds", [6, 12])
	var jump := (4 if level >= 2 else 0) - (4 if own >= 2 else 0)
	o["thresholds"] = [int(t[0]) + up + jump, int(t[1]) + up * 2 + jump]
	o["more_damage"] = int(o.get("more_damage", 0)) + 2 * up
	return o
