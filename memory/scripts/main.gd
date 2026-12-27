extends Node
## Everything around the games: home screen, choosing a level, results, settings.

const Modes = preload("res://scripts/modes.gd")
const Pictures = preload("res://scripts/pictures.gd")
const Records = preload("res://scripts/records.gd")
const Fireworks = preload("res://scripts/fireworks.gd")
const Home = preload("res://scripts/home.gd")
const UI = preload("res://scripts/ui.gd")
const GAMES := {"follow": "follow", "arrival": "arrival", "trip": "trip", "hide": "where", "gone": "missing"}


## The mistakes still allowed, as small brass discs.
class Chances extends Control:
	var left := 3:
		set(v):
			left = v
			queue_redraw()

	func _init() -> void:
		custom_minimum_size = Vector2(74, 24)
		size_flags_vertical = SIZE_SHRINK_CENTER

	func _draw() -> void:
		for i in 3:
			var c := Vector2(13 + i * 24, 12)
			if i < left:
				draw_circle(c, 8, Color("b08a45"), true, -1, true)
			draw_circle(c, 8, Color(UI.INK, .55 if i < left else .3), false, 1.5, true)


var records := Records.new()
var game: Control                     # the game being played, or null on the home screen
var home: Control
var config := {}
var fireworks: Control
var focused := true
var testing := false
var speed := 1.0                      # length of every animation and pause

var _root := Control.new()
var _stage := Control.new()
var _bar := PanelContainer.new()
var _name: Label
var _status: Label
var _clock: Label
var _chances := Chances.new()
var _look: Button
var _corner: HBoxContainer            # Records and Options on the home screen
var _overlay: Control
var _toast: Label
var _toast_tween: Tween
var _sounds := {}


func _ready() -> void:
	testing = OS.get_cmdline_user_args().has("--smoke-test")
	if testing:
		records.path = "user://smoke_test.cfg"
		DirAccess.remove_absolute(ProjectSettings.globalize_path(records.path))
	records.load_file()
	_fit_window()
	_build()
	_build_menu()
	for file in ["flip", "slide", "match", "miss", "click", "win", "burst"] + range(12).map(func(i): return "note_%d" % i):
		var p := AudioStreamPlayer.new()
		p.stream = load("res://assets/sounds/%s.wav" % file)
		p.max_polyphony = 4
		add_child(p)
		_sounds[file] = p
	get_window().focus_exited.connect(func(): focused = false)
	get_window().focus_entered.connect(func(): focused = true)
	go_home()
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
	layer.add_child(_root)
	var table := TextureRect.new()
	var glow := GradientTexture2D.new()          # green baize under a lamp
	glow.width = 512
	glow.height = 512
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(.5, .35)
	glow.fill_to = Vector2(.5, 1.25)
	glow.gradient = Gradient.new()
	glow.gradient.colors = PackedColorArray([Color("345e4e"), Color("14291f")])
	table.texture = glow
	table.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	table.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(table)
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_stage)

	_bar.add_theme_stylebox_override("panel", UI.box(UI.IVORY, 0, Color.TRANSPARENT, Vector2(18, 9)))
	_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_root.add_child(_bar)
	_name = UI.label("", 23)
	_name.add_theme_font_override("font", UI.title_font())
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_status = UI.label("", 19)
	_clock = UI.label("", 19, UI.SOFT)
	var room := UI.spacer()             # stands in for the name when the window is narrow
	var narrow := func():
		_name.visible = _root.size.x >= 1140
		room.visible = not _name.visible
	_root.resized.connect(narrow)
	narrow.call_deferred()
	_look = UI.button("Quick look", func(): game.quick_look())
	var buttons := [UI.button("All games", go_home), _name, room, _status, _chances, _clock, UI.spacer(), _look,
		UI.button("Start again", restart), UI.button("Options", show_options), UI.button("Help", show_help)]
	for b in buttons:
		if b is Button:
			b.focus_mode = Control.FOCUS_NONE
			for state in ["normal", "hover", "pressed", "disabled"]:
				var slim: StyleBox = _root.theme.get_stylebox(state, "Button").duplicate()
				slim.content_margin_left = 13
				slim.content_margin_right = 13
				b.add_theme_stylebox_override(state, slim)
	_bar.add_child(UI.row(buttons, 9))

	_corner = UI.row([UI.button("Records", show_records), UI.button("Options", show_options), UI.button("Credits", show_credits)], 10)
	_corner.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_corner.offset_right = -32
	_corner.offset_top = 34
	_root.add_child(_corner)

	_toast = UI.label("", 21, UI.INK)
	_toast.add_theme_stylebox_override("normal", UI.box(UI.IVORY, 8, UI.BRASS, Vector2(28, 9), 1))
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.z_index = 40
	_toast.modulate.a = 0.0
	_root.add_child(_toast)

	fireworks = Fireworks.new()
	fireworks.z_index = 45              # behind panels
	fireworks.burst.connect(func(): sound("burst"))
	_root.add_child(fireworks)


