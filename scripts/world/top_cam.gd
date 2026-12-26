class_name TopCam
extends RefCounted
## The camera from above, for walking about and for every fight. It follows a spot on the ground, comes
## nearer and flatter or goes higher and steeper with the wheel, turns with Q and E or by dragging with the
## middle or right button, and slides with W A S D or at the edge of the screen. What hides the people it
## looks after is cut away: plants, bark, rock and timber in their shaders, everything else by solids.gd.

const FOV := 38.0
const CLOSE := 6.0           # metres from the lens to the ground, at the least
const FAR := 25.0
const FLAT := deg_to_rad(40.0)
const STEEP := deg_to_rad(61.0)
const SECS := 1.0            # to rise, and to come down

static var last_dist := 14.0  # kept from one place to the next
static var last_yaw := INF

var w: WildScreen
var on := false              # wanted
var k := 0.0                 # 0 down, 1 above
var goal := Vector2.ZERO     # the spot it follows
var pan := Vector2.ZERO      # how far it has been slid from there
var leash := []              # [spot, metres]: no further than this
var low := 0.05              # how much of the lower edge is covered
var heads := []              # who must stay in sight: Vector3
var focus := Vector2.ZERO
var yaw := 0.0
var yaw_t := 0.0
var dist := 14.0
var dist_t := 14.0
var idle := 0.0              # seconds since it was last slid
var _y := 0.0
var _up := false
var _lamp: OmniLight3D


func _init(screen: WildScreen) -> void:
	w = screen
	dist_t = last_dist
	dist = dist_t


## At once, without the flight: a new place, or after a cut.
func snap() -> void:
	k = 1.0 if on else 0.0
	focus = goal
	_y = w.land.height(goal.x, goal.y)
	yaw = yaw_t
	dist = dist_t


func rise(at: Vector2, facing: float) -> void:
	on = true
	goal = at
	if k <= 0.0:
		pan = Vector2.ZERO
		focus = at
		_y = w.land.height(at.x, at.y)
		yaw_t = facing
		yaw = yaw_t


func centre() -> void:
	pan = Vector2.ZERO


# ---------------- every frame ----------------
func view(dt: float) -> void:
	k = move_toward(k, 1.0 if on else 0.0, dt / SECS)
	if k <= 0.0:
		if _up:
			_up = false
			_ground_again()
		w.solids.restore(dt)
		return
	_up = true
	focus = focus.lerp(goal + pan, 1.0 - exp(-dt * 5.0))
	_y = lerpf(_y, w.land.height(focus.x, focus.y), 1.0 - exp(-dt * 4.0))
	yaw = lerp_angle(yaw, yaw_t, 1.0 - exp(-dt * 9.0))
	dist = lerpf(dist, dist_t, 1.0 - exp(-dt * 7.0))
	last_dist = dist_t
	last_yaw = yaw_t
	var tilt := lerpf(FLAT, STEEP, smoothstep(CLOSE, 18.0, dist))
	var b := Basis.from_euler(Vector3(-tilt, yaw + PI, 0), EULER_ORDER_YXZ)
	var down := Vector2(sin(yaw), cos(yaw)) * dist * low
	var p := Vector3(focus.x - down.x, _y + 0.9, focus.y - down.y) + b.z * dist
	p.y = maxf(p.y, w.land.height(p.x, p.z) + 1.5)
	var above := Transform3D(b, p + w.cam_shake() * 0.5)
	var e := smoothstep(0.0, 1.0, k)
	var cam := w.camera
	cam.global_transform = cam.global_transform.interpolate_with(above, e) if e < 1.0 else above
	cam.fov = lerpf(w.base_fov(), FOV, e)
	cam.near = lerpf(0.06, 0.6, e)
	_air(e)
	var who: Vector3 = heads[0] if not heads.is_empty() else Vector3(focus.x, _y + 1.5, focus.y)
	cut(smoothstep(0.35, 0.9, k), Vector4(focus.x, _y, focus.y, maxf(9.0, dist)), Vector4(who.x, who.y, who.z, 1.5), cam.global_position)
	if k > 0.4:
		w.solids.clear_view(cam.global_position, heads, dt)
	_light(e)


