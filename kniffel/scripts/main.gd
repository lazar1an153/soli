extends Node
## The game around the table: whose turn it is, the computer's moves, panels and records.

const Rules = preload("res://scripts/rules.gd")
const Column = preload("res://scripts/column.gd")
const Solver = preload("res://scripts/solver.gd")
const Records = preload("res://scripts/records.gd")
const Fireworks = preload("res://scripts/fireworks.gd")
const Tray = preload("res://scripts/tray.gd")
const Sheet = preload("res://scripts/sheet.gd")
const UI = preload("res://scripts/ui.gd")
const THROWS := 3
enum {COMPUTER, FRIEND, ALONE}

var records := Records.new()
var solver := Solver.new()
var tray: Node3D
var sheet: Control
var fireworks: Control
var testing := false

var rival := COMPUTER
var level := 1
var players: Array = []            # {name, col, pen, computer}
var turn := 0                      # whose turn
var throws := 0                    # throws made this turn
var over := true
var helped := false                # a tip was used, so the game doesn't count for records
var starter := 0                   # who began the last game; the other begins the next

var pace := 1.0                    # below 1 the computer thinks more briefly
var _news := ""                    # what the computer just did, shown until you throw
var _run := 0                      # goes up with every new game; the computer's old moves then stop
var _root := Control.new()
var _bar: HBoxContainer
var _status: Label
var _roll: Button
var _tip: Button
var _dots: Control
var _overlay: Control
var _banner: Label
var _banner_tween: Tween
var _sounds := {}


class Dots extends Control:
	var used := 0:
		set(v):
			used = v
			queue_redraw()

	func _init() -> void:
		custom_minimum_size = Vector2(74, 24)
		size_flags_vertical = SIZE_SHRINK_CENTER

	func _draw() -> void:
		for i in 3:
			var c := Vector2(13 + i * 24, 12)
			if i < used:
				draw_circle(c, 8, UI.YELLOW, true, -1, true)
			else:
				draw_circle(c, 7, Color(UI.CREAM, .55), false, 2, true)


func _ready() -> void:
	testing = OS.get_cmdline_user_args().has("--smoke-test")
	if testing:
		records.path = "user://smoke_test.cfg"
		DirAccess.remove_absolute(ProjectSettings.globalize_path(records.path))
	records.load_file()
	_fit_window()
	tray = Tray.new()
	add_child(tray)
	tray.die_clicked.connect(_on_die)
	tray.knocked.connect(_on_knock)
	tray.set_dice(records.setting("dice", "Ivory"))
	tray.set_felt(records.setting("felt", "Green"))
	_build()
	_build_menu()
	for file in ["hit_0", "hit_1", "hit_2", "clack_0", "clack_1", "clack_2", "rattle", "tap", "click", "write", "cross", "good", "kniffel", "win", "lose", "burst"]:
		var p := AudioStreamPlayer.new()
		p.stream = load("res://assets/sounds/%s.wav" % file)
		p.max_polyphony = 4
		add_child(p)
		_sounds[file] = p
	rival = records.setting("rival", COMPUTER)
	level = records.setting("level", 1)
	_set_table()
	show_setup()
	if testing:
		add_child(load("res://scripts/smoke_test.gd").new())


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


