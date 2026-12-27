extends Node
## Game flow and interface. The rules are in rules.gd, the table in board.gd.

const Rules = preload("res://scripts/rules.gd")
const Layouts = preload("res://scripts/layouts.gd")
const Records = preload("res://scripts/records.gd")
const Board = preload("res://scripts/board.gd")
const Fireworks = preload("res://scripts/fireworks.gd")
const UI = preload("res://scripts/ui.gd")

const VARIANT_ABOUT := [
	"Match two identical tiles that are free: nothing on top, and open on the left or right. The game most people call mahjong solitaire, or Shanghai.",
	"Classic rules, but blocked tiles are face down. You see a tile only once it is free, so you plan with memory and luck.",
	"Any uncovered tile goes into a tray with seven spaces. Three of a kind clear. Fill the tray and you lose.",
	"A flat grid, also known as Shisen-Sho. Connect two identical tiles with a line through empty space that turns at most twice.",
	"Numbered levels that grow harder. Tap a free tile and it waits in a tray with four spaces until you tap its partner. Fill the tray and the level is lost. Gold tiles blast more pairs off the board, and quick matches build combos.",
]
const LEVEL_ABOUT := [
	"Forgiving deals, where matching sets open up together. Unlimited hints and shuffles.",
	"An ordinary deal: winnable, but careless matches can block you. 5 hints, 2 shuffles.",
	"Picked for how few ways there are to win. Think before each match. 2 hints, 1 shuffle.",
	"The tightest of a dozen deals. No hints, no shuffles and no undo.",
]
const LEVEL_ABOUT_TRAY := [
	"Few different tiles, and sets lie close together. Unlimited hints.",
	"More different tiles, with two sets tangled up at a time. 5 hints.",
	"Many different tiles and three sets tangled at a time. 2 hints.",
	"All 34 different tiles and the tightest of several deals. No hints and no undo.",
]
const LEVEL_ABOUT_RIVERS := [
	"Many matches are open from the start. Unlimited hints and shuffles.",
	"An ordinary deal with a fair number of matches to find. 5 hints, 2 shuffles.",
	"Few matches open at a time, so each takes a real search. 2 hints, 1 shuffle.",
	"The fewest open matches of a dozen deals. No hints, no shuffles and no undo.",
]
const HINTS := [-1, 5, 2, 0]
const SHUFFLES := [-1, 2, 1, 0]
const BLAST_HINTS := 5
const BLAST_SHUFFLES := 3
const CALLOUTS := {3: "Nice!", 5: "Great!", 8: "Excellent!", 12: "Amazing!", 16: "Incredible!", 20: "Unbelievable!"}
const TUNE := [0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24]      # semitones, one step per combo
enum Finish { AUTO, ASK, OFF }

var rules: RefCounted
var records := Records.new()
var board: Node3D
var fireworks: Control

var elapsed := 0.0
var running := false                  # the clock runs from the first move
var over := false
var hints_used := 0
var shuffles_used := 0
var chain := 0
var best_chain := 0
var score := 0
var since_match := 0.0
var finishing := false
var assured := false
var assured_declined := false
var focused := true
var testing := false                  # no saved files, no waiting

var _version := 0                     # goes up with every change to the board
var _check_task := -1
var _deal_task := -1
var _dealing := false
var _ask_after_deal := false          # open the New Game dialog at launch
var _finish_wait := 0.0
var _auto_moves := 0
var _finish_taps: Array = []          # Blast: the rest of the pair being cleared
var _scores := {}                     # move count -> score, so undo takes points back
var _called := 0                      # the combo last called out
var _callout: Control
var _chimes: Array = []
var _styled: Array = []               # style, tile back and table now showing
var _root := Control.new()
var _overlay: Control
var _overlay_closable := true
var _buttons := {}
var _title: Label
var _clock: Label
var _left: Label
var _status: Label
var _score: Label
var _combo_bar: ColorRect
var _toast: Label
var _toast_tween: Tween
var _finish_button: Button
var _sounds := {}
var _native_menu := false


func _ready() -> void:
	testing = OS.get_cmdline_user_args().has("--smoke-test")
	if testing:
		records.path = "user://smoke_test.cfg"
		DirAccess.remove_absolute(ProjectSettings.globalize_path(records.path))
	records.load_file()
	# Before styles came along these two were counted without "From the theme".
	for k in [["backs", "style_back"], ["table", "style_table"]]:
		if records.setting(k[1], -1) < 0:
			var old: int = records.setting(k[0], 0)
			records.set_setting(k[1], old + 1 if old > 0 else 0)
	_fit_window()
	board = Board.new()
	board.quick = testing
	add_child(board)
	board.tile_clicked.connect(_on_tile_clicked)
	board.clacked.connect(_on_clacked)
	_build_ui()
	_build_menu()
	_load_sounds()
	_apply_settings()
	get_window().focus_exited.connect(func(): focused = false)
	get_window().focus_entered.connect(func(): focused = true)
	get_tree().auto_accept_quit = false
	if testing:
		add_child(load("res://scripts/smoke_test.gd").new())
		return
	if not _resume():
		var last: Array = records.setting("last", [0, "turtle", Rules.Level.EASY])
		_ask_after_deal = true
		new_game(last[0], last[1], last[2],
			records.stat(last[0], "level") if last[0] == Rules.Variant_.BLAST else randi_range(1, 999999))


## Godot reports no scale on Windows, so work it out from the display setting
## (125%, 150%...), but never so large that the smallest window doesn't fit.
func _screen_scale() -> float:
	if testing and OS.get_cmdline_user_args().has("--retina"):
		return 2.0
	var screen := get_window().current_screen
	if OS.get_name() != "Windows":
		return DisplayServer.screen_get_scale(screen)
	var room := Vector2(DisplayServer.screen_get_usable_rect(screen).size) / Vector2(960, 640 + 32)
	return clampf(DisplayServer.screen_get_dpi(screen) / 96.0, 1.0, maxf(1.0, minf(room.x, room.y)))


