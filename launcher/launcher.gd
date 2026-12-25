extends Control
## Ashfall Launcher: reads the numbered releases (v0.4, v1.0, ...) of the GitHub repo,
## shows their release notes as update posts, installs any version side by side,
## keeps the game up to date, starts it, and updates itself.
##
## Command line (after --):
##   --check            fetch the releases, print "LAUNCHER READY", quit (CI)
##   --check-install    also download and verify the newest version (CI)
##   --shots=DIR        save screenshots, then quit (CI / docs)
##   --data-dir=DIR     where versions are installed (default %LOCALAPPDATA%\Ashfall Launcher)
##   --api=URL          releases API base (testing)

const REPO := "szekyaron-prog/ashfall-game"
const GAME_EXE := "Ashfall.exe"
const LAUNCHER_EXE_ASSET := "AshfallLauncher.exe"
const LAUNCHER_TAG := "launcher"
const KEEP_VERSIONS := 3
const BACKGROUND := 2  # art/hall.gdshader style: 0 stone hall, 1 ashen void, 2 cathedral window, 3 pyre
const SETTINGS_PATH := "user://launcher.json"
const CACHE_PATH := "user://releases_cache.json"
const DecorScript := preload("res://decor.gd")
const BackdropScript := preload("res://art/hall.gd")

var api := "https://api.github.com/repos/" + REPO
var data_dir := ""
var args := {}

var settings := {"auto_update": true, "close_on_play": true, "selected": ""}
var releases: Array = []   # remote releases, newest first: see _parse_release()
var installed := {}        # tag -> release dict saved next to the exe
var selected := ""
var offline := false
var loading := true
var status := ""
var status_kind := "info"  # info | good | bad
var remove_armed := 0.0

var dl: HTTPRequest        # game download
var dl_info := {}          # {tag, part, size, started, last_bytes}
var verify_thread: Thread
var self_update := {}      # {version, url, size} when a newer launcher exists
var self_dl: HTTPRequest

# ui
var backdrop: Node2D
var decor: Control
var posts_box: VBoxContainer
var version_pick: OptionButton
var main_btn: Button
var update_btn: Button
var remove_btn: Button
var folder_btn: Button
var refresh_btn: Button
var auto_chk: CheckBox
var close_chk: CheckBox
var self_btn: Button
var shown_tags: Array = []

# resting: no drawing while the game runs or the launcher is minimized / in the background,
# so it doesn't take graphics card time from the game
const AWAKE_FPS := 30
const RESTING_FPS := 4
var game_pid := -1
var game_tag := ""
var focused := true
var resting := false
var watch: Timer


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv = a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if args.has("api"):
		api = args["api"]
	data_dir = args.get("data-dir", _default_data_dir())
	DirAccess.make_dir_recursive_absolute(_versions_dir())
	_cleanup_old_launcher()
	_load_settings()
	_scan_installed()
	_load_cache()
	selected = settings.get("selected", "")
	_build_ui()
	Engine.max_fps = AWAKE_FPS
	watch = Timer.new()
	watch.wait_time = 0.5
	watch.timeout.connect(_watch_tick)
	add_child(watch)
	watch.start()
	_refresh()
	if args.has("test-rest"):
		_test_rest.call_deferred()
	_fetch_releases()
	_fetch_launcher_release()


# ------------------------------------------------------------------ paths & storage

func _default_data_dir() -> String:
	var local = OS.get_environment("LOCALAPPDATA")
	if OS.get_name() == "Windows" and local != "":
		return local.path_join("Ashfall Launcher")
	return OS.get_user_data_dir()


func _versions_dir() -> String:
	return data_dir.path_join("versions")


func _exe_path(tag: String) -> String:
	return _versions_dir().path_join(tag).path_join(GAME_EXE)


func _load_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var f = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	return JSON.parse_string(f.get_as_text())


func _save_json(path: String, v: Variant) -> void:
	var f = FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(v, "  "))


func _load_settings() -> void:
	var s = _load_json(SETTINGS_PATH)
	if s is Dictionary:
		settings.merge(s, true)


func _save_settings() -> void:
	settings["selected"] = selected
	_save_json(SETTINGS_PATH, settings)


