class_name RestMenu
extends RefCounted
## Rest, as Daggerheart has it: everyone picks two things to do. A short rest mends a little and can be
## taken three times before a long one is needed; a long rest mends all of it, at the camp. The moves that
## help most are proposed, so resting is one press.

signal closed

const MOVES := [["wounds", "Tend wounds", "Clears 1d4+1 Hit Points", "Clears all Hit Points"], ["stress", "Clear Stress", "Clears 1d4+1 Stress", "Clears all Stress"],
	["armor", "Mend armor", "Clears 1d4+1 Armor Slots", "Clears all Armor Slots"], ["prepare", "Prepare", "Gain a Hope, or two when others prepare with you", "Gain a Hope, or two when others prepare with you"]]
const AT := Rect2(330, 176, 1260, 700)

var w: WildScreen
var long := false
var who := []
var picks := {}               # id -> [move, move]
var did := []                 # what came of it: [who, words]
var rested := false
var camp := false             # the player chose to make camp instead
var me := 0
var t := 0.0


func _init(screen: WildScreen, for_the_night: bool) -> void:
	w = screen
	long = for_the_night
	who = Party.resting(w.state, long)
	for id in who:
		picks[id] = _propose(id)
	Sfx.play("step_leaf2", -10.0, 0.75)


## How many things someone gets done: elves drop into a trance and find time for a third.
func count(id: String) -> int:
	return 3 if (w.hero_c if id == "you" else Party.character(id)).get("ancestry", "") == "elf" else 2


## A clank does one of the two as well as if it had the whole night.
func efficient(id: String) -> bool:
	return not long and (w.hero_c if id == "you" else Party.character(id)).get("ancestry", "") == "clank"


func _propose(id: String) -> Array:
	var out := []
	for m in ["wounds", "stress", "armor", "prepare"]:
		if Party.useful(w, id, m):
			out.append(m)
	return out.slice(0, count(id))


func able() -> bool:
	return long or Party.can_rest_short(w.state)


func toggle(id: String, move: String) -> void:
	var p: Array = picks[id]
	if move in p:
		p.erase(move)
	else:
		if p.size() >= count(id):
			p.pop_front()
		p.append(move)
	Sfx.play("pickup", -18.0, 1.3)


func rest() -> void:
	if not able():
		Sfx.play("fail", -16.0)
		return
	var together := who.filter(func(id): return "prepare" in picks[id]).size()
	for id in who:
		var said := []
		for i in picks[id].size():
			var m: String = picks[id][i]
			var n := Party.tend(w, id, m, long or (i == 0 and efficient(id)), together)
			if n > 0:
				said.append({"wounds": "%d Hit Point%s", "stress": "%d Stress%s", "armor": "%d Armor Slot%s", "prepare": "%d Hope%s"}[m] % [n, "s" if n > 1 and m in ["wounds", "armor"] else ""])
		if not said.is_empty():
			did.append([id, said])
	Party.rested(w.state, long)
	rested = true
	close()


func make_camp() -> void:
	camp = true
	close()


func close() -> void:
	if w.panel == self:
		w.panel = null
	closed.emit()


## What to say about it afterwards.
func words() -> String:
	if long:
		return "You sleep. Nothing eats anybody. In the morning the fire is still warm underneath."
	return "You sit down for an hour, and nobody wants anything from you."


# ---------------- input ----------------
func update(dt: float) -> void:
	t += dt


func key(e: InputEventKey) -> void:
	if t < 0.15:
		return
	match e.physical_keycode if e.physical_keycode != 0 else e.keycode:
		KEY_ENTER, KEY_KP_ENTER, KEY_E: rest()
		KEY_T, KEY_TAB, KEY_Q: close()
		KEY_C:
			if not long:
				make_camp()
		KEY_UP, KEY_W: me = posmod(me - 1, who.size())
		KEY_DOWN, KEY_S: me = posmod(me + 1, who.size())
		KEY_1, KEY_2, KEY_3, KEY_4:
			toggle(who[me], MOVES[(e.physical_keycode if e.physical_keycode != 0 else e.keycode) - KEY_1][0])


func wheel(_dy: float) -> void:
	pass


func press(_p: Vector2, button: int) -> void:
	if button == MOUSE_BUTTON_RIGHT:
		close()