## On a Mac the same commands also live in the real menu bar.
func _build_menu() -> void:
	if not NativeMenu.has_feature(NativeMenu.FEATURE_GLOBAL_MENU):
		return
	var bar := MenuBar.new()
	bar.prefer_global_menu = true
	_root.add_child(bar)
	var pop := PopupMenu.new()
	pop.name = "Game"
	var items := [["All Games", go_home, KEY_N], ["Start Again", restart, KEY_R], [], ["Records", show_records, KEY_B],
		["Options", show_options, KEY_COMMA], ["Help", show_help, 0], ["Credits", show_credits, 0]]
	for i in items.size():
		if items[i].is_empty():
			pop.add_separator()
		else:
			pop.add_item(items[i][0], i, (items[i][2] | KEY_MASK_META) if items[i][2] else 0)
	pop.id_pressed.connect(func(id): items[id][1].call())
	bar.add_child(pop)


# --- Helpers the games use ----------------------------------------------------

func t(seconds: float) -> float:
	return seconds * speed


## A pause that belongs to a node: if the node goes away, so does whatever was waiting.
func rest(node: Node, seconds: float) -> void:
	var tw := node.create_tween()
	tw.tween_interval(maxf(t(seconds), .001))
	await tw.finished


func sound(file: String) -> void:
	if records.setting("sound", true) and not testing:
		_sounds[file].play()


func toast(text: String, seconds := 1.5) -> void:
	_toast.text = text
	_toast.reset_size()
	_toast.position = Vector2((_root.size.x - _toast.size.x) / 2, _root.size.y - _toast.size.y - 16)
	if _toast_tween:
		_toast_tween.kill()
	_toast.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(seconds)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, .3)


func hide_toast() -> void:
	if _toast_tween:
		_toast_tween.kill()
	_toast.modulate.a = 0.0


## True while a panel lies over the game.
func covered() -> bool:
	return _overlay != null


## Brings the bar up to date with the game.
func refresh() -> void:
	if game == null:
		return
	_status.text = game.status()
	_chances.visible = game.chances() >= 0
	_chances.left = game.chances()
	_look.visible = Modes.is_cards(config.mode) and config.players == 1
	_look.disabled = not game.can_look()


func _process(_delta: float) -> void:
	if game:
		_clock.visible = records.setting("clock", true)
		_clock.text = Records.clock(game.elapsed)
		if _look.visible:
			_look.disabled = not game.can_look()


# --- Moving between screens -----------------------------------------------------

func _clear_stage() -> void:
	close_overlay()
	hide_toast()
	fireworks.stop()
	for c in _stage.get_children():
		c.queue_free()
	game = null
	home = null


func go_home() -> void:
	_clear_stage()
	_bar.visible = false
	_corner.visible = true
	home = Home.new()
	home.main = self
	home.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage.add_child(home)
	home.picked.connect(show_setup)
	home.start.call_deferred()


