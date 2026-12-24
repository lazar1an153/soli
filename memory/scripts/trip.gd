extends "res://scripts/round_game.gd"
## Road Trip: visit places one by one, then pick them out in the same order.

var cards: Array = []
var big: Control


func arrange() -> void:
	lay_out(cards, 1.0, 230)
	if is_instance_valid(big):
		var h := minf(size.y - TOP - 34, size.x * .7)
		big.size = Vector2(h * Card.shape(1.0, true), h)
		big.position = Vector2((size.x - big.size.x) / 2, TOP + 6)


func clear() -> void:
	for c in cards:
		c.queue_free()
	cards = []


func play_round():
	clear()
	var p := Puzzles.trip(config.level, round_, rng)
	for i in p.stops.size():
		big = Card.new(p.stops[i], true, true)
		big.disabled = true
		add_child(big)
		arrange()
		big.modulate.a = 0.0
		create_tween().tween_property(big, "modulate:a", 1.0, main.t(.3))
		main.sound("slide")
		var last: bool = i == p.stops.size() - 1
		await press("Stop %d of %d" % [i + 1, p.stops.size()], "I'm ready" if last else "Next stop")
		big.queue_free()
		big = null
	for id in p.shown:
		var c := Card.new(id, true, names())
		c.pressed.connect(func(): chosen.emit(c))
		add_child(c)
		cards.append(c)
	arrange()
	for i in p.stops.size():
		say("Where did you go first?" if i == 0 else "And then? Stop %d of %d" % [i + 1, p.stops.size()])
		var right: Control = cards.filter(func(c): return c.id == p.stops[i])[0]
		answer = right
		var pick: Control = await chosen
		while main.covered() or pick.badge != "":
			pick = await chosen
		answer = null
		if pick != right:
			pick.ring = UI.CORAL
			pick.shake(main.t(.3))
			lose_heart()
			# Show the whole route before moving on.
			for k in range(i, p.stops.size()):
				for c in cards:
					if c.id == p.stops[k]:
						c.badge = str(k + 1)
						c.queue_redraw()
			right.ring = UI.GREEN
			if lives > 0:
				await press("Stop %d was: %s" % [i + 1, Pictures.label(right.id)], "Try a new trip")
			else:
				await main.rest(self, 2.0)
			return false
		pick.badge = str(i + 1)
		pick.queue_redraw()
		pick.hop(main.t(.35))
		main.sound("note_%d" % mini(i, 11))
	await main.rest(self, .5)
	return true