## Scale the window and interface to suit the display.
func _fit_window() -> void:
	var w := get_window()
	var scale := _screen_scale()
	w.content_scale_factor = scale
	w.min_size = Vector2i(Vector2(960, 640) * scale)
	var area := DisplayServer.screen_get_usable_rect(w.current_screen)
	var room := area.size - Vector2i(0, int(32 * scale))      # leave space for the title bar
	w.size = Vector2i(Vector2(1280, 820) * scale).min(room)
	w.position = area.position + (area.size - w.size) / 2 + Vector2i(0, int(14 * scale))
	w.dpi_changed.connect(func():
		w.content_scale_factor = _screen_scale()
		w.min_size = Vector2i(Vector2(960, 640) * w.content_scale_factor))


# --- Building the interface ---------------------------------------------------

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UI.theme()
	layer.add_child(_root)

	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", UI.box(Color(UI.PANEL, 0.92), 0, Color.TRANSPARENT, Vector2(14, 10)))
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_root.add_child(bar)
	for b in [["new", "New Game", show_new_game], ["undo", "Undo", undo], ["redo", "Redo", redo],
			["hint", "Hint", hint], ["shuffle", "Shuffle", shuffle]]:
		_buttons[b[0]] = UI.button(b[1], b[2])
		_buttons[b[0]].focus_mode = Control.FOCUS_NONE
	_title = UI.label("", 15, UI.MUTED)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_left = UI.label("", 15, UI.MUTED)
	_score = UI.label("0 pts", 18, UI.IVORY)
	_score.tooltip_text = "Score: 100 for a match, times the combo"
	_score.mouse_filter = Control.MOUSE_FILTER_STOP
	_clock = UI.label("0:00", 21, UI.GOLD)
	_clock.custom_minimum_size.x = 74
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var right := [_left, _score, _clock]
	for b in [["records", "Records", show_records], ["options", "Options", show_options], ["help", "Help", show_help]]:
		_buttons[b[0]] = UI.button(b[1], b[2])
		_buttons[b[0]].focus_mode = Control.FOCUS_NONE
		right.append(_buttons[b[0]])
	bar.add_child(UI.row([_buttons.new, _buttons.undo, _buttons.redo, _buttons.hint, _buttons.shuffle, _title] + right))

	# Runs down while the combo can still be kept going.
	_combo_bar = ColorRect.new()
	_combo_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combo_bar.visible = false
	bar.resized.connect(func(): _combo_bar.position.y = bar.size.y)
	_root.add_child(_combo_bar)

	_status = UI.label("", 14, Color(UI.IVORY, 0.85))
	_status.add_theme_constant_override("outline_size", 5)
	_status.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55))
	_status.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_status.offset_top = -38
	_status.offset_bottom = -12
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(_status)

	_finish_button = UI.button("You can't lose from here. Finish for me", start_finishing, true)
	_finish_button.focus_mode = Control.FOCUS_NONE
	_finish_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_finish_button.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_finish_button.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_finish_button.offset_bottom = -9
	_finish_button.visible = false
	_root.add_child(_finish_button)

	_toast = UI.label("", 16)
	_toast.add_theme_stylebox_override("normal", UI.box(Color(UI.PANEL, 0.94), 18, UI.EDGE, Vector2(20, 8)))
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.offset_top = 82
	_toast.modulate.a = 0.0
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_toast)

	fireworks = Fireworks.new()
	fireworks.z_index = 50
	fireworks.burst.connect(func(): play("pair", -9.0))
	_root.add_child(fireworks)


## On a Mac the same commands also live in the real menu bar.
func _build_menu() -> void:
	if not NativeMenu.has_feature(NativeMenu.FEATURE_GLOBAL_MENU):
		return
	_native_menu = true
	var bar := MenuBar.new()
	bar.prefer_global_menu = true
	_root.add_child(bar)
	for m in [
		["Game", [["New Game...", show_new_game, KEY_N], ["Next Deal", next_deal, KEY_D], ["Restart This Deal", restart, KEY_R], [],
			["Records", show_records, KEY_B], ["Options", show_options, KEY_COMMA], [],
			["How to Play", show_help, 0], ["Credits", show_credits, 0]]],
		["Move", [["Undo", undo, KEY_Z], ["Redo", redo, KEY_Z | KEY_MASK_SHIFT], [], ["Hint", hint, KEY_H | KEY_MASK_SHIFT],
			["Shuffle", shuffle, KEY_S], ["Finish for Me", start_finishing, KEY_F]]],
	]:
		var pop := PopupMenu.new()
		pop.name = m[0]
		var actions: Array = []
		for item in m[1]:
			if item.is_empty():
				pop.add_separator()
				actions.append(Callable())
			else:
				pop.add_item(item[0], actions.size(), (item[2] | KEY_MASK_META) if item[2] else 0)
				actions.append(item[1])
		pop.id_pressed.connect(func(id):
			close_overlay()
			actions[id].call())
		bar.add_child(pop)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	var k: int = event.keycode
	if k == KEY_ESCAPE:
		if _overlay:
			if _overlay_closable:
				close_overlay()
		elif finishing:
			stop_finishing()
		else:
			_select(-1)
		return
	if _overlay:
		return
	if event.is_command_or_control_pressed():
		if _native_menu:
			return
		match k:
			KEY_N: show_new_game()
			KEY_D: next_deal()
			KEY_R: restart()
			KEY_Z:
				if event.shift_pressed: redo()
				else: undo()
			KEY_Y: redo()
			KEY_F: start_finishing()
			KEY_S: shuffle()
		return
	match k:
		KEY_H: hint()
		KEY_LEFT: undo()
		KEY_RIGHT: redo()
		KEY_F2: show_new_game()


func _load_sounds() -> void:
	for s in [["pick", ["pick_1", "pick_2"]], ["pair", ["pair_1", "pair_2", "pair_3"]], ["shuffle", ["shuffle_1"]], ["win", ["win_1"]], ["wrong", ["wrong"]],
			["callout", ["callout"]], ["blast", ["blast"]], ["fanfare", ["fanfare"]], ["lose", ["lose"]]]:
		var r := AudioStreamRandomizer.new()
		r.random_pitch = 1.08
		for f in s[1]:
			r.add_stream(-1, load("res://assets/sounds/%s.ogg" % f))
		var p := AudioStreamPlayer.new()
		p.stream = r
		p.max_polyphony = 6
		add_child(p)
		_sounds[s[0]] = p
	# Several players, so that a new note doesn't bend the ones still ringing.
	for i in 5:
		var c := AudioStreamPlayer.new()
		c.stream = load("res://assets/sounds/chime.ogg")
		add_child(c)
		_chimes.append(c)


