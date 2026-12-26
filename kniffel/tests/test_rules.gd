extends SceneTree
## godot --headless --path kniffel -s res://tests/test_rules.gd

const Rules = preload("res://scripts/rules.gd")
const Column = preload("res://scripts/column.gd")
const Solver = preload("res://scripts/solver.gd")

var fails := 0


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		print("FAIL  ", what)


func _init() -> void:
	boxes()
	columns()
	odds()
	opponents()
	print("rules: %d failed" % fails)
	quit(1 if fails else 0)


func boxes() -> void:
	for t in [
		[Rules.THREES, [3, 3, 1, 3, 6], 9], [Rules.ONES, [2, 3, 4, 5, 6], 0],
		[Rules.PAIR, [5, 5, 2, 2, 6], 10], [Rules.PAIR, [1, 2, 3, 4, 6], 0], [Rules.PAIR, [4, 4, 4, 4, 1], 8],
		[Rules.PAIRS, [5, 5, 2, 2, 6], 14], [Rules.PAIRS, [3, 3, 3, 1, 1], 8], [Rules.PAIRS, [4, 4, 4, 4, 1], 0], [Rules.PAIRS, [2, 2, 3, 4, 5], 0],
		[Rules.THREE, [4, 4, 4, 1, 6], 19], [Rules.THREE, [4, 4, 1, 1, 6], 0],
		[Rules.FOUR, [2, 2, 2, 2, 6], 14], [Rules.FOUR, [2, 2, 2, 6, 6], 0],
		[Rules.HOUSE, [2, 2, 2, 6, 6], 25], [Rules.HOUSE, [2, 2, 2, 2, 6], 0], [Rules.HOUSE, [3, 3, 3, 3, 3], 0],
		[Rules.SMALL, [1, 2, 3, 4, 6], 30], [Rules.SMALL, [3, 4, 4, 5, 6], 30], [Rules.SMALL, [1, 2, 3, 5, 6], 0], [Rules.SMALL, [6, 5, 4, 3, 2], 30],
		[Rules.LARGE, [6, 5, 4, 3, 2], 40], [Rules.LARGE, [1, 2, 3, 4, 6], 0],
		[Rules.FIVE, [6, 6, 6, 6, 6], 50], [Rules.FIVE, [6, 6, 6, 6, 5], 0], [Rules.CHANCE, [1, 3, 4, 6, 6], 20],
	]:
		check(Rules.points(t[0], t[1]) == t[2], "%s of %s is %d" % [Rules.GERMAN[t[0]], t[1], t[2]])
	check(Rules.points(Rules.PAIR, [5, 5, 2, 2, 6], true) == 20 and Rules.points(Rules.PAIRS, [5, 5, 2, 2, 6], true) == 20, "the house rule counts all dice for pairs")
	for t in [[Rules.THREE, [4, 4, 4, 1, 6], 12], [Rules.THREE, [5, 5, 5, 5, 6], 15], [Rules.THREE, [4, 4, 1, 1, 6], 0],
		[Rules.FOUR, [6, 2, 2, 2, 2], 8], [Rules.FOUR, [3, 3, 3, 3, 3], 12], [Rules.FOUR, [2, 2, 2, 6, 6], 0], [Rules.CHANCE, [4, 4, 4, 1, 6], 19]]:
		check(Rules.points(t[0], t[1], false, true) == t[2], "with only matching dice, %s of %s is %d" % [Rules.GERMAN[t[0]], t[1], t[2]])
	for house in 4:
		for cat in Rules.COUNT:
			var most := 0
			for a in 7776:
				most = maxi(most, Rules.points(cat, [a % 6 + 1, a / 6 % 6 + 1, a / 36 % 6 + 1, a / 216 % 6 + 1, a / 1296 + 1], house & 1, house & 2))
			check(most == Rules.most_points(cat, house & 1, house & 2), "the most for %s is %d, house rules %d" % [Rules.GERMAN[cat], most, house])


func columns() -> void:
	var c := Column.new()
	for n in 6:
		c.write(n, [n + 1, n + 1, n + 1, n % 6 + 1 if n == 5 else 6 if n < 5 else 1, 1 if n else 2])
	check(c.upper() >= 63 and c.bonus() == 35, "63 points above earn 35")
	c = Column.new()
	for n in 6:
		c.boxes[n] = 3 * (n + 1)
	c.boxes[0] = 2
	check(c.upper() == 62 and c.bonus() == 0, "62 points don't")
	c = Column.new()
	check(not c.joker([4, 4, 4, 4, 4]), "the first 5 Gleiche is no joker")
	c.write(Rules.FIVE, [4, 4, 4, 4, 4])
	check(c.joker([2, 2, 2, 2, 2]) and c.write(Rules.LARGE, [2, 2, 2, 2, 2]) == 40 and c.total() == 140, "a further one fits any box and earns 50")
	c.wild = false
	check(c.worth(Rules.SMALL, [2, 2, 2, 2, 2]) == 0, "unless that rule is off")
	var before := c.total()
	c.write(Rules.TWOS, [2, 2, 2, 2, 2])
	check(c.total() == before + 10 and c.extras == 1, "and then a further one earns only its box")
	c.wild = true
	c.matching = true
	check(c.worth(Rules.THREE, [2, 2, 2, 2, 2]) == 18, "a joker earns the most the house rules allow")
	c = Column.new()
	c.write(Rules.FIVE, [4, 4, 4, 4, 1])
	check(not c.joker([2, 2, 2, 2, 2]), "a crossed out 5 Gleiche earns nothing more")
	check(Column.from_data(c.to_data()).boxes == c.boxes, "columns can be saved")


