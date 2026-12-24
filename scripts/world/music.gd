extends Node
## Music (autoload "Music"): one piece at a time, fading into the next.
## The score and the program that plays it into files are in tools/music.

const DIR := "res://assets/audio/"
const PERIL := {"music_battle": "music_battle_peril"}  # a second layer that joins in when it goes badly
const SILENT := -60.0

var piece := ""  # what is playing, "" for silence
var danger := false
var _playing := {}  # piece -> {player, level, goal, rate}
var _left := {}     # piece -> seconds: walking back into the wood does not start its music again
var _peril := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


## Fades over to a piece. from: where to start in seconds; without it a piece goes on where it was left.
func play(id: String, fade: float = 4.0, from: float = -1.0) -> void:
	if id == piece:
		return
	stop(fade)
	piece = id
	if not _playing.has(id):
		var p := _player(_stream(id))
		if p == null:
			return
		p.volume_db = SILENT
		p.play(from if from >= 0.0 else float(_left.get(id, 0.0)))
		_playing[id] = {"player": p, "level": 0.0}
	_aim(id, 1.0, fade)


func stop(fade: float = 3.0) -> void:
	piece = ""
	danger = false
	for id in _playing:
		_aim(id, 0.0, fade)


## A short piece played once over the silence it makes. What comes next is up to the caller.
func sting(id: String) -> void:
	stop(0.6)
	var p := _player(_stream(id))
	if p:
		p.finished.connect(p.queue_free)
		p.play()


func _aim(id: String, goal: float, fade: float) -> void:
	var l: Dictionary = _playing[id]
	l["goal"] = goal
	l["rate"] = 1.0 / maxf(0.05, fade)


func _player(s: AudioStream) -> AudioStreamPlayer:
	if s == null:
		return null
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.bus = "Music"
	add_child(p)
	return p


func _load(id: String) -> AudioStream:
	var path := DIR + id + ".ogg"
	if not ResourceLoader.exists(path):
		push_warning("missing music " + id)
		return null
	return load(path)


func _stream(id: String) -> AudioStream:
	var s := _load(id)
	if s == null or not PERIL.has(id):
		return s
	var both := AudioStreamSynchronized.new()
	both.stream_count = 2
	both.set_sync_stream(0, s)
	both.set_sync_stream(1, _load(PERIL[id]))
	both.set_sync_stream_volume(1, SILENT)
	_peril = 0.0
	return both


func _process(dt: float) -> void:
	dt = minf(dt, 0.1)   # loading a scene is one long frame, not the end of a fade
	for id in _playing.keys():
		var l: Dictionary = _playing[id]
		var p: AudioStreamPlayer = l["player"]
		l["level"] = move_toward(l["level"], l["goal"], l["rate"] * dt)
		# equal power: the sum of two pieces stays as loud as one
		p.volume_db = maxf(SILENT, linear_to_db(sin(l["level"] * PI / 2.0)))
		if l["goal"] <= 0.0 and l["level"] <= 0.0:
			_left[id] = 0.0 if PERIL.has(id) else p.get_playback_position()
			p.queue_free()
			_playing.erase(id)
		elif PERIL.has(id):
			_peril = move_toward(_peril, 1.0 if danger else 0.0, dt / 2.5)
			(p.stream as AudioStreamSynchronized).set_sync_stream_volume(1, maxf(SILENT, linear_to_db(_peril)))