func play(sound: String, volume := 0.0) -> void:
	if records.setting("sound", true) and not testing:
		_sounds[sound].volume_db = volume
		_sounds[sound].play()


## Climbs a scale as the combo grows.
func _chime(combo: int) -> void:
	if records.setting("sound", true) and not testing:
		var c: AudioStreamPlayer = _chimes.pop_front()
		_chimes.append(c)
		c.pitch_scale = pow(2.0, TUNE[clampi(combo - 1, 0, TUNE.size() - 1)] / 12.0)
		c.volume_db = -5.0
		c.play()


## Matched tiles have met: sounds, points and praise.
func _on_clacked(at: Vector2, combo: int, big: bool) -> void:
	play("pair")
	if big:
		play("blast")
	if combo < 1:
		return
	_chime(combo)
	_float_text(at, "+%s" % Records.commas(100 * combo), "Combo ×%d" % combo if combo > 1 else "", 30 + mini(combo, 12))
	if combo == _called:
		return                                  # more pairs from the same blast
	_called = combo
	var word: String = CALLOUTS.get(combo, "Unbelievable!" if combo > 20 and combo % 10 == 0 else "")
	if word == "" and big:
		word = "Blast!"
	if word != "":
		play("callout", -3.0)
		if is_instance_valid(_callout):
			_callout.queue_free()
		_callout = _float_text(Vector2(_root.size.x / 2, _root.size.y * 0.42), word, "", 84, 1.1)