## For the shaders of plants, bark, rock and timber.
static func cut(much: float, at: Vector4, who: Vector4, lens: Vector3) -> void:
	RenderingServer.global_shader_parameter_set("cut_on", much)
	RenderingServer.global_shader_parameter_set("cut_at", at)
	RenderingServer.global_shader_parameter_set("cut_who", who)
	RenderingServer.global_shader_parameter_set("cut_eye", lens)


## Someone else has the camera for a while: a conversation.
func lend() -> void:
	if _up:
		_up = false
		_ground_again()
	w.solids.restore(1.0)


func _ground_again() -> void:
	w.camera.environment = null
	w.camera.near = 0.06
	w.camera.fov = w.base_fov()
	cut(0.0, Vector4.ZERO, Vector4.ZERO, Vector3.ZERO)
	if is_instance_valid(_lamp):
		_lamp.visible = false


## From up here the fog of the place would hide everything, and no eye gets used to the dark.
func _air(e: float) -> void:
	var here: Environment = w.mood["env"]
	if w.camera.environment == null:
		w.camera.environment = here.duplicate()
	var air := w.camera.environment
	var cave: bool = (w.mood["sun"] as DirectionalLight3D).light_energy < 0.05
	air.ambient_light_color = here.ambient_light_color
	air.fog_light_color = here.fog_light_color
	air.fog_sky_affect = here.fog_sky_affect
	air.fog_density = here.fog_density * lerpf(1.0, 0.3, e)
	air.volumetric_fog_density = here.volumetric_fog_density * lerpf(1.0, 0.25, e)
	air.ambient_light_energy = here.ambient_light_energy * lerpf(1.0, 1.7 if cave else 1.25, e)
	air.tonemap_exposure = here.tonemap_exposure * lerpf(1.0, 1.35 if cave else 1.2, e)


## A little light on whoever is looked after, so that they stand out from the ground.
func _light(e: float) -> void:
	if not is_instance_valid(_lamp):
		_lamp = OmniLight3D.new()
		_lamp.shadow_enabled = false
		_lamp.light_specular = 0.1
		_lamp.light_volumetric_fog_energy = 0.0
		_lamp.omni_attenuation = 0.9
		w.viewport.add_child(_lamp)
	_lamp.visible = true
	_lamp.omni_range = maxf(11.0, dist * 0.9)
	_lamp.light_color = Color(0.92, 0.86, 0.78)
	_lamp.light_energy = 1.9 * e
	var b := w.camera.global_basis
	_lamp.global_position = Vector3(focus.x, _y + 5.0, focus.y) + Vector3(b.z.x, 0, b.z.z).normalized() * 3.0


# ---------------- steering ----------------
## Keys and the edge of the screen. Call it each frame while the player may steer.
func steer(dt: float, edge: bool = false) -> void:
	var m := Vector2.ZERO
	for q in [[KEY_W, Vector2(0, 1)], [KEY_S, Vector2(0, -1)], [KEY_D, Vector2(1, 0)], [KEY_A, Vector2(-1, 0)], [KEY_UP, Vector2(0, 1)], [KEY_DOWN, Vector2(0, -1)], [KEY_RIGHT, Vector2(1, 0)], [KEY_LEFT, Vector2(-1, 0)]]:
		if Input.is_physical_key_pressed(q[0]):
			m += q[1]
	if edge and not Game.testing and int(Game.settings["edgePan"]) == 1 and w.get_window().has_focus():
		var p: Vector2 = w.mouse
		m += Vector2(float(p.x > 1908) - float(p.x < 12), float(p.y < 12) - float(p.y > 1068))
	idle += dt
	if m != Vector2.ZERO:
		idle = 0.0
		var fwd := Vector2(sin(yaw), cos(yaw))
		pan += (fwd * m.y + Vector2(-fwd.y, fwd.x) * m.x).normalized() * dt * maxf(8.0, dist * 0.8)
		if not leash.is_empty():
			pan = (goal + pan - leash[0]).limit_length(leash[1]) + leash[0] - goal
	yaw_t += dt * (0.8 + 0.4 * int(Game.settings["camSpeed"])) * (float(Input.is_physical_key_pressed(KEY_E)) - float(Input.is_physical_key_pressed(KEY_Q)))


