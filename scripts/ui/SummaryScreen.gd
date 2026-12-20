class_name SummaryScreen
extends Control
## Crash summary. One card, no level screens: score, best badge, coins earned, retry.
##
## v1.1.0:
##  - NEW BEST is a gold pill under the score, so the hierarchy is score -> badge -> best
##  - a compact NEXT UNLOCK coin-gap readout is computed from Catalog + SaveManager
##  - SaveManager.record_run() has already written and verified the save before this
##    screen opens, so BEST SCORE / DISTANCE / COINS / NEAR MISS survive a force-close

signal retry_pressed
signal locker_pressed
signal menu_pressed

var _card: Control
var _score: Label
var _badge_pill: PanelContainer
var _new_badge: Label
var _best_line: Label
var _dist: Label
var _coins: Label
var _tricks: Label
var _unlock: Label
var _unlock_gap: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.01, 0.015, 0.03, 0.80)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := UI.panel(0.95, 34, Color(1, 1, 1, 0.10))
	card.custom_minimum_size = Vector2(636, 0)
	center.add_child(card)
	_card = card

	var v := UI.vbox(8)
	card.add_child(v)

	var head := UI.label("RUN OVER", 22, Tuning.COL_TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(head)

	_score = UI.title("0", 104)
	v.add_child(_score)

	# NEW BEST pill: a clear first-level badge directly under the score.
	_badge_pill = UI.pill(0.95, 22, Color(Tuning.COL_GOLD.r, Tuning.COL_GOLD.g, Tuning.COL_GOLD.b, 0.75),
		Color(0.30, 0.22, 0.05, 0.95))
	_badge_pill.name = "NewBestPill"
	_badge_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(_badge_pill)
	_new_badge = UI.label("NEW BEST", 26, Tuning.COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_new_badge.name = "NewBestLabel"
	_new_badge.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_new_badge.add_theme_constant_override("outline_size", 5)
	_badge_pill.add_child(_new_badge)
	UI.ignore_mouse(_badge_pill)

	_best_line = UI.label("BEST 0", 20, Tuning.COL_TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(_best_line)

	v.add_child(UI.spacer(14))

	var chips := UI.hbox(12, true)
	v.add_child(chips)
	_dist = _chip(chips, "DISTANCE", "0 m", Tuning.COL_CYAN)
	_coins = _chip(chips, "COINS", "0", Tuning.COL_GOLD)
	_tricks = _chip(chips, "NEAR MISS", "0", Tuning.COL_ORANGE)

	v.add_child(UI.spacer(8))
	_unlock = UI.label("", 19, Tuning.COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_unlock.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_unlock)
	_unlock_gap = UI.label("", 18, Tuning.COL_TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	_unlock_gap.name = "NextUnlockGap"
	_unlock_gap.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_unlock_gap)
	v.add_child(UI.spacer(14))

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
	var is_best: bool = bool(s.get("is_best", false))
	_score.text = _fmt(int(s.get("score", 0)))
	_score.add_theme_color_override("font_color", Tuning.COL_GOLD if is_best else Tuning.COL_TEXT)
	_new_badge.visible = is_best
	_badge_pill.visible = is_best
	_best_line.text = "BEST %s" % _fmt(int(s.get("best", 0)))
	_dist.text = "%d m" % int(s.get("distance", 0.0))
	_coins.text = "+%d" % int(s.get("coins_earned", 0))
	_tricks.text = str(int(s.get("near_misses", GameState.run_near_misses)))

	var names: Array = []
	for id in s.get("new_unlocks", []):
		var it := Catalog.get_item(String(id))
		if not it.is_empty():
			names.append(String(it["name"]))
	_unlock.text = ("UNLOCKED: " + ", ".join(names)) if not names.is_empty() else ""
	_unlock.visible = not names.is_empty()
	_unlock_gap.text = _next_unlock_text()

	if is_best:
		AudioSys.play("milestone", 1.0, -3.0)
	UI.spring_in(_card, 0.82)
	if is_best:
		_badge_pill.pivot_offset = _badge_pill.size * 0.5
		UI.pop(_badge_pill)


## Compact coin-gap readout: the locked coins item closest to being affordable.
func _next_unlock_text() -> String:
	var info: Dictionary = SaveManager.next_unlock()
	if info.is_empty():
		return "ALL WARDROBE ITEMS UNLOCKED"
	match String(info.get("kind", "")):
		"coins":
			var gap := int(info.get("gap", 0))
			var item_name := String(info.get("name", ""))
			if gap <= 0:
				return "NEXT UNLOCK: %s  ·  READY IN LOCKER" % item_name
			return "NEXT UNLOCK: %s  ·  %s COINS TO GO" % [item_name, _fmt(gap)]
		"achievement":
			return "NEXT UNLOCK: %s  ·  GOAL: %s" % [String(info.get("name", "")),
				String(info.get("label", "ACHIEVEMENT"))]
	return ""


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
