class_name UI
## Immediate-mode drawing helpers for the dark fantasy UI.
## Every function draws onto a CanvasItem inside its _draw().

const BONE := Color8(236, 228, 214)
const BONE_DIM := Color8(163, 154, 141)
const BONE_FAINT := Color8(109, 101, 92)
const INK := Color8(11, 8, 9)
const BLOOD := Color8(143, 29, 26)
const BLOOD_BRIGHT := Color8(208, 55, 42)
const GOLD := Color8(201, 164, 90)
const HOPE := Color8(217, 179, 90)
const FEAR := Color8(154, 47, 176)
const BODY := Color8(216, 208, 195)
const LINE := Color(236 / 255.0, 228 / 255.0, 214 / 255.0, 56 / 255.0)
const LINE_STRONG := Color(236 / 255.0, 228 / 255.0, 214 / 255.0, 140 / 255.0)

const FONT_FILES := {
	"black": "res://assets/fonts/grenze.ttf",
	"fell": "res://assets/fonts/fell.ttf",
	"fell_i": "res://assets/fonts/fell_italic.ttf",
	"serif": "res://assets/fonts/cormorant.ttf",
	"serif_b": "res://assets/fonts/cormorant_bold.ttf",
	"serif_i": "res://assets/fonts/cormorant_italic.ttf",
}
static var _fonts := {}
static var _wrap_cache := {}


static func rgba(r: int, g: int, b: int, a: int = 255) -> Color:
	return Color8(r, g, b, a)


static func with_a(c: Color, a: int) -> Color:
	return Color(c.r, c.g, c.b, a / 255.0)


static func font(kind: String) -> Font:
	if not _fonts.has(kind):
		_fonts[kind] = load(FONT_FILES[kind])
	return _fonts[kind]


static func text_width(s: String, kind: String, size: int, spacing: int = 0) -> float:
	var f := font(kind)
	if spacing == 0:
		return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var w := 0.0
	for ch in s:
		w += f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	return w + spacing * maxi(0, s.length() - 1)


static func text_height(kind: String, size: int) -> float:
	return font(kind).get_height(size)


## Draws a string. anchor is one of: tl tc tr ml c mr bl bc br.
## Returns the rect the text occupies.
static func text(ci: CanvasItem, s: String, kind: String, size: int, color: Color, pos: Vector2,
		anchor: String = "tl", spacing: int = 0, shadow: bool = false) -> Rect2:
	var f := font(kind)
	var w := text_width(s, kind, size, spacing)
	var h := f.get_height(size)
	var x := pos.x
	var y := pos.y
	match anchor[anchor.length() - 1]:
		"c": x -= w / 2.0
		"r": x -= w
	if anchor.length() == 2:
		match anchor[0]:
			"m": y -= h / 2.0
			"b": y -= h
		if anchor == "tc":
			pass
	if anchor == "c":
		x = pos.x - w / 2.0
		y = pos.y - h / 2.0
	var r := Rect2(x, y, w, h)
	if s.is_empty():
		return r
	if shadow:
		var sc := Color(0, 0, 0, 0.67)
		for d in [Vector2(0, 3), Vector2(2, 4), Vector2(-2, 4)]:
			_raw(ci, f, s, size, sc, Vector2(x, y) + d, spacing)
	_raw(ci, f, s, size, color, Vector2(x, y), spacing)
	return r


