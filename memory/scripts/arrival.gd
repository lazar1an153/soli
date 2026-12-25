extends "res://scripts/round_game.gd"
## New Arrival: one more picture joins each round, and you point it out.

var puzzle: Dictionary


func setup() -> void:
	puzzle = Puzzles.arrival(config.level, config.set, rng)


func play_round():
	if round_ == 0 and lives == 3:
		deal(puzzle.ids.slice(0, puzzle.start))
		main.sound("slide")
		await press("Remember these %d" % puzzle.start, "I'm ready")
	var n: int = puzzle.start + round_ + (3 - lives)
	# Everything is face down while the cards are shuffled.
	turn_all(false)
	await main.rest(self, .5)
	if n >= puzzle.ids.size():
		puzzle.ids.append_array(Puzzles.some(Pictures.ids(config.set).filter(func(id): return not puzzle.ids.has(id)), 3, rng))
	deal(Puzzles.some(puzzle.ids.slice(0, n + 1), n + 1, rng), false)
	turn_all(true)
	say("Which one is new?")
	var right := card_of(puzzle.ids[n])
	var c: Control = await pick(right)
	for other in cards:
		other.disabled = true
	right.ring = UI.BRASS
	right.hop(main.t(.5))
	if c == right:
		return true
	c.ring = UI.RUST
	c.shake(main.t(.3))
	lose_chance()
	if lives > 0:
		await press("The new one was: %s" % Pictures.label(right.id), "Carry on")
	else:
		await main.rest(self, 1.8)
	return false
