extends "res://scripts/round_game.gd"
## Grand Tour: visit places one by one, then pick them out in the same order.

var big: Control


func arrange() -> void:
	lay_out()
	if is_instance_valid(big):
		var h := minf(size.y - TOP - 34, size.x * .6)
		big.size = Vector2(h * Card.shape(true), h)
		big.position = Vector2((size.x - big.size.x) / 2, TOP + 6)


func play_round():
	deal([])
	var p := Puzzles.trip(config.level, round_, config.set, rng)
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
	deal(p.shown)
	for i in p.stops.size():
		say("Where did you go first?" if i == 0 else "And then? Stop %d of %d" % [i + 1, p.stops.size()])
		var right := card_of(p.stops[i])
		var c: Control = await pick(right)
		while c.badge != "":
			c = await pick(right)
		if c != right:
			c.ring = UI.RUST
			c.shake(main.t(.3))
			lose_chance()
			# Show the whole route before moving on.
			for k in range(i, p.stops.size()):
				number(card_of(p.stops[k]), k + 1)
			right.ring = UI.BRASS
			if lives > 0:
				await press("Stop %d was: %s" % [i + 1, Pictures.label(right.id)], "Try a new tour")
			else:
				await main.rest(self, 2.0)
			return false
		number(c, i + 1)
		c.hop(main.t(.35))
		main.sound("note_%d" % mini(i, 11))
	await main.rest(self, .5)
	return true


func number(c: Control, n: int) -> void:
	c.badge = str(n)
	c.queue_redraw()
