extends RefCounted

## "16-bit Deluxe" look: every card, the felt, the font and the UI skin are
## built pixel by pixel from the little bitmaps below. Nothing is loaded from
## disk. Textures are cached per size and rebuilt when the layout changes.

const Klondike = preload("res://scripts/klondike.gd")

# Logical resolution the window is scaled up from (3x at 1280x860).
const BASE := Vector2i(426, 286)

# --- palette
const F0 := Color8(11, 61, 42)
const F1 := Color8(18, 85, 58)
const F2 := Color8(26, 107, 71)
const F3 := Color8(35, 130, 87)
const WOOD0 := Color8(59, 34, 20)
const WOOD1 := Color8(94, 55, 32)
const WOOD2 := Color8(138, 85, 48)
const GOLD := Color8(232, 182, 74)
const GOLD2 := Color8(168, 122, 34)
const CREAM := Color8(251, 243, 220)
const CREAM2 := Color8(233, 220, 184)
const HILITE := Color8(255, 252, 240)
const COURT := Color8(247, 232, 200)
const EDGE := Color8(42, 29, 22)
const RED := Color8(194, 38, 58)
const INK := Color8(31, 35, 51)
const SHADOW := Color(0.02, 0.14, 0.09, 0.75)
const CLEAR := Color(0, 0, 0, 0)

