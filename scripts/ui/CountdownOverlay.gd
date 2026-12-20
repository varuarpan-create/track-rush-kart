class_name CountdownOverlay
extends Control
## 3 - 2 - 1 - GO. Purely cosmetic: the machine switch to RUNNING happens in Main.

var current: int = -1
var _label: Label
var _sub: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label = UI.title("3", 200, Tuning.COL_ORANGE)
	_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_label)

	_sub = UI.label("SWIPE TO DODGE", 24, Tuning.COL_TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	_sub.set_anchors_preset(Control.PRESET_CENTER)
	_sub.offset_left = -260
	_sub.offset_right = 260
	_sub.offset_top = 130
	_sub.offset_bottom = 180
	add_child(_sub)


func begin() -> void:
	visible = true
	current = -1
	_label.modulate.a = 1.0
	set_value(3)


func set_value(n: int) -> void:
	if n == current:
		return
	current = n
	_label.text = "GO!" if n <= 0 else str(n)
	_label.add_theme_color_override("font_color", Tuning.COL_ORANGE if n > 0 else Tuning.COL_CYAN)
	_label.pivot_offset = size * 0.5
	_label.scale = Vector2.ONE * 1.35
	var tw := create_tween()
	tw.tween_property(_label, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_sub.text = ["HOLD TO DRIFT  -  TAP FOR NITRO", "SWIPE UP TO JUMP",
		"SWIPE DOWN TO SLIDE", "GO!"][clampi(3 - n, 0, 3)]
	AudioSys.play("click" if n > 0 else "boost", 1.6 if n > 0 else 1.2, -6.0)


func finish() -> void:
	if not visible:
		return
	visible = false
	current = -1