func _scan_installed() -> void:
	installed.clear()
	var d = DirAccess.open(_versions_dir())
	if d == null:
		return
	for tag in d.get_directories():
		var info = _load_json(_versions_dir().path_join(tag).path_join("release.json"))
		if info is Dictionary and FileAccess.file_exists(_exe_path(tag)):
			info["ver"] = parse_version(tag)
			installed[tag] = info


func _load_cache() -> void:
	var c = _load_json(CACHE_PATH)
	if c is Array:
		releases = []
		for r in c:
			if r is Dictionary:
				r["ver"] = parse_version(r["tag"])
				releases.append(r)


# ------------------------------------------------------------------ versions

static func parse_version(tag: String) -> Array:
	var out = []
	for p in tag.trim_prefix("v").trim_prefix("V").split("."):
		out.append(int(p) if p.is_valid_int() else 0)
	while out.size() < 3:
		out.append(0)
	return out


static func version_cmp(a: Array, b: Array) -> int:
	for i in maxi(a.size(), b.size()):
		var x = a[i] if i < a.size() else 0
		var y = b[i] if i < b.size() else 0
		if x != y:
			return 1 if x > y else -1
	return 0


static func is_version_tag(tag: String) -> bool:
	var re = RegEx.create_from_string("^[vV]\\d+(\\.\\d+)*$")
	return re.search(tag) != null


func _newest_tag() -> String:
	return releases[0]["tag"] if releases.size() > 0 else ""


## Every version the dropdown offers: the remote ones plus anything installed (offline).
func _all_versions() -> Array:
	var by_tag = {}
	for r in releases:
		by_tag[r["tag"]] = r
	for tag in installed:
		if not by_tag.has(tag):
			by_tag[tag] = installed[tag]
	var list = by_tag.values()
	list.sort_custom(func(a, b): return version_cmp(a["ver"], b["ver"]) > 0)
	return list


func _info(tag: String) -> Dictionary:
	for r in releases:
		if r["tag"] == tag:
			return r
	return installed.get(tag, {})


# ------------------------------------------------------------------ GitHub

func _headers() -> PackedStringArray:
	var h = PackedStringArray(["User-Agent: AshfallLauncher/" + _launcher_version(), "Accept: application/vnd.github+json"])
	# Only set in CI runs (--check): GitHub's shared runners hit the anonymous rate limit.
	var tok = OS.get_environment("GITHUB_TOKEN")
	if tok != "" and args.has("check"):
		h.append("Authorization: Bearer " + tok)
	return h


func _get_json(url: String, cb: Callable) -> void:
	var req = HTTPRequest.new()
	req.timeout = 20.0
	add_child(req)
	req.request_completed.connect(func(result, code, _h, body):
		req.queue_free()
		var parsed = null
		if result == HTTPRequest.RESULT_SUCCESS and code == 200:
			parsed = JSON.parse_string(body.get_string_from_utf8())
		cb.call(parsed, "HTTP %d" % code if result == HTTPRequest.RESULT_SUCCESS else "network error %d" % result))
	var err = req.request(url, _headers())
	if err != OK:
		req.queue_free()
		cb.call(null, "request error %d" % err)


func _fetch_releases() -> void:
	loading = true
	_refresh()
	_get_json(api + "/releases?per_page=100", _on_releases)


func _parse_release(r: Dictionary) -> Dictionary:
	var asset = {}
	for a in r.get("assets", []):
		if a.get("name", "") == GAME_EXE:
			asset = a
	var tag: String = r.get("tag_name", "")
	var title: String = r.get("name", "") if r.get("name") is String else ""
	return {
		"tag": tag,
		"ver": parse_version(tag),
		"title": _short_title(title, tag),
		"date": str(r.get("published_at", "")),
		"notes": str(r.get("body", "")) if r.get("body") is String else "",
		"url": str(asset.get("browser_download_url", "")),
		"size": int(asset.get("size", 0)),
		"digest": str(asset.get("digest", "")) if asset.get("digest") is String else "",
		"prerelease": bool(r.get("prerelease", false)),
	}


