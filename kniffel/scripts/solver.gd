extends RefCounted
## The computer opponent. It weighs every choice by the points it can expect for
## the rest of the game, using a table worked out by tools/build_table.c.
## Easier levels misjudge those odds by a random amount.

const Rules = preload("res://scripts/rules.gd")
const Column = preload("res://scripts/column.gd")
const LEVELS := ["Easy", "Medium", "Hard"]
const ABOUT := ["Misjudges the odds a lot, and averages about 210 points by the usual rules.",
	"Makes some mistakes, and averages about 250 points by the usual rules.",
	"Plays the odds almost perfectly, and averages about 295 points by the usual rules."]
const SLIPS := [22.0, 7.5, 0.0]        # how far off a judgement can be, in points
const TABLE := 2 * 64 * 32768 * 2

var rng := RandomNumberGenerator.new()

static var _future: PackedByteArray
static var _sets: Array = []            # every set of up to five dice, as counts
static var _index := {}                 # counts as one number -> place in _sets
static var _more: Array = []            # place of the set with one more die, for each number
static var _rolls: PackedInt32Array = []
static var _keeps: Array = []           # for each full throw, the sets that can be kept


func _init() -> void:
	rng.randomize()
	if _future.is_empty():
		_future = FileAccess.get_file_as_bytes("res://assets/future.bin.gz").decompress(TABLE, FileAccess.COMPRESSION_GZIP)
		_generate([], 5)
		for s in _sets:
			var next := PackedInt32Array()
			var c: Array = s.duplicate()
			for f in 6:
				c[f] += 1
				next.append(_index.get(_code(c), -1))
				c[f] -= 1
			_more.append(next)
		for i in _sets.size():
			if _more[i][0] < 0:
				_rolls.append(i)
				var keeps := PackedInt32Array()
				_subsets(_sets[i], keeps)
				_keeps.append(keeps)


static func _code(c: Array) -> int:
	var k := 0
	for n in c:
		k = k * 6 + n
	return k


static func _generate(start: Array, left: int) -> void:
	if start.size() == 6:
		_index[_code(start)] = _sets.size()
		_sets.append(start)
		return
	for n in left + 1:
		_generate(start + [n], left - n)


static func _subsets(whole: Array, out: PackedInt32Array) -> void:
	var todo: Array = [[]]
	for f in 6:
		var next: Array = []
		for s in todo:
			for n in whole[f] + 1:
				next.append(s + [n])
		todo = next
	for s in todo:
		out.append(_index[_code(s)])


static func dice_of(c: Array) -> Array:
	var d: Array = []
	for f in 6:
		for i in c[f]:
			d.append(f + 1)
	return d


## Points still to come once a column looks like this.
func future(filled: int, upper: int, flag: int) -> float:
	return _future.decode_u16(((flag * 64 + mini(upper, 63)) * 32768 + filled) * 2) / 20.0


func _filled(col: Column) -> int:
	var mask := 0
	for i in Rules.COUNT:
		if not col.is_free(i):
			mask |= 1 << i
	return mask


## What every free box is worth for these dice, counting what it leaves for later.
func box_values(col: Column, dice: Array) -> Dictionary:
	var filled := _filled(col)
	var upper := col.upper()
	var had := 1 if col.wild and col.boxes[Rules.FIVE] == 50 else 0
	var extra := Rules.EXTRA if col.joker(dice) else 0
	var out := {}
	for cat in Rules.COUNT:
		if not col.is_free(cat):
			continue
		var p := col.worth(cat, dice)
		var up := upper + (p if cat < 6 else 0)
		var flag := 1 if had or (col.wild and cat == Rules.FIVE and p == 50) else 0
		out[cat] = p + extra + (Rules.BONUS if up >= Rules.GOAL and upper < Rules.GOAL else 0) + future(filled | 1 << cat, up, flag)
	return out


