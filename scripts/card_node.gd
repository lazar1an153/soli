extends Node2D

const CardArt = preload("res://scripts/card_art.gd")
## One visible card. Position is its top-left corner.

var card := 0
var face_up := false:
	set(v):
		if v != face_up:
			face_up = v
			queue_redraw()
var size := Vector2(90, 126):
	set(v):
		if v != size:
			size = v
			queue_redraw()
var back_style := 0:
	set(v):
		if v != back_style:
			back_style = v
			queue_redraw()
var glow := Color(0, 0, 0, 0):
	set(v):
		if v != glow:
			glow = v
			queue_redraw()
var tween: Tween


func rect() -> Rect2:
	return Rect2(position, size)


func _draw() -> void:
	CardArt.draw_shadow(self, Rect2(Vector2.ZERO, size))
	CardArt.draw_card(self, Rect2(Vector2.ZERO, size), card, face_up, back_style, glow)