## Words that pop up at a point, drift upwards and fade.
func _float_text(at: Vector2, text: String, under: String, size: int, seconds := 0.75) -> Control:
	var lines: Array = []
	for part in [[text, size, UI.GOLD.lightened(0.15)], [under, 19, Color.WHITE]]:
		if part[0] != "":
			var l := UI.label(part[0], part[1], part[2])
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.add_theme_constant_override("outline_size", 6 + part[1] / 6)
			l.add_theme_color_override("font_outline_color", Color(0.24, 0.08, 0.02, 0.9))
			lines.append(l)
	var box := UI.column(lines, -4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.z_index = 20
	_root.add_child(box)
	box.size = box.get_combined_minimum_size()
	var room := _root.size - box.size - Vector2(8, 40)
	box.position = (at - box.size / 2).clamp(Vector2(8, 70), Vector2(maxf(room.x, 8), maxf(room.y, 70)))
	box.pivot_offset = box.size / 2
	box.scale = Vector2.ONE * 0.3
	var tw := box.create_tween()
	tw.tween_property(box, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(box, "position:y", box.position.y - 34, seconds)
	tw.parallel().tween_property(box, "modulate:a", 0.0, 0.3).set_delay(seconds - 0.3)
	tw.tween_callback(box.queue_free)
	return box


func toast(text: String) -> void:
	_toast.text = text
	_toast.reset_size()
	_toast.position.y = maxf(82, board.below_tray() + 2)      # keep the tray in sight
	_toast.position.x = (_root.size.x - _toast.size.x) / 2
	if _toast_tween:
		_toast_tween.kill()
	_toast.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(1.9)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.4)


# --- Starting games -------------------------------------------------------------

func new_game(variant: int, layout: String, level: int, number: int) -> void:
	if _dealing:
		return
	_count_abandoned()
	_dealing = true
	finishing = false
	assured = false
	_status.text = "Shuffling the tiles..."
	if variant == Rules.Variant_.BLAST:
		var was: Array = records.setting("last", [0, "turtle", 0])
		records.set_setting("last", [variant, was[1], was[2]])     # Blast picks its own boards
		layout = Layouts.blast_level(number).layout
		level = Layouts.blast_level(number).level
	else:
		records.set_setting("last", [variant, layout, level])
	var fresh := Rules.new()
	# Hard deals are picked from many, so deal off the main thread.
	_deal_task = WorkerThreadPool.add_task(func():
		fresh.deal(variant, layout, level, number)
		_begin.call_deferred(fresh))


func _begin(fresh: RefCounted) -> void:
	WorkerThreadPool.wait_for_task_completion(_deal_task)
	_deal_task = -1
	_dealing = false
	rules = fresh
	elapsed = 0.0
	hints_used = 0
	shuffles_used = 0
	chain = 0
	best_chain = 0
	score = 0
	_scores = {0: 0}
	_auto_moves = 0
	_start_board()
	records.save_game({})
	play("shuffle")
	if _ask_after_deal:
		_ask_after_deal = false
		show_new_game()


func _start_board() -> void:
	over = false
	running = false
	finishing = false
	assured = false
	assured_declined = false
	fireworks.stop()
	_apply_style()
	board.show_board(rules)
	_changed()


func _resume() -> bool:
	var s := records.saved_game()
	if s.is_empty():
		return false
	var r := Rules.new()
	if not r.from_save(s.rules):
		return false
	rules = r
	elapsed = s.elapsed
	hints_used = s.hints
	shuffles_used = s.shuffles
	best_chain = s.chain
	score = s.get("score", 0)
	_scores = {0: score}
	_start_board()
	running = true
	toast("Welcome back. Your game is where you left it.")
	return true


func _save_progress() -> void:
	if rules and running and not over and not testing:
		records.save_game({"rules": rules.to_save(), "elapsed": elapsed, "hints": hints_used,
			"shuffles": shuffles_used, "chain": best_chain, "score": score})


## Leaving a game you had started ends a winning streak.
func _count_abandoned() -> void:
	if rules and running and not over:
		records.game_lost(rules.variant)
	running = false


func next_deal() -> void:
	if rules and rules.variant == Rules.Variant_.BLAST:
		new_game(rules.variant, "", 0, mini(rules.deal_number + 1, records.stat(rules.variant, "level")))
		close_overlay()
	elif rules:
		new_game(rules.variant, rules.layout, rules.level, randi_range(1, 999999))
		close_overlay()


## Back to the first tile. The clock keeps its time, so a restart can't be used
## to practise a deal and then claim a record.
func restart() -> void:
	if rules == null or _dealing:
		return
	close_overlay()
	stop_finishing()
	if over and rules.is_won():
		new_game(rules.variant, rules.layout, rules.level, rules.deal_number)
		return
	rules.restart()
	over = false
	chain = 0
	score = 0
	_scores = {0: 0}
	running = elapsed > 0.0
	assured = false
	assured_declined = false
	_select(-1)
	_changed()


# --- Playing --------------------------------------------------------------------

func _on_tile_clicked(i: int) -> void:
	if over or _dealing or _overlay or rules == null:
		return
	if finishing:
		stop_finishing()
		return
	if i < 0:
		_select(-1)
		return
	if rules.is_stuck():
		show_stuck()
		return
	if not rules.is_free(i):
		board.shake(i)
		play("wrong")
		toast("That tile is covered" if rules.variant == Rules.Variant_.TRAY else "That tile is blocked")
		return
	if rules.tray_size() > 0:
		_play([i])
		return
	var a: int = board.selected
	if a < 0:
		play("pick", -4.0)
		_select(i)
	elif a == i:
		_select(-1)
	elif rules.can_pair(a, i):
		_play([a, i])
	else:
		if rules.matches(a, i):
			toast("No open path between those two")
			board.shake(i)
			play("wrong")
			return
		# Not a match: say so, and carry on from the tile just clicked.
		play("wrong", -3.0)
		_select(i)


func _select(i: int) -> void:
	board.selected = i
	board.refresh()


## Carries out a legal move: two tiles, or one for a tray.
func _play(tiles: Array) -> void:
	_first_move()
	board.selected = -1
	if rules.variant == Rules.Variant_.BLAST:
		var pairs: Array = rules.tap(tiles[0])
		if pairs.is_empty():
			_picked()
		else:
			var combo := _count_chain(pairs.size())
			board.clear_triple(pairs[0], tiles[0], combo, pairs.size() > 1)
			for k in range(1, pairs.size()):
				board.take_away(pairs[k], 0.35 + 0.16 * k, combo)
	elif rules.variant == Rules.Variant_.TRAY:
		var cleared: Array = rules.take_to_tray(tiles[0])
		if cleared.is_empty():
			_picked()
		else:
			board.clear_triple(cleared, tiles[0], _count_chain())
	else:
		if rules.variant == Rules.Variant_.RIVERS:
			board.draw_path(rules.river_path(tiles[0], tiles[1]))
		rules.take_pair(tiles[0], tiles[1])
		board.take_away(tiles, 0.12 if rules.variant == Rules.Variant_.RIVERS else 0.0, _count_chain())
	_scores[rules.move_count()] = score
	_changed()


func _picked() -> void:
	play("pick")
	if rules.tray.size() == rules.tray_size() - 1 and not finishing:
		toast("One space left in the tray")


func _first_move() -> void:
	if running or over:
		return
	running = true
	if elapsed == 0.0:
		elapsed = 0.001
		records.game_started(rules.variant)


## Scores a match and returns the combo it reached, or 0 while finishing.
func _count_chain(matches := 1) -> int:
	if finishing:
		score += 100 * matches
		return 0
	chain = chain + 1 if chain > 0 and since_match <= Records.CHAIN_SECONDS else 1
	if chain == 1:
		_called = 0
	since_match = 0.0
	best_chain = maxi(best_chain, chain)
	score += 100 * chain * matches
	return chain


## Everything that follows from the board having changed.
func _changed() -> void:
	_version += 1
	assured = false
	board.refresh()
	_update_ui()
	if rules.is_won():
		_won()
	elif rules.is_stuck():
		finishing = false
		over = rules.tray_size() > 0 and not _can_undo() and not _allowed(_shuffle_limit(), shuffles_used)
		if over:
			records.game_lost(rules.variant)
			records.save_game({})
		_after(0.5, show_stuck)
	elif not finishing:
		_check_assured()


func _after(seconds: float, what: Callable) -> void:
	if testing:
		what.call()
		return
	var v := _version
	get_tree().create_timer(seconds).timeout.connect(func():
		if v == _version:
			what.call())


func _can_undo() -> bool:
	return rules != null and rules.can_undo() \
		and (rules.level != Rules.Level.EXPERT or rules.variant == Rules.Variant_.BLAST)


func undo() -> void:
	if _dealing or finishing or (over and rules.is_won()) or not _can_undo():
		return
	rules.undo()
	over = false
	chain = 0
	score = _scores.get(rules.move_count(), 0)
	board.selected = -1
	play("pick", -6.0)
	_changed()


func redo() -> void:
	if _dealing or finishing or over or rules == null or not rules.redo():
		return
	chain = 0
	score = _scores.get(rules.move_count(), score)
	board.selected = -1
	play("pick", -6.0)
	_changed()


func _allowed(limit: int, used: int) -> bool:
	return limit < 0 or used < limit


func _hint_limit() -> int:
	return BLAST_HINTS if rules.variant == Rules.Variant_.BLAST else HINTS[rules.level]


func _shuffle_limit() -> int:
	match rules.variant:
		Rules.Variant_.BLAST: return BLAST_SHUFFLES
		Rules.Variant_.TRAY: return 0
	return SHUFFLES[rules.level]


func hint() -> void:
	if rules == null or over or _dealing or finishing or _overlay:
		return
	if not _allowed(_hint_limit(), hints_used):
		toast("No hints left on this level")
		return
	var h: Array = rules.hint()
	if h.is_empty():
		return
	_first_move()
	hints_used += 1
	_select(-1)
	board.bounce(h)
	_update_ui()


func shuffle() -> void:
	if rules == null or over or _dealing or finishing or rules.variant == Rules.Variant_.TRAY:
		return
	if not _allowed(_shuffle_limit(), shuffles_used):
		toast("No shuffles left on this level")
		return
	if not rules.shuffle_rest(hash([rules.deal_number, shuffles_used, rules.remaining])):
		toast("These last tiles can't be won in any order. Try Undo.")
		return
	_first_move()
	shuffles_used += 1
	_scores[rules.move_count()] = score
	board.selected = -1
	play("shuffle")
	close_overlay()
	_changed()


# --- Finishing automatically ------------------------------------------------------

func _finish_mode() -> int:
	return records.setting("finish", Finish.ASK)


## Looks, off the main thread, for any way this game could still be lost.
func _check_assured() -> void:
	if _finish_mode() == Finish.OFF or _check_task >= 0 or testing or rules.move_count() == 0:
		return
	var copy: RefCounted = rules.snapshot()
	var v := _version
	_check_task = WorkerThreadPool.add_task(func():
		_assured_result.call_deferred(copy.victory_assured(), v))


func _assured_result(yes: bool, version: int) -> void:
	WorkerThreadPool.wait_for_task_completion(_check_task)
	_check_task = -1
	if version != _version:
		if not over and not finishing and not _dealing:
			_check_assured()
		return
	if not yes or over or _dealing or _finish_mode() == Finish.OFF:
		return
	assured = true
	if _finish_mode() == Finish.AUTO and not assured_declined and not _overlay:
		start_finishing()
	else:
		_update_ui()


func start_finishing() -> void:
	if finishing or over or _dealing or rules == null:
		return
	if not assured:
		toast("Not yet: this game can still be lost")
		return
	finishing = true
	_finish_taps = []
	_finish_wait = 0.45
	board.selected = -1
	board.refresh()
	toast(("The rest is easy." if rules.variant == Rules.Variant_.BLAST else "You can't lose from here.") + " Finishing for you...")
	_update_ui()


## A click or Esc hands the tiles back to the player.
func stop_finishing() -> void:
	if not finishing:
		return
	finishing = false
	assured_declined = true
	assured = true
	toast("Over to you")
	_update_ui()


func _finish_step() -> void:
	_auto_moves += 1
	if rules.variant == Rules.Variant_.BLAST:
		if _finish_taps.is_empty():
			_finish_taps = rules.finish_taps()
		_play([_finish_taps.pop_front()])
	elif rules.variant == Rules.Variant_.TRAY:
		_play([rules._tray_choice(rules.alive, rules._tray_counts(), RandomNumberGenerator.new())])
	else:
		_play(rules.available_pairs()[0])


func _process(delta: float) -> void:
	if finishing:
		_finish_wait -= delta
		if _finish_wait <= 0.0:
			_finish_wait = 0.13
			_finish_step()
	if running and not over and focused and _overlay == null:
		elapsed += delta
		since_match += delta
	var left := 1.0 - since_match / Records.CHAIN_SECONDS if chain > 1 and not over and not finishing else 0.0
	_combo_bar.visible = left > 0.0
	if left > 0.0:
		_combo_bar.size = Vector2(_root.size.x * left, 5)
		_combo_bar.position.x = (_root.size.x - _combo_bar.size.x) / 2
		_combo_bar.color = UI.GOLD.lerp(Color(1.0, 0.36, 0.16), clampf((chain - 2) / 10.0, 0, 1))
	var text := Records.clock(elapsed).get_slice(".", 0)
	if _clock.text != text:
		_clock.text = text


func _update_ui() -> void:
	if rules == null:
		return
	var tray: bool = rules.variant == Rules.Variant_.TRAY
	var blast: bool = rules.variant == Rules.Variant_.BLAST
	_title.text = "%s  ·  %s  ·  %s" % [Records.VARIANTS[rules.variant], Layouts.info(rules.layout).name, Records.LEVELS[rules.level]]
	if blast:
		_title.text = "Level %d  ·  %s" % [rules.deal_number, Records.LEVELS[rules.level]]
	_left.text = "%d tiles" % rules.remaining
	_score.text = "%s pts" % Records.commas(score)
	var h := _hint_limit()
	var s := _shuffle_limit()
	_buttons.hint.text = "Hint" if h <= 0 else "Hint (%d)" % (h - hints_used)
	_buttons.shuffle.text = "Shuffle" if s <= 0 else "Shuffle (%d)" % (s - shuffles_used)
	_buttons.shuffle.visible = not tray
	_buttons.undo.disabled = finishing or over or not _can_undo()
	_buttons.redo.disabled = finishing or over or not rules.can_redo()
	_buttons.hint.disabled = finishing or over or not _allowed(h, hints_used)
	_buttons.shuffle.disabled = finishing or over or not _allowed(s, shuffles_used)
	_finish_button.text = "The rest is easy. Finish for me" if blast else "You can't lose from here. Finish for me"
	_finish_button.visible = assured and not finishing and not over
	_status.visible = not _finish_button.visible      # they share the bottom line
	_status.text = "%s %d.  %s" % ["Level" if blast else "Deal", rules.deal_number, _deal_difficulty()]


## What the simulated games said about this particular deal, in plain words.
func _deal_difficulty() -> String:
	if rules.variant == Rules.Variant_.RIVERS:
		var n: int = rules.available_pairs().size()
		return "%d %s open right now." % [n, "match is" if n == 1 else "matches are"]
	var p := roundi(rules.forgiving * 100)
	var word := "Very forgiving" if p >= 70 else "Forgiving" if p >= 45 else "Tricky" if p >= 20 else "Hard" if p >= 8 else "Brutal"
	var how := "almost never clears it" if p < 2 else "clears it nearly every time" if p > 97 else "clears it about %d%% of the time" % p
	return "%s: careless play %s. A solution always exists." % [word, how]


# --- Winning and getting stuck ------------------------------------------------------

func _won() -> void:
	finishing = false
	over = true
	running = false
	var helped := hints_used > 0 or shuffles_used > 0
	var broken: Array = records.game_won(rules.variant, rules.layout, rules.level, elapsed, best_chain, helped,
		score, rules.deal_number)
	records.save_game({})
	_update_ui()
	_after(1.0, func(): show_won(broken, helped))


func show_won(broken: Array, helped: bool) -> void:
	var blast: bool = rules.variant == Rules.Variant_.BLAST
	play("fanfare" if blast or not broken.is_empty() else "win")
	var parts: Array = []
	if broken.is_empty():
		parts.append(_center(UI.label("Level %d cleared" % rules.deal_number if blast else "Board cleared", 30, UI.GOLD)))
	else:
		parts.append(_center(UI.label("Congratulations! New record%s" % ("s" if broken.size() > 1 else ""), 30, UI.GOLD)))
		for b in broken:
			var name := UI.label(b[0], 17)
			name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var line := UI.row([name, UI.label(b[2], 14, UI.MUTED), UI.label(b[1], 21, UI.GOLD)], 14)
			var p := PanelContainer.new()
			p.add_theme_stylebox_override("panel", UI.box(UI.RAISED, 8, UI.EDGE, Vector2(16, 8)))
			p.add_child(line)
			parts.append(p)
	parts.append(_center(UI.label("%s points" % Records.commas(score), 24)))
	parts.append(_center(UI.label("%s, %s, %s in %s. Biggest combo %d." % ["Blast level %d" % rules.deal_number if blast else Records.VARIANTS[rules.variant],
		Layouts.info(rules.layout).name, Records.LEVELS[rules.level], Records.clock(elapsed), best_chain], 16)))
	var best := records.best_time(rules.variant, rules.layout, rules.level)
	if helped:
		parts.append(_center(UI.label("Times count as records only without hints or shuffles.", 14, UI.MUTED)))
	elif broken.is_empty() and not blast and best > 0.0:
		parts.append(_center(UI.label("Your best here is %s" % Records.clock(best), 14, UI.MUTED)))
	parts.append(_center(UI.row([UI.button("Next Level" if blast else "Play Another", next_deal, true), UI.button("New Game...", show_new_game),
		UI.button("Close", close_overlay)], 10)))
	var content := UI.column(parts, 12)
	content.custom_minimum_size.x = 470
	open_overlay(content, 0.35)
	var when: int = records.setting("fireworks", 0)
	if when == 1 or (when == 0 and not broken.is_empty()):
		fireworks.launch(16 if not broken.is_empty() else 7)


func show_stuck() -> void:
	play("lose")
	var tray: bool = rules.tray_size() > 0
	var actions: Array = []
	if _can_undo():
		actions.append(UI.button("Undo", func(): close_overlay(); undo(), true))
	if _allowed(_shuffle_limit(), shuffles_used):
		actions.append(UI.button("Shuffle the Rest", shuffle))
	actions.append(UI.button("Try This Level Again" if rules.variant == Rules.Variant_.BLAST else "Restart This Deal", restart))
	actions.append(UI.button("New Game...", show_new_game))
	open_overlay(UI.column([
		_center(UI.label("The tray is full" if tray else "No matches left", 28, UI.GOLD)),
		_center(UI.label("%d tiles were still on the board." % rules.remaining, 16)),
		_center(UI.row(actions, 10))], 14), 0.45)


# --- Overlays -----------------------------------------------------------------------

func _center(c: Control) -> Control:
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return c


func open_overlay(content: Control, dim := 0.6, closable := true) -> void:
	close_overlay()
	_overlay_closable = closable
	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, dim)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.gui_input.connect(func(e):
		if closable and e is InputEventMouseButton and e.pressed:
			close_overlay())
	_overlay.add_child(shade)
	var mid := CenterContainer.new()
	mid.set_anchors_preset(Control.PRESET_FULL_RECT)
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel := PanelContainer.new()
	panel.add_child(content)
	mid.add_child(panel)
	_overlay.add_child(mid)
	_root.add_child(_overlay)