## "Ashfall v0.4 — The Bloodlines Gather" -> "The Bloodlines Gather"
static func _short_title(name: String, tag: String) -> String:
	var t = name.strip_edges()
	for sep in [" — ", " – ", " - ", ": "]:
		var i = t.find(sep)
		if i >= 0 and t.substr(0, i).contains(tag):
			return t.substr(i + sep.length()).strip_edges()
	if t == "" or t.ends_with(tag):
		return ""
	return t


func _on_releases(data: Variant, err: String) -> void:
	loading = false
	if not (data is Array):
		offline = true
		_set_status("Could not reach GitHub (%s). Showing what is saved on this PC." % err, "bad")
		if args.has("check"):
			print("LAUNCHER CHECK FAILED: ", err)
			get_tree().quit(1)
			return
		_after_load()
		return
	offline = false
	var list = []
	for r in data:
		if r is Dictionary and not r.get("draft", false) and is_version_tag(r.get("tag_name", "")):
			var p = _parse_release(r)
			if p["url"] != "":
				list.append(p)
	list.sort_custom(func(a, b): return version_cmp(a["ver"], b["ver"]) > 0)
	releases = list
	var cache = []
	for r in releases:
		var c = r.duplicate()
		c.erase("ver")
		cache.append(c)
	_save_json(CACHE_PATH, cache)
	if args.has("check"):
		print("LAUNCHER READY releases=%d newest=%s" % [releases.size(), _newest_tag()])
		for r in releases:
			print("  %s  %s  %d bytes" % [r["tag"], r["title"], r["size"]])
		if args.has("check-install") and releases.size() > 0:
			selected = _newest_tag()
			_install(selected)
			return
		get_tree().quit(0)
		return
	_after_load()


## Decides what to show/do once the release list (or the cache) is known.
func _after_load() -> void:
	var newest = _newest_tag()
	if settings.get("auto_update", true) and newest != "":
		selected = newest
		if not installed.has(newest) and dl_info.is_empty():
			_install(newest)
	if selected == "" or _info(selected).is_empty():
		selected = newest if newest != "" else (_all_versions()[0]["tag"] if installed.size() > 0 else "")
	_save_settings()
	_rebuild_posts()
	_refresh()
	if args.has("shots"):
		_take_shots.call_deferred()


func _fetch_launcher_release() -> void:
	_get_json(api + "/releases/tags/" + LAUNCHER_TAG, func(data, _err):
		if not (data is Dictionary):
			return
		var re = RegEx.create_from_string("(\\d+(?:\\.\\d+)+)")
		var m = re.search(str(data.get("name", "")))
		if m == null:
			return
		var v = m.get_string(1)
		if version_cmp(parse_version(v), parse_version(_launcher_version())) <= 0:
			return
		for a in data.get("assets", []):
			if a.get("name", "") == LAUNCHER_EXE_ASSET:
				self_update = {"version": v, "url": a["browser_download_url"], "size": int(a.get("size", 0))}
		_refresh())


func _launcher_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "1.0.0"))


# ------------------------------------------------------------------ install / remove / play

func _install(tag: String) -> void:
	var info = _info(tag)
	if info.is_empty() or info.get("url", "") == "" or not dl_info.is_empty():
		return
	var dir = _versions_dir().path_join(tag)
	DirAccess.make_dir_recursive_absolute(dir)
	var part = dir.path_join(GAME_EXE + ".part")
	if FileAccess.file_exists(part):
		DirAccess.remove_absolute(part)
	dl = HTTPRequest.new()
	dl.use_threads = true
	dl.download_chunk_size = 1 << 18
	dl.download_file = part
	add_child(dl)
	dl.request_completed.connect(_on_download_done)
	var err = dl.request(info["url"], PackedStringArray(["User-Agent: AshfallLauncher/" + _launcher_version()]))
	if err != OK:
		dl.queue_free()
		_set_status("Could not start the download (error %d)." % err, "bad")
		return
	dl_info = {"tag": tag, "part": part, "size": int(info.get("size", 0)), "started": Time.get_ticks_msec(), "speed": 0.0,
		"last_bytes": 0, "last_t": Time.get_ticks_msec(), "phase": "download"}
	_set_status("Downloading %s…" % tag, "info")
	_refresh()


