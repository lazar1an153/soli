extends Control
## The first screen: one tile for each game.

const Modes = preload("res://scripts/modes.gd")
const Card = preload("res://scripts/card.gd")
const Pictures = preload("res://scripts/pictures.gd")
const BUSH = preload("res://assets/bush.png")
const UI = preload("res://scripts/ui.gd")

signal picked(mode: String)


class Tile extends BaseButton:
	const COLORS := {"pairs": "bfe3cf", "homes": "f6d79a", "cars": "b9d3ea", "threes": "f7c4b4", "wander": "d6c9f0",
		"hide": "a9d8a0", "gone": "9fb4dd", "arrival": "f9d0df", "trip": "a8dbe6", "follow": "ffe08f"}
	var mode := ""
	var best := ""
	var _bold := UI.font(900)
	var _plain := UI.font(700)

	func _init(mode_: String, best_: String) -> void:
		mode = mode_
		best = best_
		texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		clip_contents = false

	func _draw() -> void:
		var lift := -4.0 if is_hovered() else 0.0
		var r := Rect2(Vector2(0, lift), size)
		draw_style_box(UI.box(Color(0, 0, 0, .22), 20), Rect2(Vector2(0, 5), size))
		draw_style_box(UI.box(UI.CREAM, 20), r)
		var art := Rect2(r.position + Vector2(9, 9), Vector2(size.x - 18, size.y - 112))
		draw_style_box(UI.box(Color(COLORS[mode]), 14), art)
		_art(art)
		var info: Dictionary = Modes.INFO[mode]
		var y := art.end.y
		var fs := UI.fit(_bold, info.name, size.x - 30, 23)
		_centre(_bold, info.name, y + 30, fs, UI.INK)
		_centre(_plain, info.short, y + 55, UI.fit(_plain, info.short, size.x - 24, 15), UI.SOFT)
		_centre(_plain, best, y + 82, UI.fit(_plain, best, size.x - 24, 14), UI.GREEN)
		if has_focus(true):
			draw_style_box(UI.box(Color.TRANSPARENT, 24, UI.YELLOW, Vector2.ZERO, 5), r.grow(5))

	func _centre(f: Font, text: String, y: float, fs: int, color: Color) -> void:
		draw_string(f, Vector2((size.x - f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x) / 2, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)

	## A tilted card. `at` is its middle, `w` its width. No id draws the back.
	func _card(id: String, at: Vector2, w: float, tilt: float, aspect := 1.0, ring := Color.TRANSPARENT) -> void:
		var s := Vector2(w, w / aspect)
		draw_set_transform(at, deg_to_rad(tilt))
		var r := Rect2(-s / 2, s)
		draw_style_box(UI.box(Color(0, 0, 0, .18), 8), Rect2(r.position + Vector2(0, 4), s))
		draw_style_box(UI.box(UI.CREAM, 8), r)
		if id == "":
			draw_style_box(UI.box(UI.CORAL, 5), r.grow(-w * .06))
			draw_texture_rect(Card.EMBLEM, r.grow(-w * .2), false)
		else:
			Card._draw_face(self, r.grow(-w * .06), id, false)
		if ring.a > 0:
			draw_style_box(UI.box(Color.TRANSPARENT, 10, ring, Vector2.ZERO, 5), r.grow(3))
		draw_set_transform(Vector2.ZERO)

	func _picture(id: String, at: Vector2, w: float) -> void:
		draw_texture_rect(Pictures.texture(id), Rect2(at - Vector2(w, w) / 2, Vector2(w, w)), false)

	func _art(a: Rect2) -> void:
		var c := a.get_center()
		var u := minf(a.size.x / 1.95, a.size.y / 1.35)
		match mode:
			"pairs":
				_card("pictures/koala", c + Vector2(-.38, .02) * u, u * .72, -7)
				_card("pictures/koala", c + Vector2(.38, .02) * u, u * .72, 7)
			"homes":
				_card("scenes/desert", c + Vector2(.34, -.03) * u, u * .84, 6)
				_card("pictures/camel", c + Vector2(-.4, .08) * u, u * .66, -7)
			"cars":
				_card("cars/holden_monaro_1", c + Vector2(-.3, -.2) * u, u * .92, -5, 1.333)
				_card("cars/holden_monaro_2", c + Vector2(.3, .22) * u, u * .92, 4, 1.333)
			"threes":
				_card("pictures/parrot", c + Vector2(-.55, .07) * u, u * .6, -12)
				_card("pictures/parrot", c + Vector2(.55, .07) * u, u * .6, 12)
				_card("pictures/parrot", c + Vector2(0, -.04) * u, u * .64, 0)
			"wander":
				_card("", c + Vector2(-.52, .12) * u, u * .58, -5)
				_card("pictures/fox", c + Vector2(.52, .12) * u, u * .58, 5)
				for k in [-1, 1]:
					var from := -PI * .78 if k == 1 else PI * .22
					var o := c + Vector2(0, .08) * u
					draw_arc(o, u * .5 * (1 if k == 1 else .92), from, from + PI * .52, 24, Color("7a5cc0"), 6, true)
					var tip: Vector2 = o + Vector2.from_angle(from + PI * .56) * u * .5 * (1 if k == 1 else .92)
					var d := Vector2.from_angle(from + PI * 1.06)
					draw_colored_polygon(PackedVector2Array([tip + d * 12, tip + d.orthogonal() * 11 - d * 6, tip - d.orthogonal() * 11 - d * 6]), Color("7a5cc0"))
			"hide":
				_picture("pictures/fox", c + Vector2(.2, -.2) * u, u * .56)
				draw_texture_rect(BUSH, Rect2(c + Vector2(-.62, -.16) * u, Vector2(1.0, .74) * u), false)
			"gone":
				_picture("pictures/owl", c + Vector2(-.62, .06) * u, u * .54)
				_picture("pictures/penguin", c + Vector2(.62, .06) * u, u * .54)
				for k in 12:
					draw_arc(c + Vector2(0, .06) * u, u * .27, TAU * k / 12, TAU * (k + .55) / 12, 6, UI.NIGHT, 4, true)
				var fs := int(u * .36)
				draw_string(_bold, c + Vector2(-.09, .19) * u, "?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UI.NIGHT)
			"arrival":
				_card("pictures/duck", c + Vector2(-.45, -.2) * u, u * .46, -4)
				_card("pictures/tiger", c + Vector2(.12, -.27) * u, u * .46, 3)
				_card("pictures/snail", c + Vector2(-.33, .34) * u, u * .46, 3)
				_card("pictures/panda", c + Vector2(.4, .24) * u, u * .58, 7, 1.0, UI.YELLOW)
			"trip":
				_card("scenes/farm", c + Vector2(-.55, -.12) * u, u * .58, -9)
				_card("scenes/mountains", c + Vector2(0, .06) * u, u * .58, 2)
				_card("scenes/lighthouse", c + Vector2(.55, -.1) * u, u * .58, 9)
			"follow":
				for k in 3:
					_picture(["pictures/frog", "pictures/lion", "pictures/pig"][k], c + Vector2(-.6 + .6 * k, .16) * u, u * .5)
					var n := c + Vector2(-.6 + .6 * k, [-.3, -.42, -.24][k]) * u
					draw_circle(n, u * .065, UI.INK, true, -1, true)
					draw_line(n + Vector2(u * .055, 0), n + Vector2(u * .055, -u * .22), UI.INK, 4, true)
					draw_line(n + Vector2(u * .055, -u * .22), n + Vector2(u * .15, -u * .16), UI.INK, 5, true)


var main: Node
var tiles: Array = []


func start() -> void:
	for mode in Modes.ORDER:
		var t := Tile.new(mode, main.best_line(mode))
		t.pressed.connect(func(): picked.emit(mode))
		t.tooltip_text = ""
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
	draw_string(UI.font(900), Vector2(x, top - 48), "Soli Memory", HORIZONTAL_ALIGNMENT_LEFT, -1, 42, UI.CREAM)
	draw_string(UI.font(700), Vector2(x + 2, top - 20), "Pick a game", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(UI.CREAM, .8))
