class_name UI
extends RefCounted
## Small UI kit: frosted-glass panels, neon buttons, labels. Everything is code, so the
## whole visual language is defined in one file and works without any imported theme.

static func style(alpha: float = 0.82, radius: int = 26, border_color: Color = Color(1, 1, 1, 0.10),
		border_width: int = 2, bg: Color = Tuning.COL_PANEL) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(bg.r, bg.g, bg.b, alpha)
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.border_width_left = border_width
	sb.border_width_right = border_width
	sb.border_width_top = border_width
	sb.border_width_bottom = border_width
	sb.border_color = border_color
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	return sb


static func label(text: String, size: int = 24, color: Color = Tuning.COL_TEXT,
		align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 2)
	return l


static func title(text: String, size: int = 72, color: Color = Tuning.COL_TEXT) -> Label:
	var l := label(text, size, color, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 8)
	return l


static func button(text: String, primary: bool = false, height: int = 84, size: int = 28) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, height)
	b.add_theme_font_size_override("font_size", size)
	var base := Tuning.COL_ORANGE if primary else Color(0.16, 0.18, 0.26)
	var fg := Color(0.06, 0.05, 0.04) if primary else Tuning.COL_TEXT
	b.add_theme_color_override("font_color", fg)
	b.add_theme_color_override("font_hover_color", fg)
	b.add_theme_color_override("font_pressed_color", fg)
	b.add_theme_color_override("font_focus_color", fg)

	var normal := style(1.0, 22, Color(1, 1, 1, 0.14), 2, base)
	normal.content_margin_top = 14
	normal.content_margin_bottom = 14
	var hover: StyleBoxFlat = normal.duplicate()
	hover.bg_color = base.lightened(0.12)
	var pressed: StyleBoxFlat = normal.duplicate()
	pressed.bg_color = base.darkened(0.18)
	var focus: StyleBoxFlat = normal.duplicate()
	focus.border_color = Tuning.COL_CYAN
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("focus", focus)
	b.add_theme_stylebox_override("disabled", style(0.45, 22, Color(1, 1, 1, 0.06), 2, base))
	b.pressed.connect(func(): AudioSys.ui_click())
	return b


static func ghost_button(text: String, size: int = 24) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", Tuning.COL_TEXT_DIM)
	for state in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	b.pressed.connect(func(): AudioSys.ui_click())
	return b


static func panel(alpha: float = 0.86, radius: int = 26,
		border_color: Color = Color(1, 1, 1, 0.10)) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", style(alpha, radius, border_color))
	return p


static func panel_node(alpha: float = 0.55, radius: int = 20,
		border_color: Color = Color(1, 1, 1, 0.08)) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", style(alpha, radius, border_color))
	return p


## Small dark pill used behind the countdown and behind transient callouts.
## Never eats touches: mouse_filter is IGNORE here and on every child label.
static func pill(alpha: float = 0.62, radius: int = 24,
		border_color: Color = Color(1, 1, 1, 0.12), bg: Color = Tuning.COL_PANEL) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := style(alpha, radius, border_color, 2, bg)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## Soft dark vertical scrim: light at the top, darkest behind the mid/bottom content.
## Sits between a 3D preview and the text so a bright kart can never wash out a title.
static func scrim(top_alpha: float = 0.05, mid_alpha: float = 0.64, bottom_alpha: float = 0.92,
		mid_offset: float = 0.38) -> TextureRect:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, clampf(mid_offset, 0.05, 0.95), 1.0])
	grad.colors = PackedColorArray([
		Color(0.015, 0.02, 0.04, top_alpha),
		Color(0.015, 0.02, 0.04, mid_alpha),
		Color(0.01, 0.012, 0.025, bottom_alpha),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_LINEAR
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	tex.width = 8
	tex.height = 256
	var tr := TextureRect.new()
	tr.name = "Scrim"
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


## Force a control and every Control below it to ignore the mouse / touch.
static func ignore_mouse(node: Control) -> void:
	if node == null:
		return
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		if child is Control:
			ignore_mouse(child as Control)


static func hbox(sep: int = 12, align_center: bool = false) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	if align_center:
		h.alignment = BoxContainer.ALIGNMENT_CENTER
	return h


static func vbox(sep: int = 12) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


static func spacer(h: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c


static func expander() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c


static func check(label_text: String, value: bool, on_change: Callable) -> CheckButton:
	var cb := CheckButton.new()
	cb.text = label_text
	cb.button_pressed = value
	cb.add_theme_font_size_override("font_size", 26)
	cb.add_theme_color_override("font_color", Tuning.COL_TEXT)
	cb.add_theme_color_override("font_pressed_color", Tuning.COL_CYAN)
	cb.add_theme_color_override("font_hover_color", Tuning.COL_CYAN)
	cb.toggled.connect(func(v: bool) -> void:
		AudioSys.ui_click()
		on_change.call(v))
	return cb


static func slider(min_v: float, max_v: float, step: float, value: float,
		on_change: Callable) -> HSlider:
	var s := HSlider.new()
	s.min_value = min_v
	s.max_value = max_v
	s.step = step
	s.value = value
	s.custom_minimum_size = Vector2(0, 44)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.value_changed.connect(func(v: float) -> void: on_change.call(v))
	return s


static func gradient_rect(top: Color, bottom: Color) -> TextureRect:
	var grad := Gradient.new()
	grad.set_color(0, top)
	grad.set_color(1, bottom)
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_LINEAR
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	tex.width = 8
	tex.height = 256
	var tr := TextureRect.new()
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


static func radial_glow(color: Color) -> TextureRect:
	var grad := Gradient.new()
	grad.set_color(0, Color(color.r, color.g, color.b, 0.85))
	grad.set_color(1, Color(color.r, color.g, color.b, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 256
	tex.height = 256
	var tr := TextureRect.new()
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


## Spring-like entrance used by every screen change (overshoot = spring feel).
static func spring_in(node: Control, from_scale: float = 0.86) -> void:
	node.pivot_offset = node.size * 0.5
	node.scale = Vector2.ONE * from_scale
	node.modulate.a = 0.0
	var tw := node.create_tween().set_parallel(true)
	tw.tween_property(node, "scale", Vector2.ONE, 0.42).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "modulate:a", 1.0, 0.22)


static func pop(node: Control) -> void:
	node.pivot_offset = node.size * 0.5
	node.scale = Vector2.ONE * 0.94
	var tw := node.create_tween()
	tw.tween_property(node, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
