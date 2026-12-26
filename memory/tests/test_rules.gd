extends SceneTree
## godot --headless --path memory -s res://tests/test_rules.gd

const Deck = preload("res://scripts/deck.gd")
const Puzzles = preload("res://scripts/puzzles.gd")
const Pictures = preload("res://scripts/pictures.gd")
const Modes = preload("res://scripts/modes.gd")
const Records = preload("res://scripts/records.gd")

var fails := 0


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		print("FAIL  ", what)


func unique(a: Array) -> bool:
	var seen := {}
	for x in a:
		seen[x] = true
	return seen.size() == a.size()


func _init() -> void:
	pictures()
	cards()
	rules()
	rounds()
	records()
	print("rule tests: %d failed" % fails)
	quit(1 if fails else 0)


func pictures() -> void:
	for s in Pictures.SETS:
		var ids := Pictures.ids(s)
		check(unique(ids), s + " has no repeats")
		check(ids.size() >= 24, s + " has enough pictures")
		check(unique(ids.map(Pictures.label)), s + " names are unique")
		for id in ids:
			check(Pictures.texture(id) != null and Pictures.label(id) != "", "picture " + id)
	for k in Pictures.CARS:
		check(ResourceLoader.exists("res://assets/cars/%s_2.jpg" % k), "second photo of " + k)
	for h in Pictures.HOMES:
		check(Pictures.ANIMALS.has(h[0]) and Pictures.PLACES.has(h[1]), "home of " + h[0])
	check(unique(Pictures.HOMES.map(func(h): return h[1])), "one animal per home")
	for mode in Modes.ORDER:
		for s in Modes.INFO[mode].sets:
			check(Pictures.SETS.has(s) and Modes.set_for(mode, s) == s, "%s can use %s" % [mode, s])
	check(Modes.set_for("pairs", "food") == "animals" and Modes.set_for("trip", "animals") == "landmarks", "sets a game doesn't have are replaced")


## Every card game, set and level: right number of cards, solvable, fits a small window.
func cards() -> void:
	for mode in Modes.CARD_GAMES:
		var sets: Array = Modes.INFO[mode].sets if Modes.INFO[mode].sets.size() else ["animals"]
		for s in sets:
			for level in 4:
				var d := Deck.new()
				d.deal(mode, s, level, 1, 77)
				var n := d.cards.size()
				check(n == Modes.INFO[mode].sizes[level], "%s %s %d has %d cards" % [mode, s, level, n])
				var groups := {}
				for c in d.cards:
					groups[c.group] = groups.get(c.group, []) + [c.id]
				check(groups.values().all(func(g): return g.size() == d.need), "%s: whole groups" % mode)
				if mode in ["homes", "cars"]:
					check(unique(d.cards.map(func(c): return c.id)), "%s: every card differs" % mode)
				else:
					check(unique(groups.values().map(func(g): return g[0])), "%s: groups differ" % mode)
				for g in groups:
					for i in n:
						if d.cards[i].group == g:
							d.pick(i)
				check(d.won() and d.turns == n / d.need, "%s %d can be won in %d turns" % [mode, level, n / d.need])
				var space := Rect2(0, 0, 900, 540)
				var grid := Deck.layout(n, space.size, 1.11, 12)
				check(grid.size.x >= 70, "%s %d cards are big enough: %s" % [mode, level, grid.size])
				for i in n:
					check(space.grow(.5).encloses(Rect2(Deck.place(i, n, grid, space, 12), grid.size)), "card %d of %d is on the table" % [i, n])


