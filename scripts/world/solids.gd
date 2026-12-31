class_name Solids
extends RefCounted
## What stands in the way of a camera: single meshes of the place, tested triangle by triangle. Trees and
## plants are not among them (they are drawn by the hundred); those dissolve in their shaders, see cut.gdshaderinc.

const NEAR := 26.0           # metres round the player that are looked at

var w: WildScreen
var _land: Node3D
var _all := []               # [mesh instance, its box]
var _near := []
var _near_at := Vector2.INF
var _near_t := 0.0
var _all_t := 0.0
var _tris := {}              # Mesh -> TriangleMesh
var _shown := {}             # mesh instance -> how much of it is gone, 0 to 1
var _gone := {}              # mesh instance -> true: should be gone
var _look_t := 0.0


func _init(screen: WildScreen) -> void:
	w = screen


func _gather() -> void:
	_land = w.land
	_all.clear()
	_all_t = 8.0
	var todo: Array[Node] = [w.land]
	while not todo.is_empty():
		var n: Node = todo.pop_back()
		if n is Actor or n is Beast:
			continue
		todo.append_array(n.get_children())
		var m := n as MeshInstance3D
		if m == null or m.mesh == null or m.material_override == w.land.ground_m or m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		var mat := m.get_active_material(0) as BaseMaterial3D if m.mesh.get_surface_count() > 0 else null
		if mat and mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		var box := m.global_transform * m.mesh.get_aabb()
		if box.get_longest_axis_size() > 0.3 and box.size.y > 0.08:
			_all.append([m, box])


func update(dt: float) -> void:
	_all_t -= dt
	_near_t -= dt
	if _land != w.land:
		_shown.clear()
		_gone.clear()
		_near.clear()
		_gather()
		_near_t = 0.0
	elif _all_t <= 0.0:
		_gather()      # doors, wrecks and logs come and go
	if _near_t <= 0.0 or _near_at.distance_to(w.pos) > 3.0:
		_near_t = 1.0
		_near_at = w.pos
		var here := AABB(Vector3(w.pos.x - NEAR, -1000, w.pos.y - NEAR), Vector3(NEAR * 2, 2000, NEAR * 2))
		_near = _all.filter(func(s): return is_instance_valid(s[0]) and (s[1] as AABB).intersects(here))


func _cuts(s: Array, a: Vector3, b: Vector3) -> float:
	if not is_instance_valid(s[0]) or not (s[1] as AABB).grow(0.01).intersects_segment(a, b):
		return 1.0
	var m := s[0] as MeshInstance3D
	if not m.is_visible_in_tree():
		return 1.0
	if not _tris.has(m.mesh):
		_tris[m.mesh] = m.mesh.generate_triangle_mesh()
	var tm: TriangleMesh = _tris[m.mesh]
	if tm == null:
		return 1.0
	var inv := m.global_transform.affine_inverse()
	var hit := tm.intersect_segment(inv * a, inv * b)
	return 1.0 if hit.is_empty() else (m.global_transform * (hit["position"] as Vector3)).distance_to(a) / maxf(0.001, a.distance_to(b))


## How far one gets from a towards b before something is in the way, 0 to 1.
func open(a: Vector3, b: Vector3) -> float:
	var best := 1.0
	for s in _near:
		best = minf(best, _cuts(s, a, b))
	return best


## Seen from above: roofs over the people looked after, and what hides them, fade away.
func clear_view(lens: Vector3, heads: Array, dt: float) -> void:
	_look_t -= dt
	if _look_t <= 0.0:
		_look_t = 0.15
		_gone.clear()
		for s in _near:
			var m = s[0]
			if not is_instance_valid(m) or m.has_meta("shell"):
				continue
			var box: AABB = s[1]
			for h: Vector3 in heads:
				var over: bool = box.position.y > h.y + 0.15 and box.grow(1.6).intersects_segment(h, h + Vector3(0, 14, 0))
				if over or _cuts(s, h, lens) < 0.98 or _cuts(s, h - Vector3(0, 0.8, 0), lens) < 0.98:
					_gone[m] = true
					break
	for m in _gone:
		if not _shown.has(m):
			_shown[m] = 0.0
	_fade(dt)


## Everything comes back.
func restore(dt: float) -> void:
	_gone.clear()
	_fade(dt)


func _fade(dt: float) -> void:
	for m in _shown.keys():
		if not is_instance_valid(m):
			_shown.erase(m)
			continue
		var t := move_toward(float(_shown[m]), 1.0 if _gone.has(m) else 0.0, dt * 4.0)
		(m as MeshInstance3D).transparency = t
		if t <= 0.0:
			_shown.erase(m)
		else:
			_shown[m] = t
