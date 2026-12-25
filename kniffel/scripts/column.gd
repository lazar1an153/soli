extends RefCounted
## One player's column on the sheet.

const Rules = preload("res://scripts/rules.gd")

var boxes: Array = []          # points, or null while a box is empty
var extras := 0                # further "5 Gleiche" after the first
var all_dice := false          # house rule: pairs count all five dice
var matching := false         # house rule: Dreierpasch and Viererpasch count only the matching dice
var wild := true               # further "5 Gleiche" earn 50 and fit any box


func _init() -> void:
	boxes.resize(Rules.COUNT)


func is_free(cat: int) -> bool:
	return boxes[cat] == null


func full() -> bool:
	return not boxes.has(null)


## True if these dice are a further "5 Gleiche", after one that scored.
func joker(dice: Array) -> bool:
	return wild and boxes[Rules.FIVE] == 50 and Rules.counts(dice).max() == 5


## What the dice would score in a box, without the extra 50.
func worth(cat: int, dice: Array) -> int:
	return Rules.most_points(cat, all_dice, matching) if joker(dice) else Rules.points(cat, dice, all_dice, matching)


func write(cat: int, dice: Array) -> int:
	var p := worth(cat, dice)
	if joker(dice):
		extras += 1
	boxes[cat] = p
	return p


func _sum(from: int, to: int) -> int:
	var s := 0
	for i in range(from, to):
		s += boxes[i] if boxes[i] != null else 0
	return s


func upper() -> int:
	return _sum(0, 6)


func bonus() -> int:
	return Rules.BONUS if upper() >= Rules.GOAL else 0


func lower() -> int:
	return _sum(6, Rules.COUNT) + extras * Rules.EXTRA


func total() -> int:
	return upper() + bonus() + lower()


func to_data() -> Dictionary:
	return {"boxes": boxes.duplicate(), "extras": extras}


static func from_data(d: Dictionary) -> RefCounted:
	var c := new()
	c.boxes = d.boxes.duplicate()
	c.extras = d.extras
	return c
