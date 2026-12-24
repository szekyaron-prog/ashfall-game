class_name DiceTable
extends Node
## The roll screen: an ornate panel with the difficulty above and the player's own dice
## below. A screen adds it as a child, opens a roll, and calls step() and draw() each frame.
##
##     table.open({"title", "why", "diff", "mod", "parts", "adv"}, result)
##     await table.closed
##
## The result is decided before the throw (WorldScreen.throw_values); the dice then fall for
## real and are numbered so that they show it.

signal closed

const P := Rect2(510, 40, 900, 1000)       # the baked frame
const VIEW := Rect2(572, 430, 776, 424)
const FAIL := Color8(208, 55, 42)
const OK := Color8(154, 208, 138)
const FEAR := Color8(190, 116, 214)
const TALLY := 0.24                         # seconds between the numbers of the sum
const LINGER := 3.6

var stage: DiceStage
var shelf: DiceShelf
var spec := {}
var result := {}
var state := ""       # "", ready, rolling, shown, styles
var t := 0.0
var age := 0.0        # since it opened, for the fade in
var standalone := false   # opened from the options, only to pick dice
var fear_side := false    # which die the picker is dressing
var practice := false     # a throw for fun in the picker
var tried := []           # what it showed; the real result stays untouched
var _hot := false
var _hot_style := -1
var _rung := false


func _init() -> void:
	if not UI._fonts.has("num"):     # the same bold serif, with even figures: 12, not I2
		var f := FontVariation.new()
		f.base_font = UI.font("serif_b")
		f.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("lnum"): 1}
		UI._fonts["num"] = f
	stage = DiceStage.new()
	add_child(stage)
	stage.set_dice(false)    # drawn once now, so the first roll does not stutter


func is_open() -> bool:
	return state != ""


func open(s: Dictionary, r: Dictionary) -> void:
	spec = s
	result = r
	age = 0.0
	stage.set_dice(spec["adv"] != 0)
	stage.dress_extra(spec["adv"] < 0)
	_ready_up()


func _ready_up() -> void:
	state = "ready"
	t = 0.0
	_rung = false
	stage.reset()
	var vals := [result["h"], result["f"]]
	if result["a"] != 0:
		vals.append(absi(result["a"]))
	stage.plan(vals)
	stage.live(true)


func open_styles(alone: bool = false) -> void:
	standalone = alone
	if alone:
		age = 0.0
	stage.set_dice(false)
	state = "styles"
	practice = false
	t = 0.0
	stage.live(true)
	if shelf == null:
		shelf = DiceShelf.new()
		add_child(shelf)


func close_styles() -> void:
	if state != "styles":
		return
	shelf.queue_free()
	shelf = null
	if standalone:
		_shut()
	else:
		stage.set_dice(spec["adv"] != 0)
		stage.dress_extra(spec["adv"] < 0)
		_ready_up()


func throw_dice() -> void:
	if state == "ready":
		state = "rolling"
		t = 0.0
	elif state == "styles" and not practice:
		practice = true
		t = 0.0
		_rung = false
		tried = [randi_range(1, 12), randi_range(1, 12)]
		stage.reset()
		stage.plan(tried)


## A click or key: throws, hurries the dice along, or closes.
func press() -> void:
	match state:
		"ready":
			throw_dice()
		"rolling":
			t = maxf(t, stage.throw_time())
		"shown":
			if t < _verdict_at():
				t = _verdict_at()
			elif t > _verdict_at() + 0.25:
				_shut()


func _shut() -> void:
	state = ""
	stage.live(false)
	closed.emit()


func _verdict_at() -> float:
	return 0.12 + TALLY * (1 + _terms().size())


func step(dt: float) -> void:
	if state == "":
		return
	age += dt
	t += dt
	stage.step(dt)
	match state:
		"ready":
			stage.idle(dt, _hot)
		"rolling":
			stage.play(t)
			_sounds()
			if t > stage.throw_time() + stage.REACH * 0.8:
				state = "shown"
				t = 0.0
		"shown":
			stage.play(stage.throw_time() + stage.REACH * 0.8 + t)
			stage.flare(smoothstep(0.0, 0.5, t), result["hope"], result["crit"])
			if not _rung and t >= _verdict_at():
				_rung = true
				stage.burst(result["hope"], result["crit"])
				Sfx.play("success" if result["ok"] else "fail", -9.0)
			if t > _verdict_at() + LINGER or (Game.testing and t > _verdict_at() + 0.3):
				_shut()
		"styles":
			if shelf:
				shelf.step(dt, _hot_style if _hot_style >= 0 else DiceStyles.chosen(fear_side))
			if practice:
				stage.play(t)
				_sounds()
				var after := t - stage.throw_time() - stage.REACH
				if after > 0.0:
					stage.flare(smoothstep(0.0, 0.5, after) * smoothstep(2.4, 2.0, after), tried[0] >= tried[1], tried[0] == tried[1])
				if after > 2.4:
					practice = false
					stage.reset()
			else:
				stage.idle(dt, _hot)


