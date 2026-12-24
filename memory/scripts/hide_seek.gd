extends "res://scripts/landscape_game.gd"
## Hide and Seek: the animals duck behind bushes, and you find them.


func _cover(s: Spot, to: float, seconds := .4) -> void:
	create_tween().tween_property(s, "cover", to, main.t(seconds)).set_trans(Tween.TRANS_BACK if to == 1.0 else Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func play_round():
	var p := Puzzles.hide(config.level, round_, rng)
	gather(p.animals, p.spots, true)
	main.sound("slide")
	await press("Remember where everyone is", "Hide!")
	for s in spots:
		_cover(s, 1.0)
	main.sound("pop")
	say("Hiding...")
	await main.rest(self, .7)
	for pair in p.swaps:
		say("Keep watching...")
		var a: Spot = spots[pair[0]]
		var b: Spot = spots[pair[1]]
		var t := a.spot
		a.spot = b.spot
		b.spot = t
		main.sound("slide")
		for s: Spot in [a, b]:
			var from := s.position
			var big := s.size
			_stand(s)
			var to := s.position
			var grown := s.size
			s.position = from
			s.size = big
			s.z_index = 5
			var move := create_tween().set_parallel()
			move.tween_property(s, "position", to, main.t(1.1)).set_trans(Tween.TRANS_SINE)
			move.tween_property(s, "size", grown, main.t(1.1))
		await main.rest(self, 1.25)
		arrange()
	var good := true
	for k in p.ask:
		var right: Spot = spots[k]
		if right.cover < 1.0:
			continue                      # already given away by a wrong guess
		say("Where is the %s?" % Pictures.label(right.id).to_lower(), "", right.id)
		answer = right
		var pick: Spot = await chosen
		while main.covered() or pick.cover < 1.0:
			pick = await chosen
		answer = null
		_cover(pick, 0.0, .3)
		main.sound("pop")
		await main.rest(self, .35)
		if pick == right:
			right.glow = Color("9be27a")
			main.sound("note_%d" % rng.randi_range(4, 9))
			await main.rest(self, .7)
			right.glow = Color.TRANSPARENT
			continue
		good = false
		lose_heart()
		_cover(right, 0.0, .3)
		right.glow = Color("9be27a")
		say("That's the %s. The %s was here." % [Pictures.label(pick.id).to_lower(), Pictures.label(right.id).to_lower()], "", right.id)
		await main.rest(self, 2.2)
		right.glow = Color.TRANSPARENT
		if lives <= 0:
			return false
	for s in spots:
		_cover(s, 0.0, .3)
	await main.rest(self, .5)
	return good