func wheel(dy: float) -> void:
	dist_t = clampf(dist_t * pow(0.9, dy), CLOSE, FAR)


## Returns true when the mouse was turning the view.
func drag(rel: Vector2) -> bool:
	if not (Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)):
		return false
	yaw_t -= rel.x * 0.0022 * (0.5 + int(Game.settings["camSpeed"]) * 0.35)
	return true


# ---------------- the ground on the screen ----------------
func ground(p: Vector2, up: float = 0.0) -> Vector3:
	return Vector3(p.x, w.land.height(p.x, p.y) + up, p.y)


func ground_under(p: Vector2) -> Vector2:
	var from := w.camera.project_ray_origin(p)
	var dir := w.camera.project_ray_normal(p)
	if dir.y > -0.05:
		return Vector2.INF
	var y := _y
	var q := Vector2.INF
	for i in 5:
		var h := from + dir * ((y - from.y) / dir.y)
		q = Vector2(h.x, h.z)
		y = lerpf(y, w.land.height(q.x, q.y), 0.8)
	return q


func on_screen(p: Vector3) -> Vector2:
	return w.camera.unproject_position(p)


func circle(at: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var y := w.land.height(at.x, at.y)
	for i in 41:
		var q := at + Vector2.from_angle(TAU * i / 40.0) * r
		pts.append(on_screen(Vector3(q.x, clampf(w.land.height(q.x, q.y), y - 0.5, y + 0.5) + 0.05, q.y)))
	return pts


func ring(at: Vector2, r: float, col: Color, wide: float) -> void:
	var pts := circle(at, r)
	w.draw_polyline(pts, Color(0, 0, 0, col.a * 0.5), wide + 2.5, true)
	w.draw_polyline(pts, col, wide, true)


func dots(from: Vector2, points: PackedVector2Array, metres: float, good: Color, bad: Color) -> void:
	var gone := 0.0
	var a := from
	for p in points:
		var d := a.distance_to(p)
		var t := fmod(0.32 - fmod(gone, 0.32), 0.32)
		while t < d:
			var fine := gone + t <= metres
			var c := on_screen(ground(a.lerp(p, t / d), 0.05))
			w.draw_circle(c, 4.6, Color(0, 0, 0, 0.45))
			w.draw_circle(c, 3.4 if fine else 2.6, good if fine else bad)
			t += 0.32
		gone += d
		a = p


## Words on a dark strip, their middle at p.
func label(p: Vector2, big: String, small: String, col: Color) -> void:
	var wide := maxf(UI.text_width(big, "serif_b", 25), UI.text_width(small, "fell_i", 20) if small != "" else 0.0) + 34
	var tall := 62.0 if small != "" else 38.0
	p.x = clampf(p.x, wide / 2 + 10, 1910 - wide / 2)
	p.y = maxf(p.y, 60)
	var r := Rect2(p.x - wide / 2, p.y - 20, wide, tall)
	w.draw_rect(r, Color(0.025, 0.018, 0.018, 0.78))
	UI.rect(w, UI.with_a(col, 90), r, true)
	UI.text(w, big, "serif_b", 25, col.lightened(0.15), p, "c")
	if small != "":
		UI.text(w, small, "fell_i", 20, UI.BONE, p + Vector2(0, 26), "c")
