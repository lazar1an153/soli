extends RefCounted

const Klondike = preload("res://scripts/klondike.gd")
const PixelArt = preload("res://scripts/pixel_art.gd")
## All card artwork is drawn procedurally here (no image assets).

## True while the 16-bit Deluxe look is on; cards then come from PixelArt.
static var pixel := false

const RED := Color(0.78, 0.07, 0.15)
const BLACK := Color(0.1, 0.1, 0.12)
const FACE := Color(0.99, 0.99, 0.97)
const EDGE := Color(0.25, 0.25, 0.28)
const RANKS := ["", "A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]

const BACKS := [
	{"name": "Midnight", "a": Color(0.1, 0.2, 0.55), "b": Color(0.2, 0.36, 0.78)},
	{"name": "Brick", "a": Color(0.55, 0.1, 0.1), "b": Color(0.78, 0.24, 0.2)},
	{"name": "Fern", "a": Color(0.06, 0.36, 0.22), "b": Color(0.2, 0.58, 0.36)},
	{"name": "Plum", "a": Color(0.35, 0.12, 0.42), "b": Color(0.56, 0.28, 0.64)},
]

# Pip positions for 2..10 in a unit box (x 0..1, y 0..1). y > 0.5 pips are
# drawn upside down, like on a real deck.
const PIPS := {
	2: [Vector2(0.5, 0.0), Vector2(0.5, 1.0)],
	3: [Vector2(0.5, 0.0), Vector2(0.5, 0.5), Vector2(0.5, 1.0)],
	4: [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)],
	5: [Vector2(0, 0), Vector2(1, 0), Vector2(0.5, 0.5), Vector2(0, 1), Vector2(1, 1)],
	6: [Vector2(0, 0), Vector2(1, 0), Vector2(0, 0.5), Vector2(1, 0.5), Vector2(0, 1), Vector2(1, 1)],
	7: [Vector2(0, 0), Vector2(1, 0), Vector2(0.5, 0.25), Vector2(0, 0.5), Vector2(1, 0.5),
		Vector2(0, 1), Vector2(1, 1)],
	8: [Vector2(0, 0), Vector2(1, 0), Vector2(0.5, 0.25), Vector2(0, 0.5), Vector2(1, 0.5),
		Vector2(0.5, 0.75), Vector2(0, 1), Vector2(1, 1)],
	9: [Vector2(0, 0), Vector2(1, 0), Vector2(0, 0.333), Vector2(1, 0.333), Vector2(0.5, 0.5),
		Vector2(0, 0.667), Vector2(1, 0.667), Vector2(0, 1), Vector2(1, 1)],
	10: [Vector2(0, 0), Vector2(1, 0), Vector2(0.5, 0.167), Vector2(0, 0.333), Vector2(1, 0.333),
		Vector2(0, 0.667), Vector2(1, 0.667), Vector2(0.5, 0.833), Vector2(0, 1), Vector2(1, 1)],
}

static var _heart: PackedVector2Array = PackedVector2Array()
static var _boxes: Dictionary = {}


static func _box(bg: Color, border: Color, radius: int, bw: int) -> StyleBoxFlat:
	var key := "%s|%s|%d|%d" % [bg.to_html(), border.to_html(), radius, bw]
	if _boxes.has(key):
		return _boxes[key]
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	_boxes[key] = sb
	return sb


## Unit heart outline, roughly within -0.5..0.5, point downward.
static func _heart_points() -> PackedVector2Array:
	if _heart.is_empty():
		var n := 48
		for i in n:
			var t := TAU * i / n
			var x := 16.0 * pow(sin(t), 3)
			var y := -(13.0 * cos(t) - 5.0 * cos(2 * t) - 2.0 * cos(3 * t) - cos(4 * t))
			_heart.append(Vector2(x / 33.0, (y + 2.5) / 31.0))
	return _heart


static func suit_color(suit: int) -> Color:
	return RED if suit == 1 or suit == 2 else BLACK


