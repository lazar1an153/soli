extends RefCounted
## The rules of all five games, the dealer, and the "can this still be lost?"
## check. No nodes and no drawing, so it can run on a worker thread and in tests.
##
## Faces are ints 0..41: 0-8 characters, 9-17 bamboo, 18-26 circles, 27-30
## winds, 31-33 dragons, 34-37 flowers, 38-41 seasons. Any flower matches any
## flower and any season any season, so tiles are compared by group (0..35).

const Layouts = preload("res://scripts/layouts.gd")

enum Variant_ { CLASSIC, HIDDEN, TRAY, RIVERS, BLAST }
enum Level { EASY, MEDIUM, HARD, EXPERT }

const GROUPS := 36
const HELD := 2                        # in simulated Blast boards: waiting in the tray

var variant := Variant_.CLASSIC
var layout := "turtle"
var level := Level.EASY
var deal_number := 1
var slots: Array = []                 # Vector3i per tile
var faces := PackedInt32Array()
var alive := PackedByteArray()
var tray: Array = []                  # tile indices, Triple Tray and Blast
var bonus := PackedByteArray()        # Blast: tiles that set off a blast
var remaining := 0
## Share of sensible-but-careless simulated games that clear this deal, 0..1.
var forgiving := 0.0

var _above: Array = []
var _left: Array = []
var _right: Array = []
var _cols := 0                        # Four Rivers grid incl. empty border
var _rows := 0
var _cell := PackedInt32Array()       # tile -> cell in the bordered grid
var _members: Array = []              # group -> tile indices
var _first_faces := PackedInt32Array()
var _history: Array = []
var _future: Array = []


func tray_size() -> int:
	return 7 if variant == Variant_.TRAY else 4 if variant == Variant_.BLAST else 0


static func group_of(face: int) -> int:
	return face if face < 34 else (34 if face < 38 else 35)


# --- Dealing ----------------------------------------------------------------

## Same settings and number, same tiles, on every machine.
func deal(p_variant: int, p_layout: String, p_level: int, number: int) -> void:
	variant = p_variant as Variant_
	layout = p_layout
	level = p_level as Level
	deal_number = number
	slots = _tile_places()
	_build_geometry()
	tray = []
	_history = []
	_future = []
	alive.resize(slots.size())
	alive.fill(1)
	remaining = slots.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("soli-mahjong-%d-%s-%d-%d" % [variant, layout, level, number])
	# Every candidate is winnable by construction. Easy keeps the most
	# forgiving of a few, Hard and Expert the least. Four Rivers can nearly
	# always be won; what makes it hard is having few matches to find, so
	# there the number of matches open at the start decides.
	var rivers := variant == Variant_.RIVERS
	var tries: int = ([4, 1, 6, 12] if variant != Variant_.TRAY else [2, 1, 4, 8])[level]
	var best := PackedInt32Array()
	var best_rate := -1.0
	for t in tries:
		faces = _deal_tray(rng) if variant == Variant_.TRAY else _deal_pairs(rng, _fresh_pairs(rng))
		_index_groups()
		var rate := float(available_pairs().size()) if rivers else win_rate(24, rng)
		if best_rate < 0.0 or (rate > best_rate if level == Level.EASY else rate < best_rate):
			best = faces
			best_rate = rate
	faces = best
	_first_faces = faces.duplicate()
	bonus.resize(slots.size())
	bonus.fill(0)
	if variant == Variant_.BLAST:
		for i in clampi(slots.size() / 22, 1, 5):
			bonus[rng.randi_range(0, slots.size() - 1)] = 1
	forgiving = 1.0 if rivers else best_rate
	_index_groups()


func _tile_places() -> Array:
	var out := Layouts.slots(layout)
	if variant == Variant_.TRAY:
		# Triples need a multiple of three; leave a tile or two off the top.
		out.sort_custom(func(a, b): return [a.z, a.y, a.x] < [b.z, b.y, b.x])
		while out.size() % 3 != 0:
			out.pop_back()
	return out


