extends Node
## Sound (autoload "Sfx"): one-shots, positional sounds and named loops that cross-fade.
## Volumes follow the Master, Music and Effects options.

const DIR := "res://assets/audio/"
var _cache := {}
var _mouth: AudioStreamPlayer
var _next := []
var _loops := {}  # name -> {player, goal, rate}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for b in ["Music", "Effects", "Voice"]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
	var limit := AudioEffectHardLimiter.new()  # storm, crash and roar together never distort
	limit.ceiling_db = -1.0
	AudioServer.add_bus_effect(0, limit)
	# everything else steps back while someone speaks (Voice is the last bus, so it is mixed first)
	for b in ["Music", "Effects"]:
		var duck := AudioEffectCompressor.new()
		duck.sidechain = "Voice"
		duck.threshold = -34.0
		duck.ratio = 2.6
		duck.attack_us = 60000.0
		duck.release_ms = 500.0
		AudioServer.add_bus_effect(AudioServer.get_bus_index(b), duck)
	_mouth = AudioStreamPlayer.new()
	_mouth.bus = "Voice"
	add_child(_mouth)
	_mouth.finished.connect(_spoken)
	apply_volumes()


## Speaks a line of the story and returns its length in seconds, 0 when it has no recording.
## text: as written in the data file, before the hero is named.
func speak(who: String, text: String) -> float:
	hush()
	var path := voice_path(who, text)
	if not ResourceLoader.exists(path):
		if Game.testing:
			print("NO VOICE ", who, " | ", text)
		return 0.0
	_mouth.stream = load(path)
	_mouth.stream_paused = false
	_mouth.play()
	return _mouth.stream.get_length()


## How long a line's recording is, or how long it stays up without one.
func length(who: String, text: String) -> float:
	var path := voice_path(who, text)
	return (load(path) as AudioStream).get_length() if ResourceLoader.exists(path) else 1.5 + text.length() * 0.055


static func voice_path(who: String, text: String) -> String:
	return DIR + "voice/" + (who + "|" + text).md5_text().left(12) + ".ogg"


func speaking() -> bool:
	return _mouth.playing


## Several lines, one after the other.
func speak_all(who: String, texts: Array) -> void:
	speak(who, texts[0])
	_next = texts.slice(1).map(func(t): return [who, t])


func _spoken() -> void:
	if not _next.is_empty():
		var rest := _next.slice(1)
		speak(_next[0][0], _next[0][1])
		_next = rest


func hush() -> void:
	_next = []
	_mouth.stop()


func hold_voice(on: bool) -> void:
	if _mouth.stream_paused != on:
		_mouth.stream_paused = on


## Options store 0 to 5 steps.
func apply_volumes() -> void:
	for pair in [["Master", "master"], ["Music", "music"], ["Effects", "sfx"], ["Voice", "voice"]]:
		var i := AudioServer.get_bus_index(pair[0])
		var v := clampf(int(Game.settings.get(pair[1], 4)) / 5.0, 0.0, 1.0)
		AudioServer.set_bus_mute(i, v <= 0.0)
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(0.001, v * v)))


func stream(id: String, loop: bool = false) -> AudioStream:
	var key := id + ("~" if loop else "")
	if _cache.has(key):
		return _cache[key]
	var path := DIR + id + ".wav"
	if not ResourceLoader.exists(path):
		push_warning("missing sound " + id)
		_cache[key] = null
		return null
	var s = load(path)
	if loop and s is AudioStreamWAV:
		s = s.duplicate()
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(s.get_length() * s.mix_rate)
	_cache[key] = s
	return s


func play(id: String, db: float = 0.0, pitch: float = 1.0) -> void:
	var s := stream(id)
	if s == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = db
	p.pitch_scale = pitch
	p.bus = "Effects"
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func play_at(id: String, at: Node3D, db: float = 0.0, pitch: float = 1.0, reach: float = 40.0) -> void:
	var s := stream(id)
	if s == null or not at.is_inside_tree():
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.volume_db = db
	p.pitch_scale = pitch
	p.unit_size = 5.0
	p.max_distance = reach
	p.bus = "Effects"
	at.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


## Starts or re-levels a loop. db below -60 fades it out and removes it.
func loop(id: String, db: float = 0.0, fade: float = 2.0, music: bool = false) -> void:
	if not _loops.has(id):
		if db <= -60.0:
			return
		var p := AudioStreamPlayer.new()
		p.stream = stream(id, true)
		p.bus = "Music" if music else "Effects"
		p.volume_db = -60.0
		add_child(p)
		p.play()
		_loops[id] = {"player": p, "goal": 0.0, "rate": 1.0, "lin": 0.0}
	var l: Dictionary = _loops[id]
	l["goal"] = db_to_linear(db) if db > -60.0 else 0.0
	l["rate"] = absf(l["goal"] - l["lin"]) / maxf(0.05, fade)


func stop_loop(id: String, fade: float = 1.5) -> void:
	loop(id, -80.0, fade)


## Keeps only the named loops: {id: db}. Music ids start with "music_".
func scene(want: Dictionary, fade: float = 2.5) -> void:
	for id in _loops.keys():
		if not want.has(id):
			stop_loop(id, fade)
	for id in want:
		loop(id, want[id], fade, String(id).begins_with("music_"))


func _process(dt: float) -> void:
	for id in _loops.keys():
		var l: Dictionary = _loops[id]
		l["lin"] = move_toward(l["lin"], l["goal"], l["rate"] * dt)
		var p: AudioStreamPlayer = l["player"]
		p.volume_db = linear_to_db(maxf(0.001, l["lin"]))
		if l["goal"] <= 0.0 and l["lin"] <= 0.0:
			p.queue_free()
			_loops.erase(id)