func close_overlay() -> void:
	if _overlay == null:
		return
	_overlay.queue_free()
	_overlay = null
	fireworks.stop()
	# The finish offer may have come up while a dialog was open.
	if assured and not finishing and not over and _finish_mode() == Finish.AUTO and not assured_declined:
		start_finishing()


func _heading(text: String) -> Control:
	return UI.label(text, 24, UI.GOLD)


func _section(text: String) -> Control:
	return UI.label(text, 13, UI.MUTED)


func show_new_game() -> void:
	if _dealing:
		return
	var last: Array = records.setting("last", [0, "turtle", 0])
	var pick := {"variant": last[0], "layout": last[1], "level": last[2], "number": records.stat(Rules.Variant_.BLAST, "level")}
	var seed_box := LineEdit.new()
	seed_box.placeholder_text = "random"
	seed_box.max_length = 9
	seed_box.custom_minimum_size.x = 110
	var body := UI.column([], 10)
	body.custom_minimum_size.x = 860
	var fill := [null]
	fill[0] = func():
		for c in body.get_children():
			body.remove_child(c)
			if c.get_meta("keep", false) == false:
				c.queue_free()
		body.add_child(_heading("New Game"))
		body.add_child(_section("VARIANT"))
		body.add_child(_choices(Records.VARIANTS, pick.variant, func(i):
			var was_grid: bool = pick.variant == Rules.Variant_.RIVERS
			pick.variant = i
			if (i == Rules.Variant_.RIVERS) != was_grid:
				pick.layout = "medium" if i == Rules.Variant_.RIVERS else "turtle"
			fill[0].call()))
		body.add_child(_about(VARIANT_ABOUT[pick.variant]))
		if pick.variant == Rules.Variant_.BLAST:
			_blast_picker(body, pick, func(): fill[0].call())
			return
		var rivers: bool = pick.variant == Rules.Variant_.RIVERS
		var ids: Array = Layouts.GRID_ORDER if rivers else Layouts.ORDER
		body.add_child(_section("BOARD"))
		var grid := GridContainer.new()
		grid.columns = 3 if rivers else 5
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		for id in ids:
			grid.add_child(_board_card(id, id == pick.layout, func():
				pick.layout = id
				fill[0].call()))
		body.add_child(grid)
		var info := Layouts.info(pick.layout)
		body.add_child(_about("%s: %s" % [["", "Easiest", "Easy", "Moderate", "Hard", "Hardest"][info.stars], info.about]))
		body.add_child(_section("DIFFICULTY"))
		body.add_child(_choices(Records.LEVELS, pick.level, func(i):
			pick.level = i
			fill[0].call()))
		body.add_child(_about([LEVEL_ABOUT, LEVEL_ABOUT, LEVEL_ABOUT_TRAY, LEVEL_ABOUT_RIVERS][pick.variant][pick.level]
			+ " Every deal can be won."))
		var best := records.best_time(pick.variant, pick.layout, pick.level)
		var note := UI.label("Your best: %s" % Records.clock(best) if best > 0.0 else "No record here yet", 14, UI.MUTED)
		if seed_box.get_parent():
			seed_box.get_parent().remove_child(seed_box)
		var start := UI.button("Deal", func():
			var n := seed_box.text.to_int()
			var p := pick.duplicate()
			close_overlay()
			new_game(p.variant, p.layout, p.level, n if n > 0 else randi_range(1, 999999)), true)
		body.add_child(UI.row([UI.label("Deal number", 14, UI.MUTED), seed_box, note, UI.spacer(),
			UI.button("Cancel", close_overlay), start], 10))
	fill[0].call()
	open_overlay(body)


