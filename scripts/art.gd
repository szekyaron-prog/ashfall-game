class_name Art
## Procedural art: SVG ornaments (rasterized at runtime) and the menu
## backdrop layers (built as polygon draw lists). No image files shipped.

const LW := 1920
const LH := 1080
const MARGIN := 240

static var _tex_cache := {}


static func svg_texture(svg: String, w: int, h: int) -> Texture2D:
	var key := "%d|%d|%d" % [svg.hash(), w, h]
	if _tex_cache.has(key):
		return _tex_cache[key]
	var vb := svg.get_slice("viewBox=\"", 1).get_slice("\"", 0).split(" ")
	var vw := float(vb[2])
	var img := Image.new()
	# rasterize at 2x then downscale for clean edges
	var sc := 2.0 * w / vw
	img.load_svg_from_string(svg, sc)
	img.resize(w, h, Image.INTERPOLATE_LANCZOS)
	var t := ImageTexture.create_from_image(img)
	_tex_cache[key] = t
	return t


static func ornament(name: String, w: int, h: int, color: String = "#ece4d6") -> Texture2D:
	var svg := ""
	match name:
		"sigil": svg = sigil(color)
		"corner": svg = corner(color)
		"thorn_vine": svg = thorn_vine(h, color)
	return svg_texture(svg, w, h)


static func sigil(color: String) -> String:
	return ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 60 24">'
		+ '<path d="M4 12 L22 12 M38 12 L56 12" stroke="{c}" stroke-width="1"/>'
		+ '<path d="M22 4 L38 20 M38 4 L22 20" stroke="{c}" stroke-width="2.2" stroke-linecap="round"/>'
		+ '<path d="M30 6 L33 12 L30 18 L27 12 Z" fill="{c}"/>'
		+ '<circle cx="20" cy="12" r="1.6" fill="{c}"/><circle cx="40" cy="12" r="1.6" fill="{c}"/></svg>').format({"c": color})


static func corner(color: String) -> String:
	return ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">'
		+ '<path d="M2 62 C2 30 10 10 40 4 C30 10 18 18 14 34 C22 22 34 18 46 20 C34 24 24 32 20 48" fill="none" stroke="{c}" stroke-width="2"/>'
		+ '<path d="M40 4 q8 -2 14 2 q-8 0 -12 4z M14 34 q-6 -4 -6 -10 q4 6 8 7z M46 20 q6 0 10 5 q-6 -2 -11 -2z M20 48 q-7 0 -10 -4 q6 1 10 1z" fill="{c}"/>'
		+ '<circle cx="2" cy="62" r="2.4" fill="{c}"/></svg>').format({"c": color})


static func thorn_vine(height: int, color: String) -> String:
	var d := "M14 0"
	var thorns := ""
	for y in range(0, height + 1, 20):
		var x := 14 + sin(y / 34.0) * 6
		d += " L%.1f %d" % [x, y]
		if (y / 20) % 2 == 1:
			var s := 1 if (y / 20) % 4 == 1 else -1
			thorns += '<path d="M%.1f %d q%d -2 %d -8 q%d 5 %d 11z" fill="%s"/>' % [x, y, s * 6, s * 10, -s * 3, -s * 9, color]
	var d2 := "M14 0"
	for y in range(0, height + 1, 10):
		d2 += " L%.1f %d" % [14 + sin(y / 34.0 + 2.5) * 7, y]
	return ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 28 %d"><path d="%s" fill="none" stroke="%s" stroke-width="2.2"/>' % [height, d, color]
		+ '<path d="%s" fill="none" stroke="%s" stroke-width="1.2" opacity=".7"/>%s</svg>' % [d2, color, thorns])


