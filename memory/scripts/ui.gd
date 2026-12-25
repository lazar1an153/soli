extends RefCounted
## The look of the interface: one theme and a few small building blocks.

const INK := Color("26231d")
const SOFT := Color("665e50")
const IVORY := Color("f7f3ea")
const LINE := Color("d3cab6")
const BRASS := Color("c9a86a")
const RUST := Color("a23c2c")
const GREEN := Color("2c5a47")
const SHADE := Color("0e1c17")
const SANS := preload("res://assets/fonts/SourceSans3.ttf")
const SERIF := preload("res://assets/fonts/EBGaramond.ttf")


static func font(weight := 500, base: FontFile = SANS) -> Font:
	var f := FontVariation.new()
	f.base_font = base
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	return f


## For names and headings.
static func title_font() -> Font:
	return font(600, SERIF)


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
	t.default_font = font()
	t.default_font_size = 19
	t.set_color("font_color", "Label", INK)
	t.set_stylebox("normal", "Button", box(Color("fdfbf6"), 6, LINE, Vector2(18, 9), 1))
	t.set_stylebox("hover", "Button", box(Color("f1ead9"), 6, BRASS, Vector2(18, 9), 1))
	t.set_stylebox("pressed", "Button", box(GREEN, 6, GREEN, Vector2(18, 9), 1))
	t.set_stylebox("hover_pressed", "Button", box(GREEN.lightened(.08), 6, GREEN, Vector2(18, 9), 1))
	t.set_stylebox("disabled", "Button", box(Color(1, 1, 1, .4), 6, Color(LINE, .5), Vector2(18, 9), 1))
	var f := box(Color.TRANSPARENT, 8, BRASS, Vector2(18, 9), 3)
	f.draw_center = false
	f.set_expand_margin_all(3)
	t.set_stylebox("focus", "Button", f)
	for c in ["font_color", "font_hover_color", "font_focus_color"]:
		t.set_color(c, "Button", INK)
	for c in ["font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(c, "Button", IVORY)
	t.set_color("font_disabled_color", "Button", Color(INK, .4))
	t.set_stylebox("panel", "PanelContainer", box(IVORY, 10, BRASS, Vector2(38, 30), 1))
	t.set_constant("separation", "HBoxContainer", 10)
	t.set_constant("separation", "VBoxContainer", 10)
	return t


static func label(text: String, size := 18, color := INK, wrap := 0.0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", size)
	if size >= 26:
		l.add_theme_font_override("font", title_font())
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
		b.add_theme_stylebox_override("normal", box(GREEN, 6, Color.TRANSPARENT, Vector2(32, 11)))
		b.add_theme_stylebox_override("hover", box(GREEN.lightened(.14), 6, Color.TRANSPARENT, Vector2(32, 11)))
		b.add_theme_stylebox_override("pressed", box(GREEN.darkened(.2), 6, Color.TRANSPARENT, Vector2(32, 11)))
		for c in ["font_color", "font_hover_color", "font_focus_color"]:
			b.add_theme_color_override(c, IVORY)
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
