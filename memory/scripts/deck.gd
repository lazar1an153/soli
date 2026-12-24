extends RefCounted
## Rules for the five card games. No drawing here, so tests can play it.

const Pictures = preload("res://scripts/pictures.gd")
const Modes = preload("res://scripts/modes.gd")

enum { IGNORED, TURNED, MATCH, MISS }

var mode := "pairs"
var level := 0
var need := 2                         # cards that make a match
var cards: Array = []                 # {id, group, done}, by place on the table
var picked: Array = []                # places turned over this turn
var turns := 0
var misses := 0
var players := 1
var player := 0
var scores := [0, 0]
var rng := RandomNumberGenerator.new()


func deal(mode_: String, set_name: String, level_: int, players_: int, rng_seed: int) -> void:
	mode = mode_
	level = level_
	players = players_
	need = 3 if mode == "threes" else 2
	rng.seed = rng_seed
	var groups: Array = []            # each a list of picture ids that match
	match mode:
		"homes":
			for h in Pictures.HOMES:
				groups.append(["pictures/" + h[0], "scenes/" + h[1]])
		"cars":
			for k in Pictures.CARS:
				groups.append(["cars/%s_1" % k, "cars/%s_2" % k])
		_:
			for id in Pictures.ids(set_name):
				var same: Array = []
				same.resize(need)
				same.fill(id)
				groups.append(same)
	shuffle(groups, rng)
	groups.resize(Modes.INFO[mode].sizes[level] / need)
	cards = []
	for g in groups.size():
		for id in groups[g]:
			cards.append({"id": id, "group": g, "done": false})
	shuffle(cards, rng)
	picked = []
	turns = 0
	misses = 0
	player = 0
	scores = [0, 0]


static func shuffle(a: Array, with: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := with.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t


## Turns a card over. After a MISS call end_miss() once the player has seen it.
func pick(i: int) -> int:
	if cards[i].done or picked.has(i) or missed():
		return IGNORED
	picked.append(i)
	if missed():
		turns += 1
		misses += 1
		return MISS
	if picked.size() < need:
		return TURNED
	turns += 1
	for p in picked:
		cards[p].done = true
	scores[player] += 1
	picked = []
	return MATCH


func missed() -> bool:
	return picked.any(func(p): return cards[p].group != cards[picked[0]].group)


## Turns the cards back and passes the turn. Returns the places that swap, as pairs.
func end_miss() -> Array:
	picked = []
	player = (player + 1) % players
	if mode != "wander" or (level == 0 and misses % 2 == 1):
		return []
	var open := range(cards.size()).filter(func(i): return not cards[i].done)
	shuffle(open, rng)
	var swaps: Array = []
	for k in [1, 1, 2, 3][level]:
		if open.size() >= 2:
			var a: int = open.pop_back()
			var b: int = open.pop_back()
			var t: Dictionary = cards[a]
			cards[a] = cards[b]
			cards[b] = t
			swaps.append([a, b])
	return swaps


func won() -> bool:
	return cards.all(func(c): return c.done)


func matches_left() -> int:
	return cards.filter(func(c): return not c.done).size() / need


## Rows and card size that fill the space best. Returns {cols, rows, size}.
static func layout(n: int, space: Vector2, aspect: float, gap: float) -> Dictionary:
	var best := {"cols": 1, "rows": n, "size": Vector2.ZERO}
	var best_score := -1.0
	for cols in range(1, n + 1):
		var rows := ceili(float(n) / cols)
		var w := minf((space.x - gap * (cols - 1)) / cols, ((space.y - gap * (rows - 1)) / rows) * aspect)
		var score := w * (1.0 if n % cols == 0 else 0.85)
		if score > best_score:
			best_score = score
			best = {"cols": cols, "rows": rows, "size": Vector2(w, w / aspect)}
	return best


## Where card i goes, with a short last row centred.
static func place(i: int, n: int, grid: Dictionary, space: Rect2, gap: float) -> Vector2:
	var row: int = i / grid.cols
	var in_row: int = mini(grid.cols, n - row * grid.cols)
	var step: Vector2 = grid.size + Vector2(gap, gap)
	var width := in_row * step.x - gap
	var height: float = grid.rows * step.y - gap
	return space.position + Vector2((space.size.x - width) / 2 + (i % grid.cols) * step.x, (space.size.y - height) / 2 + row * step.y)