func _cancel_download() -> void:
	if dl_info.is_empty() or dl_info.get("phase") != "download":
		return
	dl.cancel_request()
	dl.queue_free()
	DirAccess.remove_absolute(dl_info["part"])
	_remove_dir_if_empty(dl_info["tag"])
	_set_status("Download of %s cancelled." % dl_info["tag"], "info")
	dl_info = {}
	_refresh()


func _on_download_done(result: int, code: int, _h: PackedStringArray, _body: PackedByteArray) -> void:
	dl.queue_free()
	var tag: String = dl_info["tag"]
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_download_failed("Download of %s failed (%s)." % [tag, "HTTP %d" % code if result == HTTPRequest.RESULT_SUCCESS else "network error %d" % result])
		return
	var got = FileAccess.get_size(dl_info["part"]) if FileAccess.file_exists(dl_info["part"]) else 0
	if dl_info["size"] > 0 and got != dl_info["size"]:
		_download_failed("Download of %s was incomplete (%d of %d bytes)." % [tag, got, dl_info["size"]])
		return
	dl_info["phase"] = "verify"
	_set_status("Checking %s…" % tag, "info")
	_refresh()
	verify_thread = Thread.new()
	verify_thread.start(func(): return FileAccess.get_sha256(dl_info["part"]))


func _finish_verify(sha: String) -> void:
	var tag: String = dl_info["tag"]
	var info = _info(tag)
	var want: String = info.get("digest", "")
	if want.begins_with("sha256:") and want.trim_prefix("sha256:") != sha:
		_download_failed("%s failed its checksum. Please try again." % tag)
		return
	var exe = _exe_path(tag)
	if FileAccess.file_exists(exe):
		DirAccess.remove_absolute(exe)
	var err = DirAccess.rename_absolute(dl_info["part"], exe)
	if err != OK:
		_download_failed("Could not place %s (error %d)." % [GAME_EXE, err])
		return
	var keep = info.duplicate()
	keep.erase("ver")
	keep["installed_at"] = Time.get_datetime_string_from_system()
	keep["sha256"] = sha
	_save_json(_versions_dir().path_join(tag).path_join("release.json"), keep)
	dl_info = {}
	_scan_installed()
	_prune(tag)
	_set_status("%s is installed. Ready to play." % tag, "good")
	if args.has("check-install"):
		print("LAUNCHER INSTALL OK %s sha256=%s" % [tag, sha])
		get_tree().quit(0)
		return
	_rebuild_posts()
	_refresh()


func _download_failed(msg: String) -> void:
	var tag: String = dl_info.get("tag", "")
	if dl_info.has("part") and FileAccess.file_exists(dl_info["part"]):
		DirAccess.remove_absolute(dl_info["part"])
	_remove_dir_if_empty(tag)
	dl_info = {}
	_set_status(msg, "bad")
	if args.has("check-install"):
		print("LAUNCHER INSTALL FAILED: ", msg)
		get_tree().quit(1)
		return
	_refresh()


## Keeps at most KEEP_VERSIONS versions on disk: the oldest others go first.
func _prune(just_installed: String) -> void:
	var tags = installed.keys()
	tags.sort_custom(func(a, b): return version_cmp(parse_version(a), parse_version(b)) < 0)
	while tags.size() > KEEP_VERSIONS:
		var victim = ""
		for t in tags:
			if t != just_installed and t != selected:
				victim = t
				break
		if victim == "":
			break
		_remove_version(victim)
		tags.erase(victim)


func _remove_version(tag: String) -> void:
	var dir = _versions_dir().path_join(tag)
	var d = DirAccess.open(dir)
	if d:
		for f in d.get_files():
			DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)
	installed.erase(tag)


func _remove_dir_if_empty(tag: String) -> void:
	if tag == "":
		return
	var dir = _versions_dir().path_join(tag)
	var d = DirAccess.open(dir)
	if d and d.get_files().size() == 0:
		DirAccess.remove_absolute(dir)


