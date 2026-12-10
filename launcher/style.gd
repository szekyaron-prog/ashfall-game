class_name Style
## Theme for the launcher's controls (matches the game's menus) and a tiny Markdown -> BBCode converter
## for the release notes.


static func box(bg: Color, edge: Color, width: int = 1, pad: Vector2 = Vector2(18, 8)) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.set_border_width_all(width)
	s.content_margin_left = pad.x
	s.content_margin_right = pad.x
	s.content_margin_top = pad.y
	s.content_margin_bottom = pad.y
	return s


static func make_theme() -> Theme:
	var t = Theme.new()
	t.default_font = UI.font("serif")
	t.default_font_size = 24
	var bg = UI.rgba(24, 17, 18, 235)
	for cls in ["Button", "OptionButton"]:
		t.set_stylebox("normal", cls, box(bg, UI.with_a(UI.BONE_DIM, 130)))
		t.set_stylebox("hover", cls, box(UI.rgba(34, 22, 23, 240), UI.with_a(UI.BONE, 210)))
		t.set_stylebox("pressed", cls, box(UI.rgba(48, 18, 17, 245), UI.BLOOD_BRIGHT))
		t.set_stylebox("disabled", cls, box(UI.rgba(18, 13, 14, 200), UI.with_a(UI.BONE_FAINT, 80)))
		t.set_stylebox("focus", cls, StyleBoxEmpty.new())
		t.set_font("font", cls, UI.font("fell"))
		t.set_color("font_color", cls, UI.BONE_DIM)
		t.set_color("font_hover_color", cls, UI.BONE)
		t.set_color("font_pressed_color", cls, UI.BONE)
		t.set_color("font_disabled_color", cls, UI.with_a(UI.BONE_FAINT, 150))
	t.set_stylebox("panel", "PopupMenu", box(UI.rgba(16, 11, 12, 250), UI.LINE_STRONG, 1, Vector2(6, 6)))
	t.set_stylebox("hover", "PopupMenu", box(UI.rgba(70, 18, 15, 240), UI.with_a(UI.BLOOD_BRIGHT, 180), 1, Vector2(6, 4)))
	t.set_font("font", "PopupMenu", UI.font("fell"))
	t.set_color("font_color", "PopupMenu", UI.BONE_DIM)
	t.set_color("font_hover_color", "PopupMenu", UI.BONE)
	t.set_constant("v_separation", "PopupMenu", 14)
	t.set_font("font", "CheckBox", UI.font("fell_i"))
	t.set_font_size("font_size", "CheckBox", 23)
	t.set_color("font_color", "CheckBox", UI.BONE_DIM)
	t.set_color("font_hover_color", "CheckBox", UI.BONE)
	t.set_color("font_pressed_color", "CheckBox", UI.BONE)
	t.set_color("font_hover_pressed_color", "CheckBox", UI.BONE)
	t.set_icon("checked", "CheckBox", check_icon(true))
	t.set_icon("unchecked", "CheckBox", check_icon(false))
	t.set_icon("checked_disabled", "CheckBox", check_icon(true))
	t.set_icon("unchecked_disabled", "CheckBox", check_icon(false))
	t.set_constant("h_separation", "CheckBox", 12)
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		t.set_stylebox(st, "CheckBox", StyleBoxEmpty.new())
	t.set_stylebox("scroll", "VScrollBar", box(UI.rgba(0, 0, 0, 60), UI.rgba(0, 0, 0, 0), 0, Vector2(3, 0)))
	t.set_stylebox("grabber", "VScrollBar", box(UI.with_a(UI.BONE_FAINT, 150), UI.rgba(0, 0, 0, 0), 0, Vector2(3, 0)))
	t.set_stylebox("grabber_highlight", "VScrollBar", box(UI.with_a(UI.BONE_DIM, 200), UI.rgba(0, 0, 0, 0), 0, Vector2(3, 0)))
	t.set_stylebox("grabber_pressed", "VScrollBar", box(UI.BLOOD_BRIGHT, UI.rgba(0, 0, 0, 0), 0, Vector2(3, 0)))
	t.set_font("normal_font", "RichTextLabel", UI.font("serif"))
	t.set_font("bold_font", "RichTextLabel", UI.font("serif_b"))
	t.set_font("italics_font", "RichTextLabel", UI.font("serif_i"))
	t.set_font("bold_italics_font", "RichTextLabel", UI.font("serif_b"))
	t.set_font_size("normal_font_size", "RichTextLabel", 25)
	t.set_font_size("bold_font_size", "RichTextLabel", 25)
	t.set_font_size("italics_font_size", "RichTextLabel", 25)
	t.set_color("default_color", "RichTextLabel", UI.BODY)
	t.set_color("selection_color", "RichTextLabel", UI.with_a(UI.BLOOD, 160))
	t.set_constant("line_separation", "RichTextLabel", 4)
	t.set_color("font_color", "Label", UI.BONE)
	return t


