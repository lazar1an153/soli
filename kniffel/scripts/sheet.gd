extends Control
## The paper scoresheet. Shows one column for each player, or a finished sheet of six
## games. In play, the free boxes show in pencil what the dice would score.

signal picked(cat: int)

const Rules = preload("res://scripts/rules.gd")
const UI = preload("res://scripts/ui.gd")
const PEN := preload("res://assets/fonts/Caveat.ttf")
const INK := Color("16181c")
const LINE := Color("8f8f8f")
const PENCIL := Color("8a8a92")
const PENS := [Color("1b3f9c"), Color("a01c28")]

# The rows of the printed sheet: a box, or a sum.
const ROWS := [0, 1, 2, 3, 4, 5, "upper", "bonus", "upper_all", 6, 7, 8, 9, 10, 11, 12, 13, 14, "lower", "upper_all", "total"]
const SUMS := {"upper": ["Gesamt", "Total"], "bonus": ["ab 63 Punkten", "63 points or more"], "upper_all": ["Gesamt oben", "Upper total"],
	"lower": ["Gesamt unten", "Lower total"], "total": ["Endsumme", "Grand total"]}

var columns: Array = []            # {name, col, pen}
var active := -1                   # the column whose turn it is
var dice: Array = []               # what they threw, or empty before the first throw
var playable := false              # boxes can be clicked
var english := false
var owner_name := ""
var tip := -1                      # a box to point out
var last := [-1, -1]               # column and box written last

var _hover := -1
var _sure := -1                    # a box waiting for a second click to be crossed out
var _pop := 1.0
var _pen_font := FontVariation.new()


func _init() -> void:
	_pen_font.base_font = PEN
	_pen_font.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 700}
	mouse_exited.connect(func():
		_hover = -1
		queue_redraw())
	resized.connect(queue_redraw)


func update() -> void:
	_sure = -1
	queue_redraw()


## Writes a number with a little flourish.
func wrote(column: int, cat: int) -> void:
	last = [column, cat]
	_sure = -1
	_pop = 0.0
	create_tween().tween_method(func(k: float):
		_pop = k
		queue_redraw(), 0.0, 1.0, .45)


# --- Where things are -------------------------------------------------------------

func _pad() -> float:
	return size.y * .022

func _row_height() -> float:
	return (size.y - _pad() * 2) / 25.6

func _label_width() -> float:
	return (size.x - _pad() * 2) * (.44 if columns.size() <= 2 else .31)

func _row_top(row: int) -> float:
	var h := _row_height()
	return _pad() + h * 2.75 + row * h + (h * .3 if row >= 9 else 0.0)

func cell(row: int, column: int) -> Rect2:
	var w := (size.x - _pad() * 2 - _label_width()) / columns.size()
	return Rect2(_pad() + _label_width() + column * w, _row_top(row), w, _row_height())

func cell_of(cat: int, column: int) -> Rect2:
	return cell(ROWS.find(cat), column)


func _box_at(at: Vector2) -> int:
	if not playable or active < 0 or dice.is_empty():
		return -1
	for row in ROWS.size():
		if ROWS[row] is int and at.y >= _row_top(row) and at.y < _row_top(row) + _row_height() and at.x > _pad() and at.x < size.x - _pad():
			return ROWS[row] if columns[active].col.is_free(ROWS[row]) else -1
	return -1


## The box under the mouse, free or not, for the explanation line.
func _row_at(at: Vector2) -> int:
	for row in ROWS.size():
		if at.y >= _row_top(row) and at.y < _row_top(row) + _row_height():
			return row
	return -1


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var row := _row_at(event.position)
		if row != _hover:
			_hover = row
			queue_redraw()
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if _box_at(event.position) >= 0 else CURSOR_ARROW
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var cat := _box_at(event.position)
		accept_event()
		if cat < 0:
			return
		if columns[active].col.worth(cat, dice) == 0 and _sure != cat:
			_sure = cat
			queue_redraw()
			return
		picked.emit(cat)


# --- Drawing ----------------------------------------------------------------------

