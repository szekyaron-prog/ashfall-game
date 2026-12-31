class_name Quests
## Reads the quests (assets/data/quests*.json) against what the player has done.
## Conditions ("when", "until", "done", "failed") are flags in state.flags: "a" is one flag, "a|b" either,
## ["a", "b|c"] a and one of the others. A stage is a lead while it is open and its "until" is not met.

const FILES := ["res://assets/data/quests_prologue.json", "res://assets/data/quests.json", "res://assets/data/quests_byways.json"]
const KINDS := [["main", "Main Quests"], ["side", "Side Quests"], ["companion", "Companion Quests"]]
const COLOURS := {"main": Color8(224, 178, 88), "side": Color8(168, 186, 196), "companion": Color8(196, 116, 92)}
## The flag that says a chapter has begun. A quest never shows before its chapter.
const CHAPTER_FLAGS := {"Prologue": "awake", "Dunmarrow": "v_arrive"}

static var _all := []
static var _clues := {}


static func all() -> Array:
	if _all.is_empty():
		for f in FILES:
			if FileAccess.file_exists(f):
				_all.append_array(JSON.parse_string(FileAccess.get_file_as_string(f))["quests"])
	return _all


static func by_id(id: String) -> Dictionary:
	for q in all():
		if q["id"] == id:
			return q
	return {}


static func met(cond, flags: Dictionary) -> bool:
	if cond is Array:
		return cond.all(func(c): return met(c, flags))
	return Array(String(cond).split("|")).any(func(f): return flags.get(f.strip_edges(), false))


static func _blank(cond) -> bool:
	return cond == null or (cond is Array or cond is String) and cond.is_empty()


## "" (not known yet), "open", "done" or "failed".
static func status(q: Dictionary, flags: Dictionary) -> String:
	var begun: String = CHAPTER_FLAGS.get(q.get("chapter", ""), "")
	if begun != "" and not flags.get(begun, false):
		return ""
	if not _blank(q.get("when")) and not met(q["when"], flags):
		return ""
	if not _blank(q.get("done")) and met(q["done"], flags):
		return "done"
	if not _blank(q.get("failed")) and met(q["failed"], flags):
		return "failed"
	return "open"


## The stages the player has reached, in file order.
static func stages(q: Dictionary, flags: Dictionary) -> Array:
	return q.get("stages", []).filter(func(s): return _blank(s.get("when")) or met(s["when"], flags))


## Everything there is to follow up right now: stages with a hint. Never empty while a quest has an open stage.
static func leads(q: Dictionary, flags: Dictionary) -> Array:
	var open := stages(q, flags)
	var live := open.filter(func(s): return s.get("hint", "") != "" and (_blank(s.get("until")) or not met(s["until"], flags)))
	return live if not live.is_empty() else open.slice(-1)


static func hint(q: Dictionary, flags: Dictionary) -> String:
	var l := leads(q, flags)
	return "" if l.is_empty() else l[0].get("hint", "")


## How the quest ended.
static func ending(q: Dictionary, flags: Dictionary) -> String:
	var t = q.get("failed_text" if status(q, flags) == "failed" else "done_text", "")
	if t is Array:
		for o in t:
			if _blank(o.get("when")) or met(o["when"], flags):
				return o["text"]
		return ""
	return t


static func clue_text(id: String) -> String:
	if _clues.is_empty():
		_clues = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/dunmarrow.json"))["clues"]
	return _clues.get(id, "")


static func clues(q: Dictionary, flags: Dictionary) -> Array:
	return q.get("clues", []).filter(func(c): return flags.get("clue_" + c, false)).map(clue_text)


static func list(kind: String, state: Dictionary, want: Array = ["open"]) -> Array:
	return all().filter(func(q): return q["kind"] == kind and status(q, state["flags"]) in want)


## The quest whose hint and marks are on the screen: the chosen one, or the first main quest of the newest chapter.
static func tracked(state: Dictionary) -> Dictionary:
	var q := by_id(state.get("track", ""))
	if not q.is_empty() and status(q, state["flags"]) == "open":
		return q
	for k in KINDS:
		var l := list(k[0], state)
		for o in l:
			if o["chapter"] == l[-1]["chapter"]:
				return o
	return {}


## What is known of every quest, to notice changes: {id: [status, stages, clues]}.
static func snapshot(state: Dictionary) -> Dictionary:
	var out := {}
	for q in all():
		var s := status(q, state["flags"])
		if s != "":
			out[q["id"]] = [s, stages(q, state["flags"]).size(), clues(q, state["flags"]).size()]
	return out


## What changed between two snapshots, as [[words, quest], ...].
static func news(was: Dictionary, now: Dictionary) -> Array:
	var out := []
	for id in now:
		var q := by_id(id)
		if not was.has(id):
			if now[id][0] == "open":
				out.append(["New quest", q])
		elif was[id][0] != now[id][0]:
			out.append(["Quest finished" if now[id][0] == "done" else "Quest closed", q])
		elif was[id] != now[id] and now[id][0] == "open":
			out.append(["Journal updated", q])
	return out