func _play() -> void:
	var exe = _exe_path(selected)
	if not FileAccess.file_exists(exe):
		_scan_installed()
		_refresh()
		return
	var pid = OS.create_process(exe, [])
	if pid <= 0:
		_set_status("Could not start %s. Your antivirus may have blocked it." % selected, "bad")
		return
	_set_status("Ashfall %s is starting…" % selected, "good")
	game_pid = pid
	game_tag = selected
	_update_rest()
	if settings.get("close_on_play", true):
		get_tree().create_timer(1.2).timeout.connect(get_tree().quit)


# ------------------------------------------------------------------ resting

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			focused = false
			_update_rest()
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_IN:
			focused = true
			_update_rest()


func _game_running() -> bool:
	return game_pid > 0 and OS.is_process_running(game_pid)


func _watch_tick() -> void:
	if game_pid > 0 and not OS.is_process_running(game_pid):
		game_pid = -1
		_set_status("Welcome back. Ashfall %s has closed." % game_tag, "info")
		_refresh()
	_update_rest()


func _should_rest() -> bool:
	if _game_running():
		return true
	# screenshot / check runs have no real window focus
	if args.has("shots") or args.has("check") or DisplayServer.get_name() == "headless":
		return false
	return not focused or DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_MINIMIZED


func _update_rest() -> void:
	var r = _should_rest()
	if r == resting:
		return
	resting = r
	RenderingServer.render_loop_enabled = not r
	Engine.max_fps = RESTING_FPS if r else AWAKE_FPS
	if backdrop:
		backdrop.set_resting(r)
	if r and _game_running():
		_set_status("Ashfall %s is running. The launcher rests until you close the game." % game_tag, "good")
	if not r:
		_refresh()
	print("LAUNCHER %s" % ("RESTING" if r else "AWAKE"))


## CI/dev test: starts the selected version, expects rest while it runs and waking after.
func _test_rest() -> void:
	await get_tree().create_timer(1.0).timeout
	var seen_rest = false
	_play()
	for i in 60:
		await get_tree().create_timer(0.5).timeout
		if resting and not RenderingServer.render_loop_enabled:
			seen_rest = true
		if seen_rest and game_pid == -1 and not resting:
			print("LAUNCHER REST TEST OK")
			get_tree().quit(0)
			return
	print("LAUNCHER REST TEST FAILED rest=%s pid=%d" % [seen_rest, game_pid])
	get_tree().quit(1)


# ------------------------------------------------------------------ launcher self-update

func _start_self_update() -> void:
	if self_update.is_empty() or self_dl != null:
		return
	var exe = OS.get_executable_path()
	self_dl = HTTPRequest.new()
	self_dl.use_threads = true
	self_dl.download_file = exe + ".new"
	add_child(self_dl)
	self_dl.request_completed.connect(func(result, code, _h, _b):
		self_dl.queue_free()
		self_dl = null
		var newf = exe + ".new"
		var ok = result == HTTPRequest.RESULT_SUCCESS and code == 200 and FileAccess.file_exists(newf)
		if ok and self_update["size"] > 0:
			ok = FileAccess.get_size(newf) == self_update["size"]
		# Windows lets a running exe be renamed, not overwritten: move it aside, put the new one in its place.
		if ok:
			DirAccess.remove_absolute(exe + ".old")
			ok = DirAccess.rename_absolute(exe, exe + ".old") == OK
			if ok and DirAccess.rename_absolute(newf, exe) != OK:
				DirAccess.rename_absolute(exe + ".old", exe)
				ok = false
		if not ok:
			DirAccess.remove_absolute(newf)
			_set_status("The launcher could not update itself. Download the new one from GitHub.", "bad")
			_refresh()
			return
		OS.create_process(exe, [])
		get_tree().quit())
	var err = self_dl.request(self_update["url"], PackedStringArray(["User-Agent: AshfallLauncher/" + _launcher_version()]))
	if err != OK:
		self_dl.queue_free()
		self_dl = null
		return
	_set_status("Updating the launcher to %s…" % self_update["version"], "info")
	_refresh()


func _cleanup_old_launcher() -> void:
	if OS.has_feature("template"):
		var old = OS.get_executable_path() + ".old"
		if FileAccess.file_exists(old):
			DirAccess.remove_absolute(old)