func _build_geometry() -> void:
	var n := slots.size()
	_above = []
	_left = []
	_right = []
	for i in n:
		var a := PackedInt32Array()
		var l := PackedInt32Array()
		var r := PackedInt32Array()
		for j in n:
			var d: Vector3i = slots[j] - slots[i]
			if d.z == 1 and absi(d.x) < 2 and absi(d.y) < 2:
				a.append(j)
			elif d.z == 0 and absi(d.y) < 2:
				if d.x == -2:
					l.append(j)
				elif d.x == 2:
					r.append(j)
		_above.append(a)
		_left.append(l)
		_right.append(r)
	_cell.resize(n)
	if variant == Variant_.RIVERS:
		_cols = Layouts.GRIDS[layout].cols + 2
		_rows = Layouts.GRIDS[layout].rows + 2
		for i in n:
			_cell[i] = (slots[i].y / 2 + 1) * _cols + slots[i].x / 2 + 1


func _index_groups() -> void:
	_members = []
	for g in GROUPS:
		_members.append(PackedInt32Array())
	for i in faces.size():
		_members[group_of(faces[i])].append(i)


static func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t


## The faces for a new board as pairs, in the order they will be laid out.
func _fresh_pairs(rng: RandomNumberGenerator) -> Array:
	var groups: Array = range(GROUPS)
	_shuffle(groups, rng)
	var pairs: Array = []
	var need := slots.size() / 2
	for g in groups:
		var four: Array = [g, g, g, g]
		if g >= 34:
			four = range(34, 38) if g == 34 else range(38, 42)
			_shuffle(four, rng)
		pairs.append([four[0], four[1]])
		if pairs.size() < need:
			pairs.append([four[2], four[3]])
		if pairs.size() >= need:
			break
	if level == Level.EASY:
		# Keep the two halves of a set close together so all four tend to be
		# available at once.
		var sets: Array = []
		for i in range(0, pairs.size(), 2):
			sets.append(pairs.slice(i, i + 2))
		_shuffle(sets, rng)
		pairs = []
		for s in sets:
			pairs.append_array(s)
		for i in pairs.size():
			var j := clampi(i + rng.randi_range(-3, 3), 0, pairs.size() - 1)
			var t = pairs[i]
			pairs[i] = pairs[j]
			pairs[j] = t
	else:
		_shuffle(pairs, rng)
	return pairs


## Lays pairs onto the tiles still on the board by playing a random game
## backwards in thought: take two open places, give them the same face. That
## very order of play is a guaranteed solution. Returns [] if it can't be done.
func _deal_pairs(rng: RandomNumberGenerator, pairs: Array) -> PackedInt32Array:
	for attempt in 200:
		var out := faces.duplicate()
		out.resize(slots.size())
		var up := alive.duplicate()
		var ok := true
		for p in pairs:
			var two := _open_places(up, rng)
			if two.is_empty():
				ok = false
				break
			out[two[0]] = p[0]
			out[two[1]] = p[1]
			up[two[0]] = 0
			up[two[1]] = 0
		if ok:
			return out
	return PackedInt32Array()


func _open_places(up: PackedByteArray, rng: RandomNumberGenerator) -> Array:
	var open: Array = []
	for i in up.size():
		if up[i] and (variant == Variant_.RIVERS or _is_free(up, i)):
			open.append(i)
	if variant != Variant_.RIVERS:
		if open.size() < 2:
			return []
		var a: int = open.pop_at(rng.randi_range(0, open.size() - 1))
		return [a, open[rng.randi_range(0, open.size() - 1)]]
	_shuffle(open, rng)
	for i in open:
		var hit := _reachable(up, i)
		if not hit.is_empty():
			return [i, hit[rng.randi_range(0, hit.size() - 1)]]
	return []