## The Blast half of the New Game dialog: twenty levels at a time.
func _blast_picker(body: Control, pick: Dictionary, refill: Callable) -> void:
	var open := records.stat(Rules.Variant_.BLAST, "level")
	var first: int = pick.get("first", (open - 1) / 20 * 20 + 1)
	body.add_child(_section("LEVEL"))
	var grid := GridContainer.new()
	grid.columns = 10
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	for n in range(first, first + 20):
		var b := UI.button(str(n), func():
			pick.number = n
			refill.call())
		b.toggle_mode = true
		b.set_pressed_no_signal(n == pick.number)
		b.disabled = n > open
		b.custom_minimum_size.y = 46
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(b)
	body.add_child(grid)
	var flip := func(by: int):
		pick.first = first + by
		refill.call()
	var back := UI.button("Earlier Levels", flip.bind(-20))
	back.disabled = first == 1
	var on := UI.button("Later Levels", flip.bind(20))
	on.disabled = first + 20 > open
	body.add_child(UI.row([back, on]))
	var level := Layouts.blast_level(pick.number)
	body.add_child(_about("Level %d is %s, %s, with %d tiles. Clear a level to open the next. Every fifth level is harder, and every tenth harder still. 5 hints, 3 shuffles and unlimited undo on each level. Every level can be won."
		% [pick.number, Layouts.info(level.layout).name, Records.LEVELS[level.level].to_lower(), Layouts.slots(level.layout).size()]))
	body.add_child(_section("THEME"))
	body.add_child(_theme_picker(true, refill))
	var high := records.stat(Rules.Variant_.BLAST, "score")
	body.add_child(UI.row([UI.label("Your high score: %s" % Records.commas(high) if high else "No record here yet", 14, UI.MUTED), UI.spacer(),
		UI.button("Cancel", close_overlay), UI.button("Play Level %d" % pick.number, func():
			close_overlay()
			new_game(Rules.Variant_.BLAST, "", 0, pick.number), true)], 10))