static func _raw(ci: CanvasItem, f: Font, s: String, size: int, color: Color, top_left: Vector2, spacing: int) -> void:
	var base := top_left + Vector2(0, f.get_ascent(size))
	if spacing == 0:
		ci.draw_string(f, base, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
		return
	for ch in s:
		ci.draw_string(f, base, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
		base.x += f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + spacing


static func wrap(s: String, kind: String, size: int, width: float) -> PackedStringArray:
	var key := "%s|%s|%d|%d" % [s, kind, size, int(width)]
	if _wrap_cache.has(key):
		return _wrap_cache[key]
	var lines := PackedStringArray()
	var cur := ""
	for word in s.split(" "):
		var t := (cur + " " + word).strip_edges()
		if cur.is_empty() or text_width(t, kind, size) <= width:
			cur = t
		else:
			lines.append(cur)
			cur = word
	if not cur.is_empty():
		lines.append(cur)
	_wrap_cache[key] = lines
	return lines


## Paragraph; returns the y below the last line.
static func para(ci: CanvasItem, s: String, kind: String, size: int, color: Color, pos: Vector2, width: float, lh: int = 0) -> float:
	if lh == 0:
		lh = int(size * 1.3)
	var y := pos.y
	for line in wrap(s, kind, size, width):
		text(ci, line, kind, size, color, Vector2(pos.x, y))
		y += lh
	return y


static func rect(ci: CanvasItem, color: Color, r: Rect2, outline: bool = false, width: float = 1.0) -> void:
	if outline:
		ci.draw_rect(r.grow(-0.5), color, false, width)
	else:
		ci.draw_rect(r, color, true)


## Horizontal line, optionally fading to the left or right.
static func hline(ci: CanvasItem, x0: float, x1: float, y: float, color: Color = LINE, fade: String = "") -> void:
	if x1 <= x0:
		return
	var c0 := color
	var c1 := color
	if fade == "right":
		c1 = with_a(color, 0)
	elif fade == "left":
		c0 = with_a(color, 0)
	ci.draw_polygon(PackedVector2Array([Vector2(x0, y), Vector2(x1, y), Vector2(x1, y + 1), Vector2(x0, y + 1)]),
			PackedColorArray([c0, c1, c1, c0]))


static func ornament(name: String, w: int, h: int, color: String = "#ece4d6") -> Texture2D:
	return Art.ornament(name, w, h, color)


## Draws a texture, optionally mirrored.
static func tex(ci: CanvasItem, t: Texture2D, pos: Vector2, flip_h: bool = false, flip_v: bool = false, modulate: Color = Color.WHITE) -> void:
	if not flip_h and not flip_v:
		ci.draw_texture(t, pos, modulate)
		return
	var sz := t.get_size()
	var o := pos + Vector2(sz.x if flip_h else 0.0, sz.y if flip_v else 0.0)
	ci.draw_set_transform(o, 0.0, Vector2(-1.0 if flip_h else 1.0, -1.0 if flip_v else 1.0))
	ci.draw_texture(t, Vector2.ZERO, modulate)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func frame(ci: CanvasItem, r: Rect2, active: bool = true, fill: Color = Color8(18, 13, 14, 235), corners: int = 30, inner: bool = true) -> void:
	if fill.a > 0:
		ci.draw_rect(r, fill, true)
	rect(ci, LINE_STRONG if active else LINE, r, true)
	if inner:
		rect(ci, rgba(236, 228, 214, 60 if active else 22), r.grow(-5), true)
	if corners > 0 and active:
		var c := ornament("corner", corners, corners)
		var o := corners / 3.0
		tex(ci, c, Vector2(r.position.x - o, r.position.y - o), false, true)
		tex(ci, c, Vector2(r.end.x - corners + o, r.position.y - o), true, true)
		tex(ci, c, Vector2(r.position.x - o, r.end.y - corners + o))
		tex(ci, c, Vector2(r.end.x - corners + o, r.end.y - corners + o), true, false)


static func title_bar(ci: CanvasItem, label: String, y: float = 26, size: int = 86) -> Rect2:
	var r := text(ci, label, "black", size, BONE, Vector2(960, y), "tc", 0, true)
	var sg := ornament("sigil", 58, 23)
	var mid := r.get_center().y + 6
	tex(ci, sg, Vector2(r.position.x - 74, mid - 11))
	tex(ci, sg, Vector2(r.end.x + 16, mid - 11), true)
	hline(ci, r.position.x - 374, r.position.x - 80, mid, LINE_STRONG, "left")
	hline(ci, r.end.x + 80, r.end.x + 380, mid, LINE_STRONG, "right")
	return r


## Key hints along the bottom: items = [[key, label], ...]
static func kbd_hints(ci: CanvasItem, items: Array, y: float = 1030) -> void:
	var total := 0.0
	for it in items:
		total += text_width(it[0], "serif", 18) + 16 + 8 + text_width(it[1], "serif", 22)
	total += 36 * (items.size() - 1)
	var x := 960 - total / 2
	for it in items:
		var kw := text_width(it[0], "serif", 18)
		var box := Rect2(x, y - 13, kw + 16, 26)
		rect(ci, LINE_STRONG, box, true)
		text(ci, it[0], "serif", 18, BONE_DIM, box.get_center(), "c")
		x = box.end.x + 8
		var lr := text(ci, it[1], "serif", 22, BONE_DIM, Vector2(x, y), "ml")
		x = lr.end.x + 36


static func button(ci: CanvasItem, r: Rect2, label: String, hover: bool, enabled: bool = true, glow: bool = false, size: int = 24) -> void:
	ci.draw_rect(r, rgba(24, 17, 18, 235), true)
	var edge := BLOOD_BRIGHT if glow else (BONE if hover and enabled else BONE_DIM)
	rect(ci, with_a(edge, 200 if hover or glow else 130), r, true)
	rect(ci, with_a(edge, 60), r.grow(-4), true)
	text(ci, label, "fell", size, BONE if enabled else BONE_FAINT, r.get_center(), "c")


static func arrow(ci: CanvasItem, c: Vector2, d: int, color: Color, size: float = 16) -> void:
	ci.draw_line(Vector2(c.x - size * d, c.y), Vector2(c.x + size * d, c.y), color, 3.0, true)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(c.x + (size + 4) * d, c.y), Vector2(c.x + (size - 8) * d, c.y - 8),
			Vector2(c.x + (size - 8) * d, c.y + 8)]), color)


