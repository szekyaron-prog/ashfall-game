extends Node
## Global state (autoload "Game"): rules data, settings, saves, navigation.

const TITLE := ["Ashfall", "of the", "Last Vigil"]  # working title
var VERSION := str(ProjectSettings.get_setting("application/config/version", "0.0"))
const SAVE_PATH := "user://save.json"
const TEST_PATH := "user://save_test.json"  # used with --test and --shots, so test runs never touch real saves

const DEFAULT_SETTINGS := {"goreLevel": 3, "aiAggro": 2, "diceShow": 0, "autoEnd": 0, "envDamage": 2, "hud": 1, "subs": 1,
	"fps": 60, "fullscreen": 0, "brightness": 3, "grain": 1, "master": 4, "music": 3, "sfx": 4, "voice": 5,
	"diceSfx": 1, "diceHope": 0, "diceFear": 1, "camSpeed": 3, "edgePan": 0, "headBob": 2, "view": 0}

var data = {}
var settings = {}
var saves = []
var main: Node  # set by main.gd
var testing := false     # dice throw themselves, the mouse is never captured
var story_speed := 1.0   # cutscene speed, raised by tests
var save_path := SAVE_PATH
var _opening := {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--test" or a.begins_with("--shots="):
			testing = true
			save_path = TEST_PATH
		elif a.begins_with("--speed="):
			story_speed = maxf(0.1, float(a.split("=")[1]))
	var f = FileAccess.open("res://assets/data/daggerheart.json", FileAccess.READ)
	data = JSON.parse_string(f.get_as_text())
	var store = {}
	if FileAccess.file_exists(save_path):
		var sf = FileAccess.open(save_path, FileAccess.READ)
		var parsed = JSON.parse_string(sf.get_as_text())
		if parsed is Dictionary:
			store = parsed
	settings = DEFAULT_SETTINGS.duplicate()
	settings.merge(store.get("settings", {}), true)
	for k in settings:
		settings[k] = int(settings[k])
	saves = store.get("saves", [])
	# a new version of the game leaves a copy of the saves as they were
	var copy := save_path.replace(".json", "_before_%s.json" % VERSION)
	if not store.is_empty() and store.get("version", "") != VERSION and not testing and not FileAccess.file_exists(copy):
		DirAccess.copy_absolute(save_path, copy)
	apply_settings(false)


func write_store() -> void:
	var f = FileAccess.open(save_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"version": VERSION, "settings": settings, "saves": saves}, " "))


func apply_settings(save: bool = true) -> void:
	Engine.max_fps = int(settings["fps"])
	var fs = int(settings["fullscreen"]) == 1
	var mode = DisplayServer.window_get_mode()
	var is_fs = mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if fs != is_fs and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fs else DisplayServer.WINDOW_MODE_WINDOWED)
	if main:
		main.apply_look()
	if is_instance_valid(Sfx) and Sfx.is_node_ready():
		Sfx.apply_volumes()
	if save:
		write_store()


func toggle_fullscreen() -> void:
	settings["fullscreen"] = 0 if int(settings["fullscreen"]) == 1 else 1
	apply_settings()


func go(screen: String, params: Dictionary = {}) -> void:
	main.go(screen, params)


func quit() -> void:
	get_tree().quit()


## Adds a save to the front of the list. Each run keeps one auto save; Merciless keeps one slot.
func store_save(entry: Dictionary) -> void:
	entry["date"] = Time.get_datetime_string_from_system()
	var run = entry.get("run", "")
	var single: bool = entry.get("path", "") == "Merciless"
	saves = saves.filter(func(s): return run == "" or s.get("run", "") != run or not (single or (s.get("kind") == "Auto Save" and entry["kind"] == "Auto Save")))
	saves.push_front(entry)
	saves = saves.slice(0, 12)
	write_store()


## Continues a saved game where it was left.
func resume(sv: Dictionary) -> void:
	var st: Dictionary = sv.get("state", {})
	var p := {"character": sv["character"], "path": sv["path"], "state": st, "run": sv.get("run", "")}
	go({"ship": "intro", "village": "village", "hollow": "hollow", "burrow": "hollow", "greatwood": "greatwood", "cult": "cult", "camp": "camp"}.get(st.get("zone", "ship"), "wild"), p)


## Texts of the opening chapter.
func opening() -> Dictionary:
	if _opening.is_empty():
		_opening = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/opening.json"))
	return _opening


func trait_mod(c: Dictionary, id: String) -> int:
	var v = c.get("traits", {}).get(id)
	return (int(v) if v != null else 0) + Levels.trait_plus(c, id)


func by_id(arr: Array, id) -> Variant:
	for x in arr:
		if x["id"] == id:
			return x
	return null


## Evasion, hit points, stress, thresholds and armor of a character.
## The level counts: thresholds rise with it, and so does what was chosen on the way (levels.gd).
## rags: the class armor is only for show in character creation; the story starts without any.
const RAGS := {"name": "Prisoner's Rags", "thresholds": [4, 9], "score": 0, "feature": "", "evasion": 0}

func derive(c: Dictionary, rags: bool = false) -> Dictionary:
	var cls = by_id(data["CLASSES"], c["cls"])
	var sub = null
	if cls:
		sub = by_id(cls["subclasses"], c["subclass"])
	var armor = (RAGS if rags else data["ARMOR"][cls["armor"]]) if cls else null
	var ev = int(cls["evasion"] + armor["evasion"]) if cls else 0
	if c["ancestry"] == "simiah":
		ev += 1
	var hp = int(cls["hp"]) if cls else 0
	if c["ancestry"] == "giant":
		hp += 1
	var sid: String = sub["id"] if sub else ""
	if sid == "war":
		hp += 1
	var stress = 6 + (1 if c["ancestry"] == "human" else 0) + (1 if sid == "vengeance" else 0)
	var thr = null
	if armor:
		thr = [int(armor["thresholds"][0]) + Levels.of(c), int(armor["thresholds"][1]) + Levels.of(c)]
		if sid == "stalwart":
			thr = [thr[0] + 1, thr[1] + 1]
		if c["ancestry"] in ["galapa", "earthkin"]:
			thr = [thr[0] + 1, thr[1] + 1]
	var score = (int(armor["score"]) if armor else 0) + (1 if cls and not rags and "roundShield" in cls["weapons"] else 0)
	if armor and not rags and c["ancestry"] == "earthkin":
		score += 1
	hp += Levels.times(c, "hp")
	stress += Levels.times(c, "stress")
	ev += Levels.times(c, "evasion")
	return {"cls": cls, "sub": sub, "armor": armor, "evasion": ev, "hp": hp, "stress": stress, "thr": thr, "score": score}
