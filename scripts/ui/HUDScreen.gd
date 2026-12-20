class_name HUDScreen
extends Control
## Minimal run HUD: score, multiplier, coins, active power-up, nitro meter and pause.
## Everything else (distance, speed) stays out of the way; the track tells the story.
##
## v1.1.0 HUD safe zones (all sizes in Tuning.gd):
##  - top band 0 .. HUD_TOP_SAFE holds the score block, coin chip, pause button and the
##    power-up badge
##  - the countdown pill (CountdownOverlay) sits below that band
##  - transient callouts (power-up names like EMP SHOCKWAVE, the gesture tutorial hint)
##    use one dedicated banner slot between the countdown pill and the toast ticker
##  - every decorative node has mouse_filter = IGNORE so swipes never hit the HUD
##  - callouts clear immediately when a run starts or ends

signal pause_pressed

var _score: Label
var _mult: Label
var _coins: Label
var _power_icon: Label
var _power_name: Label
var _power_panel: Panel
var _nitro_bar: ColorRect
var _nitro_bg: ColorRect
var _chase_bar: ColorRect
var _boost_flash: ColorRect
var _callout: PanelContainer
var _callout_label: Label
var _callout_time: float = 0.0
var _power_time: float = 0.0
var _power_max: float = 1.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	GameState.score_changed.connect(_on_score)
	GameState.coins_changed.connect(_on_coins)
	GameState.multiplier_changed.connect(_on_mult)
	GameState.run_finished.connect(_on_run_finished)