func _can_self_update() -> bool:
	return OS.has_feature("template") and OS.get_name() == "Windows"


# ------------------------------------------------------------------ frame loop

func _process(delta: float) -> void:
	if backdrop:
		var m = get_local_mouse_position() / Vector2(1920, 1080) - Vector2(0.5, 0.5)
		backdrop.par = backdrop.par.lerp(m * 0.5, minf(1.0, delta * 3.0))
	if remove_armed > 0:
		remove_armed -= delta
		if remove_armed <= 0:
			_refresh()
	if not dl_info.is_empty():
		if dl_info["phase"] == "download" and is_instance_valid(dl):
			var now = Time.get_ticks_msec()
			if now - dl_info["last_t"] >= 500:
				var b = dl.get_downloaded_bytes()
				var inst = (b - dl_info["last_bytes"]) * 1000.0 / maxf(1.0, now - dl_info["last_t"])
				dl_info["speed"] = inst if dl_info["speed"] == 0.0 else lerpf(dl_info["speed"], inst, 0.3)
				dl_info["last_bytes"] = b
				dl_info["last_t"] = now
		elif dl_info["phase"] == "verify" and verify_thread and not verify_thread.is_alive():
			var sha = verify_thread.wait_to_finish()
			verify_thread = null
			_finish_verify(sha)
		_update_buttons()
		decor.queue_redraw()


func _exit_tree() -> void:
	if verify_thread:
		verify_thread.wait_to_finish()


func _set_status(s: String, kind: String) -> void:
	status = s
	status_kind = kind


## Progress of the running download: [fraction 0..1 or -1, label]
func progress() -> Array:
	if dl_info.is_empty():
		return []
	if dl_info["phase"] == "verify":
		return [1.0, "Checking the download…"]
	var b = dl.get_downloaded_bytes() if is_instance_valid(dl) else 0
	var total = dl.get_body_size() if is_instance_valid(dl) else -1
	if total <= 0:
		total = dl_info["size"]
	var f = float(b) / total if total > 0 else -1.0
	var label = "%s of %s" % [mb(b), mb(total)] if total > 0 else mb(b)
	if dl_info["speed"] > 0:
		label += "  ·  %.1f MB/s" % (dl_info["speed"] / 1048576.0)
		if total > 0:
			var left = int((total - b) / dl_info["speed"])
			label += "  ·  %s left" % ("%d s" % left if left < 90 else "%d min" % ceili(left / 60.0))
	return [f, label]


static func mb(bytes: int) -> String:
	return "%.0f MB" % (bytes / 1048576.0) if bytes >= 1048576 else "%.1f MB" % (bytes / 1048576.0)


static func nice_date(iso: String) -> String:
	if iso.length() < 10:
		return ""
	const MONTHS = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
	var p = iso.substr(0, 10).split("-")
	return "%d %s %s" % [int(p[2]), MONTHS[clampi(int(p[1]) - 1, 0, 11)], p[0]]


# ------------------------------------------------------------------ ui

