extends Screen
## The Hall of Embers: a castle hall testing ground where the created hero walks around
## with point-and-click CRPG controls. Left click moves (double click or Shift runs),
## wheel zooms, Q/E or middle/right drag turns the camera, 1/2 attack and cast.

const CM = preload("res://scripts/character.gd")
const WALK_SPEED := 1.45
const RUN_SPEED := 3.9
const PITCH_MIN := 0.55
const PITCH_MAX := 1.25

var viewport: SubViewport
var camera: Camera3D
var room: CastleRoom
var hero_root: Node3D
var hero: HeroModel
var hero_fill: OmniLight3D
var stand_in: MeshInstance3D  # used when no character models are installed
var c := {}

var path := PackedVector3Array()
var running := false
var facing := 0.0
var moving := false

var cam_target := Vector3.ZERO
var yaw := 0.0
var yaw_goal := 0.0
var pitch := 0.88
var dist := 11.0
var dist_goal := 11.0
var dragging := false

var hover_ring: MeshInstance3D
var click_ring: MeshInstance3D
var click_t := 0.0
var last_click := -10.0
var hover_ok := false


func _init() -> void:
	super()
	background = "stage"
	vignette = 0.55
	animated = true
	_build()


func _build() -> void:
	var box := SubViewportContainer.new()
	box.size = Vector2(1920, 1080)
	box.stretch = true
	box.show_behind_parent = true
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	viewport = SubViewport.new()
	viewport.size = Vector2i(1920, 1080)
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.positional_shadow_atlas_size = 4096
	box.add_child(viewport)
	room = CastleRoom.new()
	viewport.add_child(room)
	camera = Camera3D.new()
	camera.fov = 40.0
	camera.near = 0.1
	camera.far = 120.0
	viewport.add_child(camera)
	hero_root = Node3D.new()
	hero_root.name = "Hero"
	viewport.add_child(hero_root)
	# soft fill that follows the hero, so they read against the dark stone (a CRPG staple)
	var fill := OmniLight3D.new()
	fill.light_color = Color(1.0, 0.86, 0.74)
	fill.light_energy = 0.9
	fill.omni_range = 4.5
	fill.light_volumetric_fog_energy = 0.0
	fill.position = Vector3(0.6, 2.6, 1.6)
	fill.light_cull_mask = 0xFFFFF
	viewport.add_child(fill)
	hero_fill = fill
	hover_ring = _ring(Color(0.93, 0.89, 0.84, 0.55), 0.32)
	click_ring = _ring(Color(1.0, 0.2, 0.12, 0.9), 0.4)
	click_ring.visible = false