func _build() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UI.theme()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_root)
	sheet = Sheet.new()
	sheet.picked.connect(_on_box)
	_root.add_child(sheet)
	_bar = UI.row([UI.button("New game", show_setup), UI.button("Sheets", show_block), UI.button("Records", show_records),
		UI.button("Options", show_options), UI.button("Rules", show_help)], 8)
	for b in _bar.get_children():
		b.focus_mode = Control.FOCUS_NONE
	_root.add_child(_bar)
	_status = UI.label("", 21, UI.CREAM)
	_status.add_theme_color_override("font_shadow_color", Color(0, 0, 0, .6))
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(_status)
	_roll = UI.button("Throw", throw, true)
	_roll.custom_minimum_size.x = 190
	_roll.focus_mode = Control.FOCUS_NONE
	_roll.add_theme_stylebox_override("disabled", UI.box(Color(UI.YELLOW, .25), 14, Color.TRANSPARENT, Vector2(30, 12)))
	_tip = UI.button("Tip", show_tip)
	_tip.focus_mode = Control.FOCUS_NONE
	_dots = Dots.new()
	var controls := UI.row([_dots, _roll, _tip], 14)
	controls.name = "Controls"
	_root.add_child(controls)
	_banner = UI.label("", 64, UI.CREAM)
	_banner.add_theme_constant_override("outline_size", 18)
	_banner.add_theme_color_override("font_outline_color", Color("3a1d0c"))
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.modulate.a = 0
	_root.add_child(_banner)
	fireworks = Fireworks.new()
	fireworks.z_index = 45              # behind panels
	fireworks.burst.connect(func(): sound("burst"))
	_root.add_child(fireworks)
	_root.resized.connect(_lay_out)
	_lay_out()


## The sheet on the right, the tray in the space that's left.
func _lay_out() -> void:
	var s := _root.size
	if s.x < 10:
		return
	var h := s.y - 28
	var w := minf(h * .6, s.x * .4)
	sheet.position = Vector2(s.x - w - 16, 14)
	sheet.size = Vector2(w, h)
	var left := s.x - w - 32
	_bar.position = Vector2(16, 14)
	var controls: Control = _root.get_node("Controls")
	controls.reset_size()
	controls.position = Vector2(16 + (left - controls.size.x) / 2, s.y - controls.size.y - 16)
	_status.add_theme_font_size_override("font_size", UI.fit(UI.font(700), _status.text, left - 10, 21))
	_status.position = Vector2(16, controls.position.y - 40)
	_status.size = Vector2(left, 30)
	tray.area = Rect2(20, 122, left - 8, _status.position.y - 128)
	tray.frame()


## On a Mac the same commands also live in the real menu bar.
func _build_menu() -> void:
	if not NativeMenu.has_feature(NativeMenu.FEATURE_GLOBAL_MENU):
		return
	var bar := MenuBar.new()
	bar.prefer_global_menu = true
	_root.add_child(bar)
	var pop := PopupMenu.new()
	pop.name = "Game"
	var items := [["New Game", show_setup, KEY_N], [], ["Finished Sheets", show_block, KEY_B], ["Records", show_records, KEY_R],
		["Options", show_options, KEY_COMMA], ["Rules", show_help, 0], ["Credits", show_credits, 0]]
	for i in items.size():
		if items[i].is_empty():
			pop.add_separator()
		else:
			pop.add_item(items[i][0], i, (items[i][2] | KEY_MASK_META) if items[i][2] else 0)
	pop.id_pressed.connect(func(id): items[id][1].call())
	bar.add_child(pop)


func sound(file: String, volume := 1.0) -> void:
	if records.setting("sound", true) and not testing:
		_sounds[file].volume_db = linear_to_db(volume)
		_sounds[file].play()


func _on_knock(kind: String, loud: float) -> void:
	sound(kind + "_%d" % (randi() % 3) if kind in ["hit", "clack"] else kind, loud)


func rest(seconds: float):
	await get_tree().create_timer(maxf(seconds * pace, .001) if not tray.quick else .001).timeout


# --- Playing ----------------------------------------------------------------------

func _set_table() -> void:
	var fresh := func() -> RefCounted:
		var c := Column.new()
		c.all_dice = records.setting("pairs_all", false)
		c.matching = records.setting("matching", false)
		c.wild = records.setting("extra", true)
		return c
	players = []
	turn = 0
	match rival:
		COMPUTER:
			players = [{"name": "You", "computer": false}, {"name": "Computer", "computer": true}]
		FRIEND:
			players = [{"name": "Player 1", "computer": false}, {"name": "Player 2", "computer": false}]
		ALONE:
			players = [{"name": "You", "computer": false}]
	for i in players.size():
		players[i].col = fresh.call()
		players[i].pen = i
	sheet.columns = players
	sheet.active = -1
	sheet.dice = []
	sheet.last = [-1, -1]
	_news = ""
	sheet.english = records.setting("english", false)
	sheet.owner_name = {COMPUTER: "against the computer", FRIEND: "two players", ALONE: "on my own"}[rival]
	refresh()


