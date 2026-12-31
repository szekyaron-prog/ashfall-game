class_name Paths
extends RefCounted
## The way on foot to a spot that was clicked, in any land: a search over what settle() leaves free, a few
## milliseconds each frame. A straight way is found at once. Out of reach: as near as one can get.

const CELL := 0.4
const MOST := 9000           # places looked at before it makes do with the nearest
const BUDGET := 2500         # microseconds a frame
const ROUND := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]

var land: Wilds
var busy := false
var way := PackedVector2Array()      # the result
var arrives := false                 # it gets there, not only near
var _free := {}
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _near := 0.0
var _cost := {}
var _back := {}
var _heap := []
var _best := Vector2i.ZERO
var _best_d := 1e9


func is_free(p: Vector2) -> bool:
	return land.settle(p, 0.34).distance_to(p) < 0.04


func _cell_free(c: Vector2i) -> bool:
	if not _free.has(c):
		_free[c] = is_free(Vector2(c) * CELL)
	return _free[c]


func _line(a: Vector2, b: Vector2) -> bool:
	var n := ceili(a.distance_to(b) / 0.22)
	for i in range(1, n + 1):
		if not is_free(a.lerp(b, float(i) / n)):
			return false
	return true


## near: how close to the spot is close enough.
func start(on_land: Wilds, from: Vector2, to: Vector2, near: float = 0.0) -> void:
	land = on_land
	_free.clear()      # a gate may have opened since
	busy = false
	_from = from
	_to = to if near > 0.0 else land.settle(to, 0.36)
	_near = near
	way = PackedVector2Array()
	var goal := _to if near <= 0.0 else _to + (from - _to).limit_length(near * 0.9)
	if from.distance_to(_to) <= near:
		arrives = true
		return
	if from.distance_to(goal) < 60.0 and _line(from, goal):
		way.append(goal)
		arrives = true
		return
	busy = true
	arrives = false
	_cost.clear()
	_back.clear()
	_heap.clear()
	_best_d = 1e9
	var a := Vector2i((from / CELL).round())
	for r in 4:      # the first free place under one's feet
		for i in range(-r, r + 1):
			for j in range(-r, r + 1):
				var c := a + Vector2i(i, j)
				if maxi(absi(i), absi(j)) == r and _cell_free(c) and not _cost.has(c):
					_cost[c] = from.distance_to(Vector2(c) * CELL)
					_push(c)
		if not _heap.is_empty():
			break


func _push(c: Vector2i) -> void:
	var h := (Vector2(c) * CELL).distance_to(_to)
	if h < _best_d:
		_best_d = h
		_best = c
	var f: float = _cost[c] + h * 1.25
	_heap.append([f, c])
	var i := _heap.size() - 1
	while i > 0:
		var up := (i - 1) >> 1
		if _heap[up][0] <= _heap[i][0]:
			break
		var t = _heap[up]
		_heap[up] = _heap[i]
		_heap[i] = t
		i = up


func _pop() -> Vector2i:
	var top: Vector2i = _heap[0][1]
	var last = _heap.pop_back()
	var n := _heap.size()
	if n > 0:
		_heap[0] = last
		var i := 0
		while true:
			var a := i * 2 + 1
			if a >= n:
				break
			if a + 1 < n and _heap[a + 1][0] < _heap[a][0]:
				a += 1
			if _heap[i][0] <= _heap[a][0]:
				break
			var t = _heap[a]
			_heap[a] = _heap[i]
			_heap[i] = t
			i = a
	return top


## Goes on looking. Returns true in the frame the way is ready.
func step() -> bool:
	if not busy:
		return false
	var until := Time.get_ticks_usec() + BUDGET
	var enough := maxf(CELL * 0.75, _near)
	while not _heap.is_empty() and _cost.size() < MOST and _best_d > enough:
		var c := _pop()
		var g: float = _cost[c]
		for d: Vector2i in ROUND:
			var q := c + d
			if not _cell_free(q) or d.x != 0 and d.y != 0 and not (_cell_free(c + Vector2i(d.x, 0)) and _cell_free(c + Vector2i(0, d.y))):
				continue
			var n := g + d.length() * CELL
			if n < _cost.get(q, 1e9) - 0.001:
				_cost[q] = n
				_back[q] = c
				_push(q)
		if Time.get_ticks_usec() > until:
			return false
	busy = false
	arrives = _best_d <= enough
	if _best_d >= 1e9:
		return true
	var pts := [Vector2(_best) * CELL]
	var c := _best
	while _back.has(c):
		c = _back[c]
		pts.push_front(Vector2(c) * CELL)
	if arrives and _near <= 0.0 and _line(pts[-1], _to):
		pts.append(_to)
	# straight on wherever nothing is in between
	var at := _from
	var i := 0
	while i < pts.size():
		var j := mini(pts.size() - 1, i + 40)
		while j > i and not _line(at, pts[j]):
			j -= 1
		at = pts[j]
		way.append(at)
		i = j + 1
	return true


static func length(from: Vector2, points: PackedVector2Array) -> float:
	var n := 0.0
	for p in points:
		n += from.distance_to(p)
		from = p
	return n
