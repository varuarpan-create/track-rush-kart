class_name ToastLayer
extends Control
## Tiny event ticker ("NEAR MISS", "OVERTAKE +") above the nitro bar and below the
## HUD callout banner. Timings and offset come from Tuning; it ignores the mouse.

var _label: Label
var _tween: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label = UI.label("", 30, Tuning.COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_label.name = "ToastLabel"
	_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_label.offset_left = -340
	_label.offset_right = 340
	_label.offset_top = -Tuning.HUD_TOAST_BOTTOM_OFFSET
	_label.offset_bottom = -Tuning.HUD_TOAST_BOTTOM_OFFSET + 50
	_label.modulate.a = 0.0
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_label.add_theme_constant_override("outline_size", 7)
	add_child(_label)
	GameState.toast.connect(show_toast)


func show_toast(text: String) -> void:
	if _label == null:
		return
	_label.text = text
	_label.modulate.a = 1.0
	_label.pivot_offset = _label.size * 0.5
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_label, "modulate:a", 0.0, Tuning.TOAST_FADE_TIME).set_delay(Tuning.TOAST_HOLD_TIME)