func _text(f: Font, text: String, r: Rect2, px: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	px = UI.fit(f, text, r.size.x, px)
	var y := r.position.y + (r.size.y + f.get_ascent(px) - f.get_descent(px)) / 2
	draw_string(f, Vector2(r.position.x, y), text, align, r.size.x, px, color)


func _draw() -> void:
	var bold := UI.font(800)
	var heavy := UI.font(900)
	var h := _row_height()
	var pad := _pad()
	var px := int(h * .56)
	var lang := 1 if english else 0
	draw_style_box(_paper(), Rect2(Vector2.ZERO, size))
	_text(heavy, "Würfel", Rect2(pad, pad * .8, _label_width(), h * .95), int(h * .92), INK)
	_text(bold, "Spielblock", Rect2(pad, pad * .8 + h * .85, _label_width(), h * .6), int(h * .56), INK)
	var name_box := Rect2(pad + _label_width(), pad, size.x - pad * 2 - _label_width(), h * 1.25)
	draw_rect(name_box, LINE, false, 1.0)
	_text(bold, "Name:", name_box.grow_individual(-h * .3, 0, 0, 0), int(h * .5), INK)
	_text(_pen_font, owner_name, name_box.grow_individual(-h * 1.9, 0, -4, 0), int(h * .95), PENS[0])
	for c in columns.size():
		var top := cell(0, c)
		var head := Rect2(top.position.x, pad + h * 1.45, top.size.x, h * 1.15)
		if c == active:
			draw_style_box(UI.box(UI.YELLOW, int(h * .25)), head.grow_individual(-3, -1, -3, -3))
		_text(heavy, columns[c].name, head.grow(-4), int(h * .62), INK, HORIZONTAL_ALIGNMENT_CENTER)
	for row in ROWS.size():
		_draw_row(row, bold, heavy, px, lang)
	_text(UI.font(700), _explain(), Rect2(pad, _row_top(ROWS.size()) + h * .12, size.x - pad * 2, h * .8), int(h * .5), UI.SOFT, HORIZONTAL_ALIGNMENT_CENTER)


func _paper() -> StyleBoxFlat:
	var s := UI.box(Color("fdfcf8"), 5)
	s.shadow_color = Color(0, 0, 0, .4)
	s.shadow_size = 14
	s.shadow_offset = Vector2(0, 5)
	return s


func _draw_row(row: int, bold: Font, heavy: Font, px: int, lang: int) -> void:
	var what: Variant = ROWS[row]
	var h := _row_height()
	var is_box := what is int
	var total := "" if is_box else str(what)
	var label := Rect2(_pad(), _row_top(row), _label_width(), h)
	var tint := Color("fdfcf8") if is_box or total == "bonus" else Color("e9e6da") if total == "total" else Color("f2f0e8")
	var lit: bool = is_box and playable and active >= 0 and not dice.is_empty() and row == _hover and columns[active].col.is_free(what)
	if is_box and tip == what:
		tint = Color("ffe9a8")
	if lit:
		tint = Color("fff3cf")
	draw_rect(label, tint)
	draw_rect(label, LINE, false, 1.0)
	var inner := label.grow_individual(-h * .3, 0, -h * .25, 0)
	var text: String = Rules.names(english)[what] if is_box else SUMS[what][lang]
	var right := ""
	if is_box and what >= Rules.HOUSE and what <= Rules.FIVE:
		right = str(Rules.MOST[what])
	elif total == "bonus":
		right = "+35"
	_text(bold if total != "total" else heavy, text, inner.grow_individual(0, 0, -h * (1.15 if right or (is_box and what < 6) else 0.0), 0), px if total != "total" else int(px * 1.12), INK)
	if right:
		_text(bold, right, inner, int(px * 1.02), INK, HORIZONTAL_ALIGNMENT_RIGHT)
	elif is_box and what < 6:
		_draw_die(Rect2(label.end.x - h * .95, label.position.y + h * .14, h * .72, h * .72), what + 1)
	for c in columns.size():
		_draw_cell(what, cell(row, c), c, tint)


func _draw_die(r: Rect2, n: int) -> void:
	draw_style_box(UI.box(Color.WHITE, int(r.size.x * .22), INK, Vector2.ZERO, maxi(1, int(r.size.x * .07))), r)
	var at: Array = []
	if n % 2:
		at.append(Vector2.ZERO)
	if n > 1:
		at += [Vector2(1, -1), Vector2(-1, 1)]
	if n > 3:
		at += [Vector2(-1, -1), Vector2(1, 1)]
	if n == 6:
		at += [Vector2(-1, 0), Vector2(1, 0)]
	for p in at:
		draw_circle(r.get_center() + p * r.size.x * .235, r.size.x * .095, INK, true, -1, true)


func _draw_cell(what: Variant, r: Rect2, c: int, tint: Color) -> void:
	var col: RefCounted = columns[c].col
	var h := r.size.y
	var pen: Color = PENS[columns[c].pen]
	var big := int(h * .98)
	var fresh: bool = last[0] == c and what is int and last[1] == what
	draw_rect(r, Color(pen, .12) if fresh else tint)
	draw_rect(r, LINE, false, 1.0)
	if col == null:
		return
	var inside := r.grow_individual(-3, 0, -3, 0)
	if what is int:
		var p: Variant = col.boxes[what]
		if p == null:
			if c == active and dice.size():
				var worth: int = col.worth(what, dice)
				if _sure == what:
					_text(UI.font(800), "Cross out?", inside, int(h * .5), UI.CORAL, HORIZONTAL_ALIGNMENT_CENTER)
				else:
					_text(_pen_font, str(worth) if worth else "–", inside, int(h * .86), Color(PENCIL, 1.0 if worth else .45), HORIZONTAL_ALIGNMENT_CENTER)
			return
		if p == 0:
			var k := _pop if fresh else 1.0
			var a := Vector2(r.position.x + r.size.x * .3, r.end.y - h * .28)
			draw_line(a, a.lerp(Vector2(r.end.x - r.size.x * .3, r.position.y + h * .28), k), pen, h * .085, true)
			return
		var text := str(p)
		if what == Rules.FIVE and col.extras:
			text += " +%d" % (col.extras * Rules.EXTRA)
		if fresh and _pop < 1.0:
			big = int(big * (1.0 + 1.1 * sin(PI * minf(_pop * 1.0, 1.0)) * (1.0 - _pop * .5)))
			draw_string(_pen_font, Vector2(r.position.x - r.size.x, r.get_center().y + big * .3), text, HORIZONTAL_ALIGNMENT_CENTER, r.size.x * 3, big, pen)
		else:
			_text(_pen_font, text, inside, big, pen, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var sum := 0
	match what:
		"upper": sum = col.upper()
		"bonus": sum = col.bonus()
		"upper_all": sum = col.upper() + col.bonus()
		"lower": sum = col.lower()
		"total": sum = col.total()
	if what == "bonus" and sum == 0:
		var open := range(6).filter(func(i): return col.is_free(i))
		var room := 0
		for i in open:
			room += Rules.MOST[i]
		if col.upper() + room < Rules.GOAL:
			_text(_pen_font, "–", inside, big, pen, HORIZONTAL_ALIGNMENT_CENTER)
		elif columns.size() <= 2:
			_text(_pen_font, "%d to go" % (Rules.GOAL - col.upper()), inside, int(h * .78), PENCIL, HORIZONTAL_ALIGNMENT_CENTER)
		return
	if sum or col.full():
		_text(_pen_font, str(sum), inside, int(h * (1.06 if what == "total" else .98)), pen, HORIZONTAL_ALIGNMENT_CENTER)


func _explain() -> String:
	if _sure >= 0:
		return "That scores nothing. Click again to cross out %s." % Rules.names(english)[_sure]
	if _hover < 0:
		return ""
	var what: Variant = ROWS[_hover]
	if what is int:
		var col: RefCounted = columns[0].col
		return Rules.about(what, col != null and col.all_dice, col != null and col.matching)
	return {"bonus": "63 points in the upper boxes earn 35 more. That's three of each number.",
		"upper": "The upper boxes added up.", "upper_all": "The upper boxes with the bonus.",
		"lower": "The lower boxes added up.", "total": "Everything added up."}[what]
