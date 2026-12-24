extends SubScreen
## Scrolling credits.

const LINES := [["h", "Created by"], ["p", "Áron"], ["h", "Rules"], ["p", "Built on the Daggerheart System Reference Document 1.0"],
	["i", "Daggerheart is a trademark of Critical Role, LLC. Used under the Darrington Press Community Gaming License."],
	["h", "Engine"], ["p", "Godot Engine (MIT License)"], ["h", "Typefaces"], ["p", "Grenze Gotisch · IM Fell English · Cormorant Garamond"],
	["i", "SIL Open Font License"], ["h", "Sound recordings"], ["p", "AntumDeluge · rubberduck · TinyWorlds · kindland"], ["p", "Tsorthan Grove · jasinski · RandomMind · JaggedStone · artisticdude"], ["i", "Released into the public domain (CC0) on OpenGameArt.org"], ["h", "Music"], ["p", "Written for Ashfall by Claude"], ["i", "Played with the VSCO 2 Community Edition orchestra (Versilian Studios, CC0)"], ["h", "Voices"], ["p", "Original voices made with Kokoro (Apache License 2.0)"], ["h", "Bodies, cloth and movement"], ["p", "Universal Base Characters, Modular Character Outfits and Universal Animation Library by Quaternius"], ["i", "CC0. Heads, skins, hair, armor and the other ancestries are made from them for Ashfall"], ["h", "Forest and animals"], ["p", "Fir trees, maple trees and daisies by LOLIPOP"], ["p", "Dead trees by DJMaesen · Old tree by iGauravRajput"], ["p", "Dried mud with small plants by 3dhdscan · Horse running by verena stabel"], ["i", "From Sketchfab, licensed CC BY 4.0 (creativecommons.org/licenses/by/4.0), changed for Ashfall"], ["h", "The Stag"], ["p", "Made from \"The Human Deer\" by ceeleste"], ["i", "Sketchfab, Creative Commons Attribution 4.0. Changed for Ashfall"], ["h", "Motion capture"], ["p", "The data used in this project was obtained from mocap.cs.cmu.edu."],
	["i", "The database was created with funding from NSF EIA-0196217."], ["h", "Interface inspiration"], ["p", "Dark fantasy menu concepts by Rodrigo Bellão"],
	["h", "Prototype code & placeholder art"], ["p", "Claude"], ["s", ""], ["i", "The dark remembers every roll."]]

var t0 = 0.0


func _init() -> void:
	super()
	animated = true


func enter(_p: Dictionary) -> void:
	t0 = time


func draw_screen() -> void:
	UI.title_bar(self, "Credits")
	# clip the scroll to the band between title and hints
	var clip = Rect2(0, 180, 1920, 800)
	var y = clip.position.y + 800 - (time - t0) * 45
	for ln in LINES:
		var vis = y > clip.position.y - 60 and y < clip.end.y
		var a = 1.0
		if vis:
			a = clampf(minf(y - clip.position.y, clip.end.y - y) / 90.0, 0.0, 1.0)
		match ln[0]:
			"h":
				y += 40
				if vis: UI.text(self, ln[1], "black", 40, UI.with_a(UI.BONE, int(255 * a)), Vector2(960, y), "tc")
				y += 52
			"p":
				if vis: UI.text(self, ln[1], "serif", 27, UI.with_a(UI.BONE_DIM, int(255 * a)), Vector2(960, y), "tc")
				y += 36
			"i":
				if vis: UI.text(self, ln[1], "serif_i", 23, UI.with_a(UI.BONE_FAINT, int(255 * a)), Vector2(960, y), "tc")
				y += 32
			_:
				if vis: UI.tex(self, UI.ornament("sigil", 72, 29, "#a39a8d"), Vector2(924, y + 40), false, false, Color(1, 1, 1, a))
				y += 90
	if y < clip.position.y - 50:
		t0 = time
	UI.kbd_hints(self, [["Esc", "Back"]])


func key(e: InputEventKey) -> void:
	if e.keycode in [KEY_ESCAPE, KEY_BACKSPACE, KEY_ENTER]:
		Game.go("main")