func play(mode: String, set_name: String, level: int, players := 1, look := false) -> void:
	set_name = Modes.set_for(mode, set_name)
	_clear_stage()
	config = {"mode": mode, "set": set_name, "level": level, "players": players, "look": look}
	records.set_setting("last_" + mode, [set_name, level, players, look])
	records.count_game(mode)
	_corner.visible = false
	_bar.visible = true
	_name.text = "%s · %s" % [Modes.INFO[mode].name, Modes.LEVELS[level]]
	game = load("res://scripts/%s.gd" % GAMES.get(mode, "card_game")).new()
	game.main = self
	game.config = config
	game.finished.connect(_on_finished)
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game.offset_top = 62
	_stage.add_child(game)
	game.start()
	refresh()


func restart() -> void:
	if game:
		play(config.mode, config.set, config.level, config.players, config.look)


# --- Panels -----------------------------------------------------------------------

func close_overlay() -> void:
	if _overlay:
		_overlay.queue_free()
		_overlay = null


## Shows content in a panel over everything. Long content scrolls.
func _open(content: Control, closable := true) -> void:
	close_overlay()
	hide_toast()
	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.z_index = 50
	var shade := ColorRect.new()
	shade.color = Color(UI.SHADE, .7)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(shade)
	if closable:
		shade.gui_input.connect(func(e):
			if e is InputEventMouseButton and e.pressed:
				close_overlay())
	_overlay.set_meta("closable", closable)
	get_viewport().gui_release_focus()
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(centre)
	var panel := PanelContainer.new()
	centre.add_child(panel)
	panel.add_child(content)
	_root.add_child(_overlay)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE:
		if _overlay:
			if _overlay.get_meta("closable"):
				close_overlay()
		elif game:
			go_home()
	elif event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] and _overlay and _overlay.has_meta("go"):
		get_viewport().set_input_as_handled()
		_overlay.get_meta("go").call()
	elif event.keycode in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN] and get_viewport().gui_get_focus_owner() == null:
		# The first arrow key puts the focus somewhere; Godot moves it from there.
		for b in (_overlay if _overlay else _stage).find_children("*", "BaseButton", true, false):
			if b.is_visible_in_tree() and not b.disabled and b.focus_mode == Control.FOCUS_ALL:
				b.grab_focus()
				get_viewport().set_input_as_handled()
				return


func show_setup(mode: String) -> void:
	var info: Dictionary = Modes.INFO[mode]
	var last: Array = records.setting("last_" + mode, ["animals", 0, 1, false])
	var pick := {"set": Modes.set_for(mode, last[0]), "level": last[1], "players": last[2], "look": last[3]}
	var about := UI.label("", 18, UI.SOFT, 640)
	var best := UI.label("", 18, UI.GREEN)
	var update := func():
		about.text = info.levels[pick.level]
		best.text = best_text(mode, pick.level)
		best.visible = best.text != "" and pick.players == 1
	var rows := [UI.label(info.name, 38), UI.label(info.about, 20, UI.INK, 660)]
	if info.sets.size():
		rows.append(UI.label("Pictures", 17, UI.SOFT))
		rows.append(UI.choice(info.sets.map(func(s): return Pictures.SETS[s]), info.sets.find(pick.set), func(i): pick.set = info.sets[i]))
	rows.append(UI.label("Level", 17, UI.SOFT))
	rows.append(UI.choice(Modes.LEVELS, pick.level, func(i):
		pick.level = i
		update.call()))
	rows.append(about)
	if Modes.is_cards(mode):
		var look := UI.choice(["Start face down", "Show me the cards first"], int(pick.look), func(i): pick.look = i == 1)
		var players := UI.choice(["One player", "Two players"], pick.players - 1, func(i):
			pick.players = i + 1
			update.call())
		rows.append(UI.label("How to play", 17, UI.SOFT))
		rows.append(players)
		rows.append(look)
	rows.append(best)
	var gap := Control.new()
	gap.custom_minimum_size.y = 6
	rows.append(gap)
	var go := func(): play(mode, pick.set, pick.level, pick.players, pick.look)
	rows.append(UI.row([UI.button("Back", close_overlay), UI.spacer(), UI.button("Play", go, true)]))
	update.call()
	_open(UI.column(rows, 11))
	_overlay.set_meta("go", go)


