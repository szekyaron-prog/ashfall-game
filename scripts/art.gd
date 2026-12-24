class_name Art
## Procedural art: SVG ornaments (rasterized at runtime) and the menu
## backdrop layers (built as polygon draw lists). No image files shipped.


static var _tex_cache = {}


static func svg_texture(svg: String, w: int, h: int) -> Texture2D:
	var key = "%d|%d|%d" % [svg.hash(), w, h]
	if _tex_cache.has(key):
		return _tex_cache[key]
	var vb = svg.get_slice("viewBox=\"", 1).get_slice("\"", 0).split(" ")
	var vw = float(vb[2])
	var img = Image.new()
	# rasterize at 2x then downscale for clean edges
	var sc = 2.0 * w / vw
	img.load_svg_from_string(svg, sc)
	img.resize(w, h, Image.INTERPOLATE_LANCZOS)
	var t = ImageTexture.create_from_image(img)
	_tex_cache[key] = t
	return t


static func ornament(name: String, w: int, h: int, color: String = "#ece4d6") -> Texture2D:
	var svg = ""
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
	var d = "M14 0"
	var thorns = ""
	for y in range(0, height + 1, 20):
		var x = 14 + sin(y / 34.0) * 6
		d += " L%.1f %d" % [x, y]
		if (y / 20) % 2 == 1:
			var s = 1 if (y / 20) % 4 == 1 else -1
			thorns += '<path d="M%.1f %d q%d -2 %d -8 q%d 5 %d 11z" fill="%s"/>' % [x, y, s * 6, s * 10, -s * 3, -s * 9, color]
	var d2 = "M14 0"
	for y in range(0, height + 1, 10):
		d2 += " L%.1f %d" % [14 + sin(y / 34.0 + 2.5) * 7, y]
	return ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 28 %d"><path d="%s" fill="none" stroke="%s" stroke-width="2.2"/>' % [height, d, color]
		+ '<path d="%s" fill="none" stroke="%s" stroke-width="1.2" opacity=".7"/>%s</svg>' % [d2, color, thorns])


static func skull(variant: int) -> String:
	var ink = "#120d0d"
	var shade = 'fill="%s" fill-opacity=".32"' % ink
	var open_ = 4 if variant == 0 else (26 if variant == 2 else 18)
	var top = ""
	var bot = ""
	var i = 0
	for x in [62, 72, 82, 92, 102, 112, 122, 132]:
		var j = 160 + (i % 2) * 2
		top += '<path d="M%d 150 C%d %d %d %d %d 150" fill="#efe8da" stroke-width="1.6"/>' % [x, x, j, x + 9, j, x + 9]
		if variant >= 1 and (i == 0 or i == 7):
			top += '<path d="M%d 152 L%.1f 172 L%d 152" fill="#efe8da" stroke-width="1.6"/>' % [x + 1, x + 4.5, x + 8]
		var k = 157 - (i % 2)
		bot += '<path d="M%d 166 C%d %d %d %d %d 166" fill="#efe8da" stroke-width="1.6"/>' % [x + 1, x + 1, k, x + 9, k, x + 9]
		i += 1
	var thorns = ""
	if variant == 0:
		thorns = '<g stroke="#cfc6b6" stroke-width="1.6" fill="none" opacity=".55"><path d="M8 120 C20 40 60 0 100 -2 C140 0 180 40 192 120"/></g>'
	var spikes = ""
	if variant == 2:
		spikes = ('<g stroke="%s" stroke-width="2" stroke-linejoin="round" fill="#e3dccd">' % ink
			+ '<path d="M44 62 L-4 24 L52 76z"/><path d="M160 58 L210 20 L150 76z"/><path d="M98 22 L104 -16 L112 22z"/>'
			+ '<path d="M150 150 L206 188 L140 166z"/><path d="M56 164 L8 210 L72 172z"/></g>')
	var cracks = ""
	if variant >= 1:
		var extra = '<path d="M112 20 L106 40 L118 52 L110 70"/><path d="M160 96 L148 104 L152 118"/>' if variant == 2 else ""
		cracks = ('<g stroke="%s" stroke-width="2.2" fill="none" stroke-linecap="round">' % ink
			+ '<path d="M78 26 L84 44 L74 58 L82 70"/><path d="M84 44 L96 50"/><path d="M140 40 L130 56 L138 66"/><path d="M42 84 L54 92 L50 104"/>'
			+ extra + '</g>')
	var eyes = '<circle cx="76" cy="92" r="3" fill="#b8261c" stroke="none"/><circle cx="126" cy="92" r="3" fill="#b8261c" stroke="none"/>' if variant == 0 else ""
	var s = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="-12 -20 224 250">'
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