## Triple Tray: lay triples along a random order of play in which the tray
## never needs more than `max_open` unfinished sets.
func _deal_tray(rng: RandomNumberGenerator) -> PackedInt32Array:
	var triples := slots.size() / 3
	var kinds: Array = range(34)
	_shuffle(kinds, rng)
	kinds.resize(mini(triples, [9, 14, 22, 34][level]))
	var bag: Array = []
	for i in triples:
		bag.append(kinds[i % kinds.size()])
	_shuffle(bag, rng)
	var max_open: int = [1, 2, 3, 3][level]
	var out := PackedInt32Array()
	out.resize(slots.size())
	var up := alive.duplicate()
	var open_sets: Array = []             # [face, tiles still to place]
	for step in slots.size():
		var places: Array = []
		for i in up.size():
			if up[i] and _uncovered(up, i):
				places.append(i)
		var at: int = places[rng.randi_range(0, places.size() - 1)]
		if not bag.is_empty() and open_sets.size() < max_open:
			open_sets.append([bag.pop_back(), 3])
		var k := rng.randi_range(0, open_sets.size() - 1)
		out[at] = open_sets[k][0]
		open_sets[k][1] -= 1
		if open_sets[k][1] == 0:
			open_sets.remove_at(k)
		up[at] = 0
	return out


# --- What can be played -----------------------------------------------------

func _uncovered(up: PackedByteArray, i: int) -> bool:
	for j in _above[i]:
		if up[j]:
			return false
	return true


func _is_free(up: PackedByteArray, i: int) -> bool:
	if up[i] == HELD:
		return true
	for j in _above[i]:
		if up[j] == 1:
			return false
	var blocked := false
	for j in _left[i]:
		if up[j] == 1:
			blocked = true
			break
	if not blocked:
		return true
	for j in _right[i]:
		if up[j] == 1:
			return false
	return true


## Can this tile be picked up right now?
func is_free(i: int) -> bool:
	if not alive[i]:
		return false
	match variant:
		Variant_.TRAY: return _uncovered(alive, i)
		Variant_.RIVERS: return true
	return _is_free(alive, i)


func matches(a: int, b: int) -> bool:
	return a != b and group_of(faces[a]) == group_of(faces[b])


func can_pair(a: int, b: int) -> bool:
	if not matches(a, b) or not alive[a] or not alive[b]:
		return false
	if variant == Variant_.RIVERS:
		return not river_path(a, b).is_empty()
	return _is_free(alive, a) and _is_free(alive, b)


func _occupied(up: PackedByteArray) -> PackedByteArray:
	var occ := PackedByteArray()
	occ.resize(_cols * _rows)
	for i in up.size():
		if up[i]:
			occ[_cell[i]] = 1
	return occ


## Empty run between two cells on one line, both ends excluded.
static func _clear(occ: PackedByteArray, a: int, b: int, step: int) -> bool:
	if a > b:
		var t := a
		a = b
		b = t
	a += step
	while a < b:
		if occ[a]:
			return false
		a += step
	return true


## Corner cells of a line from a to b with at most two turns, or [].
func _path(occ: PackedByteArray, ca: int, cb: int) -> PackedInt32Array:
	var ax := ca % _cols
	var ay := ca / _cols
	var bx := cb % _cols
	var by := cb / _cols
	var best := PackedInt32Array()
	var best_len := 1 << 20
	for x in _cols:
		var length := absi(x - ax) + absi(x - bx) + absi(ay - by)
		if length >= best_len:
			continue
		var p := ay * _cols + x
		var q := by * _cols + x
		if (p != ca and occ[p]) or (q != cb and occ[q]):
			continue
		if _clear(occ, ca, p, 1) and _clear(occ, q, cb, 1) and _clear(occ, p, q, _cols):
			best = PackedInt32Array([ca, p, q, cb])
			best_len = length
	for y in _rows:
		var length := absi(y - ay) + absi(y - by) + absi(ax - bx)
		if length >= best_len:
			continue
		var p := y * _cols + ax
		var q := y * _cols + bx
		if (p != ca and occ[p]) or (q != cb and occ[q]):
			continue
		if _clear(occ, ca, p, _cols) and _clear(occ, q, cb, _cols) and _clear(occ, p, q, 1):
			best = PackedInt32Array([ca, p, q, cb])
			best_len = length
	return best


