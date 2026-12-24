extends Node
## A self-check of the packaged game: plays a few moves and a win through real
## input events, takes screenshots, and exits with an error code on a problem.
##   Soli -- --smoke-test --out=/some/folder
## Add --retina to use Retina sizes on any display. It saves over your settings.

const Klondike = preload("res://scripts/klondike.gd")

var out := ""
var fails := 0
var _shots: Array = []
@onready var main: Node = get_parent()


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	_run()


func check(cond: bool, what: String) -> void:
	print("ok    " if cond else "FAIL  ", what)
	if not cond:
		fails += 1


func rest(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func shot(name: String) -> void:
	if _shots.has(name):
		name += "-again"
	_shots.append(name)
	await RenderingServer.frame_post_draw
	if out != "":
		get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))


func key(code: Key, command := false, shift := false) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = down
		e.shift_pressed = shift
		if command:
			if OS.get_name() == "macOS":
				e.meta_pressed = true
			else:
				e.ctrl_pressed = true
		Input.parse_input_event(e)
	await rest(0.4)


func click(at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = get_viewport().get_screen_transform() * at
		e.global_position = e.position
		Input.parse_input_event(e)
	await rest(0.4)


func _run() -> void:
	var w := get_window()
	print("%s, %s, screen %s, scale %s, window %s" % [OS.get_name(), Engine.get_architecture_name(),
		DisplayServer.screen_get_size(), main.screen_k, w.size])
	check(w.size.x >= int(900 * main.screen_k), "the window is a comfortable size")
	main.new_game(7)
	await rest(2.0)
	for look in [1, 0, 1]:  # the default look first, then switching both ways
		main.opt_look = look
		main._apply_look()
		await rest(0.5)
		var wide: float = main.card_size.x * main.get_viewport().get_screen_transform().get_scale().x
		check(wide >= 80.0 * main.screen_k, "%s: cards are %d pixels wide" % [main.LOOKS[look], wide])
		var start: int = main.cursor
		await click(main.pile_pos[Klondike.STOCK] + main.card_size / 2.0)
		check(main.cursor == start + 1, "clicking the deck turns a card")
		await key(KEY_SPACE)
		check(main.cursor == start + 2, "Space turns a card")
		await key(KEY_Z, true)
		check(main.cursor == start + 1, "Cmd/Ctrl+Z undoes")
		if OS.get_name() == "macOS":
			await key(KEY_Z, true, true)
		else:
			await key(KEY_Y, true)
		check(main.cursor == start + 2, "the redo shortcut redoes")
		await shot("table-%d" % look)
		main._show_help(main._how_to())
		await rest(0.3)
		check(main.help_dialog.size.y < get_viewport().get_visible_rect().size.y,
			"the help fits in the window")
		await shot("help-%d" % look)
		main.help_dialog.hide()
		main.game_menu.get_parent().show_popup()
		await rest(0.3)
		await shot("menu-%d" % look)
		main.game_menu.hide()
		await _win(look)
	if OS.get_name() == "macOS":
		var n: int = main.game.deal_number
		await key(KEY_N, true)
		check(main.game.deal_number != n, "Cmd+N deals a new game")
	for i in 200:
		if main.audio._music_player.playing:
			break
		await rest(0.1)
	check(main.audio._music_player.playing, "music is playing")
	print("FAILS: ", fails)
	get_tree().quit(1 if fails else 0)


## Leaves only the kings to play, so auto-finish wins the game.
func _win(look: int) -> void:
	main.new_game(7)
	await rest(2.0)
	var g: Klondike = main.game
	for p in g.piles:
		p.clear()
	for suit in 4:
		for rank in 12:
			g.piles[Klondike.FOUNDATION_FIRST + suit].append(suit * 13 + rank)
		g.piles[Klondike.TABLEAU_FIRST + suit].append(suit * 13 + 12)
	g.face_up.fill(1)
	main._commit()
	await rest(4.0)
	check(main.celebrating and main.win_panel.visible, "auto-finish wins and the cards bounce")
	await shot("win-%d" % look)
	main.new_game(7)
	await rest(2.0)