func _on_finished(result: Dictionary) -> void:
	var broken: Array = []
	var title := ""
	var lines: Array = []
	if Modes.is_cards(config.mode):
		title = "All found"
		if config.players == 2:
			var s: Array = result.scores
			title = "A draw" if s[0] == s[1] else "Player %d wins" % (1 if s[0] > s[1] else 2)
			lines.append("Player 1 found %d, Player 2 found %d" % s)
		else:
			lines.append("%d turns in %s" % [result.turns, Records.clock(result.seconds)])
			if result.helped:
				lines.append("Games with a quick look don't count for records")
			elif config.look:
				lines.append("Games that start with the cards showing don't count for records")
			else:
				broken = records.cards_won(config.mode, config.level, result.turns, result.seconds)
	else:
		title = "Every round completed" if result.won else "Well played"
		lines.append("%d round%s completed" % [result.rounds, "" if result.rounds == 1 else "s"])
		if result.rounds > 0:
			broken = records.rounds_done(config.mode, config.level, result.rounds)
	if result.won or broken.size():
		sound("win")
	var rows := []
	if broken.size():
		rows.append(UI.label("New personal best" + ("s" if broken.size() > 1 else ""), 20, UI.RUST))
	rows.append(UI.label(title, 42))
	for l in lines:
		rows.append(UI.label(l, 21))
	for b in broken:
		var line := UI.row([UI.label(b[0], 20, UI.SOFT), UI.label(b[1], 30, UI.GREEN), UI.label(b[2], 17, UI.SOFT)], 14)
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		rows.append(line)
	for r in rows:
		if r is Label:
			r.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var buttons := [UI.button("All games", go_home)]
	if result.won and config.players == 1 and config.level < 3:
		buttons.append(UI.button("Try %s" % Modes.LEVELS[config.level + 1], func(): play(config.mode, config.set, config.level + 1, 1, config.look)))
	buttons.append(UI.button("Play again", restart, true))
	var gap := Control.new()
	gap.custom_minimum_size.y = 8
	rows.append(gap)
	var row := UI.row(buttons, 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	rows.append(row)
	_open(UI.column(rows, 10), false)
	_overlay.set_meta("go", restart)
	if broken.size() or (result.won and config.players == 2):
		fireworks.launch(8)


func show_options() -> void:
	var rows := [UI.label("Options", 38)]
	for o in [
		["Missed cards stay up", ["Until I click", "A little while", "Briefly"], "stay", 1],
		["Names under the pictures", ["Hide", "Show"], "names", 1],
		["Clock", ["Hide", "Show"], "clock", 1],
		["Sounds", ["Off", "On"], "sound", 1],
	]:
		rows.append(UI.label(o[0], 18, UI.SOFT))
		var yes_no: bool = o[1].size() == 2
		var now := int(records.setting(o[2], true if yes_no else o[3]))
		rows.append(UI.choice(o[1], now, func(i): records.set_setting(o[2], i == 1 if yes_no else i)))
	rows.append(UI.label("Names change from the next game. On Hard and Expert, Car Spotter never shows them.", 16, UI.SOFT, 520))
	rows.append(UI.row([UI.spacer(), UI.button("Done", close_overlay, true)]))
	_open(UI.column(rows, 11))
	_overlay.set_meta("go", close_overlay)


func best_text(mode: String, level: int) -> String:
	var b := records.best(mode, level)
	if b.is_empty():
		return ""
	return "Best: %d round%s" % [b.rounds, "" if b.rounds == 1 else "s"] if b.has("rounds") else "Best: %d turns, quickest %s" % [b.turns, Records.clock(b.seconds)]


## The record at the hardest level played, for the home screen.
func best_line(mode: String) -> String:
	for level in [3, 2, 1, 0]:
		var b := records.best(mode, level)
		if not b.is_empty():
			return "%s best: %s" % [Modes.LEVELS[level], "%d of %d rounds" % [b.rounds, Modes.INFO[mode].rounds] if b.has("rounds") else "%d turns" % b.turns]
	return ""


func show_records() -> void:
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 38)
	grid.add_theme_constant_override("v_separation", 9)
	for head in ["", "Easy", "Medium", "Hard", "Expert"]:
		grid.add_child(UI.label(head, 17, UI.SOFT))
	for mode in Modes.ORDER:
		grid.add_child(UI.label(Modes.INFO[mode].name, 19))
		for level in 4:
			var b := records.best(mode, level)
			var text := "–"
			if b.has("rounds"):
				text = "%d round%s" % [b.rounds, "" if b.rounds == 1 else "s"]
			elif not b.is_empty():
				text = "%d turns, %s" % [b.turns, Records.clock(b.seconds)]
			grid.add_child(UI.label(text, 18, UI.GREEN if not b.is_empty() else Color(UI.SOFT, .5)))
	var clear := UI.button("Clear records", func(): pass)
	clear.pressed.connect(func():
		if clear.text == "Clear records":
			clear.text = "Really clear them all?"
			return
		records.clear()
		if home:
			go_home()
		show_records())
	_open(UI.column([UI.label("Records", 38), UI.label("Fewest turns and quickest time for card games, most rounds for the others.", 17, UI.SOFT), grid,
		UI.row([clear, UI.spacer(), UI.button("Done", close_overlay, true)])], 16))
	_overlay.set_meta("go", close_overlay)


