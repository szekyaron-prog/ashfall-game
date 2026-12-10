extends Control
## Everything drawn (not clickable) on the launcher: header, panels, version details, progress.

var launcher: Node


func _init() -> void:
	size = Vector2(1920, 1080)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var L = launcher
	# darken behind the panels so text stays readable over the moon
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(1920, 0), Vector2(1920, 1080), Vector2(0, 1080)]),
		PackedColorArray([Color(0, 0, 0, 0.35), Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.2), Color(0, 0, 0, 0.5)]))

	# header
	for k in 3:
		UI.text(self, "Ashfall", "black", 112, Color(0.85, 0.12, 0.08, 0.10), Vector2(90 + (k - 1) * 3, 34 + 2), "tl")
	UI.text(self, "Ashfall", "black", 112, Color8(239, 230, 214), Vector2(90, 34), "tl", 0, true)
	UI.text(self, "of the Last Vigil", "black", 40, UI.BONE, Vector2(100, 162), "tl", 0, true)
	UI.tex(self, UI.ornament("sigil", 58, 23, "#a39a8d"), Vector2(400, 186))
	UI.text(self, "LAUNCHER", "serif", 20, UI.BONE_DIM, Vector2(476, 184), "tl", 5)

	# thorn vines climbing the panel edges
	UI.tex(self, UI.ornament("thorn_vine", 34, 640, "#5a1512"), Vector2(56, 330))
	UI.tex(self, UI.ornament("thorn_vine", 34, 560, "#5a1512"), Vector2(1846, 380), true)
	# news panel
	var news = Rect2(90, 260, 1020, 760)
	UI.frame(self, news, true, UI.rgba(14, 10, 11, 205), 34)
	UI.text(self, "Chronicle of Updates", "fell", 38, UI.BONE, Vector2(130, 286))
	var w = UI.text_width("Chronicle of Updates", "fell", 38)
	UI.hline(self, 140 + w, 1070, 312, UI.LINE_STRONG, "right")
	if L.offline:
		UI.text(self, "offline: saved posts", "serif_i", 20, UI.BLOOD_BRIGHT, Vector2(1070, 296), "tr")

	# version panel
	var side = Rect2(1250, 260, 580, 720)
	UI.frame(self, side, true, UI.rgba(14, 10, 11, 215), 34)
	if L.args.has("skull"):
		UI.tex(self, Art.svg_texture(Art.skull(0), 112, 125), Vector2(side.get_center().x - 56, side.position.y - 88), false, false, Color(0.78, 0.72, 0.68))
	UI.text(self, "VERSION", "serif", 18, UI.BONE_FAINT, Vector2(1290, 308), "tl", 4)
	var info: Dictionary = L._info(L.selected) if L.selected != "" else {}
	var y = 428.0
	if not info.is_empty():
		var title: String = info.get("title", "")
		UI.text(self, L.selected, "black", 54, UI.BLOOD_BRIGHT if L.selected == L._newest_tag() else UI.BONE, Vector2(1290, y))
		var vw = UI.text_width(L.selected, "black", 54)
		if title != "":
			var lines = UI.wrap_text(title, "fell_i", 28, 500 - vw - 20)
			var ty = y + 14
			for i in mini(2, lines.size()):
				UI.text(self, lines[i], "fell_i", 28, UI.BONE, Vector2(1290 + vw + 20, ty))
				ty += 30
		y += 76
		var facts = []
		var d = L.nice_date(info.get("date", ""))
		if d != "":
			facts.append("Released " + d)
		if int(info.get("size", 0)) > 0:
			facts.append(L.mb(int(info["size"])))
		facts.append("installed on this PC" if L.installed.has(L.selected) else "not installed")
		UI.text(self, "  ·  ".join(facts), "serif", 22, UI.BONE_DIM, Vector2(1290, y))
		y += 34
	elif L.loading:
		UI.text(self, "Asking GitHub for versions…", "fell_i", 26, UI.BONE_DIM, Vector2(1290, y))

	# status + progress
	var p: Array = L.progress()
	if p.size() > 0:
		var bar = Rect2(1290, 580, 520, 12)
		draw_rect(bar, UI.rgba(0, 0, 0, 160))
		var f: float = p[0]
		if f < 0:
			var x = fmod(Time.get_ticks_msec() / 1000.0, 1.0) * (bar.size.x - 120)
			draw_rect(Rect2(bar.position.x + x, bar.position.y, 120, bar.size.y), UI.BLOOD_BRIGHT)
		else:
			draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(f, 0, 1), bar.size.y)), UI.BLOOD_BRIGHT)
			UI.text(self, "%d%%" % int(f * 100), "fell", 24, UI.BONE, Vector2(1810, 572), "br")
		UI.rect(self, UI.LINE_STRONG, bar, true)
		UI.text(self, "Downloading %s" % L.dl_info["tag"] if L.dl_info["phase"] == "download" else "Verifying %s" % L.dl_info["tag"],
			"fell", 24, UI.BONE, Vector2(1290, 572), "bl")
		UI.text(self, p[1], "serif", 20, UI.BONE_DIM, Vector2(1290, 600))
	if L.status != "" and p.size() == 0:
		var col = {"good": UI.GOLD, "bad": UI.BLOOD_BRIGHT}.get(L.status_kind, UI.BONE_DIM)
		var sy = 548.0
		for line in UI.wrap_text(L.status, "serif_i", 22, 520).slice(0, 2):
			UI.text(self, line, "serif_i", 22, col, Vector2(1290, sy))
			sy += 26
	UI.hline(self, 1290, 1810, 858, UI.LINE, "")

	# edge vignette
	for i in 6:
		var a = 0.10 * (6 - i) / 6.0
		var m = i * 22.0
		draw_rect(Rect2(m, m, 1920 - 2 * m, 1080 - 2 * m), Color(0, 0, 0, a), false, 22.0)
	# footer
	UI.text(self, "Launcher v%s  ·  games stored in %s" % [L._launcher_version(), L._versions_dir()], "serif", 17, UI.BONE_FAINT,
		Vector2(90, 1052), "bl")
