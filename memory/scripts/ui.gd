extends RefCounted
## The look of the interface: one theme and a few small building blocks.

const INK := Color("203044")
const SOFT := Color("5c6b7c")
const CREAM := Color("fffaf0")
const LINE := Color("d9d2c3")
const YELLOW := Color("ffc857")
const CORAL := Color("f2704f")
const GREEN := Color("2f9e63")
const NIGHT := Color("173a56")
const FONT := preload("res://assets/fonts/Nunito.ttf")


static func font(weight := 700) -> Font:
	var f := FontVariation.new()
	f.base_font = FONT
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	return f


static func box(bg: Color, radius := 12, border := Color.TRANSPARENT, pad := Vector2(18, 10), width := 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	if border.a > 0:
		s.set_border_width_all(width)
		s.border_color = border
	s.content_margin_left = pad.x
	s.content_margin_right = pad.x
	s.content_margin_top = pad.y
	s.content_margin_bottom = pad.y
	return s


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = font(700)
	t.default_font_size = 18
	t.set_color("font_color", "Label", INK)
	t.set_stylebox("normal", "Button", box(Color.WHITE, 12, LINE))
	t.set_stylebox("hover", "Button", box(Color("fff3d6"), 12, YELLOW))
	t.set_stylebox("pressed", "Button", box(YELLOW, 12, Color("d99a1e")))
	t.set_stylebox("hover_pressed", "Button", box(YELLOW.lightened(.15), 12, Color("d99a1e")))
	t.set_stylebox("disabled", "Button", box(Color(1, 1, 1, .5), 12, Color(LINE, .5)))
	var f := box(Color.TRANSPARENT, 12, CORAL, Vector2(18, 10), 3)
	f.draw_center = false
	t.set_stylebox("focus", "Button", f)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(c, "Button", INK)
	t.set_color("font_disabled_color", "Button", Color(INK, .4))
	t.set_stylebox("panel", "PanelContainer", box(CREAM, 22, Color.TRANSPARENT, Vector2(34, 28)))
	t.set_constant("separation", "HBoxContainer", 10)
	t.set_constant("separation", "VBoxContainer", 10)
	return t


static func label(text: String, size := 18, color := INK, wrap := 0.0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if size >= 26:
		l.add_theme_font_override("font", font(900))
	if wrap > 0.0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = wrap
	return l


static func button(text: String, action: Callable, primary := false) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	if primary:
		b.add_theme_font_size_override("font_size", 21)
		b.add_theme_stylebox_override("normal", box(YELLOW, 14, Color.TRANSPARENT, Vector2(30, 12)))
		b.add_theme_stylebox_override("hover", box(YELLOW.lightened(.3), 14, Color.TRANSPARENT, Vector2(30, 12)))
		b.add_theme_stylebox_override("pressed", box(YELLOW.darkened(.12), 14, Color.TRANSPARENT, Vector2(30, 12)))
	return b


## A row of buttons where one is chosen. Calls action(index) on a change.
static func choice(names: Array, chosen: int, action: Callable) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 10)
	row.add_theme_constant_override("v_separation", 10)
	var group := ButtonGroup.new()
	for i in names.size():
		var b := Button.new()
		b.text = names[i]
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == chosen
		b.pressed.connect(func(): action.call(i))
		row.add_child(b)
	return row


static func row(children: Array, gap := 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", gap)
	for c in children:
		h.add_child(c)
	return h


static func column(children: Array, gap := 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	for c in children:
		v.add_child(c)
	return v


static func spacer() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## The largest font size up to `size` at which the text fits the width.
static func fit(f: Font, text: String, width: float, size: int) -> int:
	while size > 9 and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
		size -= 1
	return size
