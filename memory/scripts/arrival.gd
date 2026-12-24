extends "res://scripts/round_game.gd"
## New Arrival: one more picture joins each round, and you point it out.

var puzzle: Dictionary
var cards: Array = []


func setup() -> void:
	puzzle = Puzzles.arrival(config.level, config.set, rng)


func arrange() -> void:
	lay_out(cards, Pictures.aspect(config.set), 230 if config.set == "cars" else 190)


func deal(n: int) -> void:
	for c in cards:
		c.queue_free()
	cards = []
	for id in Puzzles.some(puzzle.ids.slice(0, n), n, rng):
		var c := Card.new(id, true, names())
		c.pressed.connect(func(): chosen.emit(c))
		add_child(c)
		cards.append(c)
	arrange()
	main.sound("slide")


func play_round():
	if round_ == 0 and lives == 3:
		deal(puzzle.start)
		await press("Remember these %d" % puzzle.start, "I'm ready")
	var n: int = puzzle.start + round_ + (3 - lives)
	# Turn everything over while the cards are shuffled.
	for c in cards:
		c.turn(false, main.t(.25))
	main.sound("flip")
	await main.rest(self, .5)
	if n >= puzzle.ids.size():
		puzzle.ids.append_array(Puzzles.some(Pictures.ids(config.set).filter(func(id): return not puzzle.ids.has(id)), 3, rng))
	deal(n + 1)
	var newcomer: String = puzzle.ids[n]
	for c in cards:
		c.up = false
		c.turn(true, main.t(.3))
		if c.id == newcomer:
			answer = c
	say("Which one is new?")
	var pick: Control = await chosen
	while main.covered():
		pick = await chosen
	var right: Control = answer
	answer = null
	for c in cards:
		c.disabled = true
	right.ring = UI.GREEN
	right.hop(main.t(.5))
	if pick == right:
		return true
	pick.ring = UI.CORAL
	pick.shake(main.t(.3))
	lose_heart()
	if lives > 0:
		await press("The newcomer was: %s" % Pictures.label(newcomer).to_lower() if config.set != "cars" and config.set != "places" else "The newcomer was: %s" % Pictures.label(newcomer), "Carry on")
	else:
		await main.rest(self, 1.8)
	return false