func _about(text: String) -> Label:
	var l := UI.label(text, 14, Color(UI.IVORY, 0.85), 860)
	l.custom_minimum_size.y = 42
	return l


func _choices(names: Array, current: int, chosen: Callable) -> Control:
	var h := UI.row([])
	for i in names.size():
		var b := UI.button(names[i], func(): chosen.call(i))
		b.toggle_mode = true
		b.set_pressed_no_signal(i == current)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(b)
	return h


func _board_card(id: String, current: bool, chosen: Callable) -> Button:
	var info := Layouts.info(id)
	var b := UI.button("", chosen)
	b.toggle_mode = true
	b.set_pressed_no_signal(current)
	b.custom_minimum_size = Vector2(0, 58)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pips := UI.Pips.new(info.stars)
	var text := UI.column([UI.label(info.name, 15), UI.row([pips, UI.label("%d" % Layouts.slots(id).size(), 12, UI.MUTED)], 6)], 2)
	text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	for c in [text] + text.get_children():
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(text)
	return b


func show_options() -> void:
	var rows := UI.column([_heading("Options")], 12)
	rows.custom_minimum_size.x = 860
	var blast: bool = rules != null and rules.variant == Rules.Variant_.BLAST
	rows.add_child(_section("THEME FOR BLAST" if blast else "THEME FOR EVERY MODE EXCEPT BLAST"))
	rows.add_child(_theme_picker(blast, show_options))
	rows.add_child(_option("When victory is assured", "Kicks in only when no possible play can lose, or in Blast when it is sure to clear the rest. The clock keeps running while it does.",
		["Finish for me", "Ask me first", "Let me play it out"], "finish", Finish.ASK))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 12)
	grid.add_child(_option("Match animation", "", ["Full", "Simple"], "effects", 0))
	grid.add_child(_option("Fireworks", "", ["For new records", "For every win", "Never"], "fireworks", 0))
	grid.add_child(_option("Tile faces", "For the Classic and Blossom themes.", ["Traditional", "With numbers and letters"], "labels", 0))
	grid.add_child(_option("Blocked tiles", "", ["Shaded", "Same as the rest"], "shade", 0))
	grid.add_child(_option("Tile backs", "", ["From the theme"] + Board.BACKS.keys(), "style_back", 0))
	grid.add_child(_option("Background", "", ["From the theme"] + Board.TABLES.keys(), "style_table", 0))
	grid.add_child(_option("Sound", "", ["On", "Off"], "mute", 0))
	rows.add_child(grid)
	rows.add_child(_center(UI.button("Done", close_overlay, true)))
	open_overlay(rows, 0.45)


func _option(title: String, about: String, names: Array, key: String, fallback: int) -> Control:
	var o := OptionButton.new()
	for n in names:
		o.add_item(n)
	o.selected = clampi(records.setting(key, fallback), 0, names.size() - 1)
	o.custom_minimum_size.x = 210
	o.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	o.item_selected.connect(func(i):
		records.set_setting(key, i)
		_apply_settings())
	var words := [UI.label(title, 16)]
	if about != "":
		words.append(UI.label(about, 13, UI.MUTED, 170 if about.length() < 60 else 560))
	var left := UI.column(words, 2)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var line := UI.row([left, o], 16)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return line


## Blast remembers its own theme; the other modes share one.
func _theme_name(blast: bool) -> String:
	var name: String = records.setting("blast_theme", "Garden") if blast else Board.STYLES.keys()[records.setting("style", 0)]
	return name if Board.STYLES.has(name) else "Classic"


## The themes side by side, each with a few of its tiles.
func _theme_picker(blast: bool, chosen: Callable) -> Control:
	var h := UI.row([])
	for name in Board.STYLES:
		var b := UI.button(name, func():
			if blast:
				records.set_setting("blast_theme", name)
			else:
				records.set_setting("style", Board.STYLES.keys().find(name))
			_apply_settings()
			chosen.call())
		b.icon = load("res://assets/styles/previews/%s.png" % name.to_lower())
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.toggle_mode = true
		b.set_pressed_no_signal(name == _theme_name(blast))
		b.custom_minimum_size = Vector2(0, 92)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(b)
	return h


func _apply_style() -> void:
	var style := _theme_name(rules != null and rules.variant == Rules.Variant_.BLAST)
	var want := [style, ([""] + Board.BACKS.keys())[records.setting("style_back", 0)],
		([""] + Board.TABLES.keys())[records.setting("style_table", 0)]]
	if want != _styled:
		_styled = want
		board.set_style(want[0], want[1], want[2])