func _sounds() -> void:
	for k in stage.knocks(t):
		if int(Game.settings["diceSfx"]) == 1:
			Sfx.play("dice_knock%d" % randi_range(1, 3), clampf(-15.0 + k * 1.5, -15.0, -3.0), randf_range(0.9, 1.12))


## The numbers added to the two dice: [caption, value, colour]
func _terms() -> Array:
	var out := []
	if result.get("a", 0) != 0:
		out.append(["Advantage" if result["a"] > 0 else "Disadvantage", result["a"], UI.BONE])
	for p in spec["parts"]:
		out.append([p[0], int(p[1]), UI.BONE])
	return out


# ---------------- drawing ----------------
func draw(ci: Screen) -> void:
	if state == "":
		return
	ci.buttons.clear()       # nothing behind the panel can be clicked
	ci.tips.clear()
	var a := smoothstep(0.0, 0.3, age)
	ci.draw_rect(Rect2(0, 0, 1920, 1080), Color(0, 0, 0, 0.62 * a))
	ci.draw_set_transform(Vector2(0, 18.0 * (1.0 - a)))
	ci.draw_texture_rect(stage.texture(), VIEW, false)
	ci.draw_texture_rect(preload("res://assets/dice/frame.png"), P, false)
	if state == "styles":
		_draw_styles(ci)
	else:
		_draw_roll(ci)
	ci.draw_set_transform(Vector2.ZERO)


func _draw_roll(ci: Screen) -> void:
	var cx := P.get_center().x
	var gl: Dictionary = Game.data["GLOSSARY"]
	UI.text(ci, "DIFFICULTY", "serif", 21, UI.BONE_DIM, Vector2(cx, 108), "tc", 4)
	var hit: bool = state == "shown" and t >= _verdict_at()
	UI.text(ci, str(spec["diff"]), "num", 92, (OK if result["ok"] else FAIL) if hit else UI.BONE, Vector2(cx, 122), "tc", 0, true)
	UI.text(ci, spec["title"], "black", 46, UI.BONE, Vector2(cx, 236), "tc", 0, true)
	var y := 296.0
	for l in UI.wrap_text(spec["why"], "serif_i", 25, 640):
		UI.text(ci, l, "serif_i", 25, UI.BONE_DIM, Vector2(cx, y), "tc")
		y += 29
	if state == "ready":
		_hot = ci.btn(VIEW, press)
		var tr := ci.btn(Rect2(735, 888, 450, 54), press)
		_hot = _hot or tr
		ci.tip(Rect2(660, 852, 600, 36), gl["duality"][0], gl["duality"][1], "", "Rule")
		_draw_bonuses(ci, 850)
		_plate(ci, Rect2(735, 888, 450, 54), "Click the dice to throw", _hot)
		_link(ci, Vector2(cx, 951), "Change your dice", open_styles)
	elif state == "shown":
		_draw_sum(ci)
	elif state == "rolling":
		_draw_bonuses(ci, 850)
	if state != "ready":
		ci.btn(Rect2(0, 0, 1920, 1080), press)


func _draw_bonuses(ci: Screen, y: float) -> void:
	var bits := []
	if spec["adv"] != 0:
		bits.append("%s d6" % ("Advantage +" if spec["adv"] > 0 else "Disadvantage −"))
	for p in spec["parts"]:
		bits.append("%s %s" % [p[0], UI.fmt(int(p[1]))])
	UI.text(ci, "     ".join(bits), "serif", 25, UI.BONE, Vector2(P.get_center().x, y), "tc")


## Hope + Fear + everything else, one after the other, then the verdict.
func _draw_sum(ci: Screen) -> void:
	var cx := P.get_center().x
	var all := [["Hope", result["h"], UI.HOPE], ["Fear", result["f"], FEAR]] + _terms()
	var step_w := minf(118.0, 560.0 / (all.size() + 1))
	var x := cx - step_w * all.size() / 2.0
	for i in all.size() + 1:
		var on := clampf((t - TALLY * maxi(0, i - 1)) / 0.16, 0.0, 1.0)
		if on <= 0.0:
			break
		var last := i == all.size()
		var it: Array = ["Total", result["total"], UI.BONE] if last else all[i]
		var col := UI.with_a(it[2], int(255 * on))
		var size := int(lerpf(62.0, 46.0, on))
		if i > 0:
			var sign_text := "=" if last else ("+" if it[1] >= 0 else "−")
			UI.text(ci, sign_text, "serif", 32, UI.with_a(UI.BONE_DIM, int(255 * on)), Vector2(x + (i - 0.5) * step_w, 869), "c")
		UI.text(ci, str(it[1] if last else absi(it[1])), "num", size, col, Vector2(x + i * step_w, 869), "c", 0, true)
		UI.text(ci, it[0], "serif_i", 19, UI.with_a(it[2], int(200 * on)), Vector2(x + i * step_w, 892), "tc")
	var v := clampf((t - _verdict_at()) / 0.2, 0.0, 1.0)
	if v > 0.0:
		var word: String = "Critical Success" if result["crit"] else ("%s with %s" % ["Success" if result["ok"] else "Failure", "Hope" if result["hope"] else "Fear"])
		var c: Color = UI.GOLD if result["crit"] else (OK if result["ok"] else FAIL)
		UI.text(ci, word, "black", int(lerpf(64.0, 47.0, v)), UI.with_a(c, int(255 * v)), Vector2(cx, 946), "c", 0, true)


