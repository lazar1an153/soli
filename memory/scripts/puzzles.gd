extends RefCounted
## Makes the rounds of the five games that aren't played with cards.
## No drawing here, so tests can check them.

const Pictures = preload("res://scripts/pictures.gd")
const Modes = preload("res://scripts/modes.gd")
const Deck = preload("res://scripts/deck.gd")


static func some(from: Array, n: int, rng: RandomNumberGenerator) -> Array:
	var a := from.duplicate()
	Deck.shuffle(a, rng)
	return a.slice(0, n)


## Round numbers start at 0. `swaps` are places on the table that trade cards.
static func hide(level: int, round_: int, set_name: String, rng: RandomNumberGenerator) -> Dictionary:
	var n: int = Modes.INFO.hide.sizes[level] + round_
	var ids := some(Pictures.ids(set_name), n, rng)
	var order := some(range(n), n, rng)
	var swaps: Array = []
	for k in [0, 0, 1, 2][level]:
		swaps.append([order[k * 2], order[k * 2 + 1]])
	return {"ids": ids, "swaps": swaps, "ask": some(ids, mini(3 + round_ / 3, n), rng)}


static func gone(level: int, round_: int, set_name: String, rng: RandomNumberGenerator) -> Dictionary:
	var n: int = Modes.INFO.gone.sizes[level] + round_
	var ids := some(Pictures.ids(set_name), n + 8, rng)
	var others := ids.slice(n)
	ids = ids.slice(0, n)
	var gone_: String = ids[rng.randi_range(0, n - 1)]
	return {"ids": ids, "gone": gone_, "choices": some([gone_] + others.slice(0, [2, 3, 5, 7][level]), 99, rng)}


## The whole game at once: the first `start` are known, then one joins each round.
static func arrival(level: int, set_name: String, rng: RandomNumberGenerator) -> Dictionary:
	var start: int = Modes.INFO.arrival.sizes[level]
	return {"start": start, "ids": some(Pictures.ids(set_name), start + Modes.INFO.arrival.rounds, rng)}


static func trip(level: int, round_: int, set_name: String, rng: RandomNumberGenerator) -> Dictionary:
	var n: int = Modes.INFO.trip.sizes[level] + round_
	var places := some(Pictures.ids(set_name), n + [0, 1, 2, 4][level], rng)
	var shown := places.duplicate()
	Deck.shuffle(shown, rng)
	return {"stops": places.slice(0, n), "shown": shown}