static func skull(variant: int) -> String:
	var ink := "#120d0d"
	var shade := 'fill="%s" fill-opacity=".32"' % ink
	var open_ := 4 if variant == 0 else (26 if variant == 2 else 18)
	var top := ""
	var bot := ""
	var i := 0
	for x in [62, 72, 82, 92, 102, 112, 122, 132]:
		var j := 160 + (i % 2) * 2
		top += '<path d="M%d 150 C%d %d %d %d %d 150" fill="#efe8da" stroke-width="1.6"/>' % [x, x, j, x + 9, j, x + 9]
		if variant >= 1 and (i == 0 or i == 7):
			top += '<path d="M%d 152 L%.1f 172 L%d 152" fill="#efe8da" stroke-width="1.6"/>' % [x + 1, x + 4.5, x + 8]
		var k := 157 - (i % 2)
		bot += '<path d="M%d 166 C%d %d %d %d %d 166" fill="#efe8da" stroke-width="1.6"/>' % [x + 1, x + 1, k, x + 9, k, x + 9]
		i += 1
	var thorns := ""
	if variant == 0:
		thorns = '<g stroke="#cfc6b6" stroke-width="1.6" fill="none" opacity=".55"><path d="M8 120 C20 40 60 0 100 -2 C140 0 180 40 192 120"/></g>'
	var spikes := ""
	if variant == 2:
		spikes = ('<g stroke="%s" stroke-width="2" stroke-linejoin="round" fill="#e3dccd">' % ink
			+ '<path d="M44 62 L-4 24 L52 76z"/><path d="M160 58 L210 20 L150 76z"/><path d="M98 22 L104 -16 L112 22z"/>'
			+ '<path d="M150 150 L206 188 L140 166z"/><path d="M56 164 L8 210 L72 172z"/></g>')
	var cracks := ""
	if variant >= 1:
		var extra := '<path d="M112 20 L106 40 L118 52 L110 70"/><path d="M160 96 L148 104 L152 118"/>' if variant == 2 else ""
		cracks = ('<g stroke="%s" stroke-width="2.2" fill="none" stroke-linecap="round">' % ink
			+ '<path d="M78 26 L84 44 L74 58 L82 70"/><path d="M84 44 L96 50"/><path d="M140 40 L130 56 L138 66"/><path d="M42 84 L54 92 L50 104"/>'
			+ extra + '</g>')
	var eyes := '<circle cx="76" cy="92" r="3" fill="#b8261c" stroke="none"/><circle cx="126" cy="92" r="3" fill="#b8261c" stroke="none"/>' if variant == 0 else ""
	var s := '<svg xmlns="http://www.w3.org/2000/svg" viewBox="-12 -20 224 250">'
	s += '<defs><radialGradient id="g" cx="45%" cy="35%" r="70%"><stop offset="0" stop-color="#efe8da"/><stop offset=".7" stop-color="#cfc6b4"/><stop offset="1" stop-color="#9a9282"/></radialGradient></defs>'
	s += thorns + spikes
	s += '<g stroke="%s" stroke-width="2.6" stroke-linejoin="round" stroke-linecap="round">' % ink
	s += '<path d="M100 14 C52 14 28 50 30 92 C31 110 38 122 46 130 C50 138 52 146 56 150 L146 150 C150 146 152 138 156 130 C164 122 171 110 172 92 C174 50 148 14 100 14Z" fill="url(#g)"/>'
	s += '<path d="M32 96 C34 118 44 128 52 140 L58 118 C46 112 40 104 32 96Z" %s/>' % shade
	s += '<path d="M170 94 C168 116 158 128 150 140 L144 118 C156 112 162 104 170 94Z" %s/>' % shade
	s += '<path d="M60 30 C66 50 64 70 54 84" fill="none" stroke-width="1.2"/><path d="M146 34 C138 52 140 70 150 84" fill="none" stroke-width="1.2"/>'
	s += '<path d="M52 84 C56 70 70 64 86 68 C98 72 100 88 94 102 C88 114 70 116 60 108 C54 102 52 94 52 84Z" fill="#0d0909"/>'
	s += '<path d="M150 84 C146 70 132 64 116 68 C104 72 102 88 108 102 C114 114 132 116 142 108 C148 102 150 94 150 84Z" fill="#0d0909"/>'
	s += '<path d="M50 80 C60 62 84 60 96 72" fill="none" stroke-width="3.4"/><path d="M152 80 C142 62 118 60 106 72" fill="none" stroke-width="3.4"/>'
	s += eyes
	s += '<path d="M48 112 C56 124 70 126 82 122" fill="none" stroke-width="1.6"/><path d="M154 112 C146 124 132 126 120 122" fill="none" stroke-width="1.6"/>'
	s += '<path d="M100 106 C94 116 90 126 92 132 L100 128 L108 132 C110 126 106 116 100 106Z" fill="#0d0909"/>'
	s += '<path d="M62 138 C74 134 128 134 140 138 L138 152 L64 152Z" fill="url(#g)"/>'
	s += top
	s += '<path d="M60 156 C80 %d 122 %d 142 156 L142 %d L60 %dZ" fill="#0d0909"/>' % [158 + open_, 158 + open_, 160 + open_, 160 + open_]
	s += '<g transform="translate(0 %d)">%s' % [open_, bot]
	s += '<path d="M52 152 C50 172 60 192 82 196 C94 198 108 198 120 196 C142 192 152 172 150 152 L140 164 C124 168 78 168 62 164Z" fill="url(#g)"/>'
	s += '<path d="M58 168 C64 184 80 192 100 192 C120 192 138 184 144 168 C140 178 120 186 100 186 C80 186 62 178 58 168Z" %s stroke="none"/></g>' % shade
	s += '</g>' + cracks + '</svg>'
	return s


