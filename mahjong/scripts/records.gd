extends RefCounted
## Settings, statistics and records, kept in one small file on this computer.

const Rules = preload("res://scripts/rules.gd")
const Layouts = preload("res://scripts/layouts.gd")

const VARIANTS := ["Classic", "Hidden Tiles", "Triple Tray", "Four Rivers", "Blast"]
const LEVELS := ["Easy", "Medium", "Hard", "Expert"]
## A match this soon after the last one keeps a combo going.
const CHAIN_SECONDS := 5.0

var path := "user://soli_mahjong.cfg"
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


func saved_game() -> Dictionary:
	return _cfg.get_value("game", "saved", {})


func save_game(d: Dictionary) -> void:
	_cfg.set_value("game", "saved", d)
	save_file()


func stat(variant: int, key: String) -> int:
	return _cfg.get_value("stats", "%d/%s" % [variant, key], 1 if key == "level" else 0)


func _bump(variant: int, key: String, to: int) -> void:
	_cfg.set_value("stats", "%d/%s" % [variant, key], to)


func game_started(variant: int) -> void:
	_bump(variant, "played", stat(variant, "played") + 1)
	save_file()


func game_lost(variant: int) -> void:
	_bump(variant, "streak", 0)
	save_file()


## Fastest time in seconds, or 0.0 if there is none.
func best_time(variant: int, layout: String, level: int) -> float:
	return _cfg.get_value("times", "%d/%s/%d" % [variant, layout, level], 0.0)


## Quickest win in a variant on any board: {time, layout, level} or {}.
func quickest(variant: int) -> Dictionary:
	return _cfg.get_value("quickest", str(variant), {})


## Files a win and returns the records it broke, as [title, value, detail].
## Times count only without hints and shuffles. Undo is fine.
func game_won(variant: int, layout: String, level: int, seconds: float, chain: int, helped: bool,
		score := 0, number := 0) -> Array:
	var broken: Array = []
	_bump(variant, "won", stat(variant, "won") + 1)
	var streak := stat(variant, "streak") + 1
	_bump(variant, "streak", streak)
	if not helped:
		var q := quickest(variant)
		if q.is_empty() or seconds < q.time:
			_cfg.set_value("quickest", str(variant), {"time": seconds, "layout": layout, "level": level, "number": number})
			broken.append(["Quickest %s game" % VARIANTS[variant], clock(seconds),
				"" if q.is_empty() else "was %s" % clock(q.time)])
		var old := best_time(variant, layout, level)
		if variant != Rules.Variant_.BLAST and (old == 0.0 or seconds < old):
			_cfg.set_value("times", "%d/%s/%d" % [variant, layout, level], seconds)
			broken.append(["Fastest %s, %s" % [Layouts.info(layout).name, LEVELS[level]], clock(seconds),
				"" if old == 0.0 else "was %s" % clock(old)])
	var best_streak := stat(variant, "best_streak")
	if streak > best_streak:
		_bump(variant, "best_streak", streak)
		if streak > 1:
			broken.append(["Longest winning streak", "%d in a row" % streak,
				"" if best_streak < 2 else "was %d" % best_streak])
	var best_chain := stat(variant, "best_chain")
	if chain > best_chain:
		_bump(variant, "best_chain", chain)
		if chain >= 5:
			broken.append(["Biggest combo", "%d matches" % chain,
				"" if best_chain == 0 else "was %d" % best_chain])
	var high := stat(variant, "score")
	if score > high:
		_bump(variant, "score", score)
		if high > 0:
			broken.append(["High score", commas(score), "was %s" % commas(high)])
	if variant == Rules.Variant_.BLAST:
		_bump(variant, "level", maxi(stat(variant, "level"), number + 1))
	save_file()
	return broken


## Blast levels stay unlocked.
func clear_records() -> void:
	var level := stat(Rules.Variant_.BLAST, "level")
	for section in ["stats", "times", "quickest"]:
		if _cfg.has_section(section):
			_cfg.erase_section(section)
	_bump(Rules.Variant_.BLAST, "level", level)
	save_file()


static func commas(n: int) -> String:
	var t := str(n)
	for i in range(t.length() - 3, 0, -3):
		t = t.insert(i, ",")
	return t


static func clock(seconds: float) -> String:
	var t := int(seconds)
	if t >= 3600:
		return "%d:%02d:%02d" % [t / 3600, t / 60 % 60, t % 60]
	return "%d:%02d.%d" % [t / 60, t % 60, int(fmod(seconds, 1.0) * 10)]
