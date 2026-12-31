class_name WoodSounds
extends Node3D
## What is heard between the trees: creaking trunks, leaves, birds and, now and then, something else.
## Each sound comes from its own place around the player. Two clocks run: one for the living wood, and a
## slow one for what doesn't belong there. After one of those the birds keep quiet for a while.
## The sounds are assets/audio/wood_*.ogg, built by tools/build_forest_sounds.py.

## kind -> {n: how many recordings, db, near and far in metres, up: height, day and night: how often}
const LIVING := {
	"creak": {"n": 5, "db": -8.0, "near": 8.0, "far": 20.0, "up": 5.0, "day": 5.0, "night": 6.0},
	"rustle": {"n": 3, "db": -15.0, "near": 7.0, "far": 14.0, "up": 0.2, "day": 2.5, "night": 3.0},
	"crack": {"n": 3, "db": -4.0, "near": 16.0, "far": 32.0, "up": 1.0, "day": 1.5, "night": 2.0},
	"bird": {"n": 4, "db": -12.0, "near": 14.0, "far": 32.0, "up": 9.0, "day": 3.5, "night": 0.0},
	"crow": {"n": 3, "db": -7.0, "near": 18.0, "far": 40.0, "up": 12.0, "day": 3.0, "night": 0.4},
	"owl": {"n": 2, "db": -6.0, "near": 18.0, "far": 38.0, "up": 9.0, "day": 0.0, "night": 3.0},
}
const WRONG := {
	"hum": {"n": 2, "db": -10.0, "near": 0.0, "far": 0.0, "up": 0.0, "day": 3.0, "night": 3.0},
	"moan": {"n": 3, "db": -2.0, "near": 24.0, "far": 38.0, "up": 1.5, "day": 1.5, "night": 2.5},
	"knock": {"n": 2, "db": -2.0, "near": 20.0, "far": 34.0, "up": 1.5, "day": 2.5, "night": 2.5},
	"steps": {"n": 1, "db": -9.0, "near": 9.0, "far": 14.0, "up": 0.1, "day": 2.0, "night": 2.5},
	"howl": {"n": 2, "db": -1.5, "near": 30.0, "far": 45.0, "up": 2.0, "day": 0.5, "night": 2.5},
	"cry": {"n": 2, "db": 0.5, "near": 30.0, "far": 45.0, "up": 2.0, "day": 1.0, "night": 2.0},
	"fall": {"n": 1, "db": 2.0, "near": 28.0, "far": 42.0, "up": 1.0, "day": 1.0, "night": 1.0},
	"breath": {"n": 1, "db": -17.0, "near": 5.0, "far": 7.0, "up": 1.6, "day": 0.3, "night": 1.0},
}
const BIRDS := ["bird", "crow", "owl"]
const LIVING_GAP := Vector2(5.0, 15.0)
const WRONG_GAP := {false: Vector2(50.0, 105.0), true: Vector2(35.0, 80.0)}   # by night
const WIND_DB := -7.0
const UNIT := 14.0           # metres at which a sound has its own loudness

var still := 0.0             # 1 just after something wrong was heard, then slowly 0: the wood listens
var _living_t := randf_range(2.0, 6.0)
var _wrong_t := randf_range(25.0, 50.0)
var _wind: AudioStreamPlayer
var _blow := 0.0
var _late: Array[String] = []   # the last few, so that nothing repeats soon


func _ready() -> void:
	_wind = AudioStreamPlayer.new()
	_wind.stream = load("res://assets/audio/wood_wind.ogg").duplicate()
	(_wind.stream as AudioStreamOggVorbis).loop = true
	_wind.bus = "Effects"
	add_child(_wind)


## The wind in the leaves, which drops while the wood listens.
func _air(depth: float, dt: float) -> void:
	_blow = move_toward(_blow, depth * (1.0 - 0.7 * still), dt * 0.35)
	if _blow > 0.0 and not _wind.playing:
		_wind.play(randf() * _wind.stream.get_length())
	elif _blow <= 0.0 and _wind.playing:
		_wind.stop()
	_wind.volume_db = WIND_DB + linear_to_db(maxf(0.001, _blow))


## Runs the clocks. depth: 0 outside the trees, 1 among them. calm: the player just walks,
## nobody talks and nothing is fought.
func step(dt: float, ear: Transform3D, depth: float, night: bool, calm: bool) -> void:
	still = maxf(0.0, still - dt / 22.0)
	_air(depth, dt)
	if depth < 0.3 or not calm:
		return
	_living_t -= dt
	if _living_t <= 0.0:
		_living_t = randf_range(LIVING_GAP.x, LIVING_GAP.y) / depth
		_sound(LIVING, ear, night, linear_to_db(depth))
	if depth < 0.8:
		return
	_wrong_t -= dt
	if _wrong_t <= 0.0 and not Sfx.speaking():
		var gap: Vector2 = WRONG_GAP[night]
		_wrong_t = randf_range(gap.x, gap.y)
		_living_t = maxf(_living_t, 7.0)
		_sound(WRONG, ear, night, 0.0)
		still = 1.0


func _sound(from: Dictionary, ear: Transform3D, night: bool, db: float) -> void:
	var kind := _pick(from, night)
	var k: Dictionary = from[kind]
	var id := _fresh(kind, k["n"])
	var s: AudioStream = load("res://assets/audio/wood_%s.ogg" % id)
	var tune := randf_range(0.93, 1.06)
	if Game.testing:
		print("WOOD %.1f %s" % [Time.get_ticks_msec() / 1000.0, id])
	if k["far"] <= 0.0:      # from everywhere
		var all := AudioStreamPlayer.new()
		_start(all, s, k["db"] + db, tune)
		return
	# what is wrong is mostly behind one's back
	var way := randf_range(-PI, PI) if from == LIVING else PI + randf_range(-1.7, 1.7)
	var look := -ear.basis.z
	var to := Vector3(look.x, 0.0, look.z).normalized().rotated(Vector3.UP, way) * randf_range(k["near"], k["far"])
	var p := AudioStreamPlayer3D.new()
	p.unit_size = UNIT
	p.attenuation_filter_cutoff_hz = 20500.0   # the recordings have lost their highs already
	p.position = ear.origin + to + Vector3(0, k["up"] - 1.6, 0)
	_start(p, s, k["db"] + db + randf_range(-3.0, 1.0), tune)


func _start(p: Node, s: AudioStream, db: float, tune: float) -> void:
	p.set("stream", s)
	p.set("volume_db", db)
	p.set("pitch_scale", tune)
	p.set("bus", "Effects")
	add_child(p)
	p.connect("finished", p.queue_free)
	p.call("play")


func _pick(from: Dictionary, night: bool) -> String:
	var weigh := func(kind: String) -> float:
		if still > 0.0 and kind in BIRDS:
			return 0.0
		var w: float = from[kind]["night" if night else "day"]
		return w * 0.25 if not _late.is_empty() and _late.back().begins_with(kind) else w
	var sum := 0.0
	for kind in from:
		sum += weigh.call(kind)
	var at := randf() * sum
	for kind in from:
		at -= weigh.call(kind)
		if at < 0.0:
			return kind
	return from.keys()[0]


func _fresh(kind: String, n: int) -> String:
	var all := range(1, n + 1).map(func(i): return kind + (str(i) if n > 1 else ""))
	var new := all.filter(func(id): return not id in _late)
	var id: String = (new if not new.is_empty() else all).pick_random()
	_late.append(id)
	if _late.size() > 6:
		_late.pop_front()
	return id