func _build() -> void:
	# boost flash border
	_boost_flash = ColorRect.new()
	_boost_flash.color = Color(1.0, 0.5, 0.1, 0.0)
	_boost_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_boost_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_boost_flash)

	# top-left score block (inside the top safe band)
	var top_left := VBoxContainer.new()
	top_left.name = "ScoreBlock"
	top_left.position = Vector2(30, 42)
	top_left.add_theme_constant_override("separation", 0)
	add_child(top_left)
	UI.ignore_mouse(top_left)
	_score = UI.label("0", 62, Tuning.COL_TEXT)
	top_left.add_child(_score)
	_mult = UI.label("1.0x", 26, Tuning.COL_CYAN)
	top_left.add_child(_mult)

	# top-right coins + pause
	var top_right := HBoxContainer.new()
	top_right.name = "TopRight"
	top_right.add_theme_constant_override("separation", 14)
	top_right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_right.offset_left = -300
	top_right.offset_right = -30
	top_right.offset_top = 44
	top_right.alignment = BoxContainer.ALIGNMENT_END
	top_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top_right)

	var coin_chip := UI.panel(0.72, 18, Color(1, 0.82, 0.25, 0.3))
	coin_chip.custom_minimum_size = Vector2(140, 56)
	coin_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ch := UI.hbox(8, true)
	ch.add_child(UI.label("$", 24, Tuning.COL_GOLD))
	_coins = UI.label("0", 28, Tuning.COL_GOLD)
	ch.add_child(_coins)
	coin_chip.add_child(ch)
	UI.ignore_mouse(ch)
	top_right.add_child(coin_chip)

	var pause_btn := Button.new()
	pause_btn.name = "PauseButton"
	pause_btn.text = "II"
	pause_btn.custom_minimum_size = Vector2(64, 56)
	pause_btn.add_theme_font_size_override("font_size", 26)
	pause_btn.add_theme_color_override("font_color", Tuning.COL_TEXT)
	pause_btn.add_theme_stylebox_override("normal", UI.style(0.72, 18, Color(1, 1, 1, 0.15)))
	pause_btn.add_theme_stylebox_override("hover", UI.style(0.9, 18, Color(1, 1, 1, 0.25)))
	pause_btn.add_theme_stylebox_override("pressed", UI.style(0.9, 18, Color(1, 1, 1, 0.25)))
	pause_btn.pressed.connect(func():
		AudioSys.ui_click()
		pause_pressed.emit())
	top_right.add_child(pause_btn)

	# active power-up slot (top centre, inside the top safe band)
	_power_panel = UI.panel_node(0.6, 18, Color(1, 1, 1, 0.12))
	_power_panel.name = "PowerBadge"
	_power_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_power_panel.offset_left = -130
	_power_panel.offset_right = 130
	_power_panel.offset_top = 58
	_power_panel.offset_bottom = 132
	_power_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_power_panel.visible = false
	add_child(_power_panel)
	var pv := VBoxContainer.new()
	pv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pv.alignment = BoxContainer.ALIGNMENT_CENTER
	pv.add_theme_constant_override("separation", 0)
	_power_panel.add_child(pv)
	var ph := HBoxContainer.new()
	ph.alignment = BoxContainer.ALIGNMENT_CENTER
	ph.add_theme_constant_override("separation", 8)
	pv.add_child(ph)
	_power_icon = UI.label("M", 30, Tuning.COL_CYAN, HORIZONTAL_ALIGNMENT_CENTER)
	ph.add_child(_power_icon)
	_power_name = UI.label("MAGNET", 18, Tuning.COL_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	ph.add_child(_power_name)
	UI.ignore_mouse(_power_panel)

	# nitro meter (bottom centre)
	var nitro_holder := Control.new()
	nitro_holder.name = "NitroMeter"
	nitro_holder.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	nitro_holder.offset_left = -170
	nitro_holder.offset_right = 170
	nitro_holder.offset_top = -178
	nitro_holder.offset_bottom = -140
	nitro_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(nitro_holder)
	_nitro_bg = ColorRect.new()
	_nitro_bg.color = Color(1, 1, 1, 0.14)
	_nitro_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_nitro_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nitro_holder.add_child(_nitro_bg)
	_nitro_bar = ColorRect.new()
	_nitro_bar.color = Tuning.COL_CYAN
	_nitro_bar.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	_nitro_bar.anchor_right = 0.0
	_nitro_bar.offset_right = 0
	_nitro_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nitro_holder.add_child(_nitro_bar)
	var nlabel := UI.label("NITRO  ·  TAP", 15, Tuning.COL_TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	nlabel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	nlabel.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nitro_holder.add_child(nlabel)

	# drone proximity warning (bottom, thin red bar)
	var cb := Control.new()
	cb.name = "ChaseBar"
	cb.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	cb.offset_top = -26
	cb.offset_bottom = -18
	cb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cb)
	var cbg := ColorRect.new()
	cbg.color = Color(1, 1, 1, 0.10)
	cbg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cb.add_child(cbg)
	_chase_bar = ColorRect.new()
	_chase_bar.color = Tuning.COL_DANGER
	_chase_bar.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	_chase_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cb.add_child(_chase_bar)

	# Transient callout banner: power-up names (EMP SHOCKWAVE ...) and the gesture
	# tutorial hint. One fixed slot above the toast ticker and below the countdown
	# pill, so it never touches the score block, multiplier, power badge or nitro.
	_callout = UI.pill(0.80, 22, Color(1.0, 0.82, 0.25, 0.30))
	_callout.name = "CalloutBanner"
	_callout.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_callout.offset_left = -Tuning.HUD_CALLOUT_WIDTH * 0.5
	_callout.offset_right = Tuning.HUD_CALLOUT_WIDTH * 0.5
	_callout.offset_top = -Tuning.HUD_CALLOUT_BOTTOM_OFFSET
	_callout.offset_bottom = -Tuning.HUD_CALLOUT_BOTTOM_OFFSET + Tuning.HUD_CALLOUT_HEIGHT
	_callout.visible = false
	_callout.modulate.a = 0.0
	add_child(_callout)
	_callout_label = UI.label("", 22, Tuning.COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_callout_label.name = "CalloutLabel"
	_callout_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_callout_label.clip_text = true
	_callout_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_callout_label.add_theme_constant_override("outline_size", 5)
	_callout.add_child(_callout_label)
	UI.ignore_mouse(_callout)


func on_run_start() -> void:
	_on_score(0)
	_on_coins(0)
	_on_mult(1.0)
	_power_panel.visible = false
	_nitro_bar.offset_right = 0
	_boost_flash.color.a = 0.0
	# run start clears every old callout, then shows the gesture hint once.
	clear_callouts()
	show_callout(Tuning.HUD_TUTORIAL_HINT, Tuning.HUD_TUTORIAL_TIME)


## Called when a run ends (crash, summary, menu): hide transient state at once.
func on_run_end() -> void:
	clear_callouts()
	_power_panel.visible = false


## Hide the callout banner immediately. Safe to call at any time.
func clear_callouts() -> void:
	_callout_time = 0.0
	if _callout:
		_callout.visible = false
		_callout.modulate.a = 0.0
		_callout.scale = Vector2.ONE


## Show a transient callout in the banner slot. duration <= 0 uses HUD_CALLOUT_TIME.
func show_callout(text: String, duration: float = -1.0) -> void:
	if _callout == null or _callout_label == null or text == "":
		return
	var d := duration if duration > 0.0 else Tuning.HUD_CALLOUT_TIME
	_callout_label.text = text
	_callout_time = d
	_callout.visible = true
	_callout.modulate.a = 1.0
	_callout.pivot_offset = _callout.size * 0.5
	if _callout.size.x > 0.0:
		_callout.scale = Vector2.ONE * 0.96
		UI.pop(_callout)


func has_callout() -> bool:
	return _callout != null and _callout.visible and _callout_time > 0.0


func callout_text() -> String:
	return _callout_label.text if _callout_label else ""


func _on_run_finished(_summary: Dictionary) -> void:
	clear_callouts()


func _on_score(v: int) -> void:
	if _score:
		_score.text = str(v)


func _on_coins(v: int) -> void:
	if _coins:
		_coins.text = str(v)


func _on_mult(v: float) -> void:
	if _mult == null:
		return
	_mult.text = "%.1fx" % v
	_mult.add_theme_color_override("font_color", Tuning.COL_CYAN if v < 2.0 else Tuning.COL_ORANGE)
	UI.pop(_mult)


func show_power(power: int, duration: float) -> void:
	if power < 0:
		_power_panel.visible = false
		return
	_power_max = maxf(0.1, duration)
	_power_time = duration
	_power_panel.visible = true
	var col := Catalog.power_color(power)
	_power_icon.text = Catalog.power_icon(power)
	_power_icon.add_theme_color_override("font_color", col)
	_power_name.text = Catalog.power_name(power)
	_power_name.add_theme_color_override("font_color", col)
	_power_panel.add_theme_stylebox_override("panel", UI.style(0.74, 18, Color(col.r, col.g, col.b, 0.7)))
	UI.pop(_power_panel)


func tick_hud(kart: PlayerKart, chaser_gap: float, delta: float) -> void:
	if _nitro_bar and kart:
		var pct := clampf(kart.nitro, 0.0, 1.0)
		var w := (_nitro_bg.size.x) * pct
		_nitro_bar.offset_right = w
		_nitro_bar.color = Tuning.COL_GOLD if pct >= 1.0 else Tuning.COL_CYAN
	if _chase_bar:
		var danger := clampf(1.0 - (chaser_gap - Tuning.CHASER_CAUGHT_GAP) / 18.0, 0.0, 1.0)
		_chase_bar.anchor_right = danger
		_chase_bar.color = Tuning.COL_DANGER if danger > 0.6 else Tuning.COL_ORANGE
	if _power_panel.visible:
		_power_time -= delta
		if _power_time <= 0.0:
			_power_panel.visible = false
	if _callout and _callout.visible:
		_callout_time = maxf(0.0, _callout_time - delta)
		if _callout_time <= 0.0:
			clear_callouts()
		elif _callout_time < Tuning.HUD_CALLOUT_FADE:
			_callout.modulate.a = clampf(_callout_time / Tuning.HUD_CALLOUT_FADE, 0.0, 1.0)
	if _boost_flash:
		var target := 0.16 if GameState.boost_timer > 0.0 else 0.0
		_boost_flash.color.a = lerpf(_boost_flash.color.a, target, clampf(delta * 6.0, 0.0, 1.0))
