class_name SummaryScreen
extends Control
## Crash summary. One card, no level screens: score, best badge, coins earned, retry.

signal retry_pressed
signal locker_pressed
signal menu_pressed

var _card: Control
var _score: Label
var _new_badge: Label
var _best_line: Label
var _dist: Label
var _coins: Label
var _tricks: Label
var _unlock: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.01, 0.015, 0.03, 0.78)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := UI.panel(0.94, 34, Color(1, 1, 1, 0.10))
	card.custom_minimum_size = Vector2(636, 0)
	center.add_child(card)
	_card = card

	var v := UI.vbox(8)
	card.add_child(v)

	var head := UI.label("RUN OVER", 22, Tuning.COL_TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(head)

	_score = UI.title("0", 104)
	v.add_child(_score)

	_new_badge = UI.label("NEW BEST", 26, Tuning.COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_new_badge.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_new_badge.add_theme_constant_override("outline_size", 6)
	v.add_child(_new_badge)

	_best_line = UI.label("BEST 0", 20, Tuning.COL_TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(_best_line)

	v.add_child(UI.spacer(18))

	var chips := UI.hbox(12, true)
	v.add_child(chips)
	_dist = _chip(chips, "DISTANCE", "0 m", Tuning.COL_CYAN)
	_coins = _chip(chips, "COINS", "0", Tuning.COL_GOLD)
	_tricks = _chip(chips, "NEAR MISS", "0", Tuning.COL_ORANGE)

	v.add_child(UI.spacer(10))
	_unlock = UI.label("", 19, Tuning.COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_unlock.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_unlock)
	v.add_child(UI.spacer(16))

	var retry := UI.button("QUICK RETRY", true, 92, 32)
	retry.pressed.connect(func() -> void: retry_pressed.emit())
	v.add_child(retry)

	var row := UI.hbox(12, true)
	v.add_child(row)
	var locker_btn := UI.button("LOCKER", false, 72, 24)
	locker_btn.pressed.connect(func() -> void: locker_pressed.emit())
	row.add_child(locker_btn)
	var menu_btn := UI.button("MENU", false, 72, 24)
	menu_btn.pressed.connect(func() -> void: menu_pressed.emit())
	row.add_child(menu_btn)


func _chip(parent: Node, caption: String, value: String, color: Color) -> Label:
	var box := UI.panel(0.55, 18, Color(color.r, color.g, color.b, 0.35))
	box.custom_minimum_size = Vector2(186, 96)
	parent.add_child(box)
	var v := UI.vbox(2)
	box.add_child(v)
	v.add_child(UI.label(caption, 15, Tuning.COL_TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER))
	var l := UI.label(value, 28, color, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(l)
	return l


func show_summary(s: Dictionary) -> void:
	visible = true
	AudioSys.set_menu_mode()
	_score.text = _fmt(int(s.get("score", 0)))
	var is_best: bool = bool(s.get("is_best", false))
	_new_badge.visible = is_best
	_best_line.text = "BEST %s" % _fmt(int(s.get("best", 0)))
	_dist.text = "%d m" % int(s.get("distance", 0.0))
	_coins.text = "+%d" % int(s.get("coins_earned", 0))
	_tricks.text = str(GameState.run_near_misses)

	var names: Array = []
	for id in s.get("new_unlocks", []):
		var it := Catalog.get_item(String(id))
		if not it.is_empty():
			names.append(String(it["name"]))
	_unlock.text = ("UNLOCKED: " + ", ".join(names)) if not names.is_empty() else ""

	if is_best:
		AudioSys.play("milestone", 1.0, -3.0)
	UI.spring_in(_card, 0.82)


func _fmt(v: int) -> String:
	var s := str(v)
	var out := ""
	var c := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		c += 1
		if c % 3 == 0 and i > 0:
			out = "," + out
	return out
