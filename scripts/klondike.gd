class_name Klondike
extends RefCounted
## Pure game rules for Klondike. No nodes, no drawing: easy to test.
##
## Cards are ints 0..51. suit = id / 13 (0 spades, 1 hearts, 2 diamonds,
## 3 clubs), rank = id % 13 + 1 (1 = ace, 13 = king).
## Piles are ints: 0 stock, 1 waste, 2..5 foundations, 6..12 tableau.

enum Scoring { STANDARD, VEGAS, NONE }

const STOCK := 0
const WASTE := 1
const FOUNDATION_FIRST := 2
const TABLEAU_FIRST := 6
const PILE_COUNT := 13

var piles: Array = []            # Array of Array[int], index 0 = bottom
var face_up := PackedByteArray()
var score := 0
var passes := 0                  # how many times the waste was recycled
var moves := 0
var draw_count := 1
var scoring := Scoring.STANDARD
var deal_number := 1


static func suit_of(card: int) -> int:
	return card / 13


static func rank_of(card: int) -> int:
	return card % 13 + 1


static func is_red(card: int) -> bool:
	var s := suit_of(card)
	return s == 1 or s == 2


static func is_foundation(pile: int) -> bool:
	return pile >= FOUNDATION_FIRST and pile < TABLEAU_FIRST


static func is_tableau(pile: int) -> bool:
	return pile >= TABLEAU_FIRST and pile < PILE_COUNT


func deal(number: int, draw: int, mode: Scoring) -> void:
	deal_number = number
	draw_count = draw
	scoring = mode
	piles.clear()
	for i in PILE_COUNT:
		piles.append([])
	face_up = PackedByteArray()
	face_up.resize(52)
	var deck: Array = []
	for c in 52:
		deck.append(c)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("soli-deal-%d" % number)
	for i in range(51, 0, -1):
		var j := rng.randi_range(0, i)
		var t = deck[i]
		deck[i] = deck[j]
		deck[j] = t
	for col in 7:
		for row in range(col, 7):
			piles[TABLEAU_FIRST + row].append(deck.pop_back())
	for col in 7:
		var p: Array = piles[TABLEAU_FIRST + col]
		face_up[p.back()] = 1
	piles[STOCK] = deck
	passes = 0
	moves = 0
	score = -52 if scoring == Scoring.VEGAS else 0


func snapshot() -> Dictionary:
	return {
		"piles": piles.duplicate(true),
		"face_up": face_up.duplicate(),
		"score": score,
		"passes": passes,
		"moves": moves,
	}


func restore(s: Dictionary) -> void:
	piles = s.piles.duplicate(true)
	face_up = s.face_up.duplicate()
	score = s.score
	passes = s.passes
	moves = s.moves


func top(pile: int) -> int:
	var p: Array = piles[pile]
	return -1 if p.is_empty() else p.back()


func is_face_up(card: int) -> bool:
	return face_up[card] == 1


func max_recycles() -> int:
	if scoring != Scoring.VEGAS:
		return -1  # unlimited
	return 0 if draw_count == 1 else 2


func can_recycle() -> bool:
	if piles[WASTE].is_empty():
		return false
	var m := max_recycles()
	return m < 0 or passes < m


func can_draw() -> bool:
	return not piles[STOCK].is_empty() or can_recycle()


## Turn cards from the stock, or recycle the waste when the stock is empty.
func draw() -> bool:
	var stock: Array = piles[STOCK]
	if not stock.is_empty():
		for i in mini(draw_count, stock.size()):
			var c: int = stock.pop_back()
			face_up[c] = 1
			piles[WASTE].append(c)
		moves += 1
		return true
	if not can_recycle():
		return false
	var waste: Array = piles[WASTE]
	while not waste.is_empty():
		var c: int = waste.pop_back()
		face_up[c] = 0
		stock.append(c)
	passes += 1
	moves += 1
	if scoring == Scoring.STANDARD:
		_add_score(-100 if draw_count == 1 else -20)
	return true