func _ring(col: Color, r: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = r - 0.03
	tm.outer_radius = r
	tm.rings = 32
	tm.ring_segments = 6
	mi.mesh = tm
	mi.scale = Vector3(1, 0.15, 1)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	m.no_depth_test = false
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	viewport.add_child(mi)
	return mi


# ---------------- hero ----------------
func enter(p: Dictionary) -> void:
	var ch = p.get("character", null)
	if ch == null:
		for s in Game.saves:
			if s is Dictionary and s.get("character") is Dictionary:
				ch = s["character"]
				break
	c = ch if ch is Dictionary else _default_hero()
	_spawn_hero()
	var start := room.to_world(room.nearest_walkable(Vector3(-9.5, 0, 0)))
	hero_root.position = start
	facing = PI / 2  # toward the throne
	path = PackedVector3Array()
	cam_target = start + Vector3(0, 1.0, 0)
	yaw = 0.0
	yaw_goal = 0.0
	_play("Idle")


func _default_hero() -> Dictionary:
	return {"name": "Wanderer", "ancestry": "human", "cls": "warrior", "body": "female", "hairStyle": "",
		"skin": CM.SKIN_TONES["default"][1], "hair": CM.HAIR_COLORS[1], "face": {}}


## Builds the hero exactly as character creation shows it. Kept in one place so a new
## character pipeline only has to change this function.
func _spawn_hero() -> void:
	for ch in hero_root.get_children():
		ch.queue_free()
	hero = null
	stand_in = null
	var anc: String = c.get("ancestry", "human")
	if HeroModel.available():
		hero = HeroModel.new()
		hero_root.add_child(hero)
		var types := HeroModel.body_types(anc)
		var body: String = c.get("body", "female")
		if not body in types and not types.is_empty():
			body = types[0]
		hero.set_body(anc, body)
		var styles := HeroModel.hair_styles(anc, body)
		var style: String = c.get("hairStyle", "")
		if not style in styles:
			style = styles[0] if not styles.is_empty() else ""
		hero.set_hair(style)
		var cls_id = c.get("cls")
		var k = Game.by_id(Game.data["CLASSES"], cls_id) if cls_id else null
		hero.set_class(cls_id if cls_id else "", k["weapons"] if k else [])
		hero.tint(Color.html(c.get("skin", "#d9a77f")), Color.html(c.get("hair", "#3a2418")),
			Color.html(CM.skin_tones(anc)[1]) if hero.own_body else Color(0.85, 0.655, 0.498))
		var face: Dictionary = c.get("face", {})
		for key in hero.face_keys():
			hero.set_face(key, float(face.get(key, 0.0)))
		var s := 1.0 if hero.own_body else CM.model_height(anc)
		hero.scale = Vector3(s, s, s)
	else:
		stand_in = MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = 0.28
		cap.height = 1.75
		stand_in.mesh = cap
		stand_in.position.y = 0.875
		stand_in.material_override = CastleRoom.mat(Color(0.5, 0.45, 0.42))
		hero_root.add_child(stand_in)


func _play(label: String) -> void:
	if hero and hero.current_anim != label:
		hero.play(label)


# ---------------- per frame ----------------
func update(dt: float) -> void:
	_walk(dt)
	# camera: smooth follow, zoom and turn
	yaw = lerp_angle(yaw, yaw_goal, minf(1.0, dt * 8.0))
	dist = lerpf(dist, dist_goal, minf(1.0, dt * 8.0))
	cam_target = cam_target.lerp(hero_root.position + Vector3(0, 1.0, 0), minf(1.0, dt * 5.0))
	var off := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * dist
	camera.look_at_from_position(cam_target + off, cam_target)
	hero_fill.position = hero_root.position + Vector3(sin(yaw) * 1.6, 2.6, cos(yaw) * 1.6)
	room.update_cutaway(camera.global_position, hero_root.position + Vector3(0, 1.0, 0))
	_update_hover()
	if click_ring.visible:
		click_t += dt
		var s := 1.0 + click_t * 0.6
		click_ring.scale = Vector3(s, 0.15, s)
		(click_ring.material_override as StandardMaterial3D).albedo_color.a = clampf(0.9 - click_t * 1.2, 0.0, 1.0)
		if click_t > 0.8:
			click_ring.visible = false


func _walk(dt: float) -> void:
	if path.is_empty():
		if moving:
			moving = false
			if hero == null or hero.current_anim in ["Walk", "Run"]:
				_play("Idle")
		_turn(dt)
		return
	var pos := hero_root.position
	var goal := path[0]
	var flat := Vector3(goal.x - pos.x, 0, goal.z - pos.z)
	var speed := RUN_SPEED if running else WALK_SPEED
	if flat.length() <= speed * dt:
		hero_root.position = Vector3(goal.x, room.floor_height(goal.x, goal.z), goal.z)
		path.remove_at(0)
		return
	var dir := flat.normalized()
	facing = atan2(dir.x, dir.z)
	var np := pos + dir * speed * dt
	np.y = lerpf(pos.y, room.floor_height(np.x, np.z), minf(1.0, dt * 12.0))
	hero_root.position = np
	moving = true
	_play("Run" if running else "Walk")
	_turn(dt)


func _turn(dt: float) -> void:
	hero_root.rotation.y = lerp_angle(hero_root.rotation.y, facing, minf(1.0, dt * 10.0))


func _ground_at(screen: Vector2) -> Variant:
	var o := camera.project_ray_origin(screen)
	var d := camera.project_ray_normal(screen)
	if absf(d.y) < 0.0001:
		return null
	var hit := o + d * (-o.y / d.y)
	if hit.x >= CastleRoom.DAIS_X:
		var hy := CastleRoom.DAIS_H
		hit = o + d * ((hy - o.y) / d.y)
	return hit


func _update_hover() -> void:
	var g = _ground_at(mouse)
	hover_ok = false
	if g == null or dragging:
		hover_ring.visible = false
		return
	var cell := room.cell_of(g)
	var inside: bool = absf(g.x) < CastleRoom.W and absf(g.z) < CastleRoom.D
	hover_ok = inside and room.walkable(cell)
	hover_ring.visible = inside
	hover_ring.position = Vector3(g.x, room.floor_height(g.x, g.z) + 0.03, g.z)
	(hover_ring.material_override as StandardMaterial3D).albedo_color = Color(0.93, 0.89, 0.84, 0.55) if hover_ok else Color(0.5, 0.1, 0.1, 0.4)


## Walks (or runs) to a point on the floor.
func move_to(target: Vector3, run: bool) -> void:
	path = room.find_path(hero_root.position, target)
	running = run
	if not path.is_empty():
		var end := path[path.size() - 1]
		click_ring.position = end + Vector3(0, 0.03, 0)
		click_ring.visible = true
		click_t = 0.0


func action(label: String) -> void:
	path = PackedVector3Array()
	if hero:
		hero.play(label)


# ---------------- HUD ----------------
func draw_screen() -> void:
	UI.text(self, "The Hall of Embers", "black", 54, UI.BONE, Vector2(48, 34), "tl", 0, true)
	UI.text(self, "Testing grounds of the Last Vigil", "fell_i", 24, UI.BONE_DIM, Vector2(52, 100), "tl")
	# hero plate
	var a = Game.by_id(Game.data["ANCESTRIES"], c.get("ancestry", "human"))
	var k = Game.by_id(Game.data["CLASSES"], c.get("cls")) if c.get("cls") else null
	var plate := Rect2(40, 880, 430, 120)
	UI.frame(self, plate, true, UI.rgba(14, 10, 11, 215), 26)
	var nm: String = c.get("name", "")
	UI.text(self, nm if nm != "" else "Nameless Wanderer", "fell", 32, UI.BONE, Vector2(plate.position.x + 28, plate.position.y + 26), "tl")
	UI.text(self, "%s %s" % [a["name"] if a else "", k["name"] if k else ""], "serif_i", 22, UI.BONE_DIM, Vector2(plate.position.x + 30, plate.position.y + 72), "tl")
	# action bar
	var acts := [["Attack", "1", "Swing your weapon at the air. Nothing here bleeds yet."], ["Cast", "2", "Call on your spellcraft. The hall answers with silence, for now."]]
	for i in acts.size():
		var r := Rect2(820 + i * 150, 950, 130, 54)
		var label: String = acts[i][0]
		UI.button(self, r, "%s  %s" % [acts[i][1], label], btn(r, action.bind(label)), hero != null, false, 21)
		tip(r, label, acts[i][2], "Key %s" % acts[i][1], "Action")
	var back := Rect2(1640, 40, 240, 52)
	UI.button(self, back, "Leave the Hall", btn(back, Game.go.bind("main", {})), true, false, 21)
	UI.kbd_hints(self, [["Click", "Walk"], ["Double click", "Run"], ["Wheel", "Zoom"], ["Q E", "Turn"], ["Esc", "Leave"]], 1040)


# ---------------- input ----------------
func mouse_down(pos: Vector2, button: int) -> void:
	if button == MOUSE_BUTTON_MIDDLE or button == MOUSE_BUTTON_RIGHT:
		dragging = true
		return
	if button != MOUSE_BUTTON_LEFT:
		return
	for i in range(buttons.size() - 1, -1, -1):
		var b: Array = buttons[i]
		if (b[0] as Rect2).has_point(pos):
			if b[2]:
				(b[1] as Callable).call()
			return
	var g = _ground_at(pos)
	if g == null or absf(g.x) > CastleRoom.W or absf(g.z) > CastleRoom.D:
		return
	var now := Time.get_ticks_msec() / 1000.0
	var dbl := now - last_click < 0.35
	last_click = now
	move_to(g, dbl or Input.is_key_pressed(KEY_SHIFT))


func mouse_up(_pos: Vector2, button: int) -> void:
	if button == MOUSE_BUTTON_MIDDLE or button == MOUSE_BUTTON_RIGHT:
		dragging = false


func mouse_move(_pos: Vector2, rel: Vector2) -> void:
	if dragging:
		yaw_goal -= rel.x * 0.006
		pitch = clampf(pitch + rel.y * 0.004, PITCH_MIN, PITCH_MAX)


func wheel(dy: float) -> void:
	dist_goal = clampf(dist_goal - dy * 1.2, 4.0, 18.0)


func key(e: InputEventKey) -> void:
	match e.keycode:
		KEY_ESCAPE:
			Game.go("main")
		KEY_Q:
			yaw_goal += PI / 4
		KEY_E:
			yaw_goal -= PI / 4
		KEY_1:
			action("Attack")
		KEY_2:
			action("Cast")