func new_game() -> void:
	close_overlay()
	fireworks.stop()
	_run += 1
	over = false
	helped = false
	tray.reset()
	pace = .55 if records.setting("fast", false) else 1.0
	tray.hurry = records.setting("throw", 0)
	_set_table()
	starter = (starter + 1) % players.size() if records.record("started") else 0
	records._cfg.set_value("records", "started", 1)
	turn = starter
	_begin_turn()


func _begin_turn() -> void:
	throws = 0
	tray.clear_holds()
	refresh()
	if players[turn].computer:
		_computer_turn()


## Brings the buttons and sheet up to date.
func refresh() -> void:
	var me: bool = not over and not players[turn].computer
	sheet.active = -1 if over else turn
	sheet.dice = tray.values.duplicate() if throws and not tray.busy else []
	sheet.playable = me and throws > 0 and not tray.busy
	sheet.tip = -1
	sheet.update()
	_dots.used = throws
	_dots.visible = not over
	_roll.visible = not over
	_tip.visible = me
	_roll.disabled = not can_throw()
	_tip.disabled = not me or throws == 0 or tray.busy
	_roll.text = "Throw" if throws == 0 else "Throw again"
	if over:
		_status.text = ""
	elif not me:
		_status.text = "The computer is playing"
	else:
		var who: String = "" if rival != FRIEND else players[turn].name + ": "
		if tray.busy:
			_status.text = ""
		elif throws == 0:
			_status.text = _news if _news else who + ("Your turn. Throw the dice." if who == "" else "throw the dice.")
		elif throws < THROWS:
			_status.text = who + ("Click the dice you want to keep, or a box to write in." if tray.held.has(false) else "All kept. Now choose a box.")
		else:
			_status.text = who + "Choose a box on the sheet."
	_lay_out.call_deferred()


func can_throw() -> bool:
	return not over and not players[turn].computer and throws < THROWS and not tray.busy and tray.held.has(false)


func throw() -> void:
	if can_throw() and _overlay == null:
		_throw()


func _throw():
	var mine := _run
	throws += 1
	if sheet.last[0] != turn:          # the mark belongs to the dice that are now being picked up
		sheet.last = [-1, -1]
	_news = ""
	tray.throw()
	refresh()
	while tray.busy:
		await get_tree().process_frame
		if mine != _run: return
	refresh()
	_admire()


## A word for a throw worth celebrating.
func _admire() -> void:
	var c := Rules.counts(tray.values)
	var col: RefCounted = players[turn].col
	if c.max() == 5:
		banner("Kniffel!", 1.7)
		sound("kniffel")
		fireworks.launch(5)
	elif Rules.points(Rules.LARGE, tray.values) and col.is_free(Rules.LARGE):
		banner(Rules.names(sheet.english)[Rules.LARGE] + "!", 1.1)
		sound("good")
	elif Rules.points(Rules.HOUSE, tray.values) and col.is_free(Rules.HOUSE):
		banner(Rules.names(sheet.english)[Rules.HOUSE] + "!", 1.1)
		sound("good")


func banner(text: String, seconds: float) -> void:
	if _banner_tween:
		_banner_tween.kill()
	_banner.text = text
	_banner.reset_size()
	_banner.position = tray.area.get_center() - _banner.size / 2 - Vector2(0, 40)
	_banner.pivot_offset = _banner.size / 2
	_banner.scale = Vector2.ONE * .3
	_banner.modulate.a = 1
	_banner_tween = create_tween()
	_banner_tween.tween_property(_banner, "scale", Vector2.ONE, .45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tween.tween_interval(seconds)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, .35)


func _on_die(i: int) -> void:
	if over or players[turn].computer or throws == 0 or throws >= THROWS or tray.busy or _overlay:
		return
	tray.unmark()
	tray.hold(i, not tray.held[i])
	refresh()


func _on_box(cat: int) -> void:
	if not sheet.playable or _overlay or not players[turn].col.is_free(cat):
		return
	_write(cat)