## The connecting line in half-tile board coordinates, for drawing.
func river_path(a: int, b: int) -> Array:
	var out: Array = []
	for c in _path(_occupied(alive), _cell[a], _cell[b]):
		out.append(Vector2i((c % _cols - 1) * 2, (c / _cols - 1) * 2))
	return out


## Every tile that `from` could connect to, whatever its face.
func _reachable(up: PackedByteArray, from: int) -> Array:
	var occ := _occupied(up)
	var out: Array = []
	for i in up.size():
		if up[i] and i != from and not _path(occ, _cell[from], _cell[i]).is_empty():
			out.append(i)
	return out


## Sorts the playable pairs on a board into [safe, choices].
## A pair is safe when taking it can never hurt: it is the last pair of its
## set, or all four of the set can be matched in any combination. Taking tiles
## away only ever opens more, so those pairs would have to go sooner or later.
func _pairs(up: PackedByteArray) -> Array:
	var safe: Array = []
	var choices: Array = []
	var rivers := variant == Variant_.RIVERS
	var occ := _occupied(up) if rivers else PackedByteArray()
	for g in GROUPS:
		var count := 0
		var open: Array = []
		for i in _members[g]:
			if up[i]:
				count += 1
				if rivers or _is_free(up, i):
					open.append(i)
		var n := open.size()
		if n < 2:
			continue
		if not rivers:
			if n == count:
				for k in range(0, n, 2):
					safe.append([open[k], open[k + 1]])
			else:
				for a in n:
					for b in range(a + 1, n):
						choices.append([open[a], open[b]])
			continue
		var links: Array = []
		for a in n:
			for b in range(a + 1, n):
				if not _path(occ, _cell[open[a]], _cell[open[b]]).is_empty():
					links.append([open[a], open[b]])
		if links.size() == n * (n - 1) / 2:
			for k in range(0, n, 2):
				safe.append([open[k], open[k + 1]])
		else:
			choices.append_array(links)
	return [safe, choices]


## The board as the simulations see it: tiles in the Blast tray still count,
## and are always open.
func _board() -> PackedByteArray:
	var up := alive.duplicate()
	if variant == Variant_.BLAST:
		for t in tray:
			up[t] = HELD
	return up


static func _empty(up: PackedByteArray) -> bool:
	return up.count(0) == up.size()


## _pairs, minus those that would overfill the Blast tray: with three tiles
## waiting, the next one picked up has to match one of them.
func _playable(up: PackedByteArray) -> Array:
	var p := _pairs(up)
	if variant == Variant_.BLAST and up.count(HELD) >= tray_size() - 1:
		var waiting := func(x): return up[x[0]] == HELD or up[x[1]] == HELD
		p = [p[0].filter(waiting), p[1].filter(waiting)]
	return p


func available_pairs() -> Array:
	var p := _playable(_board())
	return p[0] + p[1]


func is_won() -> bool:
	return remaining == 0 and tray.is_empty()


## No legal move is left (or the tray is full).
func is_stuck() -> bool:
	if is_won():
		return false
	if tray_size() > 0:
		return tray.size() >= tray_size()
	return available_pairs().is_empty()


# --- Simulated games ----------------------------------------------------------

func win_rate(games: int, rng: RandomNumberGenerator) -> float:
	var wins := 0
	for g in games:
		if variant == Variant_.TRAY:
			if _play_tray(alive.duplicate(), _tray_counts(), rng):
				wins += 1
		elif _play_pairs(_board(), rng):
			wins += 1
	return float(wins) / games


## Plays safe pairs first and guesses otherwise. True if the board clears.
func _play_pairs(up: PackedByteArray, rng: RandomNumberGenerator) -> bool:
	while true:
		var p := _playable(up)
		for pair in p[0]:
			up[pair[0]] = 0
			up[pair[1]] = 0
		if p[0].is_empty():
			if p[1].is_empty():
				break
			var pick: Array = p[1][rng.randi_range(0, p[1].size() - 1)]
			up[pick[0]] = 0
			up[pick[1]] = 0
	return _empty(up)