## Save-slot thumbnail: tinted sky with a castle silhouette.
static func castle_thumb(w: int, h: int, tint: String) -> Texture2D:
	var key := "thumb|%s|%d|%d" % [tint, w, h]
	if _tex_cache.has(key):
		return _tex_cache[key]
	var cols := {"crimson": ["#c22a1c", "#1a0506"], "amber": ["#9a7a3a", "#120c06"], "verdant": ["#2f6a62", "#061210"]}[tint]
	var pts := [[0, 1], [0, .8], [.1, .78], [.12, .6], [.15, .5], [.17, .6], [.2, .6], [.2, .72], [.3, .7], [.31, .4], [.34, .22], [.36, .4],
		[.38, .4], [.38, .58], [.44, .58], [.44, .3], [.48, .06], [.52, .3], [.52, .56], [.6, .56], [.6, .36], [.63, .18], [.66, .36], [.67, .64],
		[.75, .62], [.75, .5], [.8, .5], [.8, .66], [.9, .7], [1, .74], [1, 1]]
	var poly := PackedVector2Array()
	for p in pts:
		poly.append(Vector2(p[0] * w, p[1] * h))
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %d %d">' % [w, h]
	svg += '<defs><linearGradient id="s" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="%s" stop-opacity=".8"/><stop offset="1" stop-color="%s"/></linearGradient>' % cols
	svg += '<linearGradient id="f" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#fff" stop-opacity="0"/><stop offset=".45" stop-color="#fff" stop-opacity="1"/></linearGradient>'
	svg += '<mask id="m"><rect width="%d" height="%d" fill="url(#f)"/></mask></defs><g mask="url(#m)">' % [w, h]
	svg += '<rect width="%d" height="%d" fill="url(#s)"/>' % [w, h]
	if tint == "crimson":
		svg += '<circle cx="%d" cy="%d" r="%d" fill="#c8281c"/>' % [int(w * 0.62), int(h * 0.35), int(h * 0.28)]
	var d := "M"
	for p in poly:
		d += " %.1f %.1f" % [p.x, p.y]
	svg += '<path d="%sZ" fill="#070505"/><rect x="%.1f" y="%.1f" width="3" height="7" fill="#ff3a1c"/></g></svg>' % [d, w * .47, h * .36]
	var img := Image.new()
	img.load_svg_from_string(svg, 1.0)
	var t := ImageTexture.create_from_image(img)
	_tex_cache[key] = t
	return t


# ---------------- menu backdrop ----------------
# Each layer is an Array of draw ops: ["poly", pts, color] | ["grad", pts, colors] | ["line", pts, color, width]