# ---------------- drawing ----------------
func draw() -> void:
	var a := ease(minf(1.0, t * 5.0), 0.4)
	w.draw_rect(Rect2(0, 0, 1920, 1080), Color(0.01, 0.008, 0.008, 0.86 * a))
	if a < 0.5:
		return
	var many := who.size() > 4
	var tall := minf(136.0, 560.0 / who.size())
	UI.text(w, "A Night's Sleep" if long else "A Short Rest", "black", 60, UI.BONE, Vector2(960, 74), "tc", 0, true)
	var left := Party.SHORT_RESTS - int(w.state.get("short_rests", 0))
	UI.text(w, "Everyone gets two things done before they sleep." if long else ("Everyone gets two things done. You can do this %s more before you need a night's sleep." % ["no", "once", "twice", "three times"][clampi(left, 0, 3)] if left > 0 else "You are past an hour's rest. What you need is a night."), "fell_i", 26, UI.GOLD if able() else WorldScreen.FEAR_RED.lightened(0.3), Vector2(960, 142), "tc")
	for i in who.size():
		_row(Rect2(AT.position.x, AT.position.y + 14 + i * tall, AT.size.x, tall - 12), who[i], i == me, many)
	var y := AT.position.y + 40 + who.size() * tall
	var b := Rect2(960 - (150 if long else 330), y, 300, 62)
	UI.button(w, b, "Sleep" if long else "Rest an hour", w.btn(b, rest), able(), true, 28)
	if not long:
		var c := Rect2(960 + 30, y, 300, 62)
		UI.button(w, c, "Make camp", w.btn(c, make_camp), true, false, 28)
		w.tip(c, "Make camp", "A long rest. Everyone who has joined you is at the camp, also those who don't walk along. There is time to talk, and in the morning you go on from here.", "", "Rest")
	UI.text(w, "Rest gives your enemies time too: they start the next fight with more Fear.", "fell_i", 22, UI.BONE_FAINT, Vector2(960, y + 86), "tc")
	UI.kbd_hints(w, [["Enter", "Rest"]] + ([] if long else [["C", "Make camp"]]) + [["1 2 3 4", "Choose"], ["Tab", "Not now"]], 1040)


func _row(r: Rect2, id: String, chosen: bool, small: bool) -> void:
	var st: Dictionary = w.state if id == "you" else Party.record(w.state, id)
	var s: Dictionary = w.stats if id == "you" else Party.stats(w.state, id)
	w.draw_rect(r, Color(0.1, 0.075, 0.06, 0.55 if chosen else 0.3))
	if chosen:
		UI.rect(w, UI.with_a(UI.GOLD, 130), r, true, 1.5)
	var c := Vector2(r.position.x + 58, r.get_center().y)
	w.book.portrait(id, c, 88.0 if small else 108.0)
	var x := r.position.x + 128
	var nm: String = (w.hero_c.get("name", "") if w.hero_c.get("name", "") != "" else "You") if id == "you" else Party.called(id)
	UI.text(w, nm, "fell", 28 if small else 31, UI.BONE, Vector2(x, r.position.y + (4 if small else 10)))
	var bar := Rect2(x, r.position.y + (40 if small else 52), 250, 12)
	w.draw_rect(bar, Color(0, 0, 0, 0.6))
	w.hud._fill(Rect2(bar.position, Vector2(bar.size.x * float(st["hp"]) / float(s["hp"]), bar.size.y)), Color(0.83, 0.16, 0.1), Color(0.36, 0.03, 0.03))
	var y := bar.end.y + (13 if small else 20)
	var q := x + 8
	for k in [["hope", 6, Hud.HOPE_STONE], ["stress", int(s["stress"]), Hud.STRESS_STONE], ["armor", int(s["score"]), Hud.STEEL]]:
		for i in int(k[1]):
			var z := Vector2(20, 20)
			w.draw_texture_rect(Hud.SOCKET, Rect2(Vector2(q, y) - z / 2.0, z), false)
			if i < int(st[k[0]]):
				w.draw_texture_rect(Hud.GEM, Rect2(Vector2(q, y) - z / 2.0, z), false, k[2])
			q += 15
		q += 8
	for i in MOVES.size():
		var m: Array = MOVES[i]
		var b := Rect2(r.end.x - 4 * 204 + i * 204 + 4, r.position.y + 10, 196, r.size.y - 20)
		var on: bool = m[0] in picks[id]
		var use := Party.useful(w, id, m[0])
		var hov := w.btn(b, func(): me = who.find(id); toggle(id, m[0]))
		w.draw_rect(b, Color(0.32, 0.2, 0.08, 0.6) if on else Color(0.05, 0.04, 0.035, 0.7))
		UI.rect(w, UI.with_a(UI.GOLD, 230 if on else (130 if hov else 50)), b, true, 2.0 if on else 1.0)
		UI.text(w, m[1], "fell", 24, UI.BONE if on else (UI.BONE_DIM if use else UI.BONE_FAINT), b.get_center() - Vector2(0, 0 if small else 11), "c")
		if not small:
			UI.text(w, {"wounds": "%d / %d" % [int(st["hp"]), int(s["hp"])], "stress": "%d marked" % int(st["stress"]), "armor": "%d / %d" % [int(st["armor"]), int(s["score"])], "prepare": "Hope %d / 6" % int(st["hope"])}[m[0]], "fell_i", 19, UI.GOLD if on else UI.BONE_FAINT, b.get_center() + Vector2(0, 21), "c")
		w.tip(b, m[1], m[3 if long or (efficient(id) and not picks[id].is_empty() and picks[id][0] == m[0]) else 2], "", "Rest")
