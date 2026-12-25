class_name Chapters
## Where in the story a save stands, and how the menus show it.

## id: [chapter, place, one line under it]
const ALL := {
	"ship": ["Prologue", "The Contrition", "A prison ship, a bad captain, and a storm that has not finished."],
	"beach": ["Prologue", "The Wreck of the Contrition", "The sea gave you back. It kept everyone else."],
	"wood": ["Prologue", "The Drowned Wood", "Something in here fells trees and does not eat them."],
	"den": ["Prologue", "The Den", "The water goes down, and so do you."],
	"village": ["Chapter One", "Dunmarrow", "They are very polite about what they won't tell you."],
	"night": ["Chapter One", "Dunmarrow After Dark", "The bell has rung. Nobody uses a name until morning."],
	"hollow": ["Chapter One", "The Hollow Wood", "Somebody is calling for help. He has been calling for nine days."],
	"greatwood": ["Chapter One", "The Harrow Wood", "The road goes in at this end. Nobody can say where it comes out."],
	"burrow": ["Chapter One", "The Stag's Burrow", "It kept his boots. It kept everybody's boots."],
	"cult": ["Chapter One", "The Table", "They would like to know if you've eaten."],
}
const START := "ship"        # before the first save


static func of_state(st: Dictionary) -> String:
	var flags: Dictionary = st.get("flags", {})
	match st.get("zone", "ship"):
		"village": return "night" if flags.get("v_bell", false) else "village"
		"hollow", "burrow", "greatwood", "cult": return st["zone"]
		"lair": return "den"
		"camp": return of_state({"zone": st["camp"]["zone"], "pos": st["camp"]["pos"], "flags": flags})   # wherever they stopped
		"beach": return "wood" if float((st.get("pos", [0, 0]) as Array)[1]) < -10.0 else "beach"
	return START


static func of_save(sv: Dictionary) -> String:
	return of_state(sv.get("state", {}))


## The chapter of the newest save.
static func now() -> String:
	return START if Game.saves.is_empty() else of_save(Game.saves[0])


static func picture(id: String) -> Texture2D:
	return load("res://assets/ui/menu/%s.webp" % id)   # keep what this returns for as long as it is drawn


static func depth(id: String) -> Texture2D:
	return load("res://assets/ui/menu/%s_depth.webp" % id)


## A looping film of the place takes over from the picture when there is one: assets/ui/menu/{id}.ogv
static func film(id: String) -> String:
	var p := "res://assets/ui/menu/%s.ogv" % id
	return p if ResourceLoader.exists(p) else ""