static func _jag(x0: float, x1: float, y0: float, y1: float, rough: float, rnd: RandomNumberGenerator, n: int = 7) -> Array:
	var pts := [Vector2(x0, y0), Vector2(x1, y1)]
	for level in n:
		var nw := [pts[0]]
		for k in range(pts.size() - 1):
			var a: Vector2 = pts[k]
			var b: Vector2 = pts[k + 1]
			var m := (a + b) / 2.0
			var d := a.distance_to(b)
			m.y += (rnd.randf() - 0.5) * d * rough
			m.x += (rnd.randf() - 0.5) * d * rough * 0.3
			nw.append(m)
			nw.append(b)
		pts = nw
	return pts


static func _fog(c: Color, fog: Color, k: float) -> Color:
	return c.lerp(fog, k)


static func _rock(ops: Array, poly: Array, base: Color, rim: Color, rim_dx: float, rnd: RandomNumberGenerator, facets: int, fog: Color, fk: float) -> void:
	var p := PackedVector2Array(poly)
	var rp := PackedVector2Array()
	for v in poly:
		rp.append(v + Vector2(rim_dx, -2))
	ops.append(["poly", rp, _fog(rim, fog, fk)])
	ops.append(["poly", p, _fog(base, fog, fk)])
	var x0 := INF
	var x1 := -INF
	var y0 := INF
	var y1 := -INF
	for v in poly:
		x0 = minf(x0, v.x); x1 = maxf(x1, v.x); y0 = minf(y0, v.y); y1 = maxf(y1, v.y)
	# angular facets, clipped to the silhouette
	for i in facets:
		var c := Vector2(rnd.randf_range(x0, x1), rnd.randf_range(y0, y1))
		var r := rnd.randf_range(25, 110)
		var tri := PackedVector2Array()
		for a in [rnd.randf_range(0, 2), rnd.randf_range(2, 4), rnd.randf_range(4, 6.2)]:
			tri.append(c + Vector2(cos(a) * r * rnd.randf_range(0.6, 1.2), sin(a) * r * rnd.randf_range(0.35, 0.9)))
		var v := rnd.randf_range(0.05, 0.13)
		var col := Color(1, 1, 1, v * 0.6) if rnd.randf() < 0.5 else Color(0, 0, 0, v * 1.6)
		for piece in Geometry2D.intersect_polygons(tri, p):
			if not Geometry2D.is_polygon_clockwise(piece) or true:
				ops.append(["poly", piece, col])
	# light falloff toward the bottom
	var cols := PackedColorArray()
	for v in poly:
		var k := clampf((v.y - y0) / maxf(1.0, y1 - y0), 0, 1)
		cols.append(Color(0, 0, 0, 0.55 * k))
	ops.append(["grad", p, cols])
	# cracks
	for i in facets / 4:
		var q := Vector2(rnd.randf_range(x0, x1), rnd.randf_range(y0, y1))
		if not Geometry2D.is_point_in_polygon(q, p):
			continue
		var line := PackedVector2Array([q])
		for k in 4:
			q += Vector2(rnd.randf_range(-22, 22), rnd.randf_range(6, 28))
			line.append(q)
		ops.append(["line", line, Color(0, 0, 0, 0.35), 2.0])


static func _tower(ops: Array, x: float, base: float, w: float, h: float, roof: float, rnd: RandomNumberGenerator, wins: int = 2,
		col: Color = Color8(22, 15, 16), rim: Color = Color8(150, 24, 18), fog: Color = Color.BLACK, fk: float = 0.0) -> void:
	var l := x - w / 2
	var t := base - h
	var shapes := [[Vector2(l, t), Vector2(l + w, t), Vector2(l + w, base), Vector2(l, base)]]
	var n := 4 if w < 40 else 6
	for i in n:
		if i % 2 == 0:
			var cw := w / n
			shapes.append([Vector2(l + i * cw, t), Vector2(l + (i + 1) * cw, t), Vector2(l + (i + 1) * cw, t - w * 0.14), Vector2(l + i * cw, t - w * 0.14)])
	if roof > 0:
		var top := t - w * 0.05
		shapes.append([Vector2(l - w * 0.12, top), Vector2(l + w * 1.12, top), Vector2(x, top - roof)])
		shapes.append([Vector2(x - 1.5, top - roof + 2), Vector2(x + 1.5, top - roof + 2), Vector2(x, top - roof * 1.3)])
	for sh in shapes:
		var q := PackedVector2Array()
		for v in sh:
			q.append(v + Vector2(3, -1))
		ops.append(["poly", q, _fog(rim, fog, fk)])
	for sh in shapes:
		ops.append(["poly", PackedVector2Array(sh), _fog(col, fog, fk)])
	for i in wins:
		if rnd.randf() < 0.4:
			continue
		var wx := x + rnd.randf_range(-0.25, 0.25) * w
		var wy := t + rnd.randf_range(0.15, 0.7) * h
		var wh := maxf(6, w * 0.18)
		ops.append(["poly", PackedVector2Array([Vector2(wx - 2, wy), Vector2(wx + 2, wy), Vector2(wx + 2, wy + wh), Vector2(wx - 2, wy + wh)]), Color8(255, 70, 30)])


