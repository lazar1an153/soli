extends "res://scripts/round_game.gd"
## In Sequence: the cards light up one after another, and you repeat it.

var tune: Array = []


func setup() -> void:
	deal(Puzzles.some(Pictures.ids(config.set), Modes.INFO.follow.sizes[config.level], rng))
	for i in 2:
		tune.append(rng.randi_range(0, cards.size() - 1))


func light(i: int, seconds: float) -> void:
	main.sound("note_%d" % i)
	cards[i].ring = UI.BRASS
	cards[i].hop(main.t(seconds))
	await main.rest(self, seconds)
	cards[i].ring = Color.TRANSPARENT


func play_round():
	if tune.size() < round_ + 3:
		var next := rng.randi_range(0, cards.size() - 1)
		while tune.size() >= 2 and next == tune[-1] and next == tune[-2]:
			next = rng.randi_range(0, cards.size() - 1)
		tune.append(next)
	say("Watch the sequence")
	await main.rest(self, .9)
	var beat: float = [.75, .6, .5, .38][config.level]
	for i in tune:
		await light(i, beat)
		await main.rest(self, beat * .3)
	for k in tune.size():
		say("Your turn: %d of %d" % [k + 1, tune.size()])
		var c: Control = await pick(cards[tune[k]])
		var i := cards.find(c)
		if i != tune[k]:
			lose_chance()
			c.shake(main.t(.3))
			say("It was: %s" % Pictures.label(cards[tune[k]].id))
			await main.rest(self, .5)
			await light(tune[k], 1.0)
			await main.rest(self, .8)
			return false
		if k < tune.size() - 1:
			light(i, .3)
			await main.rest(self, .06)
		else:
			await light(i, .5)
	return true
