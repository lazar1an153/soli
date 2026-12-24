extends RefCounted
## The look of the interface: one theme and a few small building blocks.

const IVORY := Color("f3ead6")
const MUTED := Color("b9b09a")
const GOLD := Color("e6bb5c")
const PANEL := Color("17231f")
const RAISED := Color("23342e")
const EDGE := Color("3a4f46")


## A row of five dots, `filled` of them lit. Drawn, so no font is involved.
class Pips extends Control:
	var filled := 0

	func _init(n: int) -> void:
		filled = n
		custom_minimum_size = Vector2(62, 14)
		size_flags_vertical = SIZE_SHRINK_CENTER
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		for i in 5:
			draw_circle(Vector2(6 + i * 12.5, size.y / 2), 4.2, GOLD if i < filled else Color(1, 1, 1, 0.16), true, -1, true)


static func box(bg: Color, radius := 8, border := Color.TRANSPARENT, pad := Vector2(14, 8)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	if border.a > 0:
		s.set_border_width_all(1)
		s.border_color = border
	s.content_margin_left = pad.x
	s.content_margin_right = pad.x
	s.content_margin_top = pad.y
	s.content_margin_bottom = pad.y
	return s


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 15
	t.set_color("font_color", "Label", IVORY)
	for kind in ["Button", "OptionButton"]:
		t.set_stylebox("normal", kind, box(RAISED, 8, EDGE))
		t.set_stylebox("hover", kind, box(RAISED.lightened(0.09), 8, EDGE.lightened(0.15)))
		t.set_stylebox("pressed", kind, box(Color("5a4720"), 8, GOLD))
		t.set_stylebox("hover_pressed", kind, box(Color("67522a"), 8, GOLD))
		t.set_stylebox("disabled", kind, box(Color(RAISED, 0.45), 8, Color(EDGE, 0.4)))
		var f := box(Color.TRANSPARENT, 8, GOLD)
		f.draw_center = false
		t.set_stylebox("focus", kind, f)
		t.set_color("font_color", kind, IVORY)
		t.set_color("font_hover_color", kind, Color.WHITE)
		t.set_color("font_pressed_color", kind, Color("ffe6ab"))
		t.set_color("font_hover_pressed_color", kind, Color("fff1cf"))
		t.set_color("font_focus_color", kind, IVORY)
		t.set_color("font_disabled_color", kind, Color(MUTED, 0.5))
	t.set_stylebox("panel", "PanelContainer", box(PANEL, 14, EDGE, Vector2(26, 22)))
	t.set_stylebox("normal", "LineEdit", box(Color("0f1815"), 8, EDGE))
	t.set_stylebox("focus", "LineEdit", box(Color("0f1815"), 8, GOLD))
	t.set_stylebox("panel", "PopupMenu", box(RAISED, 8, EDGE, Vector2(8, 8)))
	t.set_stylebox("hover", "PopupMenu", box(Color("5a4720"), 5, Color.TRANSPARENT, Vector2(6, 2)))
	t.set_constant("separation", "HBoxContainer", 8)
	t.set_constant("separation", "VBoxContainer", 8)
	return t


static func label(text: String, size := 15, color := IVORY, wrap := 0.0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if wrap > 0.0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = wrap
	return l


static func button(text: String, action: Callable, primary := false) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	if primary:
		b.add_theme_stylebox_override("normal", box(GOLD, 8, Color.TRANSPARENT, Vector2(20, 9)))
		b.add_theme_stylebox_override("hover", box(GOLD.lightened(0.18), 8, Color.TRANSPARENT, Vector2(20, 9)))
		b.add_theme_stylebox_override("pressed", box(GOLD.darkened(0.12), 8, Color.TRANSPARENT, Vector2(20, 9)))
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(c, Color("20180a"))
	return b


static func row(children: Array, gap := 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", gap)
	for c in children:
		h.add_child(c)
	return h


static func column(children: Array, gap := 8) -> VBoxContainer:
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
