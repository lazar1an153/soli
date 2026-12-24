extends Node
## A self-check of the packaged game: plays every variant through the real
## interface, takes screenshots, and exits with an error code on any problem.
##   "Soli Mahjong" -- --smoke-test --out=/some/folder
## Add --short to stop after the first variant, for machines without a GPU.

const Rules = preload("res://scripts/rules.gd")

var out := ""
var fails := 0
@onready var main: Node = get_parent()


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	# Otherwise frames are only drawn when something changes.
	OS.low_processor_usage_mode = false
	_run()


func check(cond: bool, what: String) -> void:
	print("%s  %s  [%.0f s, frame %d]" % ["ok  " if cond else "FAIL", what, Time.get_ticks_msec() / 1000.0, Engine.get_frames_drawn()])
	if not cond:
		fails += 1


func shot(name: String) -> void:
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	if out != "":
		get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))


func rest(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func deal(variant: int, layout: String, level: int, number := 7) -> void:
	main.new_game(variant, layout, level, number)
	while main._dealing:
		await get_tree().process_frame


## Clicks a tile the way a mouse would.
func click(i: int) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = main.board.screen_position(i)
		main.board._unhandled_input(e)


## Tiles have to come out light on a green table, whatever the graphics driver.
func _check_picture() -> void:
	var img := get_viewport().get_texture().get_image()
	var scale: float = get_window().content_scale_factor
	var light := 0
	var open := 0
	for i in main.rules.slots.size():
		if main.rules.is_free(i):
			open += 1
			# Just inside the corner of the face, clear of the artwork.
			var at: Vector2 = main.board._camera.unproject_position(main.board.place(i) + Vector3(0.44, 0.8, 0.58)) * scale
			var c := img.get_pixelv(Vector2i(at))
			if c.get_luminance() > 0.7:
				light += 1
	var felt := img.get_pixelv(Vector2i(int(20 * scale), img.get_height() - int(50 * scale)))
	check(light >= open * 0.8, "open tiles are drawn (%d of %d)" % [light, open])
	check(felt.g > felt.r and felt.g > felt.b and felt.get_luminance() < 0.4, "the table is drawn (%s)" % felt)


## Picks tiles that don't match until the Blast tray is full.
func _fill_tray() -> void:
	while not main.rules.is_stuck():
		for i in main.rules.slots.size():
			if main.rules.is_free(i) and not main.rules.tray.any(func(t): return main.rules.matches(t, i)):
				click(i)
				break
	await get_tree().process_frame


func _run() -> void:
	print("Soli Mahjong %s on %s %s, %s, scale %s" % [ProjectSettings.get_setting("application/config/version"),
		OS.get_name(), Engine.get_architecture_name(), RenderingServer.get_video_adapter_name(), get_window().content_scale_factor])
	await get_tree().process_frame
	await deal(0, "turtle", Rules.Level.EASY)
	await shot("1_classic")
	_check_picture()
	main.show_new_game()
	await shot("2_new_game")
	main.close_overlay()
	main.show_options()
	await shot("3_options")
	main.close_overlay()
	for v in 5:
		await deal(v, "small" if v == 3 else "courtyard", Rules.Level.EASY, 3 if v == 4 else 7)
		var guard := 0
		while not main.over and guard < 300:
			guard += 1
			var h: Array = main.rules.hint(12)
			if h.is_empty():
				break
			var before: int = main.rules.remaining
			for i in h:
				if main.rules.alive[i]:             # it may be waiting in the tray
					click(i)
			check(main.rules.remaining < before, "a click plays the move") if main.rules.remaining >= before else null
			if guard == 14:
				await shot("4_variant_%d" % v)
		check(main.rules.is_won(), "%s is won by clicking" % main.Records.VARIANTS[v])
		check(main.score > 0, "and it scored %d" % main.score)
		main.close_overlay()
		if OS.get_cmdline_user_args().has("--short"):
			main.quit_game(1 if fails else 0)
			return
	check(main.records.stat(4, "level") == 4, "winning Blast level 3 opens level 4")
	main.records._bump(4, "level", 27)
	main.records.set_setting("last", [4, "turtle", 0])
	main.records.set_setting("blast_theme", "Ocean")
	main.show_new_game()
	await shot("9_blast_levels")
	main.close_overlay()

	# Losing in Blast: fill the tray, then shuffle out of it, and lose for good.
	await deal(4, "", 0, 27)
	await _fill_tray()
	check(main.rules.is_stuck() and main._overlay != null and not main.over, "a full tray stops the game")
	await shot("9_blast_full")
	main.undo()
	check(main.rules.tray.size() == 3, "undo takes the last tile back")
	main.close_overlay()
	await _fill_tray()
	main.shuffle()
	check(main.rules.tray.is_empty() and not main.rules.is_stuck(), "shuffle empties the tray")
	main.close_overlay()
	main.shuffles_used = 3
	await _fill_tray()
	main.restart()
	check(main.rules.tray.is_empty() and main.score == 0 and not main.over, "trying again starts the level over")

	main.close_overlay()
	main.show_options()
	await shot("9_blast_options")
	# Near the end of a Blast level it offers to clear the rest, and does.
	main.close_overlay()
	await deal(4, "", 0, 2)
	while not main.rules.victory_assured(300) and not main.rules.is_stuck():
		var h: Array = main.rules.hint(20)
		main._play([h[0] if main.rules.alive[h[0]] else h[1]])
	var few: int = main.rules.remaining
	main.testing = false
	main._check_assured()
	await rest(2.0)
	check(main._finish_button.visible and few > 0, "Blast offers to finish with %d tiles left" % few)
	main.start_finishing()
	var spent := 0.0
	while not main.over and spent < 12.0:
		await get_tree().process_frame
		spent += get_process_delta_time()
	main.testing = true
	check(main.rules.is_won(), "and finishes")

	# Every style, on a real board.
	main.close_overlay()
	for n in main.Board.STYLES.size():
		var theme: String = main.Board.STYLES.keys()[n]
		main.records.set_setting("blast_theme", theme)
		await deal(4, "", 0, n + 4)
		check(main.board.style == theme, "Blast level %d uses the chosen theme, %s" % [n + 4, theme])
		for k in 3:
			var h: Array = main.rules.hint(5)
			click(h[0])
		await shot("style_%d_%s" % [n, main.board.style])
	await deal(4, "", 0, 9)
	check(main.board.style == "Midnight", "and the next level keeps it")
	await deal(0, "turtle", Rules.Level.EASY)
	check(main.board.style == "Classic", "without changing the other modes")

	check(main.records.stat(0, "won") == 1, "the win is on file")
	check(main.records.quickest(0).size() == 4, "the quickest game is on file")

	# Assured victory, under each of the three settings.
	for mode in [main.Finish.OFF, main.Finish.AUTO, main.Finish.ASK]:
		main.records.set_setting("finish", mode)
		await deal(0, "four_winds", Rules.Level.EASY, 3)
		while not main.rules.victory_assured() and not main.rules.is_stuck():
			main._play(main.rules.hint(30))
		var left: int = main.rules.remaining
		check(left > 0 and not main.rules.is_stuck(), "victory is assured with %d tiles left" % left)
		main.testing = false
		main._check_assured()
		await rest(2.5)
		main.testing = true
		if mode == main.Finish.OFF:
			check(not main.assured and main.rules.remaining == left, "off: the board is left alone")
		elif mode == main.Finish.AUTO:
			check(main.finishing and main.rules.remaining < left, "finish for me: it starts by itself")
			main.stop_finishing()
			left = main.rules.remaining
			await rest(0.5)
			check(main.rules.remaining == left and not main.over, "and hands the board back on request")
		else:
			check(main._finish_button.visible and main.rules.remaining == left, "ask me first: it offers and waits")
	await shot("5_assured")
	main.start_finishing()
	var waited := 0.0
	while not main.over and waited < 30.0:
		await get_tree().process_frame
		waited += get_process_delta_time()
	check(main.rules.is_won(), "it finishes by itself")
	for i in 70:
		await get_tree().process_frame
	await shot("6_record")
	main.show_records()
	await shot("7_records")
	main.close_overlay()

	# Wrong moves change nothing on the board.
	await deal(0, "turtle", Rules.Level.EASY)
	var free: Array = range(144).filter(func(i): return main.rules.is_free(i))
	var other: Array = free.filter(func(i): return not main.rules.matches(free[0], i) and i != free[0])
	click(range(144).filter(func(i): return not main.rules.is_free(i) and main.board.tile_at(main.board.screen_position(i)) == i)[0])
	check(main.board.selected == -1 and main.rules.remaining == 144, "a blocked tile can't be picked")
	click(free[0])
	click(other[0])
	check(main.board.selected == other[0] and main.rules.remaining == 144, "a mismatch only moves the selection")

	# Save and resume.
	await deal(0, "turtle", Rules.Level.HARD)
	main._play(main.rules.hint(20))
	var r := Rules.new()
	check(r.from_save(main.rules.to_save()) and r.alive == main.rules.alive and r.faces == main.rules.faces, "a saved game comes back")

	# The same with animations on: everything has to come to rest in place.
	main.board.quick = false
	for v in [0, 2, 3, 4]:
		await deal(v, "small" if v == 3 else "courtyard", Rules.Level.EASY, 11)
		await rest(1.2)
		for k in 8:
			var h: Array = main.rules.hint(5)
			for i in h:
				if main.rules.alive[i]:
					click(i)
			await rest(0.05)
			if k == 5:
				await shot("combo_%d" % v)
		main.undo()
		main.undo()
		main.redo()
		await rest(1.6)
		var wrong := 0
		for i in main.board._tiles.size():
			var there: bool = main.rules.alive[i] or main.rules.tray.has(i)
			var n: Node3D = main.board._tiles[i]
			if n.visible != there or (there and not n.position.is_equal_approx(main.board.place(i))):
				wrong += 1
		check(wrong == 0, "%s animations settle (%d astray)" % [main.Records.VARIANTS[v], wrong])
	await deal(0, "turtle", Rules.Level.MEDIUM, 21)
	await rest(1.6)
	main.records._cfg.set_value("settings", "labels", 1)
	main._apply_settings()
	await shot("8_labels")
	print("smoke test: %d failed" % fails)
	main.quit_game(1 if fails else 0)
