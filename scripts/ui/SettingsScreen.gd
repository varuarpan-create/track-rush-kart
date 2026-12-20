class_name SettingsScreen
extends Control
## Settings. Independent Music / SFX / Haptics toggles plus the visual ones, swipe
## sensitivity, and a destructive reset that wipes the local save (with confirmation).

signal back_pressed
signal changed

var _toggles: Dictionary = {}        # key -> CheckButton
var _sensitivity: HSlider
var _reset_btn: Button
var _confirm: ConfirmationDialog


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.025, 0.045, 0.96)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var v := UI.vbox(12)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 40
	v.offset_right = -40
	v.offset_top = 56
	v.offset_bottom = -40
	add_child(v)

	var head := UI.hbox(16)
	v.add_child(head)
	var back := UI.button("<", false, 72, 30)
	back.pressed.connect(func() -> void: back_pressed.emit())
	head.add_child(back)
	head.add_child(UI.title("SETTINGS", 52))

	v.add_child(UI.spacer(20))

	var rows := [
		["music", "MUSIC", "synth loop, chill <-> intense by speed"],
		["sfx", "SFX", "coins, drift, crashes, power-ups"],
		["haptics", "HAPTICS", "vibration on moves and hits"],
		["shadows", "3D SHADOWS", "sun shadow, off for extra fps"],
		["motion_blur", "SPEED EFFECTS", "screen vignette at high speed"],
		["drift_camera", "KEEPS CARD", "keeps the kart fully in view when it drifts"],
	]
	for r in rows:
		v.add_child(_toggle_row(String(r[0]), String(r[1]), String(r[2])))

	v.add_child(UI.spacer(14))

	var sens_val := UI.label("1.0x", 24, Tuning.COL_CYAN)
	var sens_row := UI.hbox(14)
	v.add_child(sens_row)
	sens_row.add_child(UI.label("SWIPE SENSITIVITY", 24))
	var exp := UI.expander()
	exp.custom_minimum_size = Vector2(10, 10)
	sens_row.add_child(exp)
	sens_row.add_child(sens_val)
	_sensitivity = HSlider.new()
	_sensitivity.min_value = 0.6
	_sensitivity.max_value = 1.6
	_sensitivity.step = 0.1
	_sensitivity.custom_minimum_size = Vector2(260, 56)
	sens_row.add_child(_sensitivity)
	_sensitivity.value_changed.connect(func(val: float) -> void:
		SaveManager.set_setting("sensitivity", val)
		sens_val.text = "%.1fx" % val
		changed.emit()
	)

	v.add_child(UI.spacer(26))

	var about := UI.label(
		"TRACK RUSH KART\nOffline play with ads. All meshes and synth audio are generated at\n"
		+ "runtime, saves live only on this device. No accounts, no telemetry.",
		19, Tuning.COL_TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(about)

	v.add_child(UI.spacer(22))

	_reset_btn = UI.button("RESET PROGRESS", false, 72, 24)
	_reset_btn.add_theme_color_override("font_color", Tuning.COL_DANGER)
	_reset_btn.pressed.connect(func() -> void: _confirm.popup_centered())
	v.add_child(_reset_btn)

	_confirm = ConfirmationDialog.new()
	_confirm.title = "Reset progress?"
	_confirm.dialog_text = "This deletes your coins, wardrobe, high score and settings\non this device. It cannot be undone."
	_confirm.ok_button_text = "RESET"
	_confirm.cancel_button_text = "KEEP"
	add_child(_confirm)
	_confirm.confirmed.connect(func() -> void:
		SaveManager.reset_all()
		refresh()
		changed.emit()
	)


func _toggle_row(key: String, label: String, sub: String) -> Control:
	var row := UI.panel(0.55, 20, Color(1, 1, 1, 0.06))
	row.custom_minimum_size = Vector2(640, 88)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_child(h)

	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	v.add_child(UI.label(label, 27))
	v.add_child(UI.label(sub, 17, Tuning.COL_TEXT_DIM))

	var chk := CheckButton.new()
	chk.custom_minimum_size = Vector2(64, 64)
	chk.toggle_mode = true
	chk.button_pressed = true
	chk.toggled.connect(func(on: bool) -> void:
		SaveManager.set_setting(key, on)
		changed.emit()
		AudioSys.ui_click()
	)
	h.add_child(chk)
	_toggles[key] = chk
	return row


func refresh() -> void:
	for key in _toggles:
		(_toggles[key] as CheckButton).set_pressed_no_signal(bool(SaveManager.setting(key, true)))
	if _sensitivity:
		_sensitivity.set_value_no_signal(float(SaveManager.setting("sensitivity", 1.0)))