func _write(cat: int) -> void:
	var col: RefCounted = players[turn].col
	var had: int = col.bonus()
	var joker: bool = col.joker(tray.values)
	var p: int = col.write(cat, tray.values)
	var box: String = Rules.names(sheet.english)[cat]
	if players[turn].computer:
		var shown: Array = tray.values.duplicate()
		shown.sort()
		_news = "The computer had %s and %s." % [" ".join(shown.map(str)), "wrote %d in %s" % [p, box] if p else "crossed out %s" % box]
	tray.unmark()
	sheet.wrote(turn, cat)
	sound("write" if p else "cross")
	if joker:
		banner("+50 extra!", 1.0)
	elif col.bonus() > had:
		banner("+35 bonus!", 1.0)
		sound("good")
	if players.all(func(q): return q.col.full()):
		_finish()
		return
	turn = (turn + 1) % players.size()
	_begin_turn()


func _computer_turn():
	var mine := _run
	var col: RefCounted = players[turn].col
	await rest(.75)
	if mine != _run: return
	while true:
		await _throw()
		if mine != _run: return
		await rest(.65)
		if mine != _run: return
		if throws == THROWS:
			break
		var keep: Array = solver.choose_keep(col, tray.values, THROWS - throws, level)
		if keep.size() == 5:
			break
		# Put back what it no longer wants, then hold the rest.
		var want: Array = [false, false, false, false, false]
		for v in keep:
			for pass_ in 2:         # dice it already holds first
				var found := range(5).filter(func(i): return tray.values[i] == v and not want[i] and (pass_ or tray.held[i]))
				if found.size():
					want[found[0]] = true
					break
		for change in [false, true]:
			for i in 5:
				if want[i] == change and tray.held[i] != change:
					tray.hold(i, change)
					await rest(.2)
					if mine != _run: return
		await rest(.45)
		if mine != _run: return
	var cat := solver.choose_box(col, tray.values, level)
	await rest(.35)
	if mine != _run: return
	_write(cat)


func show_tip() -> void:
	if _tip.disabled or _overlay:
		return
	helped = true
	var col: RefCounted = players[turn].col
	var cat := solver.choose_box(col, tray.values)
	if throws < THROWS:
		var keep := solver.choose_keep(col, tray.values, THROWS - throws)
		if keep.size() < 5:
			var which: Array = []
			for v in keep:
				for i in 5:
					if tray.values[i] == v and not which.has(i):
						which.append(i)
						break
			tray.mark(which)
			_status.text = "Tip: throw them all again." if keep.is_empty() else "Tip: keep %s and throw the rest." % " ".join(keep.map(str))
			return
	sheet.tip = cat
	sheet.queue_redraw()
	_status.text = "Tip: write it in %s." % Rules.names(sheet.english)[cat]


func _finish():
	over = true
	var mine := _run
	refresh()
	records.add_to_block(players.map(func(p): return p.name), players.map(func(p): return p.col.to_data()))
	var totals := players.map(func(p): return p.col.total())
	var broken: Array = []
	if rival != FRIEND and not helped:
		broken = records.file_game(totals[0], totals[1] if rival == COMPUTER else -1, level)
	await rest(1.1)
	if mine != _run: return
	var title := ""
	var cheer := broken.size() > 0
	if rival == ALONE:
		title = "%d points" % totals[0]
	elif totals[0] == totals[1]:
		title = "It's a draw!"
	elif rival == FRIEND:
		title = "%s wins!" % players[0 if totals[0] > totals[1] else 1].name
		cheer = true
	else:
		title = "You win!" if totals[0] > totals[1] else "The computer wins"
		cheer = cheer or totals[0] > totals[1]
	var rows := []
	if broken.size():
		rows.append(UI.label("New record" + ("s!" if broken.size() > 1 else "!"), 20, UI.CORAL))
	rows.append(UI.label(title, 38))
	if players.size() > 1:
		rows.append(UI.label("%s %d,  %s %d" % [players[0].name, totals[0], players[1].name, totals[1]], 23))
	if helped and rival != FRIEND:
		rows.append(UI.label("Games with a tip don't count for records", 17, UI.SOFT))
	for b in broken:
		var line := UI.row([UI.label(b[0], 20, UI.SOFT), UI.label(b[1], 28, UI.GREEN), UI.label(b[2], 17, UI.SOFT)], 14)
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		rows.append(line)
	for r in rows:
		if r is Label:
			r.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var buttons := UI.row([UI.button("Look at the sheet", _look_at_sheet), UI.button("Change opponent", show_setup), UI.button("Play again", new_game, true)], 14)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	rows.append(_gap(8))
	rows.append(buttons)
	_open(UI.column(rows, 10), new_game)
	sound("win" if cheer else "lose" if rival == COMPUTER and totals[0] < totals[1] else "good")
	if cheer:
		fireworks.launch(12 if broken.size() else 7)


