extends Node
## Global state (autoload "Game"): rules data, settings, saves, navigation.

const TITLE := ["Ashfall", "of the", "Last Vigil"]  # working title
var VERSION := str(ProjectSettings.get_setting("application/config/version", "0.0"))
const SAVE_PATH := "user://save.json"

const DEFAULT_SETTINGS := {"goreLevel": 3, "aiAggro": 2, "diceShow": 0, "autoEnd": 0, "envDamage": 2, "hud": 1, "subs": 1,
	"fps": 60, "fullscreen": 0, "brightness": 3, "grain": 1, "master": 4, "music": 3, "sfx": 4,
	"diceSfx": 1, "camSpeed": 3, "edgePan": 0, "confirmMove": 1}

var data = {}
var settings = {}
var saves = []
var main: Node  # set by main.gd


func _ready() -> void:
	var f = FileAccess.open("res://assets/data/daggerheart.json", FileAccess.READ)
	data = JSON.parse_string(f.get_as_text())
	var store = {}
	if FileAccess.file_exists(SAVE_PATH):
		var sf = FileAccess.open(SAVE_PATH, FileAccess.READ)
		var parsed = JSON.parse_string(sf.get_as_text())
		if parsed is Dictionary:
			store = parsed
	settings = DEFAULT_SETTINGS.duplicate()
	settings.merge(store.get("settings", {}), true)
	for k in settings:
		settings[k] = int(settings[k])
	saves = store.get("saves", [])
	apply_settings(false)


func write_store() -> void:
	var f = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"settings": settings, "saves": saves}, " "))


func apply_settings(save: bool = true) -> void:
	Engine.max_fps = int(settings["fps"])
	var fs = int(settings["fullscreen"]) == 1
	var mode = DisplayServer.window_get_mode()
	var is_fs = mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if fs != is_fs and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fs else DisplayServer.WINDOW_MODE_WINDOWED)
	if main:
		main.apply_look()
	if save:
		write_store()


func toggle_fullscreen() -> void:
	settings["fullscreen"] = 0 if int(settings["fullscreen"]) == 1 else 1
	apply_settings()


func go(screen: String, params: Dictionary = {}) -> void:
	main.go(screen, params)


func quit() -> void:
	get_tree().quit()


func by_id(arr: Array, id) -> Variant:
	for x in arr:
		if x["id"] == id:
			return x
	return null
