extends "res://tools/bot.gd"
## Plays every quest of Dunmarrow to its end, set down next to each thing in turn, and prints the journal's lead after each step.
## godot --headless -- --test --speed=8 --film=/tmp/f --open=village --params='{"quests":1,"state":{"zone":"village",...}}'
## "quests":2 plays the other endings, 3 and 4 the talks about the stag. A step is [thing id, what to answer...]. A step that cannot be done prints QUEST FAIL.

const STEPS := [
	["p_marta", "Why isn't it a wolf?", "Who do you think it is?", "Why are you looking at my mouth?"], ["skulls"],
	["p_marta", "Why does every skull say sorry?"], ["q_dates"], ["p_marta", "Those aren't the wolves' names."],
	["p_godric", "Who died?", "What did the three have in common?"],
	["door_smith", "Hum, and wait."], ["door_carter", "Hum, and wait."],
	["north", "Look through the crack."], ["q_nails"], ["p_godric", "Did you order nails for the north gate?"], ["p_ismay", "Are you nailing up the north gate as well?"],
	["well"], ["mill"], ["sill_baker", "Eat it."], ["door_baker", "\"You turned over and went back to sleep.\""], ["door_baker", "\"Don't tell the bread. Tell them.\""], ["door_baker", "Hum, and wait."],
	["p_bett", "You were on watch with the three who died."], ["bowls", "Leave them alone."],
	["p_oswin", "Why was there bread on the body?", "Who eats it?", "What happened to your thumb?"],
	["graves"], ["q_cat"], ["q_cat2", "Reach in and grab her."], ["q_cat2", "Hold out some bread."], ["p_tibb", "How do I get Sibb's cat to come?"],
	["q_cat2", "Sit in the mud with your back to her."], ["door_carter", "\"There's no cat here.\""], ["door_carter", "Hum, and wait."],
	["p_mosk", "How many?", "Who is in the short grave?"], ["q_bird"], ["p_bett", "Who scratched a bird on the little bowl?"],
	["p_mosk", "I know what to cut on the short cross.", "\"Robin.\""], ["reload"], ["p_mosk", "I know what to cut on the short cross.", "\"Wren.\""],
	["barn", "Put your ear to the wood."], ["p_ismay", "Those scratches are on the inside.", "Is there something I can do?", "\"Wystan.\""],
	["q_word"], ["p_bett", "What's in the pie?"], ["q_pie"], ["p_ismay", "He asked me if it was Sunday."],
	["q_nail", "Not yet."], ["q_nail", "Pull an old one out instead."], ["p_oswin", "I pulled one out."],
	["p_marta", "The beast is a man. He's in the barn."], ["p_ismay", "I told the hunter about him."],
]
## The other way out of every quest that has one, and other orders of finding things.
const OTHER := [
	["barn", "Put your ear to the wood."], ["p_ismay", "Those scratches are on the inside.", "Is there something I can do?", "\"Wystan.\""],
	["q_word"], ["p_bett", "What's in the pie?"], ["q_pie"], ["p_ismay", "He asked me if it was Sunday."],
	["skulls"], ["p_marta", "Why does every skull say sorry?"], ["q_dates"], ["p_marta", "Those aren't the wolves' names.", "I know what it is. I can't tell you."],
	["graves"], ["bowls", "Leave them alone."], ["north", "Walk away."], ["q_nails"], ["p_oswin", "What happened to your thumb?"], ["q_nail", "Hammer it in for him."], ["p_oswin", "It's done. The nail went in straight."],
	["sill_baker", "Eat it."], ["door_baker", "\"You turned over and went back to sleep.\""], ["door_baker", "\"It's all right. You were asleep.\""],
	["door_carter", "Hum, and wait."], ["q_cat"], ["q_cat2", "Sit in the mud with your back to her."], ["door_carter", "\"There's no cat here.\""],
	["p_oswin", "Why was there bread on the body?", "Who eats it?"],
]
## The stag's side of the village: before it is met, and after both men are found (needs stag_dead and den_soldier).
const STAG := [["p_marta", "Is there anything else out there?", "The stag talks?"]]
const STAG_AFTER := [["p_marta", "I found them both."]]
var want := []
var quests: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/quests.json"))["quests"]
var told := {}


func run(screen: WildScreen, steps: Array) -> void:
	w = screen
	while not w.play:
		await get_tree().process_frame
	_journal()
	for s in [STEPS, OTHER, STAG, STAG_AFTER][int(steps[0]) - 1]:
		if s[0] == "reload":
			await _reload()
			continue
		want = s.slice(1)
		w.set("test_pick", _pick)
		await _free()
		var before: int = w.state["flags"].size()
		await _reach(s[0])
		w.use()
		await get_tree().create_timer(0.3).timeout
		await _free()
		if not want.is_empty():
			print("QUEST FAIL %s never offered %s" % [s[0], want])
		print("STEP %s  +%d flags  unease=%s stress=%s hope=%s potions=%s" % [s, w.state["flags"].size() - before, w.state.get("unease", 0), w.state["stress"], w.state["hope"], w.state["potions"]])
		_journal()
	for q in quests:
		print("QUEST %-10s %-12s %s" % [q["kind"], q["id"], "DONE" if w.holds(q["done"]) else "open"])
	get_tree().quit()


## Stands somewhere free near the thing and looks at it, from another side if something is in the way.
func _reach(id: String) -> void:
	for k in 96:          # the last words of the step before may still be running, so go round a few times
		if k % 24 == 23:
			await get_tree().create_timer(1.5).timeout
		for t in w.things:
			if t["id"] == id:
				var at := Vector2(t["at"].x, t["at"].z)
				w.pos = w.land.settle(at + Vector2(0, 1.0 + 0.5 * (k / 12 % 2)).rotated(TAU * k / 12.0))
				w.ground_y = w.land.height(w.pos.x, w.pos.y)
				for i in 12:
					var a := WorldScreen.aim_at(w.cam_p, t["at"])
					w.yaw_t = a.x
					w.pitch_t = a.y
					w.cam_yaw = a.x
					await get_tree().process_frame
		if w.near_thing and w.near_thing["id"] == id:
			return
	print("QUEST FAIL cannot reach %s, near=%s" % [id, w.near_thing["id"] if w.near_thing else "none"])


func _free() -> void:
	var t := 0.0
	while is_instance_valid(w) and (w.busy or not w.play) and t < 90.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	if t >= 90.0:
		print("QUEST FAIL never free: busy %s play %s talking %s modal %s fight %s cutscene %s fade %s" % [w.busy, w.play, w.talking, w.modal(), w.fight and w.fight.on, w.cutscene, w.fade_a])


func _pick(options: Array) -> int:
	if not want.is_empty():
		var i := options.find(want[0])
		if i >= 0:
			want.pop_front()
			return i
	return options.size() - 1


## What the journal would say: the first live lead of each quest, printed when it changes.
func _journal() -> void:
	for q in quests:
		var now := ""
		if w.holds(q["done"]):
			now = "DONE: " + (q["done_text"] if q["done_text"] is String else q["done_text"].filter(func(d): return w.holds(d["when"]))[0]["text"])
		elif w.holds(q["when"]):
			for s in q["stages"]:
				if w.holds(s["when"]) and not w.holds(s["until"]):
					now = s["hint"]
					break
			if now == "":
				now = "NO LEAD"
				print("QUEST FAIL no lead in ", q["id"])
		if told.get(q["id"], "") != now:
			told[q["id"]] = now
			print("   [%s] %s" % [q["title"], now])