func show_help() -> void:
	if game == null:
		return
	var info: Dictionary = Modes.INFO[config.mode]
	var rows := [UI.label(info.name, 38), UI.label(info.about, 20, UI.INK, 640)]
	var more := "The game lasts %d rounds, or until your third mistake. The discs at the top show how many chances are left." % info.get("rounds", 0)
	match config.mode:
		"homes":
			more = "Who lives where: " + ", ".join(Pictures.HOMES.map(func(h): return "%s (%s)" % [Pictures.label("animals/" + h[0]), Pictures.label("places/" + h[1])])) + "."
		"pairs", "threes", "wander", "cars":
			more = "Missed cards turn back by themselves, or straight away if you click. Finish in as few turns as you can."
	rows.append(UI.label(more, 18, UI.SOFT, 640))
	if Modes.is_cards(config.mode):
		rows.append(UI.label("Stuck? Quick look shows every card for a moment, but then the game doesn't count for a record. With two players, a match earns another turn.", 18, UI.SOFT, 640))
	rows.append(UI.label("Keyboard: arrow keys and Space work too, and Esc goes back to all games.", 18, UI.SOFT, 640))
	rows.append(UI.row([UI.spacer(), UI.button("Done", close_overlay, true)]))
	_open(UI.column(rows, 14))
	_overlay.set_meta("go", close_overlay)


func show_credits() -> void:
	var text := RichTextLabel.new()
	text.custom_minimum_size = Vector2(760, 430)
	text.add_theme_color_override("default_color", UI.INK)
	text.add_theme_font_size_override("normal_font_size", 16)
	text.selection_enabled = true
	text.text = FileAccess.get_file_as_string("res://assets/credits.txt")
	_open(UI.column([UI.label("Credits", 38), text, UI.row([UI.spacer(), UI.button("Done", close_overlay, true)])], 14))
	_overlay.set_meta("go", close_overlay)