func _tray_counts() -> PackedInt32Array:
	var held := PackedInt32Array()
	held.resize(GROUPS)
	for t in tray:
		held[group_of(faces[t])] += 1
	return held


## A tidy player: finish sets, then sets that can be finished, then guess.
func _tray_choice(up: PackedByteArray, held: PackedInt32Array, rng: RandomNumberGenerator) -> int:
	var open_by: Array = []
	open_by.resize(GROUPS)
	var open: Array = []
	for i in up.size():
		if up[i] and _uncovered(up, i):
			open.append(i)
			var g := group_of(faces[i])
			if open_by[g] == null:
				open_by[g] = []
			open_by[g].append(i)
	if open.is_empty():
		return -1
	var best := -1
	var best_score := -1
	for g in GROUPS:
		if open_by[g] == null:
			continue
		var score := -1
		if held[g] + open_by[g].size() >= 3:
			score = 10 + held[g]
		elif held[g] > 0:
			score = held[g]
		if score > best_score:
			best_score = score
			best = open_by[g][rng.randi_range(0, open_by[g].size() - 1)]
	return best if best >= 0 else open[rng.randi_range(0, open.size() - 1)]


func _play_tray(up: PackedByteArray, held: PackedInt32Array, rng: RandomNumberGenerator) -> bool:
	var size := 0
	for h in held:
		size += h
	while true:
		var i := _tray_choice(up, held, rng)
		if i < 0:
			return size == 0
		size = _sim_pick(up, held, size, i)
		if size >= tray_size():
			return false
	return false


func _sim_pick(up: PackedByteArray, held: PackedInt32Array, size: int, i: int) -> int:
	up[i] = 0
	var g := group_of(faces[i])
	held[g] += 1
	if held[g] == 3:
		held[g] = 0
		return size - 2
	return size + 1


## A good move to suggest: [tile, tile], or [tile] for a tray, or [].
func hint(budget_ms := 80) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 + remaining
	var moves: Array = []
	if variant == Variant_.TRAY:
		for i in alive.size():
			if is_free(i):
				moves.append([i])
	else:
		var p := _playable(_board())
		if not p[0].is_empty():
			return _held_first(p[0])[0]
		moves = p[1]
	if variant == Variant_.BLAST and moves.is_empty() and tray.size() < tray_size() - 1:
		# No pair is open, but a loose tile in the tray may uncover one.
		for i in alive.size():
			if is_free(i):
				moves.append([i])
	if moves.is_empty():
		return []
	# Try each move out in quick simulated games; keep the one that wins most.
	var wins := PackedInt32Array()
	wins.resize(moves.size())
	var stop := Time.get_ticks_msec() + budget_ms
	while Time.get_ticks_msec() < stop:
		for m in moves.size():
			var up := _board()
			var won: bool
			if variant == Variant_.TRAY:
				var held := _tray_counts()
				var size := _sim_pick(up, held, tray.size(), moves[m][0])
				won = size < tray_size() and _play_tray(up, held, rng)
			else:
				if moves[m].size() == 1:
					up[moves[m][0]] = HELD
				else:
					up[moves[m][0]] = 0
					up[moves[m][1]] = 0
				won = _play_pairs(up, rng)
			wins[m] += int(won)
			if Time.get_ticks_msec() >= stop:
				break
	var best := 0
	for m in moves.size():
		if wins[m] > wins[best]:
			best = m
	if variant == Variant_.TRAY and wins[best] == 0:
		return [_tray_choice(alive, _tray_counts(), rng)]
	return moves[best]


## Tiles waiting in the tray should go before others join them.
func _held_first(pairs: Array) -> Array:
	return pairs.filter(func(x): return tray.has(x[0]) or tray.has(x[1])) \
		+ pairs.filter(func(x): return not tray.has(x[0]) and not tray.has(x[1]))