## Draw a suit symbol centred at `c` with height `s`.
static func draw_suit(ci: CanvasItem, c: Vector2, s: float, suit: int, flip := false) -> void:
	var col := suit_color(suit)
	var k := -1.0 if flip else 1.0
	match suit:
		1:  # heart
			var pts := PackedVector2Array()
			for p in _heart_points():
				pts.append(c + p * s * k)
			ci.draw_colored_polygon(pts, col)
		2:  # diamond
			ci.draw_colored_polygon(PackedVector2Array([
				c + Vector2(0, -0.5 * s), c + Vector2(0.36 * s, 0),
				c + Vector2(0, 0.5 * s), c + Vector2(-0.36 * s, 0)]), col)
		0:  # spade: upside-down heart plus a stem
			var pts := PackedVector2Array()
			for p in _heart_points():
				pts.append(c + Vector2(p.x, -p.y - 0.08) * s * k)
			ci.draw_colored_polygon(pts, col)
			_stem(ci, c, s, k, col)
		3:  # club
			var r := 0.2 * s
			ci.draw_circle(c + Vector2(0, -0.24) * s * k, r, col)
			ci.draw_circle(c + Vector2(-0.22, 0.06) * s * k, r, col)
			ci.draw_circle(c + Vector2(0.22, 0.06) * s * k, r, col)
			ci.draw_circle(c + Vector2(0, -0.02) * s * k, r * 0.6, col)
			_stem(ci, c, s, k, col)


static func _stem(ci: CanvasItem, c: Vector2, s: float, k: float, col: Color) -> void:
	ci.draw_colored_polygon(PackedVector2Array([
		c + Vector2(0, 0.05) * s * k, c + Vector2(0.17, 0.5) * s * k,
		c + Vector2(-0.17, 0.5) * s * k]), col)


static func _text(ci: CanvasItem, pos: Vector2, text: String, size: int, col: Color,
		flip := false, width := -1.0) -> void:
	var font := ThemeDB.fallback_font
	if flip:
		ci.draw_set_transform(pos, PI, Vector2.ONE)
		ci.draw_string(font, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_CENTER, width, size, col)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		ci.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, width, size, col)


static func draw_shadow(ci: CanvasItem, r: Rect2) -> void:
	if pixel:
		PixelArt.draw_shadow(ci, r)
		return
	var rad := int(r.size.x * 0.07)
	ci.draw_style_box(_box(Color(0, 0, 0, 0.22), Color(0, 0, 0, 0), rad, 0),
		Rect2(r.position + Vector2(1.5, 2.5), r.size))


static func draw_card(ci: CanvasItem, r: Rect2, card: int, up: bool, back := 0,
		glow := Color(0, 0, 0, 0)) -> void:
	if pixel:
		PixelArt.draw_card(ci, r, card, up, BACKS[clampi(back, 0, BACKS.size() - 1)])
		return
	var w := r.size.x
	var rad := int(w * 0.07)
	if up:
		_draw_face(ci, r, card, rad)
	else:
		_draw_back(ci, r, back, rad)
	if glow.a > 0.0:
		ci.draw_style_box(_box(Color(0, 0, 0, 0), glow, rad, maxi(2, int(w * 0.035))), r)