func _plate(ci: Screen, r: Rect2, label: String, hot: bool) -> void:
	var gold := Color8(168, 122, 58)
	var c := 12.0
	var a := r.position
	var b := r.end
	var pts := PackedVector2Array([Vector2(a.x + c, a.y), Vector2(b.x - c, a.y), Vector2(b.x, a.y + c), Vector2(b.x, b.y - c), Vector2(b.x - c, b.y), Vector2(a.x + c, b.y), Vector2(a.x, b.y - c), Vector2(a.x, a.y + c)])
	ci.draw_colored_polygon(pts, Color8(52, 17, 15, 235) if hot else Color8(25, 15, 15, 235))
	UI.poly_outline(ci, pts, gold.lightened(0.3) if hot else gold, 2.0)
	for x in [a.x, b.x]:
		UI.diamond(ci, Vector2(x, r.get_center().y), 7, gold)
		UI.diamond(ci, Vector2(x, r.get_center().y), 7, Color8(40, 24, 12), true, 1.5)
	UI.text(ci, label, "fell", 29, UI.BONE if hot else Color8(214, 202, 182), r.get_center(), "c")


func _link(ci: Screen, at: Vector2, label: String, cb: Callable) -> void:
	var w := UI.text_width(label, "serif_i", 23)
	var hov := ci.btn(Rect2(at.x - w / 2 - 16, at.y - 6, w + 32, 40), cb)
	UI.text(ci, label, "serif_i", 23, UI.GOLD if hov else UI.BONE_DIM, at, "tc")
	UI.hline(ci, at.x - w / 2, at.x + w / 2, at.y + 29, UI.with_a(UI.GOLD, 200 if hov else 70))


func _draw_styles(ci: Screen) -> void:
	var cx := P.get_center().x
	UI.text(ci, "Your Dice", "black", 50, UI.BONE, Vector2(cx, 74), "tc", 0, true)
	for i in 2:
		var r := Rect2(cx - 178 + i * 184, 140, 172, 42)
		var on := fear_side == (i == 1)
		var c: Color = FEAR if i == 1 else UI.HOPE
		var hov := ci.btn(r, set_side.bind(i == 1))
		ci.draw_rect(r, Color(c.r, c.g, c.b, 0.20 if on else 0.05))
		UI.rect(ci, UI.with_a(c, 220 if on else (150 if hov else 60)), r, true)
		UI.text(ci, "Fear die" if i == 1 else "Hope die", "fell", 25, c if on or hov else UI.BONE_DIM, r.get_center(), "c")
	var o := Vector2(cx - DiceShelf.VIEW.x / 2, 191)
	ci.draw_texture_rect(shelf.texture(), Rect2(o, DiceShelf.VIEW), false)
	_hot_style = -1
	var mine := DiceStyles.chosen(fear_side)
	for i in DiceStyles.ALL.size():
		var r := DiceShelf.cell(i)
		r.position += o
		if ci.btn(r, pick.bind(i)):
			_hot_style = i
		if i == mine:
			UI.rect(ci, UI.with_a(FEAR if fear_side else UI.HOPE, 210), r.grow(-3), true, 2.0)
	var s: Dictionary = DiceStyles.ALL[_hot_style if _hot_style >= 0 else mine]
	UI.text(ci, s["name"], "fell", 31, UI.BONE, Vector2(cx, 826), "tc", 0, true)
	UI.text(ci, s["note"], "serif_i", 22, UI.BONE_DIM, Vector2(cx, 863), "tc")
	_hot = ci.btn(VIEW, throw_dice)
	var done := Rect2(cx - 130, 908, 260, 54)
	_plate(ci, done, "Done", ci.btn(done, close_styles))
	if not practice:
		UI.text(ci, "Click the dice to try them", "serif_i", 21, UI.with_a(UI.BONE_DIM, 200), Vector2(cx, 788), "tc", 0, true)


func set_side(fear: bool) -> void:
	fear_side = fear


func pick(i: int) -> void:
	DiceStyles.choose(fear_side, i)
	if practice:
		practice = false
	stage.reset()
	stage.dress()
	if int(Game.settings["diceSfx"]) == 1:
		Sfx.play("dice_knock%d" % randi_range(1, 3), -10.0)


## Returns true when the key was for the dice.
func key(code: int) -> bool:
	if state == "":
		return false
	if state == "styles":
		match code:
			KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER:
				close_styles()
			KEY_SPACE:
				throw_dice()
			KEY_TAB, KEY_Q, KEY_E:
				fear_side = not fear_side
			KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN:
				var d: int = {KEY_LEFT: -1, KEY_RIGHT: 1, KEY_UP: -DiceShelf.COLS, KEY_DOWN: DiceShelf.COLS}[code]
				pick(posmod(DiceStyles.chosen(fear_side) + d, DiceStyles.ALL.size()))
		return true
	if code in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_E]:
		press()
		return true
	return false
