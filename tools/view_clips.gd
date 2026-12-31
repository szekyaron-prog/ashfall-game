extends Node
## The three small films on "Choose your View": the same walk into Dunmarrow, seen in each of the three ways.
## Saves every frame as a picture, 24 to a second. To make them anew:
##   godot --resolution 960x540 --fixed-fps 24 -- --test --film=/tmp/clips --open=village --walk --params='{"clips": [0, 1, 2],
##     "state": {"zone": "village", "pos": [-19, 3], "yaw": 1.6, "weapon": "longsword", "pack": {"longsword": 1}, "party": ["marta", "oswin"],
##     "flags": {"awake": true, "armed": true, "net": true, "forest": true, "g_in": true, "v_arrive": true, "v_empty": true, "joined_marta": true, "joined_oswin": true}}}'
## and then for eyes, shoulder and above:
##   ffmpeg -framerate 24 -i /tmp/clips/eyes_%03d.jpg -c:v libtheora -q:v 6 -g 24 -an assets/ui/views/eyes.ogv
## shoulder begins at -start_number 44, when nobody of the company is before the lens any more.

const FILES := ["eyes", "shoulder", "above"]
const FRAMES := 156                 # 6.5 seconds
const SIZE := Vector2i(640, 360)
const START := Vector2(-19, 3)
const WAY := [Vector2(-11, 2.6), Vector2(-3.6, 1.9)]      # up the muddy lane to the well

var w: WildScreen
var hand: Polygon2D                 # the mouse is not in the picture of the window: this one is


func film(screen: WildScreen, which: Array, dir: String) -> void:
	w = screen
	Game.settings["hud"] = 2
	while not w.play:
		await get_tree().process_frame
	print("CLIP begins")
	await _wait(9.0)      # until the first words are over
	var top := CanvasLayer.new()
	top.layer = 100
	add_child(top)
	hand = Polygon2D.new()
	hand.polygon = PackedVector2Array([Vector2(0, 0), Vector2(0, 46), Vector2(11, 36), Vector2(19, 54), Vector2(27, 50), Vector2(19, 33), Vector2(34, 32)])
	hand.color = Color8(236, 222, 190)
	var rim := Line2D.new()
	rim.points = hand.polygon
	rim.closed = true
	rim.width = 3.0
	rim.default_color = Color8(20, 12, 8)
	hand.add_child(rim)
	hand.visible = false
	top.add_child(hand)
	for m in which:
		w.change_view(int(m))
		w.pos = START
		w.vel = Vector2.ZERO
		var n := 0
		for a: Actor in w.mates.values():      # they come behind
			var at := START - Vector2(2.4 + 0.5 * n, 0.9 - 1.8 * n)
			a.snap(Vector3(at.x, w.land.height(at.x, at.y), at.y), PI / 2.0)
			n += 1
		w.yaw_t = PI / 2.0
		w.cam_yaw = w.yaw_t
		w.pitch_t = -0.04
		w.top.dist_t = 13.0
		w.top.yaw_t = PI / 2.0
		w.bot_wish = {"dir": Vector2.ZERO} if m != 2 else null
		await _wait(4.0)
		print("CLIP starts ", FILES[m])
		hand.visible = m == 2
		for i in FRAMES:
			if m == 2:
				_above(i / 24.0)
			else:
				_walk(i / 24.0)
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			if img == null:      # headless
				continue
			img.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
			img.save_jpg(dir.path_join("%s_%03d.jpg" % [FILES[m], i]), 0.95)
		print("CLIP ", FILES[m], " ", w.pos)
	get_tree().quit()


## In a hurry: nothing of it is seen.
func _wait(secs: float) -> void:
	Engine.time_scale = 10.0
	await get_tree().create_timer(secs).timeout
	Engine.time_scale = 1.0


## By the keys: along the lane, with a look around on the way.
func _walk(t: float) -> void:
	var to: Vector2 = WAY[0] if w.pos.x < WAY[0].x - 0.5 else WAY[1]
	var d := to - w.pos
	w.yaw_t = lerp_angle(w.yaw_t, atan2(d.x, d.y) + 0.45 * sin(maxf(0.0, t - 1.0) * 1.05), 0.12)
	w.pitch_t = -0.04 + 0.05 * sin(t * 0.8)
	var f := Vector2(sin(w.cam_yaw), cos(w.cam_yaw))
	var n := d.normalized()
	w.bot_wish = {"dir": Vector2(n.dot(Vector2(-f.y, f.x)), n.dot(f)) if t > 0.4 and d.length() > 0.5 else Vector2.ZERO, "run": false}


## By the mouse: a click, a turn of the wheel, another click further on.
func _above(t: float) -> void:
	var a := w.camera.unproject_position(w.top.ground(WAY[0]))
	var b := w.camera.unproject_position(w.top.ground(WAY[1]))
	var rest := Vector2(1240, 760)
	hand.position = rest.lerp(a, smoothstep(0.1, 0.8, t)) if t < 3.2 else a.lerp(b, smoothstep(3.2, 3.9, t))
	if t < 3.2 and t > 1.0:
		hand.position = hand.position.lerp(rest, smoothstep(1.2, 2.4, t))
	if t > 3.2:
		hand.position = rest.lerp(b, smoothstep(3.2, 3.9, t))
	for s in [[0.9, WAY[0]], [4.0, WAY[1]]]:
		if absf(t - s[0]) < 0.02:
			w.outlook.send(s[1])
			w.outlook._mark_t = 0.0
	w.top.dist_t = lerpf(13.0, 7.5, smoothstep(1.6, 2.6, t)) + 9.0 * smoothstep(4.6, 6.2, t)
	w.top.yaw_t = PI / 2.0 - 0.5 * smoothstep(4.4, 6.4, t)