func _look_at_sheet() -> void:
	close_overlay()
	fireworks.stop()
	_status.text = "Press New game when you're ready."


# --- Panels -----------------------------------------------------------------------

func _gap(height: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = height
	return c


func close_overlay() -> void:
	if _overlay:
		_overlay.hide()             # so it can't catch a click before it's gone
		_overlay.queue_free()
		_overlay = null


## Shows content in a panel over everything. Enter does `go`; Esc and a click outside close it.
func _open(content: Control, go: Callable) -> void:
	close_overlay()
	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.z_index = 50
	_overlay.set_meta("go", go)
	var shade := ColorRect.new()
	shade.color = Color("140a05", .6)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(shade)
	shade.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed:
			close_overlay())
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(centre)
	var panel := PanelContainer.new()
	centre.add_child(panel)
	panel.add_child(content)
	_root.add_child(_overlay)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo or event.is_command_or_control_pressed():
		return
	if _overlay:
		if event.keycode == KEY_ESCAPE:
			close_overlay()
		elif event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			get_viewport().set_input_as_handled()
			_overlay.get_meta("go").call()
		return
	if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		throw()
	elif event.keycode >= KEY_1 and event.keycode <= KEY_6:
		_hold_number(event.keycode - KEY_0)
	elif event.keycode == KEY_T:
		show_tip()


## Keeps every die showing this number, or lets them all go again.
func _hold_number(n: int) -> void:
	var these := range(5).filter(func(i): return tray.values[i] == n)
	var all_held: bool = these.all(func(i): return tray.held[i])
	for i in these:
		if tray.held[i] == all_held:
			_on_die(i)


func show_setup(pick := {"rival": rival, "level": level}) -> void:
	var about := UI.label("", 18, UI.SOFT, 560)
	var levels := UI.column([UI.label("How good is it?", 17, UI.SOFT)], 9)
	levels.add_child(UI.choice(Solver.LEVELS, pick.level, func(i):
		pick.level = i
		about.text = Solver.ABOUT[i]))
	levels.add_child(about)
	about.text = Solver.ABOUT[pick.level]
	levels.modulate.a = 1.0 if pick.rival == COMPUTER else 0.0
	var go := func():
		rival = pick.rival
		level = pick.level
		records.set_setting("rival", rival)
		records.set_setting("level", level)
		new_game()
	var rows := [UI.label("Soli Kniffel", 38),
		UI.label("Three throws a turn, fifteen boxes to fill. The most points wins.", 19, UI.INK, 560),
		UI.label("Play against", 17, UI.SOFT),
		UI.choice(["The computer", "A friend, taking turns", "Nobody"], pick.rival, func(i):
			pick.rival = i
			levels.modulate.a = 1.0 if i == COMPUTER else 0.0),
		levels, _gap(4)]
	var foot := [UI.spacer(), UI.button("Play", go, true)]
	if not over:
		foot.push_front(UI.button("Back to the game", close_overlay))
		foot.insert(1, UI.button("House rules", func(): show_house_rules(func(): show_setup(pick))))
		rows.append(UI.label("Starting a new game drops the one on the table.", 16, UI.CORAL))
	else:
		foot.push_front(UI.button("Rules", show_help))
		foot.insert(1, UI.button("House rules", func(): show_house_rules(func(): show_setup(pick))))
	rows.append(UI.row(foot))
	_open(UI.column(rows, 11), go)