# --- Is victory assured? ------------------------------------------------------

## True only when no sequence of legal moves from here can lose, so finishing
## automatically takes nothing away from the player. Gives up (false) if it
## can't prove it within the time budget. Safe to call on a snapshot from a
## worker thread.
func victory_assured(budget_ms := 1500) -> bool:
	if is_won():
		return true
	if variant == Variant_.TRAY:
		# The tray holds at most two of a kind without clearing. With three
		# kinds left that is six tiles, and it takes seven to lose.
		if tray.size() >= tray_size():
			return false
		var kinds := {}
		for t in tray:
			kinds[group_of(faces[t])] = true
		for i in alive.size():
			if alive[i]:
				kinds[group_of(faces[i])] = true
		return kinds.size() * 2 < tray_size()
	if variant == Variant_.BLAST and (remaining > 24 or tray.size() >= tray_size() - 1):
		# A stray pick can always clog the four spaces, so in Blast "assured"
		# means that taking open pairs, each finished before the next is begun,
		# wins in any order. Offered near the end; finish_taps() plays that way.
		return false
	# Cheap test first: a careless game that gets stuck settles it.
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	for i in 8:
		if not _play_pairs(_board(), rng):
			return false
	return _cannot_lose(_board(), {}, Time.get_ticks_msec() + budget_ms)


## Blast: the tile or two to tap to clear one open pair.
func finish_taps() -> Array:
	return _held_first(available_pairs())[0].filter(func(t): return alive[t])


func _cannot_lose(up: PackedByteArray, seen: Dictionary, stop: int) -> bool:
	# Safe pairs don't change the outcome, so take them all, then every
	# remaining choice has to lead to a win as well.
	var p := _pairs(up)
	while not p[0].is_empty():
		for pair in p[0]:
			up[pair[0]] = 0
			up[pair[1]] = 0
		p = _pairs(up)
	if _empty(up):
		return true
	if p[1].is_empty() or Time.get_ticks_msec() > stop:
		return false
	var key := up.hex_encode()
	if seen.has(key):
		return true                     # a losing position ends the search at once
	seen[key] = true
	for pair in p[1]:
		var next := up.duplicate()
		next[pair[0]] = 0
		next[pair[1]] = 0
		if not _cannot_lose(next, seen, stop):
			return false
	return true


## A copy that a worker thread can analyse while play goes on.
func snapshot() -> RefCounted:
	var c = get_script().new()
	c.variant = variant
	c.layout = layout
	c.slots = slots
	c.faces = faces.duplicate()
	c.alive = alive.duplicate()
	c.tray = tray.duplicate()
	c.bonus = bonus
	c.remaining = remaining
	c.level = level
	c.deal_number = deal_number
	c.forgiving = forgiving
	c._above = _above
	c._left = _left
	c._right = _right
	c._cols = _cols
	c._rows = _rows
	c._cell = _cell
	c._members = _members.duplicate(true)
	return c


# --- Moves --------------------------------------------------------------------

func _remember() -> void:
	_history.append(_state())
	_future = []


func _state() -> Array:
	return [alive.duplicate(), tray.duplicate(), faces.duplicate(), remaining]


func _restore(s: Array) -> void:
	alive = s[0].duplicate()
	tray = s[1].duplicate()
	faces = s[2].duplicate()
	remaining = s[3]
	_index_groups()


func take_pair(a: int, b: int) -> bool:
	if not can_pair(a, b):
		return false
	_remember()
	alive[a] = 0
	alive[b] = 0
	remaining -= 2
	return true


## Moves a tile to the tray. Returns the three tiles that cleared, or [].
func take_to_tray(i: int) -> Array:
	if variant != Variant_.TRAY or not is_free(i) or tray.size() >= tray_size():
		return []
	_remember()
	alive[i] = 0
	remaining -= 1
	var at := tray.size()
	var same: Array = [i]
	for k in tray.size():
		if matches(tray[k], i):
			at = k + 1
			same.append(tray[k])
	tray.insert(at, i)
	if same.size() == 3:
		for t in same:
			tray.erase(t)
		return same
	return []