## True when cards[index..] of `from` may legally be placed on `to`.
func can_move(from: int, index: int, to: int) -> bool:
	if from == to or to == STOCK or to == WASTE or from == STOCK:
		return false
	var src: Array = piles[from]
	if index < 0 or index >= src.size():
		return false
	var count := src.size() - index
	if (from == WASTE or is_foundation(from)) and count != 1:
		return false
	var card: int = src[index]
	if not is_face_up(card):
		return false
	var dst_top := top(to)
	if is_foundation(to):
		if count != 1:
			return false
		if dst_top < 0:
			return rank_of(card) == 1
		return suit_of(dst_top) == suit_of(card) and rank_of(card) == rank_of(dst_top) + 1
	# tableau target
	if dst_top < 0:
		return rank_of(card) == 13
	return is_face_up(dst_top) and is_red(dst_top) != is_red(card) \
		and rank_of(card) == rank_of(dst_top) - 1


func move(from: int, index: int, to: int) -> bool:
	if not can_move(from, index, to):
		return false
	var src: Array = piles[from]
	var moving := src.slice(index)
	src.resize(index)
	piles[to].append_array(moving)
	moves += 1
	_score_move(from, to)
	if is_tableau(from) and not src.is_empty() and not is_face_up(src.back()):
		face_up[src.back()] = 1
		if scoring == Scoring.STANDARD:
			_add_score(5)
	return true


func _score_move(from: int, to: int) -> void:
	match scoring:
		Scoring.STANDARD:
			if from == WASTE and is_tableau(to):
				_add_score(5)
			elif is_foundation(to) and not is_foundation(from):
				_add_score(10)
			elif is_foundation(from) and is_tableau(to):
				_add_score(-15)
		Scoring.VEGAS:
			if is_foundation(to) and not is_foundation(from):
				score += 5
			elif is_foundation(from) and not is_foundation(to):
				score -= 5


func _add_score(n: int) -> void:
	score = maxi(0, score + n)


## Foundation a single top card could go to, or -1.
func foundation_for(from: int) -> int:
	var p: Array = piles[from]
	if p.is_empty():
		return -1
	for f in range(FOUNDATION_FIRST, TABLEAU_FIRST):
		if can_move(from, p.size() - 1, f):
			return f
	return -1


## Every top card that can currently go up, applied until nothing moves.
## Returns the number of cards moved.
func sweep_to_foundations() -> int:
	var n := 0
	var progress := true
	while progress:
		progress = false
		for pile in [WASTE] + range(TABLEAU_FIRST, PILE_COUNT):
			var f := foundation_for(pile)
			if f >= 0:
				move(pile, piles[pile].size() - 1, f)
				n += 1
				progress = true
	return n


func is_won() -> bool:
	for f in range(FOUNDATION_FIRST, TABLEAU_FIRST):
		if piles[f].size() != 13:
			return false
	return true


## When every tableau card is face up the game is solved in practice.
## Returns the list of actions that finishes it ([from, to] or [-1] for a
## draw), or an empty array if the simple strategy can't finish.
func autofinish_plan() -> Array:
	for t in range(TABLEAU_FIRST, PILE_COUNT):
		for c in piles[t]:
			if not is_face_up(c):
				return []
	var sim := Klondike.new()
	sim.draw_count = draw_count
	sim.scoring = scoring
	sim.restore(snapshot())
	var plan: Array = []
	var idle := 0
	while not sim.is_won():
		var moved := false
		for pile in [WASTE] + range(TABLEAU_FIRST, PILE_COUNT):
			var f := sim.foundation_for(pile)
			if f >= 0:
				sim.move(pile, sim.piles[pile].size() - 1, f)
				plan.append([pile, f])
				moved = true
				break
		if moved:
			idle = 0
			continue
		if not sim.can_draw():
			return []
		sim.draw()
		plan.append([-1])
		idle += 1
		if idle > 60:
			return []
	return plan