func _apply_settings() -> void:
	records.set_setting("sound", records.setting("mute", 0) == 0)
	_apply_style()
	board.effects = records.setting("effects", 0) == 0
	board.shade_blocked = records.setting("shade", 0) == 0
	if board.labels != (records.setting("labels", 0) == 1):
		board.set_labels(not board.labels)
	board.refresh()
	if rules and not over and not finishing:
		if _finish_mode() == Finish.OFF:
			assured = false
		else:
			assured_declined = false
			_check_assured()
		_update_ui()


func show_records(tab := -1) -> void:
	var v: int = tab if tab >= 0 else (rules.variant if rules else 0)
	var body := UI.column([_heading("Records"), _choices(Records.VARIANTS, v, func(i): show_records(i))], 12)
	body.custom_minimum_size.x = 860
	var q := records.quickest(v)
	var played := records.stat(v, "played")
	var won := records.stat(v, "won")
	var facts := [
		["Quickest game", Records.clock(q.time) if q else "none yet", "%s, %s" % [Layouts.info(q.layout).name, Records.LEVELS[q.level]] if q else ""],
		["High score", Records.commas(records.stat(v, "score")), "in one game"],
		["Winning streak", str(records.stat(v, "best_streak")), "now %d" % records.stat(v, "streak")],
		["Biggest combo", str(records.stat(v, "best_chain")), "under %d s apart" % int(Records.CHAIN_SECONDS)],
		["Games won", str(won), "of %d played" % maxi(played, won)],
	]
	var blast := v == Rules.Variant_.BLAST
	if blast:
		facts[0][2] = "Level %d" % q.number if q else ""
		facts.push_front(["Level reached", str(records.stat(v, "level")), ""])
	var cards := UI.row([], 10)
	for f in facts:
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", UI.box(UI.RAISED, 8, UI.EDGE, Vector2(14, 10)))
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.add_child(UI.column([UI.label(f[0], 13, UI.MUTED), UI.label(f[1], 24, UI.GOLD), UI.label(f[2], 12, UI.MUTED)], 0))
		cards.add_child(p)
	body.add_child(cards)
	if not blast:
		body.add_child(_times_table(v))
	body.add_child(_center(UI.row([UI.button("Clear All Records...", _confirm_clear), UI.button("Done", close_overlay, true)], 10)))
	open_overlay(body)


func _times_table(v: int) -> Control:
	var out := UI.column([_section("FASTEST WINS, WITHOUT HINTS OR SHUFFLES")], 12)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 5)
	for h in ["Board"] + Records.LEVELS:
		var l := UI.label(h, 13, UI.MUTED)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(l)
	for id in (Layouts.GRID_ORDER if v == Rules.Variant_.RIVERS else Layouts.ORDER):
		grid.add_child(UI.label(Layouts.info(id).name))
		for lv in 4:
			var t := records.best_time(v, id, lv)
			grid.add_child(UI.label(Records.clock(t) if t > 0.0 else "-", 15, UI.IVORY if t > 0.0 else Color(UI.MUTED, 0.5)))
	out.add_child(grid)
	return out


func _confirm_clear() -> void:
	open_overlay(UI.column([_center(UI.label("Clear all records and statistics?", 22, UI.GOLD)),
		_center(UI.label("This can't be undone. Your Blast levels stay open.", 15)),
		_center(UI.row([UI.button("Keep Them", show_records, true), UI.button("Clear", func():
			records.clear_records()
			show_records())], 10))], 14))


func show_help() -> void:
	var body := UI.column([_heading("How to Play")], 10)
	body.custom_minimum_size.x = 900
	for i in Records.VARIANTS.size():
		body.add_child(UI.column([UI.label(Records.VARIANTS[i], 16, UI.GOLD), UI.label(VARIANT_ABOUT[i], 14, UI.IVORY, 900)], 1))
	body.add_child(UI.label("Any flower matches any other flower, and any season any other season. All other tiles need an identical partner.", 14, UI.IVORY, 900))
	body.add_child(UI.label("A match scores 100 points. Match again within %d seconds, while the bar under the toolbar lasts, and the combo multiplies them: 200, 300 and so on." % int(Records.CHAIN_SECONDS), 14, UI.IVORY, 900))
	body.add_child(UI.label("The dots on each board show how hard its shape is, from one to five. The line at the bottom rates the exact deal: the game plays it many times over, carelessly, and tells you how often that works.", 14, UI.IVORY, 900))
	var mod := "Cmd" if OS.get_name() == "macOS" else "Ctrl"
	body.add_child(UI.label("Keys: H hint, Left and Right undo and redo, %s+N new game, %s+D next deal, %s+R restart, %s+F finish when victory is assured, Esc close." % [mod, mod, mod, mod], 14, UI.MUTED, 900))
	body.add_child(_center(UI.row([UI.button("Credits", show_credits), UI.button("Done", close_overlay, true)], 10)))
	open_overlay(body)


func show_credits() -> void:
	open_overlay(UI.column([_heading("Credits"),
		UI.label("Tile model: \"Mahjong\" by tsutomu.saito (sketchfab.com/tsutomu.saito), licensed CC BY 4.0. One tile was taken from the set and given new face art.", 14, UI.IVORY, 620),
		UI.label("Tile faces: SVG Oblique illustrations of Mahjong tiles by Cangjie6 and others (Wikimedia Commons), via the Perth Mahjong Society, licensed CC BY-SA 4.0. Cropped to the face, with optional numbers and letters added.", 14, UI.IVORY, 620),
		UI.label("Garden, Ocean and Bakery pictures: Noto Emoji by Google (github.com/googlefonts/noto-emoji), SIL Open Font License 1.1. Midnight faces: riichi-mahjong-tiles by FluffyStuff, CC0.", 14, UI.IVORY, 620),
		UI.label("Sounds: Casino Audio by Kenney (kenney.nl), CC0, via Jarajara by John Morris. Chimes, fanfare and blast were made for this game.", 14, UI.IVORY, 620),
		UI.label("Made with Godot Engine (godotengine.org/license).", 14, UI.IVORY, 620),
		_center(UI.button("Done", close_overlay, true))], 12))


# --- Leaving ----------------------------------------------------------------------

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit_game(0)
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_save_progress()


func quit_game(code: int) -> void:
	_save_progress()
	for t in [_check_task, _deal_task]:
		if t >= 0:
			WorkerThreadPool.wait_for_task_completion(t)
	get_tree().quit(code)