## Blast: a tile goes to the tray, or clears with its partner waiting there.
## Returns the pairs that left the board, first the player's own and then any
## that a bonus tile blasted away.
func tap(i: int) -> Array:
	if variant != Variant_.BLAST or not is_free(i) or tray.size() >= tray_size():
		return []
	_remember()
	alive[i] = 0
	remaining -= 1
	var out: Array = []
	for t in tray:
		if matches(t, i):
			tray.erase(t)
			out.append([t, i])
			break
	if out.is_empty():
		tray.append(i)
	elif bonus[out[0][0]] or bonus[out[0][1]]:
		while out.size() < 4:
			var pair := _blast_pair()
			if pair.is_empty():
				break
			for t in pair:
				if alive[t]:
					alive[t] = 0
					remaining -= 1
				tray.erase(t)
			out.append(pair)
	return out


## A pair for a blast to remove, never one that would spoil a winnable board.
func _blast_pair() -> Array:
	var p := _pairs(_board())
	if not p[0].is_empty():
		return _held_first(p[0])[0]
	var rng := RandomNumberGenerator.new()
	rng.seed = deal_number + remaining
	for pair in _held_first(p[1]).slice(0, 12):
		var up := _board()
		up[pair[0]] = 0
		up[pair[1]] = 0
		for k in 6:
			if _play_pairs(up.duplicate(), rng):
				return pair
	return []


func can_undo() -> bool:
	return not _history.is_empty()


func can_redo() -> bool:
	return not _future.is_empty()


func undo() -> bool:
	if _history.is_empty():
		return false
	_future.append(_state())
	_restore(_history.pop_back())
	return true


func redo() -> bool:
	if _future.is_empty():
		return false
	_history.append(_state())
	_restore(_future.pop_back())
	return true


func restart() -> void:
	var all := alive.duplicate()
	all.fill(1)
	_restore([all, [], _first_faces, all.size()])
	_history = []
	_future = []


## For keeping an unfinished game between launches (without its undo history).
func to_save() -> Dictionary:
	return {"variant": variant, "layout": layout, "level": level, "number": deal_number,
		"faces": faces, "alive": alive, "tray": tray, "forgiving": forgiving, "first_faces": _first_faces, "bonus": bonus}


func from_save(d: Dictionary) -> bool:
	if not (Layouts.GRIDS if d.variant == Variant_.RIVERS else Layouts.LAYOUTS).has(d.layout):
		return false
	variant = d.variant as Variant_
	layout = d.layout
	level = d.level as Level
	deal_number = d.number
	slots = _tile_places()
	if d.faces.size() != slots.size() or d.alive.size() != slots.size():
		return false
	_build_geometry()
	forgiving = d.forgiving
	_first_faces = d.first_faces
	bonus = d.get("bonus", PackedByteArray())
	bonus.resize(slots.size())
	_history = []
	_future = []
	_restore([d.alive, d.tray, d.faces, d.alive.count(1)])
	return true


func move_count() -> int:
	return _history.size()


## Mixes the faces still on the board into a winnable order. False if the
## places left can't be won in any order (say, two tiles stacked).
func shuffle_rest(rng_seed: int) -> bool:
	if variant == Variant_.TRAY or remaining == 0:
		return false
	var before := _state()
	for t in tray:                          # Blast: back to the board first
		alive[t] = 1
		remaining += 1
	tray = []
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var by_group: Array = []
	for g in GROUPS:
		by_group.append([])
	for i in alive.size():
		if alive[i]:
			by_group[group_of(faces[i])].append(faces[i])
	var pairs: Array = []
	for list in by_group:
		for k in range(0, list.size(), 2):
			pairs.append([list[k], list[k + 1]])
	_shuffle(pairs, rng)
	var mixed := _deal_pairs(rng, pairs)
	if mixed.is_empty():
		_restore(before)
		return false
	_history.append(before)
	_future = []
	faces = mixed
	_index_groups()
	return true
