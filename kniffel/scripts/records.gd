extends RefCounted
## Settings, records and finished sheets, kept in one small file on this computer.

const PER_SHEET := 6
const SHEETS := 30                # older ones are thrown away

var path := "user://soli_kniffel.cfg"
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


func record(key: String) -> int:
	return _cfg.get_value("records", key, 0)


## {won, lost, drawn} against one level of the computer.
func tally(level: int) -> Dictionary:
	return _cfg.get_value("against", str(level), {"won": 0, "lost": 0, "drawn": 0})


## Files a finished game of yours. `against` is the computer's total, or -1 without one.
## Returns the records it broke as [title, value, detail].
func file_game(total: int, against: int, level: int) -> Array:
	var broken: Array = []
	var first := record("games") == 0
	_raise("score", total, "Highest score", "%d points", broken)
	if against >= 0:
		var t := tally(level).duplicate()
		var how := "won" if total > against else "lost" if total < against else "drawn"
		t[how] += 1
		_cfg.set_value("against", str(level), t)
		var streak := record("streak_now") + 1 if how == "won" else 0
		_cfg.set_value("records", "streak_now", streak)
		if how == "won":
			_raise("margin", total - against, "Biggest win", "by %d", broken)
			_raise("streak", streak, "Longest winning streak", "%d games", broken)
	_cfg.set_value("records", "games", record("games") + 1)
	save_file()
	return [] if first else broken          # everything is a record the first time


func _raise(key: String, value: int, title: String, form: String, broken: Array) -> void:
	var old := record(key)
	if value <= old:
		return
	_cfg.set_value("records", key, value)
	if key != "streak" or value >= 2:
		broken.append([title, form % value, "it was " + form % old if old else ""])


func clear() -> void:
	for section in ["records", "against"]:
		if _cfg.has_section(section):
			_cfg.erase_section(section)
	save_file()


# --- Finished sheets ----------------------------------------------------------------

## Newest last: {names, games}. A game is one column for each name.
func sheets() -> Array:
	return _cfg.get_value("block", "sheets", [])


## Writes a finished game in the next free column, on a new sheet when the last is full.
func add_to_block(names: Array, columns: Array) -> void:
	var all := sheets()
	if all.is_empty() or all[-1].games.size() >= PER_SHEET or all[-1].names != names:
		all.append({"names": names.duplicate(), "games": []})
	all[-1].games.append(columns)
	while all.size() > SHEETS:
		all.pop_front()
	_cfg.set_value("block", "sheets", all)
	save_file()
