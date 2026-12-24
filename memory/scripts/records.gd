extends RefCounted
## Settings and personal bests, kept in one small file on this computer.

const Modes = preload("res://scripts/modes.gd")

var path := "user://soli_memory.cfg"
var _cfg := ConfigFile.new()


func load_file() -> void:
	_cfg.load(path)


func save_file() -> void:
	_cfg.save(path)


func setting(key: String, fallback: Variant) -> Variant:
	return _cfg.get_value("settings", key, fallback)


func set_setting(key: String, value: Variant) -> void:
	_cfg.set_value("settings", key, value)
	save_file()


## {turns, seconds} for a card game, {rounds} for the others, or {}.
func best(mode: String, level: int) -> Dictionary:
	return _cfg.get_value("best", "%s/%d" % [mode, level], {})


func played(mode: String) -> int:
	return _cfg.get_value("played", mode, 0)


func count_game(mode: String) -> void:
	_cfg.set_value("played", mode, played(mode) + 1)
	save_file()


## Files a finished card game and returns the records it broke, as [title, value, detail].
func cards_won(mode: String, level: int, turns: int, seconds: float) -> Array:
	var old := best(mode, level)
	var now := old.duplicate()
	var broken: Array = []
	var game := "%s, %s" % [Modes.INFO[mode].name, Modes.LEVELS[level]]
	if old.is_empty() or turns < old.turns:
		now.turns = turns
		broken.append(["Fewest turns", str(turns), "your first time at %s" % game if old.is_empty() else "it was %d" % old.turns])
	if old.is_empty() or seconds < old.seconds:
		now.seconds = seconds
		broken.append(["Quickest game", clock(seconds), "" if old.is_empty() else "it was %s" % clock(old.seconds)])
	_cfg.set_value("best", "%s/%d" % [mode, level], now)
	save_file()
	return broken


func rounds_done(mode: String, level: int, rounds: int) -> Array:
	var old: int = best(mode, level).get("rounds", 0)
	if rounds <= old:
		return []
	_cfg.set_value("best", "%s/%d" % [mode, level], {"rounds": rounds})
	save_file()
	return [["Most rounds", str(rounds), "your first time at %s, %s" % [Modes.INFO[mode].name, Modes.LEVELS[level]] if old == 0 else "it was %d" % old]]


func clear() -> void:
	for section in ["best", "played"]:
		if _cfg.has_section(section):
			_cfg.erase_section(section)
	save_file()


static func clock(seconds: float) -> String:
	var t := int(seconds)
	return "%d:%02d" % [t / 60, t % 60]
