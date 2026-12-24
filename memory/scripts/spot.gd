extends BaseButton
## An animal at one of the 15 standing places, and the bush it can hide behind.

const Pictures = preload("res://scripts/pictures.gd")
const UI = preload("res://scripts/ui.gd")
const BUSH = preload("res://assets/bush.png")

var id := ""
var spot := 0
var cover := 0.0:                # 0 in the open, 1 behind the bush
	set(v):
		cover = v
		queue_redraw()
var there := 1.0:                 # shrinks away to 0
	set(v):
		there = v
		queue_redraw()
var glow := Color.TRANSPARENT:
	set(v):
		glow = v
		queue_redraw()
var named := true
var _font := UI.font(800)


func _init() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


func _draw() -> void:
	var w := size.x
	var over := 1.05 if is_hovered() and not disabled else 1.0
	if there > 0.0 and cover < 1.0:
		var e := w * .74 * there * (1.0 - cover * .35)
		draw_set_transform(Vector2(w / 2, size.y * .95), 0, Vector2(1, .22))
		draw_circle(Vector2.ZERO, e * .42, Color(0, 0, 0, .22), true, -1, true)
		draw_set_transform(Vector2.ZERO)
		var at := Rect2(Vector2((w - e) / 2, size.y * .97 - e + cover * w * .1), Vector2(e, e))
		if glow.a > 0.0:
			draw_circle(at.get_center(), e * .62, Color(glow, .45), true, -1, true)
			draw_arc(at.get_center(), e * .62, 0, TAU, 48, glow, 5, true)
		draw_texture_rect(Pictures.texture(id), at, false)
		if named and cover == 0.0 and there == 1.0:
			var text := Pictures.label(id)
			var fs := int(w * .125)
			var tw := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var tag := Rect2(w / 2 - tw / 2 - 9, size.y * .99, tw + 18, fs * 1.3)
			draw_style_box(UI.box(Color(UI.CREAM, .9), 9), tag)
			draw_string(_font, Vector2(w / 2 - tw / 2, tag.position.y + fs * .98), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UI.INK)
	if cover > 0.0:
		var bw := w * cover * over
		var bh := bw * .74
		draw_texture_rect(BUSH, Rect2(Vector2((w - bw) / 2, size.y - bh * .96), Vector2(bw, bh)), false)
	if has_focus(true):
		draw_style_box(UI.box(Color.TRANSPARENT, 16, UI.YELLOW, Vector2.ZERO, 5), Rect2(Vector2.ZERO, size))