const RANKS := ["", "A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]

# 3x5 UI font (lowercase falls back to these capitals). Rows separated by spaces.
const FONT := {
	"A": ".#. #.# ### #.# #.#", "B": "##. #.# ##. #.# ##.", "C": ".## #.. #.. #.. .##",
	"D": "##. #.# #.# #.# ##.", "E": "### #.. ##. #.. ###", "F": "### #.. ##. #.. #..",
	"G": ".## #.. #.# #.# .##", "H": "#.# #.# ### #.# #.#", "I": "### .#. .#. .#. ###",
	"J": "..# ..# ..# #.# .#.", "K": "#.# #.# ##. #.# #.#", "L": "#.. #.. #.. #.. ###",
	"M": "#.# ### ### #.# #.#", "N": "##. #.# #.# #.# #.#", "O": ".#. #.# #.# #.# .#.",
	"P": "##. #.# ##. #.. #..", "Q": ".#. #.# #.# ##. .##", "R": "##. #.# ##. #.# #.#",
	"S": ".## #.. .#. ..# ##.", "T": "### .#. .#. .#. .#.", "U": "#.# #.# #.# #.# ###",
	"V": "#.# #.# #.# #.# .#.", "W": "#.# #.# ### ### #.#", "X": "#.# #.# .#. #.# #.#",
	"Y": "#.# #.# .#. .#. .#.", "Z": "### ..# .#. #.. ###",
	"0": "### #.# #.# #.# ###", "1": ".#. ##. .#. .#. ###", "2": "##. ..# .#. #.. ###",
	"3": "##. ..# .#. ..# ##.", "4": "#.# #.# ### ..# ..#", "5": "### #.. ##. ..# ##.",
	"6": ".## #.. ### #.# ###", "7": "### ..# .#. .#. .#.", "8": "### #.# ### #.# ###",
	"9": "### #.# ### ..# ##.",
	" ": ".. .. .. .. ..", ".": ". . . . #", ",": ". . . . # #", ":": ". # . # .",
	";": ". # . # #", "!": "# # # . #", "?": "##. ..# .#. ... .#.", "'": "# # . . .",
	"\"": "#.# #.# ... ... ...", "-": "... ... ### ... ...", "+": "... .#. ### .#. ...",
	"=": "... ### ... ### ...", "_": "... ... ... ... ###", "/": "..# ..# .#. #.. #..",
	"(": ".# #. #. #. .#", ")": "#. .# .# .# #.", "[": "## #. #. #. ##", "]": "## .# .# .# ##",
	"<": "..# .#. #.. .#. ..#", ">": "#.. .#. ..# .#. #..", "*": "#.# .#. #.# ... ...",
	"#": "#.#.# ##### #.#.# ##### #.#.#", "$": ".## ##. .#. .## ##.",
	"%": "#.# ..# .#. #.. #.#", "&": ".#. #.# .#. #.# .##", "·": ". . # . .",
	"…": "..... ..... ..... ..... #.#.#",
}

# 5x7 card ranks
const BIG := {
	"A": ".###. #...# #...# ##### #...# #...# #...#",
	"1": ".#. ##. .#. .#. .#. .#. ###",
	"0": ".###. #...# #..## #.#.# ##..# #...# .###.",
	"2": ".###. #...# ....# ...#. ..#.. .#... #####",
	"3": "####. ....# ....# .###. ....# ....# ####.",
	"4": "...#. ..##. .#.#. #..#. ##### ...#. ...#.",
	"5": "##### #.... ####. ....# ....# #...# .###.",
	"6": "..##. .#... #.... ####. #...# #...# .###.",
	"7": "##### ....# ...#. ..#.. .#... .#... .#...",
	"8": ".###. #...# #...# .###. #...# #...# .###.",
	"9": ".###. #...# #...# .#### ....# ...#. .##..",
	"J": "..### ...#. ...#. ...#. ...#. #..#. .##..",
	"Q": ".###. #...# #...# #...# #.#.# #..#. .##.#",
	"K": "#...# #..#. #.#.. ##... #.#.. #..#. #...#",
	"S": ".#### #.... #.... .###. ....# ....# ####.",
}

# suits: 0 spade, 1 heart, 2 diamond, 3 club
const SUIT5 := [
	"..#.. .###. ##### ##### ..#.. .###.",
	".#.#. ##### ##### .###. ..#..",
	"..#.. .###. ##### .###. ..#..",
	".###. .###. ##.## ##### ##.## ..#..",
]
const SUIT7 := [
	"...#... ..###.. .#####. ####### ##.#.## ...#... ..###..",
	".##.##. ####### ####### .#####. ..###.. ...#...",
	"...#... ..###.. .#####. ####### .#####. ..###.. ...#...",
	"..###.. ..###.. ##.#.## ####### ##.#.## ...#... ..###..",
]
const CROWN := "#.#.# ##### #####"

# pip spots for 2..10 in a unit box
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

static var _rows_cache: Dictionary = {}
static var _tex: Dictionary = {}
static var _tex_size := Vector2i.ZERO


static func rows(src: String) -> PackedStringArray:
	if not _rows_cache.has(src):
		_rows_cache[src] = src.split(" ")
	return _rows_cache[src]


static func _blit(img: Image, src: String, x: int, y: int, col: Color, k := 1) -> void:
	var r := rows(src)
	for j in r.size():
		var row: String = r[j]
		for i in row.length():
			if row[i] == "#":
				if k == 1:
					_px(img, x + i, y + j, col)
				else:
					img.fill_rect(Rect2i(x + i * k, y + j * k, k, k), col)


## Same as _blit but rotated 180 degrees around (x, y): the glyph's top-left
## pixel lands on (x, y) and the rest grows up and to the left.
static func _blit_rot(img: Image, src: String, x: int, y: int, col: Color) -> void:
	var r := rows(src)
	for j in r.size():
		var row: String = r[j]
		for i in row.length():
			if row[i] == "#":
				_px(img, x - i, y - j, col)


static func _px(img: Image, x: int, y: int, col: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, col)


static func _w(src: String) -> int:
	return rows(src)[0].length()


static func _h(src: String) -> int:
	return rows(src).size()


static func _outline(img: Image, r: Rect2i, col: Color) -> void:
	img.fill_rect(Rect2i(r.position.x, r.position.y, r.size.x, 1), col)
	img.fill_rect(Rect2i(r.position.x, r.end.y - 1, r.size.x, 1), col)
	img.fill_rect(Rect2i(r.position.x, r.position.y, 1, r.size.y), col)
	img.fill_rect(Rect2i(r.end.x - 1, r.position.y, 1, r.size.y), col)


## Card blank: filled, 1px edge, clipped corners.
static func _blank(w: int, h: int, fill: Color) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(fill)
	_outline(img, Rect2i(0, 0, w, h), EDGE)
	for c in [Vector2i(0, 0), Vector2i(w - 1, 0), Vector2i(0, h - 1), Vector2i(w - 1, h - 1)]:
		img.set_pixelv(c, CLEAR)
	for c in [Vector2i(1, 1), Vector2i(w - 2, 1), Vector2i(1, h - 2), Vector2i(w - 2, h - 2)]:
		img.set_pixelv(c, EDGE)
	return img


static func suit_color(suit: int) -> Color:
	return RED if suit == 1 or suit == 2 else INK


static func _rank_text(img: Image, rank: int, x: int, y: int, col: Color, rot := false) -> int:
	var s: String = RANKS[rank]
	var cx := x
	for ch in s:
		var g: String = BIG[ch]
		if rot:
			_blit_rot(img, g, cx, y, col)
			cx -= _w(g) + 1
		else:
			_blit(img, g, cx, y, col)
			cx += _w(g) + 1
	return absi(cx - x) - 1


static func face_image(card: int, w: int, h: int) -> Image:
	var img := _blank(w, h, CREAM)
	img.fill_rect(Rect2i(2, 1, w - 4, 1), HILITE)
	img.fill_rect(Rect2i(2, h - 2, w - 4, 1), CREAM2)
	img.fill_rect(Rect2i(w - 2, 2, 1, h - 4), CREAM2)
	var suit := Klondike.suit_of(card)
	var rank := Klondike.rank_of(card)
	var col := suit_color(suit)
	# corner indices
	_rank_text(img, rank, 2, 2, col)
	_blit(img, SUIT5[suit], 2, 10, col)
	# bottom-right index, upside down
	var rr: String = RANKS[rank]
	var bx := w - 3
	for i in range(rr.length() - 1, -1, -1):
		var g: String = BIG[rr[i]]
		_blit_rot(img, g, bx, h - 3, col)
		bx -= _w(g) + 1
	_blit_rot(img, SUIT5[suit], w - 3, h - 11, col)

	var pip: String = SUIT7[suit]
	if rank == 1:
		_blit(img, pip, (w - _w(pip) * 2) / 2, (h - _h(pip) * 2) / 2, col, 2)
	elif rank <= 10:
		var x0 := w * 28 / 100
		var x1 := w - w * 28 / 100 - _w(pip)
		var y0 := h * 12 / 100
		var y1 := h - h * 12 / 100 - _h(pip)
		for p in PIPS[rank]:
			var v: Vector2 = p
			_blit(img, pip, roundi(x0 + v.x * (x1 - x0)), roundi(y0 + v.y * (y1 - y0)), col)
	else:
		var fr := Rect2i(w * 24 / 100, h * 13 / 100, w - 2 * (w * 24 / 100), h - 2 * (h * 13 / 100))
		img.fill_rect(fr, COURT)
		_outline(img, fr, GOLD2)
		var mx := fr.position.x + fr.size.x / 2
		_blit(img, CROWN, mx - 5, fr.position.y + 3, GOLD, 2)
		var letter: String = BIG[rr]
		var k := 2 if fr.size.x >= 18 else 1
		_blit(img, letter, mx - _w(letter) * k / 2, fr.position.y + fr.size.y / 2 - _h(letter) * k / 2 + 1, col, k)
		var sg: String = SUIT5[suit]
		_blit(img, sg, mx - _w(sg) / 2, fr.end.y - _h(sg) - 3, col)
	return img


static func back_image(dark: Color, light: Color, w: int, h: int) -> Image:
	var img := _blank(w, h, CREAM)
	img.fill_rect(Rect2i(3, 3, w - 6, h - 6), dark)
	for j in range(4, h - 4):
		for i in range(4, w - 4):
			if (i + j) % 8 == 0 or (i - j) % 8 == 0:
				img.set_pixel(i, j, light)
			if (i + j) % 8 == 4 and posmod(i - j, 8) == 4:
				img.set_pixel(i, j, GOLD)
	var cx := w / 2
	var cy := h / 2
	for spec in [[9, GOLD], [8, dark]]:
		var r: int = spec[0]
		for j in range(-r, r + 1):
			var hw := r - absi(j)
			img.fill_rect(Rect2i(cx - hw, cy + j, 2 * hw + 1, 1), spec[1])
	_blit(img, BIG["S"], cx - 2, cy - 3, GOLD)
	return img


static func slot_image(kind: int, w: int, h: int) -> Image:
	## kind 0: foundation, 1: stock (can recycle), 2: stock (empty for good)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0.12))
	_outline(img, Rect2i(0, 0, w, h), F3)
	for c in [Vector2i(0, 0), Vector2i(w - 1, 0), Vector2i(0, h - 1), Vector2i(w - 1, h - 1)]:
		img.set_pixelv(c, CLEAR)
	var cx := w / 2
	var cy := h / 2
	match kind:
		0:
			_blit(img, BIG["A"], cx - 5, cy - 7, F3, 2)
		1:
			# chunky circular arrow
			var r := 7
			for a in range(20, 330, 4):
				var t := deg_to_rad(a)
				img.fill_rect(Rect2i(cx + roundi(cos(t) * r) - 1, cy + roundi(sin(t) * r) - 1, 2, 2), F3)
			_blit(img, "###. ##.. #.#. ...#", cx + 5, cy - 4, F3)
		2:
			for d in range(-5, 6):
				img.fill_rect(Rect2i(cx + d, cy + d, 2, 2), F3)
				img.fill_rect(Rect2i(cx + d, cy - d, 2, 2), F3)
	return img


static func _cached(key: String, size: Vector2i, make: Callable) -> ImageTexture:
	if size != _tex_size:
		_tex.clear()
		_tex_size = size
	if not _tex.has(key):
		_tex[key] = ImageTexture.create_from_image(make.call())
	return _tex[key]


static func card_texture(card: int, size: Vector2i) -> ImageTexture:
	return _cached("c%d" % card, size, func(): return face_image(card, size.x, size.y))


static func back_texture(dark: Color, light: Color, size: Vector2i) -> ImageTexture:
	return _cached("b" + dark.to_html(), size, func(): return back_image(dark, light, size.x, size.y))


static func slot_texture(kind: int, size: Vector2i) -> ImageTexture:
	return _cached("s%d" % kind, size, func(): return slot_image(kind, size.x, size.y))


static func draw_card(ci: CanvasItem, r: Rect2, card: int, up: bool, back: Dictionary) -> void:
	var size := Vector2i(r.size.round())
	var pos := r.position.round()
	var tex := card_texture(card, size) if up else back_texture(back.a, back.b, size)
	ci.draw_texture(tex, pos)


static func draw_shadow(ci: CanvasItem, r: Rect2) -> void:
	var pos := r.position.round()
	var size := r.size.round()
	ci.draw_rect(Rect2(pos + Vector2(size.x, 2), Vector2(1, size.y - 1)), SHADOW)
	ci.draw_rect(Rect2(pos + Vector2(2, size.y), Vector2(size.x - 1, 1)), SHADOW)


## Felt with a dithered vignette and wooden rails under the top bar and above
## the bottom bar.
static func felt_image(w: int, h: int, top: int, bottom: int) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var shades := [F0, F1, F2, F3]
	var cx := w / 2.0
	var cy := h / 2.0
	for y in h:
		for x in w:
			var d := pow((x - cx) / cx, 2) + pow((y - cy) / cy, 2)
			var n := (x * 7 + y * 13 + (x * y) % 5) % 4
			var s := clampi(3 - mini(3, int(d * 2.2 + n * 0.25)), 0, 3)
			img.set_pixel(x, y, shades[s])
	var rails := [WOOD2, WOOD1, WOOD0]
	for k in 3:
		img.fill_rect(Rect2i(0, top + k, w, 1), rails[k])
		img.fill_rect(Rect2i(0, h - bottom - 1 - k, w, 1), rails[k])
	return img


# ------------------------------------------------------------------ font

static var _font: FontFile


## Builds a bitmap FontFile from FONT. Glyph height 8 (5 rows of ink plus
## padding); use font sizes that are multiples of 8 to keep it crisp.
static func font() -> FontFile:
	if _font:
		return _font
	const H := 8
	var keys: Array = FONT.keys()
	var total := 0
	for k in keys:
		total += _w(FONT[k]) + 1
	var img := Image.create(total, H, false, Image.FORMAT_RGBA8)
	img.fill(CLEAR)
	var f := FontFile.new()
	f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	f.generate_mipmaps = false
	f.fixed_size = H
	f.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_INTEGER_ONLY
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	f.allow_system_fallback = false
	f.hinting = TextServer.HINTING_NONE
	f.oversampling = 1.0
	var x := 0
	var sz := Vector2i(H, 0)
	for k in keys:
		var g: String = FONT[k]
		var gw := _w(g)
		_blit(img, g, x, 1, Color.WHITE)
		var codes := [k.unicode_at(0)]
		if k.to_lower() != k:
			codes.append(k.to_lower().unicode_at(0))
		for code in codes:
			f.set_glyph_advance(0, H, code, Vector2(gw + 1, 0))
			f.set_glyph_offset(0, sz, code, Vector2(0, -H / 2))
			f.set_glyph_size(0, sz, code, Vector2(gw, H))
			f.set_glyph_uv_rect(0, sz, code, Rect2(x, 0, gw, H))
			f.set_glyph_texture_idx(0, sz, code, 0)
		x += gw + 1
	f.set_texture_image(0, sz, 0, img)
	f.set_cache_ascent(0, H, H / 2)
	f.set_cache_descent(0, H, H / 2)
	_font = f
	return f


# ----------------------------------------------------------------- theme

static func _sb(bg: Color, border := CLEAR, bw := 0, margin := 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_content_margin_all(margin)
	s.anti_aliasing = false
	return s


static func _icon(src: String, col: Color) -> ImageTexture:
	var img := Image.create(_w(src), _h(src), false, Image.FORMAT_RGBA8)
	img.fill(CLEAR)
	_blit(img, src, 0, 0, col)
	return ImageTexture.create_from_image(img)


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = 8

	var bar := _sb(WOOD0, GOLD2, 0, 2)
	bar.content_margin_left = 4
	bar.content_margin_right = 4
	t.set_stylebox("panel", "PanelContainer", bar)
	t.set_constant("separation", "HBoxContainer", 3)
	t.set_constant("separation", "VBoxContainer", 2)

	for type in ["Label", "MenuButton", "PopupMenu", "Button", "LineEdit", "TooltipLabel"]:
		t.set_font_size("font_size", type, 8)
	t.set_constant("line_spacing", "Label", 1)
	t.set_stylebox("normal", "Label", StyleBoxEmpty.new())
	t.set_color("font_color", "Label", GOLD)
	t.set_color("font_shadow_color", "Label", CLEAR)

	var plain := _sb(CLEAR, CLEAR, 0, 1)
	plain.content_margin_left = 3
	plain.content_margin_right = 3
	var hover := _sb(WOOD1, CLEAR, 0, 1)
	hover.content_margin_left = 3
	hover.content_margin_right = 3
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color",
			"font_hover_pressed_color"]:
		t.set_color(c, "MenuButton", GOLD)
	t.set_stylebox("normal", "MenuButton", plain)
	t.set_stylebox("hover", "MenuButton", hover)
	t.set_stylebox("pressed", "MenuButton", hover)
	t.set_stylebox("focus", "MenuButton", StyleBoxEmpty.new())

	# popup menus
	var pop := _sb(WOOD0, GOLD2, 1, 2)
	t.set_stylebox("panel", "PopupMenu", pop)
	t.set_stylebox("hover", "PopupMenu", _sb(GOLD, CLEAR, 0, 0))
	var sep := StyleBoxLine.new()
	sep.color = WOOD2
	sep.thickness = 1
	t.set_stylebox("separator", "PopupMenu", sep)
	t.set_color("font_color", "PopupMenu", CREAM)
	t.set_color("font_hover_color", "PopupMenu", WOOD0)
	t.set_color("font_disabled_color", "PopupMenu", WOOD2)
	t.set_color("font_accelerator_color", "PopupMenu", GOLD2)
	t.set_color("font_separator_color", "PopupMenu", GOLD2)
	t.set_constant("v_separation", "PopupMenu", 3)
	t.set_constant("h_separation", "PopupMenu", 3)
	t.set_constant("item_start_padding", "PopupMenu", 2)
	t.set_constant("item_end_padding", "PopupMenu", 3)
	t.set_constant("indent", "PopupMenu", 5)
	t.set_icon("checked", "PopupMenu", _icon("..... ....# ...#. #.#.. .#...", GOLD))
	t.set_icon("unchecked", "PopupMenu", _icon("..... ..... ..... ..... .....", GOLD))
	t.set_icon("radio_checked", "PopupMenu", _icon("..... .###. .###. .###. .....", GOLD))
	t.set_icon("radio_unchecked", "PopupMenu", _icon("..... ..... ..... ..... .....", GOLD))
	for n in ["checked_disabled", "unchecked_disabled", "radio_checked_disabled",
			"radio_unchecked_disabled"]:
		t.set_icon(n, "PopupMenu", _icon("..... ..... ..... ..... .....", GOLD))
	t.set_icon("submenu", "PopupMenu", _icon("#.. ##. ### ##. #..", GOLD))
	t.set_icon("submenu_mirrored", "PopupMenu", _icon("..# .## ### .## ..#", GOLD))

	# the Rewind Ribbon slider
	var track := _sb(WOOD2, CLEAR, 0, 0)
	track.content_margin_top = 1
	track.content_margin_bottom = 1
	t.set_stylebox("slider", "HSlider", track)
	var fill := _sb(GOLD, CLEAR, 0, 0)
	fill.content_margin_top = 1
	fill.content_margin_bottom = 1
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	var knob := ".###. ##### ##### ##### .###."
	t.set_icon("grabber", "HSlider", _icon(knob, CREAM))
	t.set_icon("grabber_highlight", "HSlider", _icon(knob, HILITE))
	t.set_icon("grabber_disabled", "HSlider", _icon(knob, WOOD2))
	t.set_icon("tick", "HSlider", _icon("# #", WOOD2))

	# dialogs
	var frame := _sb(WOOD0, GOLD, 1, 4)
	frame.expand_margin_top = 10
	frame.expand_margin_left = 1
	frame.expand_margin_right = 1
	frame.expand_margin_bottom = 1
	t.set_stylebox("embedded_border", "Window", frame)
	t.set_stylebox("embedded_unfocused_border", "Window", frame)
	t.set_font("title_font", "Window", font())
	t.set_font_size("title_font_size", "Window", 8)
	t.set_color("title_color", "Window", GOLD)
	t.set_constant("title_height", "Window", 10)
	t.set_constant("close_h_offset", "Window", 8)
	t.set_constant("close_v_offset", "Window", 8)
	t.set_constant("resize_margin", "Window", 2)
	var x_icon := "#...# .#.#. ..#.. .#.#. #...#"
	t.set_icon("close", "Window", _icon(x_icon, GOLD))
	t.set_icon("close_pressed", "Window", _icon(x_icon, CREAM))
	t.set_stylebox("panel", "AcceptDialog", _sb(WOOD0, CLEAR, 0, 4))
	t.set_constant("buttons_separation", "AcceptDialog", 6)
	t.set_color("font_color", "Label", GOLD)

	var bn := _sb(WOOD1, GOLD2, 1, 2)
	bn.content_margin_left = 5
	bn.content_margin_right = 5
	var bh := bn.duplicate()
	bh.bg_color = WOOD2
	var bp := bn.duplicate()
	bp.bg_color = GOLD2
	t.set_stylebox("normal", "Button", bn)
	t.set_stylebox("hover", "Button", bh)
	t.set_stylebox("pressed", "Button", bp)
	t.set_stylebox("hover_pressed", "Button", bp)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color",
			"font_hover_pressed_color"]:
		t.set_color(c, "Button", CREAM)

	var le := _sb(CREAM, GOLD2, 1, 2)
	t.set_stylebox("normal", "LineEdit", le)
	t.set_stylebox("focus", "LineEdit", _sb(CLEAR, GOLD, 1, 0))
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("caret_color", "LineEdit", INK)
	t.set_color("selection_color", "LineEdit", Color(GOLD, 0.6))
	t.set_constant("caret_width", "LineEdit", 1)
	t.set_constant("minimum_character_width", "LineEdit", 6)
	var ud := ".#. ### ... ### .#."
	t.set_icon("updown", "SpinBox", _icon(ud, GOLD))
	t.set_icon("up", "SpinBox", _icon(".#. ###", GOLD))
	t.set_icon("up_hover", "SpinBox", _icon(".#. ###", CREAM))
	t.set_icon("up_pressed", "SpinBox", _icon(".#. ###", CREAM))
	t.set_icon("up_disabled", "SpinBox", _icon(".#. ###", WOOD2))
	t.set_icon("down", "SpinBox", _icon("### .#.", GOLD))
	t.set_icon("down_hover", "SpinBox", _icon("### .#.", CREAM))
	t.set_icon("down_pressed", "SpinBox", _icon("### .#.", CREAM))
	t.set_icon("down_disabled", "SpinBox", _icon("### .#.", WOOD2))
	t.set_constant("buttons_width", "SpinBox", 7)
	t.set_constant("field_and_buttons_separation", "SpinBox", 1)

	t.set_stylebox("panel", "TooltipPanel", _sb(WOOD0, GOLD, 1, 2))
	t.set_color("font_color", "TooltipLabel", CREAM)
	return t
