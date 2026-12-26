extends "res://scripts/round_game.gd"
## Where Was It? The cards are turned face down, and you find the ones asked for.


func play_round():
	var p := Puzzles.hide(config.level, round_, config.set, rng)
	deal(p.ids)
	main.sound("slide")
	await press("Remember where each card lies", "Turn them over")
	turn_all(false)
	say("Turning them over")
	await main.rest(self, .7)
	for pair in p.swaps:
		say("Two cards change places")
		await _swap(pair[0], pair[1])
	var good := true
	for id in p.ask:
		var right := card_of(id)
		if right.up:
			continue                      # already given away by a wrong guess
		say("Where is it?  %s" % Pictures.label(id), "", id)
		var c: Control = await pick(right)
		while c.up:
			c = await pick(right)
		c.turn(true, main.t(.3))
		main.sound("flip")
		await main.rest(self, .35)
		if c == right:
			main.sound("note_%d" % rng.randi_range(4, 9))
		else:
			good = false
			lose_chance()
			c.ring = UI.RUST
			right.turn(true, main.t(.3))
			say("It was here:  %s" % Pictures.label(id), "", id)
		right.ring = UI.BRASS
		await main.rest(self, .7 if c == right else 2.2)
		right.ring = Color.TRANSPARENT
		c.ring = Color.TRANSPARENT
		if lives <= 0:
			return false
	turn_all(true)
	await main.rest(self, .5)
	return good


## Two face-down cards trade places, slowly enough to follow.
func _swap(a: int, b: int) -> void:
	var one: Control = cards[a]
	var two: Control = cards[b]
	cards[a] = two
	cards[b] = one
	main.sound("slide")
	for m in [[one, two.position], [two, one.position]]:
		m[0].z_index = 3
		create_tween().tween_property(m[0], "position", m[1], main.t(1.1)).set_trans(Tween.TRANS_SINE)
	await main.rest(self, 1.3)
	one.z_index = 0
	two.z_index = 0
	arrange()
