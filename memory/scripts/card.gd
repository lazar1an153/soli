extends BaseButton
## One card: a picture on one side, the pattern on the other.

const Pictures = preload("res://scripts/pictures.gd")
const UI = preload("res://scripts/ui.gd")
const BACK = preload("res://assets/back.png")
const CAPTION := 0.2                  # height of the name strip, as part of the picture

var id := ""
var up := false
var caption := true
var badge := ""                       # a small numbered disc in the corner
var ring := Color.TRANSPARENT:        # a coloured outline
	set(v):
		ring = v
		queue_redraw()
var dim := 0.0:                       # fades a card that is finished with
	set(v):
		dim = v
		queue_redraw()
var _lift := 0.0:
	set(v):
		_lift = v
		queue_redraw()
var _flip: Tween
var _hover: Tween
static var _font: Font
static var _title: Font


func _init(id_ := "", up_ := false, caption_ := true) -> void:
	id = id_
	up = up_
	caption = caption_
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if _font == null:
		_font = UI.font(600)
	mouse_entered.connect(_raise.bind(1.0))
	mouse_exited.connect(_raise.bind(0.0))
	resized.connect(func(): pivot_offset = size / 2)


## Width compared to height for a whole card.
static func shape(with_caption: bool) -> float:
	return Pictures.ASPECT / (1.0 + (CAPTION if with_caption else 0.0))


func set_id(id_: String) -> void:
	id = id_
	queue_redraw()


func turn(to: bool, seconds: float) -> void:
	if up == to and not (_flip and _flip.is_running()):
		return
	if _flip:
		_flip.kill()
	if seconds <= 0.0:
		up = to
		scale.x = 1.0
		queue_redraw()
		return
	_flip = create_tween()
	_flip.tween_property(self, "scale:x", 0.02, seconds / 2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_flip.tween_callback(func():
		up = to
		queue_redraw())
	_flip.tween_property(self, "scale:x", 1.0, seconds / 2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func hop(seconds: float) -> void:
	if seconds <= 0.0:
		return
	z_index = 2
	var t := create_tween()
	t.tween_property(self, "scale", Vector2(1.12, 1.12), seconds * .4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "scale", Vector2.ONE, seconds * .6)
	t.tween_callback(func(): z_index = 0)


func shake(seconds: float) -> void:
	if seconds <= 0.0:
		return
	var t := create_tween()
	for a in [3.0, -3.0, 2.0, 0.0]:
		t.tween_property(self, "rotation_degrees", a, seconds / 4)


## Drops back onto the table, even with the mouse still over it.
func settle() -> void:
	_raise(0.0)


func _raise(to: float) -> void:
	if disabled:
		to = 0.0
	if _hover:
		_hover.kill()
	_hover = create_tween()
	_hover.tween_property(self, "_lift", to, .1)


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var radius := int(size.x * .035)
	r.position.y -= _lift * size.y * .02
	var under := UI.box(Color(0, 0, 0, .25), radius)
	under.shadow_color = Color(0, 0, 0, .13)
	under.shadow_size = int(3 + 6 * _lift)
	draw_style_box(under, Rect2(Vector2(0, size.x * .012), size))
	draw_style_box(UI.box(UI.IVORY, radius), r)
	var m := size.x * .035
	var inner := r.grow(-m)
	if up:
		draw_face(self, inner, id, caption)
	else:
		draw_photo(self, inner, BACK)
		draw_rect(inner.grow(-m * .7), UI.BRASS, false, maxf(1.0, size.x * .006))
	if dim > 0.0:
		draw_style_box(UI.box(Color(UI.SHADE, dim), radius), r)
	if ring.a > 0.0:
		draw_style_box(UI.box(Color.TRANSPARENT, radius + 4, ring, Vector2.ZERO, maxi(4, int(size.x * .025))), r.grow(size.x * .015))
	elif has_focus(true):
		draw_style_box(UI.box(Color.TRANSPARENT, radius + 4, UI.BRASS, Vector2.ZERO, 5), r.grow(5))
	if badge != "":
		var c := r.position + Vector2(size.x * .13, size.x * .13)
		var k := size.x * .15
		draw_circle(c, k + 2, UI.BRASS, true, -1, true)
		draw_circle(c, k, UI.GREEN, true, -1, true)
		var fs := int(k * 1.25)
		var w := _font.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(_font, c + Vector2(-w / 2, fs * .36), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)


## The picture side, on any canvas. Used for the small cards on the home screen too.
static func draw_face(on: CanvasItem, area: Rect2, id_: String, caption_: bool) -> void:
	var strip := area.size.y - (area.size.y / (1.0 + CAPTION)) if caption_ else 0.0
	draw_photo(on, Rect2(area.position, Vector2(area.size.x, area.size.y - strip)), Pictures.texture(id_))
	if caption_:
		if _title == null:
			_font = UI.font(600)
			_title = UI.title_font()
		var large := area.size.x > 400          # one card on its own gets a heading
		var f := _title if large else _font
		var text := Pictures.label(id_)
		var fs := UI.fit(f, text, area.size.x * .98, mini(int(strip * .86), 46 if large else 23))
		var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		on.draw_string(f, Vector2(area.get_center().x - w / 2, area.end.y - strip / 2 + fs * .36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UI.INK)


## Covers the area, cutting off whatever doesn't fit.
static func draw_photo(on: CanvasItem, area: Rect2, tex: Texture2D) -> void:
	var ts := tex.get_size()
	var part := area.size * minf(ts.x / area.size.x, ts.y / area.size.y)
	on.draw_texture_rect_region(tex, area, Rect2((ts - part) / 2, part))