static func _draw_face(ci: CanvasItem, r: Rect2, card: int, rad: int) -> void:
	var w := r.size.x
	var h := r.size.y
	var suit := Klondike.suit_of(card)
	var rank := Klondike.rank_of(card)
	var col := suit_color(suit)
	ci.draw_style_box(_box(FACE, EDGE, rad, 1), r)

	# corner indices
	var fs := int(w * 0.19)
	var lfs := int(fs * 0.8) if rank == 10 else fs
	var cw := w * 0.2
	var tw := w * 0.3  # text box, wide enough for "10"
	var tl := r.position + Vector2(w * 0.03, h * 0.02)
	_text(ci, tl + Vector2(cw * 0.5 - tw * 0.5, fs * 0.95), RANKS[rank], lfs, col, false, tw)
	draw_suit(ci, tl + Vector2(cw * 0.5, fs * 1.35), w * 0.13, suit)
	var br := r.end - Vector2(w * 0.03, h * 0.02)
	_text(ci, br - Vector2(cw * 0.5 - tw * 0.5, fs * 0.95), RANKS[rank], lfs, col, true, tw)
	draw_suit(ci, br - Vector2(cw * 0.5, fs * 1.35), w * 0.13, suit, true)

	var inner := Rect2(r.position + Vector2(w * 0.24, h * 0.1), Vector2(w * 0.52, h * 0.8))
	if rank == 1:
		draw_suit(ci, inner.get_center(), w * (0.5 if suit == 0 else 0.38), suit)
	elif rank <= 10:
		var pip := w * 0.17
		var box := Rect2(inner.position + Vector2(pip * 0.5, pip * 0.55),
			inner.size - Vector2(pip, pip * 1.1))
		for p in PIPS[rank]:
			draw_suit(ci, box.position + p * box.size, pip, suit, p.y > 0.5)
	else:
		_draw_court(ci, inner, rank, suit, col)


## Court cards: a framed panel with a big letter and a crown of pips.
static func _draw_court(ci: CanvasItem, inner: Rect2, rank: int, suit: int, col: Color) -> void:
	var w := inner.size.x
	var tint := Color(col, 0.1)
	ci.draw_style_box(_box(tint, Color(col, 0.75), int(w * 0.08), maxi(1, int(w * 0.03))), inner)
	var c := inner.get_center()
	var fs := int(w * 0.62)
	_text(ci, inner.position + Vector2(0, inner.size.y * 0.5 + fs * 0.36), RANKS[rank], fs,
		col, false, w)
	var gold := Color(0.85, 0.65, 0.15)
	# little crown motif, more points for higher rank
	var points := rank - 9  # J 2, Q 3, K 4
	var cy := inner.position.y + inner.size.y * 0.16
	var cw := w * 0.6
	var crown := PackedVector2Array()
	crown.append(Vector2(c.x - cw / 2, cy + w * 0.12))
	for i in points * 2 + 1:
		var x := c.x - cw / 2 + cw * i / float(points * 2)
		var y := cy - w * 0.08 if i % 2 == 0 else cy + w * 0.04
		crown.append(Vector2(x, y))
	crown.append(Vector2(c.x + cw / 2, cy + w * 0.12))
	ci.draw_colored_polygon(crown, gold)
	draw_suit(ci, Vector2(c.x, inner.end.y - inner.size.y * 0.16), w * 0.26, suit)


static func _draw_back(ci: CanvasItem, r: Rect2, style: int, rad: int) -> void:
	var b: Dictionary = BACKS[clampi(style, 0, BACKS.size() - 1)]
	var w := r.size.x
	ci.draw_style_box(_box(FACE, EDGE, rad, 1), r)
	var inset := w * 0.07
	var inner := r.grow(-inset)
	ci.draw_style_box(_box(b.a, Color(b.b, 1), int(rad * 0.6), 1), inner)
	# diamond lattice
	var step := w * 0.16
	var half := step * 0.38
	var y := inner.position.y + step * 0.5
	var row := 0
	while y < inner.end.y - half * 0.6:
		var x := inner.position.x + step * (0.5 if row % 2 == 0 else 1.0)
		while x < inner.end.x - half * 0.6:
			ci.draw_colored_polygon(PackedVector2Array([
				Vector2(x, y - half), Vector2(x + half, y), Vector2(x, y + half),
				Vector2(x - half, y)]), b.b)
			x += step
		y += step * 0.5
		row += 1
	# centre medallion
	var c := inner.get_center()
	ci.draw_circle(c, w * 0.2, b.a)
	ci.draw_arc(c, w * 0.2, 0, TAU, 40, Color(1, 1, 1, 0.85), maxf(1.0, w * 0.025), true)
	_text(ci, c + Vector2(-w * 0.2, w * 0.08), "S", int(w * 0.24), Color(1, 1, 1, 0.9),
		false, w * 0.4)
