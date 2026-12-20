class_name MainMenuScreen
extends Control
## Title screen. Fast, one tap to play.
##
## v1.1.0 contrast fix: the night backdrop is now translucent so the showcase kart
## orbits behind the menu, and a soft dark vertical scrim sits between that 3D preview
## and the title / stats / buttons. A bright cyan kart can never wash out the text.

signal play_pressed
signal locker_pressed
signal settings_pressed

var _best_label: Label
var _dist_label: Label
var _coins_label: Label
var _runs_label: Label
var _content: Control
var _scrim: TextureRect


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	refresh()


func _build() -> void:
	# translucent night backdrop: the showcase kart orbits behind the menu
	add_child(UI.gradient_rect(Color(0.035, 0.045, 0.085, 0.74), Color(0.055, 0.03, 0.07, 0.86)))

	var glow := UI.radial_glow(Tuning.COL_ORANGE)
	glow.anchor_left = 0.5
	glow.anchor_right = 0.5
	glow.anchor_top = 0.0
	glow.anchor_bottom = 0.0
	glow.offset_left = -420
	glow.offset_right = 420
	glow.offset_top = -180
	glow.offset_bottom = 420
	glow.modulate.a = 0.35
	add_child(glow)

	var glow2 := UI.radial_glow(Tuning.COL_CYAN)
	glow2.anchor_left = 0.0
	glow2.anchor_right = 0.0
	glow2.anchor_top = 1.0
	glow2.anchor_bottom = 1.0
	glow2.offset_left = -260
	glow2.offset_right = 320
	glow2.offset_top = -420
	glow2.offset_bottom = 160
	glow2.modulate.a = 0.18
	add_child(glow2)

	# soft dark vertical scrim behind TRACK RUSH KART / stats / buttons
	_scrim = UI.scrim(0.10, 0.68, 0.94, 0.36)
	_scrim.name = "MenuScrim"
	add_child(_scrim)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 42)
	margin.add_theme_constant_override("margin_right", 42)
	margin.add_theme_constant_override("margin_top", 56)
	margin.add_theme_constant_override("margin_bottom", 46)
	add_child(margin)

	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 12)
	margin.add_child(_content)

	# top row: coins
	var top := UI.hbox(10)
	top.alignment = BoxContainer.ALIGNMENT_END
	_content.add_child(top)
	var coin_panel := UI.panel(0.86, 20, Color(1, 0.82, 0.25, 0.35))
	coin_panel.custom_minimum_size = Vector2(170, 58)
	var cbox := UI.hbox(8, true)
	var coin_icon := UI.label("$", 28, Tuning.COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	cbox.add_child(coin_icon)
	_coins_label = UI.label("0", 28, Tuning.COL_GOLD)
	cbox.add_child(_coins_label)
	coin_panel.add_child(cbox)
	top.add_child(coin_panel)

	_content.add_child(UI.spacer(26))

	var kicker := UI.label("OFFLINE  //  NO LEVELS  //  JUST RUN", 18, Tuning.COL_TEXT_DIM,
		HORIZONTAL_ALIGNMENT_CENTER)
	_content.add_child(kicker)

	_content.add_child(UI.title("TRACK", 78, Tuning.COL_TEXT))
	_content.add_child(UI.title("RUSH", 92, Tuning.COL_ORANGE))
	_content.add_child(UI.label("K A R T", 30, Tuning.COL_CYAN, HORIZONTAL_ALIGNMENT_CENTER))

	_content.add_child(UI.spacer(24))

	# stats card
	var card := UI.panel(0.84, 24, Color(1, 1, 1, 0.12))
	_content.add_child(card)
	var cstats := UI.vbox(6)
	card.add_child(cstats)
	var row1 := UI.hbox(10)
	row1.add_child(UI.label("BEST SCORE", 18, Tuning.COL_TEXT_DIM))
	row1.add_child(UI.expander())
	row1.add_child(UI.label("BEST DISTANCE", 18, Tuning.COL_TEXT_DIM))
	cstats.add_child(row1)
	var row2 := UI.hbox(10)
	_best_label = UI.label("0", 40, Tuning.COL_TEXT)
	_dist_label = UI.label("0 m", 40, Tuning.COL_TEXT)
	row2.add_child(_best_label)
	row2.add_child(UI.expander())
	row2.add_child(_dist_label)
	cstats.add_child(row2)
	_runs_label = UI.label("0 runs logged", 17, Tuning.COL_TEXT_DIM)
	cstats.add_child(_runs_label)

	_content.add_child(UI.expander())

	var play := UI.button("PLAY", true, 104, 38)
	play.pressed.connect(func(): play_pressed.emit())
	_content.add_child(play)

	_content.add_child(UI.spacer(6))

	var rowb := UI.hbox(14)
	var locker := UI.button("LOCKER", false, 78, 26)
	locker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	locker.pressed.connect(func(): locker_pressed.emit())
	var settings := UI.button("SETTINGS", false, 78, 26)
	settings.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings.pressed.connect(func(): settings_pressed.emit())
	rowb.add_child(locker)
	rowb.add_child(settings)
	_content.add_child(rowb)

	_content.add_child(UI.spacer(10))
	_content.add_child(UI.label("OFFLINE PLAY  ·  FREE WITH ADS  ·  NO STORE", 15, Tuning.COL_TEXT_DIM,
		HORIZONTAL_ALIGNMENT_CENTER))


func refresh() -> void:
	if _best_label == null:
		return
	_best_label.text = _fmt(SaveManager.best_score())
	_dist_label.text = "%d m" % int(SaveManager.best_distance())
	_coins_label.text = _fmt(SaveManager.coins())
	_runs_label.text = "%d runs logged  ·  %d m travelled total" % [
		int(SaveManager.data["profile"]["total_runs"]),
		int(SaveManager.data["profile"]["total_distance"]),
	]


## The scrim node (used by the headless contrast test).
func scrim_node() -> TextureRect:
	return _scrim


func _fmt(v: int) -> String:
	var s := str(v)
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return out


func play_in() -> void:
	if _content:
		UI.spring_in(_content, 0.94)