func _build_ui() -> void:
	theme = Style.make_theme()
	backdrop = BackdropScript.new()
	backdrop.style = int(args.get("style", str(BACKGROUND)))
	add_child(backdrop)
	decor = DecorScript.new()
	decor.launcher = self
	add_child(decor)

	var scroll = ScrollContainer.new()
	scroll.position = Vector2(130, 352)
	scroll.size = Vector2(940, 640)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	posts_box = VBoxContainer.new()
	posts_box.custom_minimum_size = Vector2(910, 0)
	posts_box.add_theme_constant_override("separation", 26)
	scroll.add_child(posts_box)

	version_pick = OptionButton.new()
	version_pick.position = Vector2(1290, 344)
	version_pick.size = Vector2(520, 64)
	version_pick.add_theme_font_size_override("font_size", 28)
	version_pick.get_popup().add_theme_font_size_override("font_size", 26)
	version_pick.fit_to_longest_item = false
	version_pick.clip_text = true
	version_pick.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	version_pick.item_selected.connect(_on_pick)
	add_child(version_pick)

	update_btn = _button("", Rect2(1290, 610, 520, 52), 24, _on_update_newest)
	main_btn = _button("Play", Rect2(1290, 676, 520, 108), 58, _on_main)
	main_btn.add_theme_font_override("font", UI.font("black"))
	Style.glow_button(main_btn)
	remove_btn = _button("Remove version", Rect2(1290, 800, 168, 48), 20, _on_remove)
	folder_btn = _button("Open folder", Rect2(1466, 800, 168, 48), 20, func(): OS.shell_open(_versions_dir()))
	refresh_btn = _button("Check again", Rect2(1642, 800, 168, 48), 20, _fetch_releases)

	auto_chk = _check("Keep the game up to date automatically", Rect2(1286, 868, 520, 40), "auto_update")
	close_chk = _check("Close the launcher when the game starts", Rect2(1286, 910, 520, 40), "close_on_play")

	self_btn = _button("", Rect2(1430, 44, 400, 52), 22, _start_self_update)
	Style.glow_button(self_btn, 22)
	_button("Releases on GitHub", Rect2(1610, 1012, 220, 40), 19, func(): OS.shell_open("https://github.com/%s/releases" % REPO))


func _button(text: String, r: Rect2, size: int, cb: Callable) -> Button:
	var b = Button.new()
	b.text = text
	b.position = r.position
	b.size = r.size
	b.add_theme_font_size_override("font_size", size)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(cb)
	add_child(b)
	return b


func _check(text: String, r: Rect2, key: String) -> CheckBox:
	var c = CheckBox.new()
	c.text = text
	c.position = r.position
	c.size = r.size
	c.focus_mode = Control.FOCUS_NONE
	c.button_pressed = settings.get(key, true)
	c.toggled.connect(func(on):
		settings[key] = on
		_save_settings()
		if key == "auto_update" and on:
			_after_load()
		_refresh())
	add_child(c)
	return c


func _on_pick(i: int) -> void:
	selected = shown_tags[i]
	remove_armed = 0
	if selected != _newest_tag() and settings.get("auto_update", true):
		settings["auto_update"] = false
		auto_chk.set_pressed_no_signal(false)
		_set_status("Automatic updates are paused while you play an older version.", "info")
	_save_settings()
	_refresh()


func _on_main() -> void:
	if not dl_info.is_empty():
		if dl_info["tag"] == selected:
			_cancel_download()
		return
	if installed.has(selected):
		_play()
	else:
		_install(selected)


func _on_update_newest() -> void:
	var newest = _newest_tag()
	if newest == "":
		return
	selected = newest
	_save_settings()
	if not installed.has(newest):
		_install(newest)
	_refresh()


func _on_remove() -> void:
	if not installed.has(selected):
		return
	if remove_armed <= 0:
		remove_armed = 3.0
		_update_buttons()
		return
	remove_armed = 0
	_remove_version(selected)
	_set_status("%s removed from this PC. You can install it again any time." % selected, "info")
	_rebuild_posts()
	_refresh()


func _refresh() -> void:
	if version_pick == null:
		return
	version_pick.clear()
	shown_tags.clear()
	var newest = _newest_tag()
	for r in _all_versions():
		var tag: String = r["tag"]
		var label = tag
		if r.get("title", "") != "":
			label += "  ·  " + r["title"]
		var marks = []
		if tag == newest:
			marks.append("newest")
		if installed.has(tag):
			marks.append("installed")
		if marks.size() > 0:
			label += "   (" + ", ".join(marks) + ")"
		version_pick.add_item(label)
		shown_tags.append(tag)
		if tag == selected:
			version_pick.select(shown_tags.size() - 1)
	version_pick.disabled = shown_tags.is_empty()
	if shown_tags.is_empty():
		version_pick.text = "Looking for versions…" if loading else "No versions published yet"
	auto_chk.set_pressed_no_signal(settings.get("auto_update", true))
	_update_buttons()
	decor.queue_redraw()


