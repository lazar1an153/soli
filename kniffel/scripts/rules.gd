extends RefCounted
## The boxes of the scoresheet and what a throw is worth in each. No scene dependencies.
## tools/build_table.c repeats the scoring for the computer's odds table.

enum {ONES, TWOS, THREES, FOURS, FIVES, SIXES, PAIR, PAIRS, THREE, FOUR, HOUSE, SMALL, LARGE, FIVE, CHANCE}

const COUNT := 15
const GOAL := 63               # points in the upper part that earn the bonus
const BONUS := 35
const EXTRA := 50              # each further "5 Gleiche"
const MOST := [5, 10, 15, 20, 25, 30, 12, 22, 30, 30, 25, 30, 40, 50, 30]
const GERMAN := ["1er", "2er", "3er", "4er", "5er", "6er", "1 Paar", "2 Paare", "Dreierpasch", "Viererpasch",
	"Full House", "Kleine Straße", "Große Straße", "5 Gleiche", "Chance"]
const ENGLISH := ["Ones", "Twos", "Threes", "Fours", "Fives", "Sixes", "One pair", "Two pairs", "Three of a kind", "Four of a kind",
	"Full house", "Small straight", "Large straight", "Five of a kind", "Chance"]


static func names(english: bool) -> Array:
	return ENGLISH if english else GERMAN


## How a box scores, in one sentence.
static func about(cat: int, all_dice := false, matching := false) -> String:
	if cat < 6:
		return "Add up the %s." % ENGLISH[cat].to_lower()
	match cat:
		PAIR: return "Two the same. " + ("Add up all five dice." if all_dice else "Add up your highest pair.")
		PAIRS: return "Two different pairs. " + ("Add up all five dice." if all_dice else "Add up those four dice.")
		THREE: return "Three the same. Add up " + ("those three dice." if matching else "all five dice.")
		FOUR: return "Four the same. Add up " + ("those four dice." if matching else "all five dice.")
		HOUSE: return "Three of one number and two of another. 25 points."
		SMALL: return "Four in a row, such as 2 3 4 5. 30 points."
		LARGE: return "Five in a row. 40 points."
		FIVE: return "All five the same, a Kniffel! 50 points."
	return "Anything goes. Add up all five dice."


## How many of each number, from a list of dice showing 1 to 6.
static func counts(dice: Array) -> Array:
	var c := [0, 0, 0, 0, 0, 0]
	for d in dice:
		c[d - 1] += 1
	return c


## House rules: `all_dice` makes pairs count all five dice, and `matching` makes
## Dreierpasch and Viererpasch count only the three or four that match.
static func points(cat: int, dice: Array, all_dice := false, matching := false) -> int:
	var c := counts(dice)
	if cat < 6:
		return c[cat] * (cat + 1)
	var sum := 0
	var pairs: Array = []
	var run := 0
	var longest := 0
	for i in 6:
		sum += c[i] * (i + 1)
		if c[i] >= 2:
			pairs.append(i + 1)
		run = run + 1 if c[i] else 0
		longest = maxi(longest, run)
	var most: int = c.max()
	match cat:
		PAIR:
			return 0 if pairs.is_empty() else (sum if all_dice else 2 * pairs[-1])
		PAIRS:
			return 0 if pairs.size() < 2 else (sum if all_dice else 2 * (pairs[0] + pairs[1]))
		THREE:
			return 0 if most < 3 else (3 * (c.find(most) + 1) if matching else sum)
		FOUR:
			return 0 if most < 4 else (4 * (c.find(most) + 1) if matching else sum)
		HOUSE:
			return 25 if c.has(3) and c.has(2) else 0
		SMALL:
			return 30 if longest >= 4 else 0
		LARGE:
			return 40 if longest >= 5 else 0
		FIVE:
			return 50 if most == 5 else 0
	return sum


## The most a box can earn under these house rules.
static func most_points(cat: int, all_dice := false, matching := false) -> int:
	if all_dice and cat in [PAIR, PAIRS]:
		return 30 if cat == PAIR else 28
	if matching and cat in [THREE, FOUR]:
		return 18 if cat == THREE else 24
	return MOST[cat]
