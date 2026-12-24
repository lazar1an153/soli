extends "res://scripts/round_game.gd"
## Follow the Animals: they play a tune, you play it back.

var cards: Array = []
var tune: Array = []
var listening := false


func setup() -> void:
	var n: int = Modes.INFO.follow.sizes[config.level]
	for id in Puzzles.some(Pictures.ids("animals"), n, rng):
		var c := Card.new(id, true, names())
		c.pressed.connect(_on_card.bind(cards.size()))
		add_child(c)
		cards.append(c)
	arrange()
	for i in 2:
		tune.append(rng.randi_range(0, n - 1))


func arrange() -> void:
	lay_out(cards, 1.0, 230)


func _on_card(i: int) -> void:
	if listening and not main.covered():
		chosen.emit(i)


func light(i: int, seconds: float) -> void:
	main.sound("note_%d" % i)
	cards[i].ring = UI.YELLOW
	cards[i].hop(main.t(seconds))
	await main.rest(self, seconds)
	cards[i].ring = Color.TRANSPARENT


func play_round():
	if tune.size() < round_ + 3:
		var next := rng.randi_range(0, cards.size() - 1)
		while tune.size() >= 2 and next == tune[-1] and next == tune[-2]:
			next = rng.randi_range(0, cards.size() - 1)
		tune.append(next)
	say("Watch and listen")
	await main.rest(self, .9)
	var beat: float = [.75, .6, .5, .38][config.level]
	for i in tune:
		await light(i, beat)
		await main.rest(self, beat * .3)
	for k in tune.size():
		say("Your turn: %d of %d" % [k + 1, tune.size()])
		answer = cards[tune[k]]
		listening = true
		var i: int = await chosen
		listening = false
		if i != tune[k]:
			lose_heart()
			cards[i].shake(main.t(.3))
			say("It was the %s" % Pictures.label(cards[tune[k]].id).to_lower())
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