## The finished sheets: six games to a page, like the printed block.
func show_block(page := -1, who := 0) -> void:
	var all := records.sheets()
	var paper := Sheet.new()
	var h := minf(_root.size.y - 170, 720)
	paper.custom_minimum_size = Vector2(minf(h * .98, _root.size.x - 120), h)
	paper.english = records.setting("english", false)
	page = all.size() - 1 if page < 0 else page
	var shown: Dictionary = all[page] if all.size() else {"names": ["You"], "games": []}
	who = mini(who, shown.names.size() - 1)
	paper.owner_name = shown.names[who]
	for g in Records.PER_SHEET:
		paper.columns.append({"name": "Spiel %d" % (g + 1), "pen": who,
			"col": Column.from_data(shown.games[g][who]) if g < shown.games.size() else null})
	var back := UI.button("Older", func(): show_block(page - 1, who))
	back.disabled = page <= 0
	var next := UI.button("Newer", func(): show_block(page + 1, who))
	next.disabled = page >= all.size() - 1
	var foot := [back, next]
	if shown.names.size() > 1:
		foot.append(UI.choice(shown.names, who, func(i): show_block(page, i)))
		foot[-1].size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		foot.append(UI.spacer())
	foot.append(UI.button("Done", close_overlay, true))
	_open(UI.column([paper, UI.row(foot)], 16), close_overlay)


func show_records() -> void:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 60)
	grid.add_theme_constant_override("v_separation", 8)
	for r in [["Highest score", "score", "%d points"], ["Biggest win", "margin", "by %d points"], ["Longest winning streak", "streak", "%d"], ["Games finished", "games", "%d"]]:
		var v := records.record(r[1])
		grid.add_child(UI.label(r[0], 19))
		grid.add_child(UI.label(r[2] % v if v else "–", 19, UI.GREEN if v else Color(UI.SOFT, .5)))
	var rows := [UI.label("Records", 34), grid, _gap(2), UI.label("Against the computer", 17, UI.SOFT)]
	for i in 3:
		var t := records.tally(i)
		rows.append(UI.row([UI.label(Solver.LEVELS[i], 19), UI.spacer(), UI.label("%d won,  %d lost,  %d drawn" % [t.won, t.lost, t.drawn], 19, UI.GREEN if t.won else UI.SOFT)]))
	rows.append(UI.label("Games with a tip, and games between two people, don't count.", 16, UI.SOFT))
	var clear := UI.button("Clear records", func(): pass)
	clear.pressed.connect(func():
		if clear.text == "Clear records":
			clear.text = "Really clear them all?"
			return
		records.clear()
		show_records())
	rows.append(UI.row([clear, UI.spacer(), UI.button("Done", close_overlay, true)], 40))
	_open(UI.column(rows, 11), close_overlay)


func show_options() -> void:
	var left: Array = []
	var right: Array = []
	var add := func(to: Array, title: String, names: Array, now: int, action: Callable):
		to.append(UI.label(title, 17, UI.SOFT))
		to.append(UI.choice(names, now, action))
	var toggle := func(key: String): return func(i): records.set_setting(key, i == 1)
	add.call(left, "Dice", Tray.DICE.keys(), Tray.DICE.keys().find(records.setting("dice", "Ivory")), func(i):
		records.set_setting("dice", Tray.DICE.keys()[i])
		tray.set_dice(Tray.DICE.keys()[i]))
	add.call(left, "Felt", Tray.FELTS.keys(), Tray.FELTS.keys().find(records.setting("felt", "Green")), func(i):
		records.set_setting("felt", Tray.FELTS.keys()[i])
		tray.set_felt(Tray.FELTS.keys()[i]))
	add.call(left, "Names on the sheet", ["German", "English"], int(records.setting("english", false)), func(i):
		records.set_setting("english", i == 1)
		sheet.english = i == 1
		sheet.queue_redraw())
	add.call(left, "Sounds", ["Off", "On"], int(records.setting("sound", true)), toggle.call("sound"))
	add.call(right, "Throwing the dice", ["Full shake", "Quick", "Very quick"], records.setting("throw", 0), func(i):
		records.set_setting("throw", i)
		tray.hurry = i)
	add.call(right, "The computer's pace", ["Normal", "Fast"], int(records.setting("fast", false)), func(i):
		records.set_setting("fast", i == 1)
		pace = .55 if i else 1.0)
	right.append(UI.label("House rules", 17, UI.SOFT))
	right.append(UI.row([UI.button("Change how boxes score", func(): show_house_rules(show_options))]))
	for side in [left, right]:
		for c in side:
			c.custom_minimum_size.x = 390
	_open(UI.column([UI.label("Options", 34), UI.row([UI.column(left, 10), UI.column(right, 10)], 44),
		UI.row([UI.button("Credits", show_credits), UI.spacer(), UI.button("Done", close_overlay, true)])], 14), close_overlay)


