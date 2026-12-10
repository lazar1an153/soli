extends Node2D

const CardArt = preload("res://scripts/card_art.gd")
## Lives inside a SubViewport that is never cleared, so every frame's card
## stays on screen and the bouncing cards leave trails behind them.

var stamps: Array = []  # [rect, card]
var back_style := 0


func _draw() -> void:
	for s in stamps:
		CardArt.draw_card(self, s[0], s[1], true, back_style)
	stamps.clear()