static func glow_button(b: Button, _size: int = 0) -> void:
	b.add_theme_stylebox_override("normal", box(UI.rgba(58, 13, 11, 240), UI.with_a(UI.BLOOD_BRIGHT, 210), 2))
	b.add_theme_stylebox_override("hover", box(UI.rgba(86, 18, 14, 245), UI.rgba(255, 110, 80), 2))
	b.add_theme_stylebox_override("pressed", box(UI.rgba(110, 22, 16, 250), UI.rgba(255, 150, 120), 2))
	b.add_theme_stylebox_override("disabled", box(UI.rgba(30, 16, 16, 220), UI.with_a(UI.BLOOD, 140), 2))
	b.add_theme_color_override("font_color", UI.BONE)
	b.add_theme_color_override("font_hover_color", Color8(255, 240, 225))
	b.add_theme_color_override("font_disabled_color", UI.BONE_FAINT)


static func check_icon(on: bool) -> Texture2D:
	var svg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 26 26"><rect x="3" y="3" width="20" height="20" fill="#120c0d" stroke="#a39a8d" stroke-width="1.5"/>'
	if on:
		svg += '<path d="M13 6 L20 13 L13 20 L6 13 Z" fill="#d0372a"/>'
	svg += '</svg>'
	return Art.svg_texture(svg, 26, 26)


static func _inline(s: String) -> String:
	s = s.replace("[", "[lb]")
	var link = RegEx.create_from_string("\\[lb\\]([^\\]]+)\\]\\((https?://[^)\\s]+)\\)")
	s = link.sub(s, "[url=$2][color=#d9b35a]$1[/color][/url]", true)
	s = RegEx.create_from_string("\\*\\*(.+?)\\*\\*").sub(s, "[b]$1[/b]", true)
	s = RegEx.create_from_string("__(.+?)__").sub(s, "[b]$1[/b]", true)
	s = RegEx.create_from_string("(?<![\\w*])\\*(?!\\s)(.+?)(?<!\\s)\\*(?![\\w*])").sub(s, "[i]$1[/i]", true)
	s = RegEx.create_from_string("(?<!\\w)_(?!\\s)(.+?)(?<!\\s)_(?!\\w)").sub(s, "[i]$1[/i]", true)
	s = RegEx.create_from_string("`([^`]+)`").sub(s, "[color=#c9a45a]$1[/color]", true)
	return s


## Enough Markdown for release notes: headings, bullets, bold, italics, links, code.
static func markdown_to_bbcode(md: String) -> String:
	var out = PackedStringArray()
	var blank = false
	for raw in md.replace("\r", "").split("\n"):
		var line = raw.strip_edges(false, true)
		var t = line.strip_edges()
		if t == "":
			if not blank and out.size() > 0:
				out.append("")
			blank = true
			continue
		blank = false
		if t.begins_with("#"):
			var h = t.lstrip("#").strip_edges()
			out.append("[font=res://fonts/fell.ttf][font_size=30][color=#ece4d6]%s[/color][/font_size][/font]" % _inline(h))
		elif t.begins_with("- ") or t.begins_with("* ") or t.begins_with("+ "):
			var depth = (line.length() - line.lstrip(" ").length()) / 2
			out.append("%s[color=#d0372a]◆[/color]  %s" % ["      ".repeat(depth + 1), _inline(t.substr(2))])
		elif t == "---" or t == "***":
			out.append("[color=#6d655c]────────[/color]")
		else:
			out.append(_inline(t))
	while out.size() > 0 and out[out.size() - 1] == "":
		out.remove_at(out.size() - 1)
	return "\n".join(out)
