class_name LockerScreen
extends Control
## Locker / wardrobe — rendering only.
##
##  - 360 degree turntable preview in a SubViewport, bound through KartPreview
##    (the same Appearance builder as gameplay, so what you equip is exactly what you race)
##  - four independent slots: outfit, character, kart, thruster / trail FX
##  - cards show price or achievement goal; buy with coins, equip instantly
##  - unlock / equip / buy validation and the preview loadout live in LockerLogic
##  - everything is local: SaveManager owns the unlocked list, no store, no IAP
##
## Spring feel: the detail card re-pops on every selection (UI.pop), the turntable
## eases its spin and drag has momentum.

signal back_pressed

const CARD_W := 178
const CARD_H := 150

var _slot: int = 0
var _selected: String = ""
var _dragging: bool = false

var _vp: SubViewport
var _holder: KartPreview
var _coins_label: Label
var _title_label: Label
var _cards_row: HBoxContainer
var _scroll: ScrollContainer
var _tabs: Array = []
var _buttons: Dictionary = {}          # id -> Button
var _detail: Control
var _item_name: Label
var _item_sub: Label
var _item_goal: Label
var _bar: ProgressBar
var _action: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	refresh()


func _build() -> void:
	add_child(UI.gradient_rect(Color(0.055, 0.07, 0.12), Color(0.012, 0.015, 0.028)))

	var glow := UI.radial_glow(Color(1.0, 0.45, 0.12))
	glow.set_anchors_preset(Control.PRESET_TOP_WIDE)
	glow.offset_bottom = 620
	glow.modulate.a = 0.35
	add_child(glow)

	# ---------------------------------------------------------------- preview 3D
	var pv := SubViewportContainer.new()
	pv.stretch = true
	pv.set_anchors_preset(Control.PRESET_TOP_WIDE)
	pv.offset_top = 120
	pv.offset_bottom = 600
	pv.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(pv)
	pv.gui_input.connect(_on_preview_input)

	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.size = Vector2i(540, 440)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	pv.add_child(_vp)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.55, 0.85)
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)

	var key := DirectionalLight3D.new()
	key.light_energy = 1.5
	key.light_color = Color(1.0, 0.86, 0.72)
	key.rotation_degrees = Vector3(-48, 38, 0)
	key.shadow_enabled = true
	_vp.add_child(key)

	var rim := OmniLight3D.new()
	rim.light_color = Tuning.COL_CYAN
	rim.light_energy = 4.0
	rim.omni_range = 12.0
	rim.position = Vector3(-3.2, 2.6, -2.6)
	_vp.add_child(rim)

	var warm := OmniLight3D.new()
	warm.light_color = Tuning.COL_ORANGE
	warm.light_energy = 3.0
	warm.omni_range = 10.0
	warm.position = Vector3(3.0, 1.6, 2.4)
	_vp.add_child(warm)

	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 2.05, 5.6)
	cam.fov = 46.0
	_vp.add_child(cam)
	cam.look_at(Vector3(0, 0.95, 0), Vector3.UP)

	_holder = KartPreview.new()
	_holder.name = "Turntable"
	_vp.add_child(_holder)

	var floor_disc := MeshFactory.cyl(2.5, 0.1, Color(0.03, 0.045, 0.08), 0.0)
	floor_disc.position = Vector3(0, -0.06, 0)
	_vp.add_child(floor_disc)
	var ring := MeshFactory.torus(2.3, 2.42, Tuning.COL_CYAN, 2.6)
	ring.position = Vector3(0, 0.0, 0)
	ring.rotation_degrees = Vector3(90, 0, 0)
	_vp.add_child(ring)

	# -------------------------------------------------------------------- header
	var header := UI.hbox(18)
	header.set_anchors_preset(Control.PRESET_TOP_WIDE)
	header.offset_left = 32
	header.offset_right = -32
	header.offset_top = 40
	header.offset_bottom = 116
	add_child(header)

	var back := UI.button("<", false, 72, 30)
	back.custom_minimum_size = Vector2(78, 72)
	back.pressed.connect(func() -> void: back_pressed.emit())
	header.add_child(back)

	var titles := UI.vbox(0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(titles)
	titles.add_child(UI.title("LOCKER", 46))
	_title_label = UI.label("OUTFITS", 18, Tuning.COL_TEXT_DIM)
	titles.add_child(_title_label)

	var coin_box := UI.panel(0.6, 22, Color(Tuning.COL_GOLD.r, Tuning.COL_GOLD.g, Tuning.COL_GOLD.b, 0.4))
	coin_box.custom_minimum_size = Vector2(186, 72)
	header.add_child(coin_box)
	_coins_label = UI.label("0", 30, Tuning.COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_coins_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	coin_box.add_child(_coins_label)

	# ---------------------------------------------------------------------- tabs
	var tabs := UI.hbox(10, true)
	tabs.set_anchors_preset(Control.PRESET_TOP_WIDE)
	tabs.offset_left = 28
	tabs.offset_right = -28
	tabs.offset_top = 610
	tabs.offset_bottom = 686
	add_child(tabs)
	for i in Catalog.SLOT_NAMES.size():
		var b := UI.button(String(Catalog.SLOT_NAMES[i]), false, 72, 21)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var idx := i
		b.pressed.connect(func() -> void: _open_slot(idx))
		tabs.add_child(b)
		_tabs.append(b)

	# --------------------------------------------------------------------- cards
	_scroll = ScrollContainer.new()
	_scroll.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_scroll.offset_left = 26
	_scroll.offset_right = -26
	_scroll.offset_top = 700
	_scroll.offset_bottom = 872
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)

	_cards_row = UI.hbox(12)
	_cards_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_cards_row)

	# -------------------------------------------------------------------- detail
	_detail = UI.panel(0.9, 30, Color(1, 1, 1, 0.10))
	_detail.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_detail.offset_left = 26
	_detail.offset_right = -26
	_detail.offset_top = -372
	_detail.offset_bottom = -32
	add_child(_detail)

	var dv := UI.vbox(6)
	_detail.add_child(dv)
	_item_name = UI.label("", 34)
	dv.add_child(_item_name)
	_item_sub = UI.label("", 18, Tuning.COL_TEXT_DIM)
	_item_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dv.add_child(_item_sub)

	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(0, 18)
	_bar.show_percentage = false
	_bar.max_value = 1.0
	_bar.value = 0.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = Tuning.COL_GOLD
	fill.corner_radius_top_left = 9
	fill.corner_radius_top_right = 9
	fill.corner_radius_bottom_left = 9
	fill.corner_radius_bottom_right = 9
	_bar.add_theme_stylebox_override("fill", fill)
	_bar.add_theme_stylebox_override("background", UI.style(0.4, 9, Color(1, 1, 1, 0.06), 0))
	dv.add_child(_bar)
	_item_goal = UI.label("", 18, Tuning.COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	dv.add_child(_item_goal)

	dv.add_child(UI.spacer(8))
	_action = UI.button("EQUIP", true, 88, 30)
	_action.pressed.connect(_on_action)
	dv.add_child(_action)

	var hint := UI.label("drag the kart to spin  /  tap a card to preview", 16,
		Tuning.COL_TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_top = -26
	hint.offset_bottom = -2
	add_child(hint)


# ---------------------------------------------------------------------- refresh
func refresh() -> void:
	_coins_label.text = _fmt(SaveManager.coins())
	_selected = LockerLogic.normalize_selection(_slot, _selected)
	_title_label.text = String(Catalog.SLOT_NAMES[_slot])
	for i in _tabs.size():
		var b: Button = _tabs[i]
		b.modulate = Color(1, 1, 1, 1) if i == _slot else Color(1, 1, 1, 0.55)
	_build_cards()
	_refresh_detail()
	_rebuild_preview(LockerLogic.preview_appearance(_slot, _selected))
	UI.pop(_detail)


func _open_slot(slot: int) -> void:
	if slot == _slot:
		return
	_slot = slot
	_selected = LockerLogic.normalize_selection(_slot, "")
	AudioSys.ui_click()
	_gamepad_spin()
	refresh()


func _gamepad_spin() -> void:
	if _holder:
		_holder.kick_vel(3.2)


func _build_cards() -> void:
	for c in _cards_row.get_children():
		c.queue_free()
	_buttons.clear()
	for id in Catalog.ids_for_slot(_slot):
		var item: Dictionary = Catalog.get_item(String(id))
		if item.is_empty():
			continue
		var b := _make_card(item)
		_cards_row.add_child(b)
		_buttons[String(id)] = b


func _make_card(item: Dictionary) -> Button:
	var id := String(item["id"])
	var view := LockerLogic.card_view(id)
	var unlocked: bool = bool(view["unlocked"])
	var tint: Color = view["tint"]

	var b := Button.new()
	b.custom_minimum_size = Vector2(CARD_W, CARD_H)
	b.text = String(view["text"])
	b.add_theme_font_size_override("font_size", 20)
	b.clip_text = false
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var normal := UI.style(0.9 if unlocked else 0.55, 22,
		Color(1, 1, 1, 0.18) if unlocked else Color(1, 1, 1, 0.06), 2, tint)
	normal.content_margin_top = 16
	normal.content_margin_bottom = 16
	var hover: StyleBoxFlat = normal.duplicate()
	hover.bg_color = tint.lightened(0.10)
	var pressed: StyleBoxFlat = normal.duplicate()
	pressed.bg_color = tint.darkened(0.2)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("focus", normal)
	b.add_theme_color_override("font_color", Tuning.COL_TEXT if unlocked else Color(1, 1, 1, 0.62))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.pressed.connect(func() -> void: _select(id))
	if id == _selected:
		b.modulate = Color(1.25, 1.25, 1.25)
	return b


func _select(id: String) -> void:
	if _selected == id:
		return
	_selected = id
	AudioSys.ui_click()
	_gamepad_spin()
	for key in _buttons:
		(_buttons[key] as Button).modulate = Color(1.25, 1.25, 1.25) if key == id else Color.WHITE
	_refresh_detail()
	_rebuild_preview(LockerLogic.preview_appearance(_slot, _selected))
	UI.pop(_detail)


func _rebuild_preview(app: Dictionary) -> void:
	if _holder == null:
		return
	_holder.bind(app)


func _refresh_detail() -> void:
	var view := LockerLogic.detail_view(_slot, _selected)
	if view.is_empty():
		return
	_item_name.text = String(view["name"])
	_item_name.add_theme_color_override("font_color", view["accent"])
	_item_sub.text = String(view["subtitle"])

	var show_bar: bool = bool(view["show_bar"])
	_bar.visible = show_bar
	_item_goal.visible = show_bar
	if show_bar:
		_bar.value = float(view["bar_value"])
		_item_goal.text = String(view["goal_text"])

	_action.text = String(view["action_text"])
	_action.disabled = not bool(view["action_enabled"])
	match String(view["action_tone"]):
		"normal":
			_action.modulate = Color.WHITE
		"poor":
			_action.modulate = Color(1, 0.4, 0.4, 0.7)
		_:
			_action.modulate = Color(1, 1, 1, 0.55)


func _on_action() -> void:
	var item: Dictionary = Catalog.get_item(_selected)
	if item.is_empty():
		return
	var res := LockerLogic.perform_action(_selected)
	match res:
		"equipped":
			AudioSys.play("pickup", 1.1, -4.0)
		"bought":
			AudioSys.play("milestone", 1.0, -2.0)
			GameState.toast_msg("UNLOCKED " + String(item["name"]).to_upper())
		"poor":
			AudioSys.play("click", 0.7, -4.0)
			GameState.toast_msg("NOT ENOUGH COINS")
		"goal":
			GameState.toast_msg("EARN THIS WITH A GOAL, NOT COINS")
		_:
			pass
	refresh()


# ------------------------------------------------------------------ turntable
func _process(delta: float) -> void:
	if _holder == null:
		return
	_holder.spin_tick(delta, _dragging)


func _on_preview_input(event: InputEvent) -> void:
	if _holder == null:
		return
	if event is InputEventScreenDrag:
		_dragging = true
		var rel := (event as InputEventScreenDrag).relative.x
		_holder.nudge_spin(rel * 0.012)
		_holder.kick_vel(rel * 0.9)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_dragging = (event as InputEventMouseButton).pressed
	elif event is InputEventMouseMotion and _dragging:
		var rel := (event as InputEventMouseMotion).relative.x
		_holder.nudge_spin(rel * 0.012)
		_holder.kick_vel(rel * 0.9)


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		_dragging = false


func _fmt(v: int) -> String:
	return LockerLogic.format_number(v)
