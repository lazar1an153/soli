extends Control
## The first screen: one tile for each game.

const Modes = preload("res://scripts/modes.gd")
const Card = preload("res://scripts/card.gd")
const Pictures = preload("res://scripts/pictures.gd")
const UI = preload("res://scripts/ui.gd")

signal picked(mode: String)


class Tile extends BaseButton:
	var mode := ""
	var best := ""
	var _title := UI.title_font()
	var _plain := UI.font(500)

	func _init(mode_: String, best_: String) -> void:
		mode = mode_
		best = best_
		texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _draw() -> void:
		var r := Rect2(Vector2(0, -3.0 if is_hovered() else 0.0), size)
		var under := UI.box(UI.IVORY, 8)
		under.shadow_color = Color(0, 0, 0, .28)
		under.shadow_size = 12 if is_hovered() else 7
		under.shadow_offset = Vector2(0, 4)
		draw_style_box(under, r)
		var art := Rect2(r.position + Vector2(8, 8), Vector2(size.x - 16, size.y - 108))
		draw_style_box(UI.box(Color("23443a") if not is_hovered() else Color("2b5346"), 4), art)
		_art(art)
		var info: Dictionary = Modes.INFO[mode]
		var y := art.end.y
		_centre(_title, info.name, y + 33, UI.fit(_title, info.name, size.x - 26, 26), UI.INK)
		_centre(_plain, info.short, y + 57, UI.fit(_plain, info.short, size.x - 22, 16), UI.SOFT)
		if best != "":
			_centre(_plain, best, y + 83, UI.fit(_plain, best, size.x - 22, 15), UI.GREEN)
		if has_focus(true):
			draw_style_box(UI.box(Color.TRANSPARENT, 12, UI.BRASS, Vector2.ZERO, 4), r.grow(6))

	func _centre(f: Font, text: String, y: float, fs: int, color: Color) -> void:
		draw_string(f, Vector2((size.x - f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x) / 2, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)

	## A small card with its middle at `at`. No id draws the back.
	func _card(id: String, at: Vector2, w: float, ring := false) -> void:
		var m := w * .035
		var s := Vector2(w, (w - m * 2) / Pictures.ASPECT + m * 2)
		var r := Rect2(at - s / 2, s)
		var paper := UI.box(UI.IVORY, 3)
		paper.shadow_color = Color(0, 0, 0, .3)
		paper.shadow_size = 5
		draw_style_box(paper, r)
		Card.draw_photo(self, r.grow(-m), Card.BACK if id == "" else Pictures.texture(id))
		if ring:
			draw_style_box(UI.box(Color.TRANSPARENT, 6, UI.BRASS, Vector2.ZERO, 4), r.grow(4))

	func _gap(at: Vector2, w: float) -> void:
		var r := Rect2(at - Vector2(w, w * .77) / 2, Vector2(w, w * .77))
		var c := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
		for i in 4:
			draw_dashed_line(c[i], c[(i + 1) % 4], UI.BRASS, 2, 7)
		var fs := int(w * .5)
		draw_string(_title, at + Vector2(-_title.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x / 2, fs * .32), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UI.BRASS)

	func _number(at: Vector2, n: String, r: float) -> void:
		draw_circle(at, r + 1.5, UI.BRASS, true, -1, true)
		draw_circle(at, r, UI.GREEN, true, -1, true)
		var fs := int(r * 1.35)
		draw_string(_plain, at + Vector2(-_plain.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x / 2, fs * .35), n, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UI.IVORY)

	func _art(a: Rect2) -> void:
		var c := a.get_center()
		var u := minf(a.size.x / 1.84, a.size.y / 1.55)          # half the width of the drawing
		var four := [Vector2(-.45, -.36) * u, Vector2(.45, -.36) * u, Vector2(-.45, .36) * u, Vector2(.45, .36) * u]
		match mode:
			"pairs":
				_card("animals/lion", c + Vector2(-.22, -.24) * u, u * 1.2)
				_card("animals/lion", c + Vector2(.22, .24) * u, u * 1.2)
			"homes":
				_card("places/outback", c + Vector2(-.22, -.24) * u, u * 1.2)
				_card("animals/kangaroo", c + Vector2(.22, .24) * u, u * 1.2)
			"cars":
				_card("cars/holden_monaro_1", c + Vector2(-.22, -.24) * u, u * 1.2)
				_card("cars/holden_monaro_2", c + Vector2(.22, .24) * u, u * 1.2)
			"threes":
				for k in [-1, 0, 1]:
					_card("flowers/waratah", c + Vector2(.3, .3) * u * k, u * 1.05)
			"wander":
				for i in 4:
					_card(["", "places/lighthouse", "places/lavender", ""][i], c + four[i], u * .8)
				for k in [-1, 1]:
					var o: Vector2 = c + Vector2(-.45, 0) * u * k
					var tip: Vector2 = o + Vector2(0, .13) * u * k
					draw_circle(o, u * .2, UI.IVORY, true, -1, true)
					draw_line(o - Vector2(0, .12) * u * k, o + Vector2(0, .04) * u * k, UI.GREEN, u * .045, true)
					draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-.09, -.11 * k) * u, tip + Vector2(.09, -.11 * k) * u]), UI.GREEN)
			"hide":
				for i in 4:
					_card("landmarks/taj_mahal" if i == 1 else "", c + four[i], u * .8)
			"gone":
				for i in 3:
					_card(["animals/owl", "animals/tiger", "animals/penguin"][i], c + four[i if i < 2 else 3], u * .8)
				_gap(c + four[2], u * .8)
			"arrival":
				for i in 4:
					_card(["flowers/rose", "flowers/sunflower", "flowers/iris", "flowers/protea"][i], c + four[i], u * .8, i == 3)
			"trip":
				for i in 3:
					var at := c + Vector2(-.36 + .36 * i, -.38 + .38 * i) * u
					_card(["landmarks/eiffel", "landmarks/colosseum", "landmarks/opera_house"][i], at, u * .92)
					_number(at + Vector2(-.4, -.27) * u, str(i + 1), u * .105)
			"follow":
				for i in 4:
					_card(["animals/elephant", "animals/macaw", "animals/kingfisher", "animals/orca"][i], c + four[i], u * .8, i == 1)


var main: Node
var tiles: Array = []


func start() -> void:
	for mode in Modes.ORDER:
		var t := Tile.new(mode, main.best_line(mode))
		t.pressed.connect(func(): picked.emit(mode))
		add_child(t)
		tiles.append(t)
	resized.connect(_arrange)
	_arrange()


func _arrange() -> void:
	var gap := 18.0
	var head := clampf(size.y * .16, 84, 130)
	var tile := Vector2(minf((size.x - 64 - gap * 4) / 5, 300), minf((size.y - head - 30 - gap) / 2, 330))
	var left := (size.x - tile.x * 5 - gap * 4) / 2
	for i in tiles.size():
		tiles[i].size = tile
		tiles[i].position = Vector2(left + (i % 5) * (tile.x + gap), head + (i / 5) * (tile.y + gap))
	queue_redraw()


func _draw() -> void:
	if tiles.is_empty():
		return
	var top: float = tiles[0].position.y
	var x: float = tiles[0].position.x
	draw_string(UI.title_font(), Vector2(x, top - 48), "Soli Memory", HORIZONTAL_ALIGNMENT_LEFT, -1, 50, UI.IVORY)
	draw_string(UI.font(), Vector2(x + 2, top - 19), "Choose a game", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(UI.IVORY, .75))