func rules() -> void:
	var d := Deck.new()
	d.deal("pairs", "animals", 0, 2, 5)
	var a := 0
	var twin: int = range(1, 12).filter(func(i): return d.cards[i].group == d.cards[0].group)[0]
	var other: int = range(1, 12).filter(func(i): return i != twin)[0]
	check(d.pick(a) == Deck.TURNED and d.pick(a) == Deck.IGNORED, "the same card can't be picked twice")
	check(d.pick(other) == Deck.MISS and d.pick(twin) == Deck.IGNORED, "nothing turns while a miss is showing")
	check(d.end_miss() == [] and d.player == 1, "a miss passes the turn and moves nothing in Pairs")
	d.pick(a)
	check(d.pick(twin) == Deck.MATCH and d.player == 1 and d.scores == [0, 1], "a match scores and keeps the turn")
	check(d.pick(a) == Deck.IGNORED and d.matches_left() == 5 and d.turns == 2, "matched cards are finished")

	d.deal("threes", "animals", 0, 1, 5)
	var three := range(12).filter(func(i): return d.cards[i].group == d.cards[0].group)
	check(d.pick(three[0]) == Deck.TURNED and d.pick(three[1]) == Deck.TURNED and d.pick(three[2]) == Deck.MATCH, "three of a kind")

	for level in 4:
		d.deal("wander", "animals", level, 1, 9)
		var moved := 0
		for k in 6:
			var before := d.cards.map(func(c): return c.id)
			var first: int = range(d.cards.size()).filter(func(i): return not d.cards[i].done)[0]
			d.pick(first)
			d.pick(range(d.cards.size()).filter(func(i): return d.cards[i].group != d.cards[first].group)[0])
			var swaps := d.end_miss()
			moved += swaps.size()
			var flat: Array = []
			for s in swaps:
				flat += s
				check(d.cards[s[0]].id == before[s[1]] and d.cards[s[1]].id == before[s[0]], "swapped cards trade places")
			check(unique(flat), "a card moves once at a time")
		check(moved == [3, 6, 12, 18][level], "wander level %d moved %d" % [level, moved])


func rounds() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for level in 4:
		for r in Modes.INFO.hide.rounds:
			for s in Modes.INFO.hide.sets:
				var h := Puzzles.hide(level, r, s, rng)
				check(unique(h.ids) and h.ids.size() == Modes.INFO.hide.sizes[level] + r, "hide: enough %s" % s)
				check(unique(h.ask) and h.ask.all(func(id): return h.ids.has(id)), "hide: asks about cards on the table")
				var moved: Array = []
				for pair in h.swaps:
					moved += pair
				check(unique(moved) and moved.all(func(i): return i < h.ids.size()), "hide: a card moves once")
		for r in Modes.INFO.gone.rounds:
			for s in Modes.INFO.gone.sets:
				var g := Puzzles.gone(level, r, s, rng)
				check(g.ids.has(g.gone) and unique(g.choices), "gone: the missing card was there")
				check(g.choices.size() == [3, 4, 6, 8][level], "gone: enough %s to choose from" % s)
				check(g.choices.filter(func(c): return g.ids.has(c)) == [g.gone], "gone: only one answer is right")
		for r in Modes.INFO.trip.rounds:
			for s in Modes.INFO.trip.sets:
				var t := Puzzles.trip(level, r, s, rng)
				check(unique(t.stops) and unique(t.shown) and t.stops.all(func(x): return t.shown.has(x)), "trip: every stop can be picked")
		for s in Pictures.SETS:
			var a := Puzzles.arrival(level, s, rng)
			check(unique(a.ids) and a.ids.size() == a.start + Modes.INFO.arrival.rounds, "arrival: enough %s" % s)


func records() -> void:
	var r := Records.new()
	r.path = "user://test_records.cfg"
	check(r.cards_won("pairs", 0, 12, 60.0).size() == 2, "a first game sets both records")
	check(r.cards_won("pairs", 0, 12, 60.0).is_empty(), "equalling a record doesn't break it")
	check(r.cards_won("pairs", 0, 14, 50.0).size() == 1 and r.best("pairs", 0).turns == 12, "each record stands alone")
	check(r.rounds_done("trip", 1, 3).size() == 1 and r.rounds_done("trip", 1, 2).is_empty(), "round records")
	var again := Records.new()
	again.path = r.path
	again.load_file()
	check(again.best("pairs", 0).seconds == 50.0, "records survive a restart")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(r.path))