## The value of holding each set of dice with this many throws left (1 or 2).
func keep_values(col: Column, throws: int) -> PackedFloat64Array:
	var e := PackedFloat64Array()
	e.resize(_sets.size())
	for r in _rolls:
		e[r] = box_values(col, dice_of(_sets[r])).values().max()
	_average(e)
	if throws > 1:
		var best := PackedFloat64Array()
		for i in _rolls.size():
			var b := -1.0
			for k in _keeps[i]:
				b = maxf(b, e[k])
			best.append(b)
		for i in _rolls.size():
			e[_rolls[i]] = best[i]
		_average(e)
	return e


## Fills in every smaller set from the sets with one die more, largest first.
func _average(e: PackedFloat64Array) -> void:
	for size in [4, 3, 2, 1, 0]:
		for k in _by_size(size):
			var next: PackedInt32Array = _more[k]
			e[k] = (e[next[0]] + e[next[1]] + e[next[2]] + e[next[3]] + e[next[4]] + e[next[5]]) / 6.0


static var _sizes := {}

static func _by_size(n: int) -> PackedInt32Array:
	if _sizes.is_empty():
		for i in _sets.size():
			var s: int = _sets[i].reduce(func(a, b): return a + b)
			if not _sizes.has(s):
				_sizes[s] = PackedInt32Array()
			_sizes[s].append(i)
	return _sizes[n]


## A finished Kniffel, Große Straße or Full House with a free box to put it in, or -1.
## No level throws one of these away.
func made(col: Column, dice: Array) -> int:
	if col.joker(dice):
		return choose_free(col, dice)
	for cat in [Rules.FIVE, Rules.LARGE, Rules.HOUSE]:
		if col.is_free(cat) and col.worth(cat, dice) > 0:
			return cat
	if col.is_free(Rules.SMALL) and Rules.points(Rules.LARGE, dice):
		return Rules.SMALL
	return -1


## Dice even a careless player holds on to: three or more alike, or four in a row.
func _obvious(col: Column, dice: Array) -> Array:
	if col.is_free(Rules.SMALL) and Rules.points(Rules.SMALL, dice):
		if not col.is_free(Rules.LARGE):
			return dice
		for from in [3, 2, 1]:
			var run := range(from, from + 4)
			if run.all(func(n): return dice.has(n)):
				return run
	var c := Rules.counts(dice)
	for n in 6:
		if c[n] >= 3 and [n, Rules.THREE, Rules.FOUR, Rules.FIVE].any(func(cat): return col.is_free(cat)):
			return dice.filter(func(d): return d == n + 1)
	return []


## Which dice to hold before the next throw. Holding all five means: stop and write.
func choose_keep(col: Column, dice: Array, throws: int, level := 2) -> Array:
	if made(col, dice) >= 0:
		return dice.duplicate()
	var e := keep_values(col, throws)
	var here: int = _index[_code(Rules.counts(dice))]
	e[here] = box_values(col, dice).values().max()      # stopping now
	var must := Rules.counts(_obvious(col, dice)) if level < 2 else [0, 0, 0, 0, 0, 0]
	var best := -INF
	var pick := here
	for k in _keeps[_rolls.find(here)]:
		if range(6).any(func(f): return _sets[k][f] < must[f]):
			continue
		var v := e[k] + rng.randfn(0, SLIPS[level] * .35)
		if k == here:
			v += .001
		if v > best:
			best = v
			pick = k
	return dice_of(_sets[pick])


func choose_box(col: Column, dice: Array, level := 2) -> int:
	var sure := made(col, dice)
	if sure >= 0:
		return sure
	if col.is_free(Rules.SMALL) and Rules.points(Rules.SMALL, dice):
		return Rules.SMALL
	return choose_free(col, dice, level)


## The free box that leaves the most points to expect. A careless player may pick a
## worse box to write in, but only crosses one out when that really is the best move.
func choose_free(col: Column, dice: Array, level := 2) -> int:
	var values := box_values(col, dice)
	var pick: int = values.keys()[0]
	for cat in values:
		if values[cat] > values[pick]:
			pick = cat
	if SLIPS[level] == 0.0 or col.worth(pick, dice) == 0:
		return pick
	var best := -INF
	for cat in values:
		var v: float = values[cat] + rng.randfn(0, SLIPS[level] * .5)
		if v > best and col.worth(cat, dice) > 0:
			best = v
			pick = cat
	return pick