## The table and the game must agree on the rules: work out some of its entries again.
func odds() -> void:
	var s := Solver.new()
	check(Solver._sets.size() == 462 and Solver._rolls.size() == 252, "all throws are known")
	check(absf(s.future(0, 0, 0) - 298) < .1, "a perfect game averages 298 points")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for k in 60:
		var c := Column.new()
		var flag := 0
		for cat in Rules.COUNT:
			if rng.randf() < k / 60.0:
				if cat < 6:
					c.boxes[cat] = rng.randi_range(0, 5) * (cat + 1)
				else:
					c.boxes[cat] = 0
					if cat == Rules.FIVE and k % 2:
						c.boxes[cat] = 50
						flag = 1
		if c.full():
			continue
		var mask := s._filled(c)
		var e := s.keep_values(c, 2)
		# The value before a turn is one more throw of all five dice.
		var first := PackedFloat64Array()
		first.resize(462)
		for i in 252:
			var b := -1.0
			for keep in Solver._keeps[i]:
				b = maxf(b, e[keep])
			first[Solver._rolls[i]] = b
		s._average(first)
		var want := s.future(mask, c.upper(), flag)
		check(absf(first[Solver._index[0]] - want) < .12, "the table is right for %s: %.2f, %.2f" % [c.boxes, first[Solver._index[0]], want])
	var c := Column.new()
	check(s.choose_keep(c, [6, 6, 6, 6, 2], 2) == [6, 6, 6, 6], "it holds four sixes")
	check(s.choose_keep(c, [2, 3, 4, 5, 6], 2) == [2, 3, 4, 5, 6], "it stops on a straight")
	check(s.choose_box(c, [2, 3, 4, 5, 6]) == Rules.LARGE, "and writes it down")
	for level in 3:
		for k in 300:
			var some := Column.new()
			var roll: Array = range(5).map(func(_i): return rng.randi_range(1, 6))
			for cat in Rules.COUNT:
				if rng.randf() < k / 330.0:
					some.boxes[cat] = 0
			if some.full():
				continue
			var got := s.choose_box(some, roll, level)
			check(some.is_free(got) and (some.worth(got, roll) > 0 or s.choose_free(some, roll) == got), "%s only crosses out a box when that's best" % Solver.LEVELS[level])
		for k in 60:
			for t in [[Rules.LARGE, [1, 2, 3, 4, 5]], [Rules.HOUSE, [2, 2, 2, 1, 1]], [Rules.FIVE, [1, 1, 1, 1, 1]]]:
				var free := Column.new()
				for cat in Rules.COUNT:
					if cat != t[0] and rng.randf() < k / 60.0:
						free.boxes[cat] = 0
				if s.choose_keep(free, t[1], 2, level).size() < 5 or s.choose_box(free, t[1], level) != t[0]:
					check(false, "%s takes a finished %s" % [Solver.LEVELS[level], Rules.GERMAN[t[0]]])
			var small := s.choose_keep(c, [1, 2, 3, 4, 6], 2, level)
			check(level == 2 or [1, 2, 3, 4].all(func(n): return small.has(n)), "it doesn't break up four in a row")
			check(level == 2 or s.choose_keep(c, [5, 5, 5, 1, 2], 2, level).count(5) == 3, "it doesn't break up three alike")
			check(s.choose_box(c, [1, 2, 3, 4, 6], level) == Rules.SMALL, "it takes a small straight")


## Plays whole games at each level. Pass --games=200 for a closer look.
func opponents() -> void:
	var games := 6
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--games="):
			games = int(a.trim_prefix("--games="))
	var seed_ := 11
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			seed_ = int(a.trim_prefix("--seed="))
	var last := 0.0
	for level in 3:
		var s := Solver.new()
		s.rng.seed = seed_
		var sum := 0.0
		for g in games:
			var c := Column.new()
			while not c.full():
				var dice: Array = []
				for left in [3, 2, 1]:
					while dice.size() < 5:
						dice.append(s.rng.randi_range(1, 6))
					if left > 1:
						dice = s.choose_keep(c, dice, left - 1, level)
						if dice.size() == 5:
							break
				c.write(s.choose_box(c, dice, level), dice)
			sum += c.total()
		print("%s averages %.0f points over %d games" % [Solver.LEVELS[level], sum / games, games])
		check(sum / games > last, "%s is stronger than the level below" % Solver.LEVELS[level])
		last = sum / games