func _update_buttons() -> void:
	var busy = not dl_info.is_empty()
	var has = installed.has(selected)
	if busy and dl_info["tag"] == selected:
		main_btn.text = "Cancel" if dl_info["phase"] == "download" else "Checking"
		main_btn.disabled = dl_info["phase"] != "download"
	elif has:
		main_btn.text = "Play"
		main_btn.disabled = false
	else:
		main_btn.text = "Update" if selected == _newest_tag() and installed.size() > 0 else "Install"
		main_btn.disabled = busy or selected == "" or offline
	var newest = _newest_tag()
	update_btn.visible = newest != "" and newest != selected and not busy and version_cmp(parse_version(newest), parse_version(selected)) > 0
	update_btn.text = "Update to %s%s" % [newest, "" if installed.has(newest) else "  (%s)" % mb(_info(newest).get("size", 0))]
	remove_btn.disabled = not has or busy
	remove_btn.text = "Click to confirm" if remove_armed > 0 else "Remove version"
	refresh_btn.disabled = loading
	self_btn.visible = not self_update.is_empty() and _can_self_update()
	self_btn.disabled = self_dl != null
	self_btn.text = "Updating launcher…" if self_dl != null else "New launcher %s: update now" % self_update.get("version", "")


func _rebuild_posts() -> void:
	for c in posts_box.get_children():
		c.queue_free()
	var list = _all_versions()
	if list.is_empty():
		var l = Label.new()
		l.text = "No update posts yet." if not loading else "Gathering the chronicle…"
		l.add_theme_font_override("font", UI.font("fell_i"))
		l.add_theme_font_size_override("font_size", 28)
		l.add_theme_color_override("font_color", UI.BONE_DIM)
		posts_box.add_child(l)
		return
	var newest = _newest_tag()
	for r in list:
		posts_box.add_child(_post(r, r["tag"] == newest))


func _post(r: Dictionary, newest: bool) -> Control:
	var box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var head = HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	var ver = Label.new()
	ver.text = r["tag"]
	ver.add_theme_font_override("font", UI.font("black"))
	ver.add_theme_font_size_override("font_size", 46)
	ver.add_theme_color_override("font_color", UI.BLOOD_BRIGHT if newest else UI.BONE_DIM)
	head.add_child(ver)
	var title = Label.new()
	title.text = r.get("title", "")
	title.add_theme_font_override("font", UI.font("fell"))
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", UI.BONE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.clip_text = true
	head.add_child(title)
	var meta = Label.new()
	var bits = [nice_date(r.get("date", ""))]
	if newest:
		bits.append("newest")
	if installed.has(r["tag"]):
		bits.append("installed")
	meta.text = "  ·  ".join(bits.filter(func(s): return s != ""))
	meta.add_theme_font_override("font", UI.font("serif_i"))
	meta.add_theme_font_size_override("font_size", 22)
	meta.add_theme_color_override("font_color", UI.GOLD)
	head.add_child(meta)
	box.add_child(head)
	var body = RichTextLabel.new()
	body.bbcode_enabled = true
	body.fit_content = true
	body.scroll_active = false
	body.selection_enabled = true
	body.custom_minimum_size = Vector2(900, 0)
	body.text = Style.markdown_to_bbcode(r.get("notes", "")) if r.get("notes", "") != "" else "[i]No notes for this version.[/i]"
	body.meta_clicked.connect(func(m): OS.shell_open(str(m)))
	box.add_child(body)
	var line = Control.new()
	line.custom_minimum_size = Vector2(900, 14)
	line.draw.connect(func(): UI.hline(line, 0, 900, 10, UI.LINE_STRONG, "right"))
	box.add_child(line)
	return box


# ------------------------------------------------------------------ screenshots (CI / docs)

func _take_shots() -> void:
	var dir: String = args["shots"]
	DirAccess.make_dir_recursive_absolute(dir)
	await get_tree().create_timer(float(args.get("shots-wait", "1.5"))).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join("launcher_main.png"))
	if shown_tags.size() > 1 and dl_info.is_empty():
		_on_pick(1)
		await get_tree().create_timer(0.5).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir.path_join("launcher_older.png"))
		version_pick.show_popup()
		await get_tree().create_timer(0.5).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir.path_join("launcher_versions.png"))
	if not args.has("shots-keep"):
		print("SHOTS DONE")
		get_tree().quit()
