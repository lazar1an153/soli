extends Node
## A self-check of the packaged game: plays every variant through the real
## interface, takes screenshots, and exits with an error code on any problem.
##   "Soli Mahjong" -- --smoke-test --out=/some/folder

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
	print("%s  %s" % ["ok  " if cond else "FAIL", what])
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


func _run() -> void:
	print("Soli Mahjong %s on %s %s, %s, scale %s" % [ProjectSettings.get_setting("application/config/version"),
		OS.get_name(), Engine.get_architecture_name(), RenderingServer.get_video_adapter_name(), get_window().content_scale_factor])
	await get_tree().process_frame
	await deal(0, "turtle", Rules.Level.EASY)
	await shot("1_classic")
	main.show_new_game()
	await shot("2_new_game")
	main.close_overlay()
	main.show_options()
	await shot("3_options")
	main.close_overlay()
	for v in 4:
		await deal(v, "small" if v == 3 else "courtyard", Rules.Level.EASY)
		var guard := 0
		while not main.over and guard < 300:
			guard += 1
			var h: Array = main.rules.hint(12)
			if h.is_empty():
				break
			var before: int = main.rules.remaining
			for i in h:
				click(i)
			check(main.rules.remaining < before, "a click plays the move") if main.rules.remaining >= before else null
			if guard == 14:
				await shot("4_variant_%d" % v)
		check(main.rules.is_won(), "%s is won by clicking" % main.Records.VARIANTS[v])
		main.close_overlay()
	check(main.records.stat(0, "won") == 1, "the win is on file")
	check(main.records.quickest(0).size() == 3, "the quickest game is on file")

	# Assured victory: hand over near the end and let the game finish itself.
	await deal(0, "four_winds", Rules.Level.EASY, 3)
	while not main.rules.victory_assured() and not main.rules.is_stuck():
		var h: Array = main.rules.hint(30)
		main._play(h)
	check(main.rules.remaining > 0 and not main.rules.is_stuck(), "victory is assured with %d tiles left" % main.rules.remaining)
	main.assured = true
	main._update_ui()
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

	# Save and resume.
	await deal(0, "turtle", Rules.Level.HARD)
	main._play(main.rules.hint(20))
	var r := Rules.new()
	check(r.from_save(main.rules.to_save()) and r.alive == main.rules.alive and r.faces == main.rules.faces, "a saved game comes back")

	# The same with animations on: everything has to come to rest in place.
	main.board.quick = false
	for v in [0, 2, 3]:
		await deal(v, "small" if v == 3 else "courtyard", Rules.Level.EASY, 11)
		await rest(1.2)
		for k in 8:
			var h: Array = main.rules.hint(5)
			for i in h:
				click(i)
			await rest(0.05)
		main.undo()
		main.undo()
		main.redo()
		await rest(1.0)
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