static func circled_x(ci: CanvasItem, c: Vector2, color: Color, r: float = 16) -> void:
	ci.draw_arc(c, r, 0, TAU, 40, color, 2.0, true)
	var k := r * 0.42
	ci.draw_line(c + Vector2(-k, -k), c + Vector2(k, k), color, 2.0, true)
	ci.draw_line(c + Vector2(-k, k), c + Vector2(k, -k), color, 2.0, true)


static func diamond_pts(c: Vector2, r: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(c.x, c.y - r), Vector2(c.x + r, c.y), Vector2(c.x, c.y + r), Vector2(c.x - r, c.y)])


static func diamond(ci: CanvasItem, c: Vector2, r: float, color: Color, outline: bool = false, width: float = 1.0) -> void:
	var p := diamond_pts(c, r)
	if outline:
		poly_outline(ci, p, color, width)
	else:
		ci.draw_colored_polygon(p, color)


static func poly_outline(ci: CanvasItem, p: PackedVector2Array, color: Color, width: float = 1.0) -> void:
	var q := p.duplicate()
	q.append(p[0])
	ci.draw_polyline(q, color, width, true)


static func fmt(n: int) -> String:
	if n > 0:
		return "+%d" % n
	if n < 0:
		return "−%d" % -n
	return "0"


## Tooltip box (drawn by the overlay).
static func tooltip(ci: CanvasItem, mouse: Vector2, title: String, body: String, meta: String, kind: String) -> void:
	var W := 400.0
	var lines := wrap(body, "serif", 21, W - 36)
	var h := 18 + (22 if kind != "" else 0) + 34 + (24 if meta != "" else 0) + 16 + lines.size() * 26 + 14
	var x := mouse.x + 22
	var y := mouse.y + 22
	if x + W > 1912:
		x = mouse.x - W - 22
	if y + h > 1072:
		y = 1072 - h
	var r := Rect2(x, y, W, h)
	frame(ci, r, true, rgba(20, 15, 16, 246), 0)
	var cy := y + 14
	if kind != "":
		text(ci, kind.to_upper(), "serif", 15, BLOOD_BRIGHT, Vector2(x + 18, cy), "tl", 2)
		cy += 22
	text(ci, title, "fell", 28, BONE, Vector2(x + 18, cy))
	cy += 34
	if meta != "":
		text(ci, meta, "serif_i", 19, GOLD, Vector2(x + 18, cy))
		cy += 24
	hline(ci, x + 18, x + W - 18, cy + 6, LINE_STRONG, "right")
	cy += 16
	para(ci, body, "serif", 21, BODY, Vector2(x + 18, cy), W - 36, 26)