static func _cat(parts: Array) -> Array:
	var out := []
	for i in parts.size():
		var seg: Array = parts[i]
		out.append_array(seg if i == 0 else seg.slice(1))
	return out


## Returns [[ops, depth], ...] for the four parallax layers.
static func menu_layers(seed_: int = 7) -> Array:
	var rnd := RandomNumberGenerator.new()
	rnd.seed = seed_
	var W := LW + MARGIN
	var fog := Color(0.11, 0.02, 0.025)
	var layers := []

	# 1. distant ridge
	var ops := []
	var ridge := _jag(0, W, 720, 700, 0.5, rnd, 7)
	ridge.append_array([Vector2(W, LH), Vector2(0, LH)])
	_rock(ops, ridge, Color8(34, 14, 16), Color8(110, 20, 16), 2, rnd, 30, fog, 0.45)
	layers.append([ops, 0.15])

	# 2. castle on its crag
	ops = []
	var cx := int(W * 0.44)
	var crag := [Vector2(cx - 520, LH), Vector2(cx - 420, 800)]
	crag.append_array(_jag(cx - 420, cx + 520, 770, 800, 0.35, rnd, 6))
	crag.append(Vector2(cx + 640, LH))
	_rock(ops, crag, Color8(30, 24, 25), Color8(170, 30, 22), 3, rnd, 40, fog, 0.18)
	var base := 660
	var wl := cx + 20 - 350
	ops.append(["poly", PackedVector2Array([Vector2(wl + 3, base - 1), Vector2(wl + 703, base - 1), Vector2(wl + 703, base + 69), Vector2(wl + 3, base + 69)]), _fog(Color8(150, 24, 18), fog, 0.18)])
	ops.append(["poly", PackedVector2Array([Vector2(wl, base), Vector2(wl + 700, base), Vector2(wl + 700, base + 70), Vector2(wl, base + 70)]), _fog(Color8(22, 15, 16), fog, 0.18)])
	for sp in [[-330, 40, 150, 60], [-270, 30, 200, 70], [-200, 56, 260, 80], [-120, 30, 330, 110], [120, 30, 340, 115],
			[200, 56, 280, 90], [280, 30, 210, 75], [350, 46, 170, 60], [430, 26, 140, 55]]:
		_tower(ops, cx + sp[0], base + 60, sp[1], sp[2], sp[3], rnd, 2, Color8(22, 15, 16), Color8(150, 24, 18), fog, 0.18)
	_tower(ops, cx, base + 60, 120, 280, 0, rnd, 4, Color8(22, 15, 16), Color8(150, 24, 18), fog, 0.18)
	_tower(ops, cx, base - 220, 84, 140, 0, rnd, 3, Color8(22, 15, 16), Color8(150, 24, 18), fog, 0.18)
	_tower(ops, cx, base - 360, 54, 110, 230, rnd, 2, Color8(22, 15, 16), Color8(150, 24, 18), fog, 0.18)
	ops.append(["circle", Vector2(cx, base - 145), 14.0, Color8(255, 80, 36)])
	ops.append(["poly", PackedVector2Array([Vector2(cx - 14, base - 146), Vector2(cx + 14, base - 146), Vector2(cx + 14, base - 106), Vector2(cx - 14, base - 106)]), Color8(255, 80, 36)])
	_tower(ops, cx + 520, base + 120, 130, 120, 70, rnd, 3, Color8(22, 15, 16), Color8(150, 24, 18), fog, 0.18)
	layers.append([ops, 0.3])

	# 3. framing cliffs
	ops = []
	var left := [Vector2(0, 40)]
	left.append_array(_cat([_jag(0, 420, 40, 300, 0.3, rnd, 5), _jag(420, 520, 300, 700, 0.4, rnd, 4), _jag(520, 380, 700, LH, 0.3, rnd, 4)]).slice(1))
	left.append(Vector2(0, LH))
	_rock(ops, left, Color8(46, 52, 52), Color8(190, 36, 26), 4, rnd, 90, fog, 0.05)
	var right := [Vector2(W, 120)]
	right.append_array(_cat([_jag(W, W - 380, 120, 260, 0.35, rnd, 5), _jag(W - 380, W - 600, 260, 560, 0.4, rnd, 4), _jag(W - 600, W - 480, 560, LH, 0.3, rnd, 4)]).slice(1))
	right.append(Vector2(W - 20, LH))
	right.append(Vector2(W, LH))
	_rock(ops, right, Color8(44, 50, 50), Color8(190, 36, 26), -4, rnd, 90, fog, 0.05)
	layers.append([ops, 0.7])

	# 4. foreground rubble and broken pillars
	ops = []
	for i in 9:
		var x := rnd.randf_range(200, W - 200)
		var w := rnd.randf_range(80, 220)
		var top := LH - rnd.randf_range(40, 120)
		var poly := [Vector2(x - w / 2, LH), Vector2(x - w * 0.3, top + rnd.randf_range(0, 30)), Vector2(x + w * 0.1, top),
			Vector2(x + w * 0.45, top + rnd.randf_range(10, 40)), Vector2(x + w / 2, LH)]
		_rock(ops, poly, Color8(26, 24, 24), Color8(120, 20, 16), 2, rnd, 6, fog, 0.0)
	for pl in [[W * 0.36, 210.0, 0.08], [W * 0.6, 160.0, -0.12]]:
		var x: float = pl[0]
		var h: float = pl[1]
		var tilt: float = pl[2]
		var pts := [Vector2(-26, 0), Vector2(26, 0), Vector2(22 + tilt * h, -h), Vector2(-30 + tilt * h, -h + 18)]
		var a := PackedVector2Array()
		var b := PackedVector2Array()
		for v in pts:
			a.append(Vector2(x + v.x + 3, LH + v.y))
			b.append(Vector2(x + v.x, LH + v.y))
		ops.append(["poly", a, Color8(110, 20, 16)])
		ops.append(["poly", b, Color8(28, 24, 24)])
		for k in range(1, 4):
			ops.append(["line", PackedVector2Array([Vector2(x - 24 + tilt * h * k / 4, LH - h * k / 4), Vector2(x + 22 + tilt * h * k / 4, LH - h * k / 4)]), Color8(16, 13, 13), 2.0])
	layers.append([ops, 1.2])
	return layers


## Executes a draw list built above.
static func draw_ops(ci: CanvasItem, ops: Array) -> void:
	for op in ops:
		match op[0]:
			"poly":
				_safe_poly(ci, op[1], op[2])
			"grad":
				if Geometry2D.triangulate_polygon(op[1]).size() > 0:
					ci.draw_polygon(op[1], op[2])
			"line":
				ci.draw_polyline(op[1], op[2], op[3], true)
			"circle":
				ci.draw_circle(op[1], op[2], op[3])


static func _safe_poly(ci: CanvasItem, pts: PackedVector2Array, col: Color) -> void:
	if pts.size() < 3:
		return
	if Geometry2D.triangulate_polygon(pts).size() > 0:
		ci.draw_colored_polygon(pts, col)
		return
	# self-intersecting outline: let Clipper clean it up
	for piece in Geometry2D.offset_polygon(pts, 0.01):
		if Geometry2D.triangulate_polygon(piece).size() > 0:
			ci.draw_colored_polygon(piece, col)