## Other ways to score. `back` is the panel to return to.
func show_house_rules(back: Callable) -> void:
	var names := Rules.names(records.setting("english", false))
	var rows := [UI.label("House rules", 34)]
	for r in [
		["%s and %s count" % [names[Rules.THREE], names[Rules.FOUR]], "matching", ["All five dice", "Only the matching dice"], false],
		["%s and %s count" % [names[Rules.PAIR], names[Rules.PAIRS]], "pairs_all", ["Only the pairs", "All five dice"], false],
		["A second Kniffel, or a third", "extra", ["No bonus", "+50, and it fits any free box"], true],
	]:
		rows.append(UI.label(r[0], 17, UI.SOFT))
		rows.append(UI.choice(r[2], int(records.setting(r[1], r[3])), func(i): records.set_setting(r[1], i == 1)))
	rows.append(UI.label("With no bonus, a later Kniffel scores like any other throw. Changes start with the next game.", 16, UI.SOFT, 520))
	rows.append(UI.row([UI.spacer(), UI.button("Done", back, true)]))
	_open(UI.column(rows, 11), back)


func show_help() -> void:
	var names := Rules.names(records.setting("english", false))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 3)
	grid.add_child(UI.label("%s to %s" % [names[0], names[5]], 17))
	grid.add_child(UI.label("Add up the dice showing that number. 63 or more in all earns 35 extra.", 17, UI.SOFT))
	for cat in range(6, Rules.COUNT):
		grid.add_child(UI.label(names[cat], 17))
		grid.add_child(UI.label(Rules.about(cat, records.setting("pairs_all", false), records.setting("matching", false)), 17, UI.SOFT))
	var extra := "A Kniffel after the first earns 50 extra and can go in any free box for that box's most points." if records.setting("extra", true) else "A Kniffel after the first earns no bonus."
	var go: Callable = close_overlay if not over else show_setup
	_open(UI.column([UI.label("Rules", 34),
		UI.label("Throw up to three times. After each throw, click the dice you want to keep; click again to put one back. Then write the result in a free box. If nothing fits, cross one out.", 18, UI.INK, 720),
		grid, UI.label(extra, 17, UI.INK, 720),
		UI.label("Keys: Space throws, 1 to 6 keep the dice showing that number, T gives a tip.", 17, UI.SOFT, 720),
		UI.row([UI.spacer(), UI.button("Got it", go, true)])], 11), go)


func show_credits() -> void:
	_open(UI.column([UI.label("Credits", 34),
		UI.label("Soli Kniffel is a free game made for playing at home. Dice, table, sounds and computer opponent are original.\n\nFonts: Nunito, by The Nunito Project Authors, and Caveat, by The Caveat Project Authors, both under the SIL Open Font License 1.1.\n\nBuilt with Godot Engine, copyright its contributors, MIT License.\n\nKniffel is a trademark of Schmidt Spiele, who have nothing to do with this game.", 18, UI.INK, 620),
		UI.row([UI.spacer(), UI.button("Done", close_overlay, true)])], 14), close_overlay)
