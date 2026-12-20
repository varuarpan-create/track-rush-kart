class_name CountdownOverlay
extends Control
## 3 - 2 - 1 - GO. Purely cosmetic: the machine switch to RUNNING happens in RunCoordinator.
##
## v1.1.0 safe zone: the number + hint live inside a dark pill anchored to the
## center-upper slot (Tuning.COUNTDOWN_PILL_TOP), strictly below the top HUD band.
## The overlay and every child ignore the mouse, so it never blocks a swipe.

var current: int = -1
var _pill: PanelContainer
var _label: Label
var _sub: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()


func _build() -> void:
	_pill = UI.pill(0.62, 30,
		Color(Tuning.COL_ORANGE.r, Tuning.COL_ORANGE.g, Tuning.COL_ORANGE.b, 0.28))
	_pill.name = "CountdownPill"
	_pill.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_pill.offset_left = -Tuning.COUNTDOWN_PILL_WIDTH * 0.5
	_pill.offset_right = Tuning.COUNTDOWN_PILL_WIDTH * 0.5
	_pill.offset_top = Tuning.COUNTDOWN_PILL_TOP
	_pill.offset_bottom = Tuning.COUNTDOWN_PILL_TOP + Tuning.COUNTDOWN_PILL_HEIGHT
	add_child(_pill)

	var v := UI.vbox(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	_pill.add_child(v)

	_label = UI.title("3", Tuning.COUNTDOWN_FONT_SIZE, Tuning.COL_ORANGE)
	_label.name = "CountdownNumber"
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_label)

	_sub = UI.label("SWIPE TO DODGE", Tuning.COUNTDOWN_SUB_SIZE, Tuning.COL_TEXT_DIM,
		HORIZONTAL_ALIGNMENT_CENTER)
	_sub.name = "CountdownHint"
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_sub)
	UI.ignore_mouse(_pill)


func begin() -> void:
	visible = true
	current = -1
	_pill.modulate.a = 1.0
	set_value(3)


func set_value(n: int) -> void:
	if n == current:
		return
	current = n
	_label.text = "GO!" if n <= 0 else str(n)
	_label.add_theme_color_override("font_color", Tuning.COL_ORANGE if n > 0 else Tuning.COL_CYAN)
	_label.pivot_offset = _label.size * 0.5
	_label.scale = Vector2.ONE * 1.35
	var tw := create_tween()
	tw.tween_property(_label, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_sub.text = ["HOLD TO DRIFT  ·  TAP FOR NITRO", "SWIPE UP TO JUMP",
		"SWIPE DOWN TO SLIDE", "GO!"][clampi(3 - n, 0, 3)]
	AudioSys.play("click" if n > 0 else "boost", 1.6 if n > 0 else 1.2, -6.0)


func finish() -> void:
	if not visible:
		return
	visible = false
	current = -1


## Pill rect in viewport space (used by the headless safe-zone test).
func pill_rect() -> Rect2:
	return _pill.get_global_rect() if _pill else Rect2()
