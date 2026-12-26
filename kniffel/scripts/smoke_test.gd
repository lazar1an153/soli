extends Node
## A self-check of the packaged game: plays whole games with real mouse clicks,
## takes screenshots, and exits with an error code on any problem.
##   "Soli Kniffel" -- --smoke-test --out=/some/folder
## Add --part=play, --part=edges, --part=dice or --part=pictures to run just that part.

const Rules = preload("res://scripts/rules.gd")
const Solver = preload("res://scripts/solver.gd")

var out := ""
var part := ""
var fails := 0
@onready var main: Node = get_parent()


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		if a.begins_with("--part="):
			part = a.trim_prefix("--part=")
	OS.low_processor_usage_mode = false
	_run()


func check(cond: bool, what: String) -> void:
	print("%s  %s  [%.0f s]" % ["ok  " if cond else "FAIL", what, Time.get_ticks_msec() / 1000.0])
	if not cond:
		fails += 1


func frames(n: int):
	for i in n:
		await get_tree().process_frame


func rest(seconds: float):
	await get_tree().create_timer(seconds).timeout


func shot(name: String):
	await frames(3)
	if out != "" and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))


func click(at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		get_viewport().push_input(e, true)


func click_on(c: Control) -> void:
	click(c.get_global_rect().get_center())


func click_box(cat: int) -> void:
	click(main.sheet.global_position + main.sheet.cell_of(cat, main.turn).get_center())


func key(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		get_viewport().push_input(e)


func button(text: String) -> Button:
	for b in main._root.find_children("*", "Button", true, false):
		if b.text == text and b.is_visible_in_tree() and not b.is_queued_for_deletion():
			return b
	return null


func my_move() -> bool:
	return not main.over and not main.players[main.turn].computer and not main.tray.busy and \
		(main.sheet.playable if main.throws else not main._roll.disabled)


func until(what: Callable, seconds := 20.0):
	var end := Time.get_ticks_msec() + seconds * 1000
	while not what.call():
		await frames(1)
		if Time.get_ticks_msec() > end:
			check(false, "waited too long: throws %d, turn %d, busy %s, over %s, held %s" % [main.throws, main.turn, main.tray.busy, main.over, main.tray.held])
			return


## Plays the game on the table to its end, with clicks for every person's turn.
func play_out(turns := 999):
	await frames(3)            # the buttons find their places
	while not main.over and turns > 0:
		await until(func(): return main.over or my_move())
		if main.over:
			return
		if main.throws == 0:
			click_on(main._roll)
			await until(func(): return my_move() and main.throws == 1)
		# Keep whatever shows most, then throw again.
		var c := Rules.counts(main.tray.values)
		var n: int = c.find(c.max()) + 1
		for i in 5:
			if main.tray.values[i] == n and not main.tray.held[i]:
				click(main.tray.seen_at(i))
		await frames(2)
		if main.can_throw():
			var made: int = main.throws
			click_on(main._roll)
			await until(func(): return my_move() and main.throws == made + 1)
		var col: RefCounted = main.players[main.turn].col
		var cat: int = main.solver.choose_box(col, main.tray.values)
		var worth: int = col.worth(cat, main.tray.values)
		click_box(cat)
		if worth == 0:
			if not col.is_free(cat):
				check(false, "crossing out needs a second click")
			click_box(cat)
		if col.boxes[cat] != worth:
			check(false, "a click writes in the box")
			return
		turns -= 1
		await frames(1)


func _run():
	print("Soli Kniffel %s on %s %s, %s, scale %s" % [ProjectSettings.get_setting("application/config/version"),
		OS.get_name(), Engine.get_architecture_name(), RenderingServer.get_video_adapter_name(), get_window().content_scale_factor])
	await frames(5)
	check(main.rival == main.COMPUTER and main._overlay != null, "it starts by offering a game against the computer")
	await shot("01_start")
	click_on(button("Play"))
	await frames(2)
	check(not main.over and main.players.size() == 2 and main.players[1].computer and main.turn == 0, "Play begins, and you go first")
	if part in ["", "play"]:
		await _play()
	if part in ["", "edges"]:
		await _edges()
	if part in ["", "dice"]:
		await _throws(120)
		for hurry in [1, 2]:
			await _hurried(hurry)
	if part in ["", "pictures"]:
		await _pictures()
	print("smoke test: %d failed" % fails)
	get_tree().quit(1 if fails else 0)


func _play():
	main.tray.quick = true
	for rival in [main.COMPUTER, main.FRIEND, main.ALONE]:
		main.rival = rival
		main.level = rival
		main.new_game()
		await play_out()
		await until(func(): return main._overlay != null, 5)
		check(main.over and main._overlay != null and main.players.all(func(p): return p.col.full()), "a whole game is played, kind %d" % rival)
		var sheets: Array = main.records.sheets()
		check(sheets[-1].games.size() == 1 and sheets[-1].games[0].size() == main.players.size() and
			sheets[-1].games[0][0].boxes == main.players[0].col.boxes, "and kept in the block")
	var t: Dictionary = main.records.tally(0)
	check(t.won + t.lost + t.drawn == 1 and main.records.record("games") == 2, "games against the computer and alone count for records")
	main.rival = main.COMPUTER
	for g in 7:
		main.new_game()
		await play_out()
		await until(func(): return main._overlay != null, 5)
	check(main.records.sheets().size() == 5 and main.records.sheets()[3].games.size() == 6 and main.records.sheets()[4].games.size() == 1, "a new sheet starts after six games")
	main.tray.quick = false


func _edges():
	main.rival = main.ALONE
	main.new_game()
	var tray: Node3D = main.tray
	click_box(Rules.CHANCE)
	check(main.players[0].col.is_free(Rules.CHANCE), "nothing can be written before a throw")
	click(tray.seen_at(0))
	check(not tray.held.has(true), "nothing can be kept before a throw")
	key(KEY_SPACE)
	await frames(2)
	check(tray.busy and main.throws == 1, "Space throws")
	click_box(Rules.CHANCE)
	key(KEY_SPACE)
	check(main.throws == 1 and main.players[0].col.is_free(Rules.CHANCE), "clicks wait for the dice")
	await until(func(): return not tray.busy)
	await frames(2)
	for i in 5:
		check(tray.die_at(tray.seen_at(i)) == i, "die %d can be clicked" % i)
	var before: Array = tray.values.duplicate()
	click(tray.seen_at(2))
	await rest(.4)
	check(tray.held[2] and tray._dice[2].position.z > 4.5, "a click keeps a die on the ledge")
	key(KEY_SPACE)
	await frames(2)
	await until(func(): return not tray.busy)
	check(tray.values[2] == before[2] and main.throws == 2 and tray.top(tray._dice[2].basis) == before[2], "a kept die isn't thrown")
	click(tray.seen_at(2))
	await rest(.4)
	var gaps: Array = range(5).filter(func(i): return i != 2).map(func(i): return tray._dice[i].position.distance_to(tray._dice[2].position))
	check(not tray.held[2] and gaps.min() > .99, "and goes back to a clear spot")
	key(KEY_0 + tray.values[0])
	await frames(1)
	check(range(5).all(func(i): return tray.held[i] == (tray.values[i] == tray.values[0])), "a number key keeps every die showing it")
	await rest(.4)
	key(KEY_SPACE)
	await rest(.7)
	main.new_game()
	await frames(3)
	check(main.throws == 0 and not tray.busy and tray._dice.all(func(d): return d.visible and d.freeze), "a new game can start in the middle of a throw")
	await rest(1.5)
	check(main.throws == 0 and not tray.busy and tray._dice.all(func(d): return d.freeze), "and the old throw stays stopped")
	main.rival = main.COMPUTER
	main.starter = 0
	main.new_game()
	check(main.turn == 1, "the players take turns to begin")
	await rest(2.0)
	main.rival = main.ALONE
	main.new_game()
	await rest(3.0)
	check(main.throws == 0, "the computer stops when its game is dropped")
	# What the computer did stays readable until your next throw.
	main.rival = main.COMPUTER
	main.starter = 0
	tray.quick = true
	main.new_game()
	await until(my_move)
	await frames(3)
	check(main._status.text.begins_with("The computer had") and main.sheet.last[0] == 1, "it says what the computer did: " + main._status.text)
	check(main._status.size.x <= main.sheet.position.x, "and that fits beside the sheet")
	await shot("51_news")
	click_on(main._roll)
	await until(func(): return my_move() and main.throws == 1)
	check(main.sheet.last[0] == -1 and not main._status.text.begins_with("The computer had"), "and clears when you throw")
	tray.quick = false
	main.rival = main.ALONE
	# A die thrown again while it's still on its way back from the ledge.
	for hurry in 3:
		main.new_game()
		tray.hurry = hurry
		await frames(3)
		key(KEY_SPACE)
		await until(func(): return my_move() and main.throws == 1)
		click(tray.seen_at(0))
		await rest(.4)
		click(tray.seen_at(0))
		key(KEY_SPACE)
		await until(func(): return my_move() and main.throws == 2)
		check(range(5).all(func(i): return tray._flat(i) and tray.top(tray._dice[i].basis) == tray.values[i]), "the dice read as they lie, speed %d" % hurry)
	tray.hurry = 0
	# House rules, set by clicking.
	main.over = true
	main.show_setup()
	await frames(3)
	click_on(button("A friend, taking turns"))
	click_on(button("House rules"))
	await frames(3)
	await shot("50_house_rules")
	click_on(button("Only the matching dice"))
	click_on(button("No bonus"))
	click_on(button("Done"))
	await frames(3)
	click_on(button("Play"))
	await frames(3)
	var house: RefCounted = main.players[0].col
	house.boxes[Rules.FIVE] = 50
	check(main.rival == main.FRIEND, "the new game panel remembers its choices")
	main.rival = main.ALONE
	check(house.worth(Rules.THREE, [4, 4, 4, 1, 6]) == 12 and house.worth(Rules.FOUR, [5, 5, 5, 5, 6]) == 20 and not house.joker([2, 2, 2, 2, 2]),
		"house rules apply from the next game")
	main.records.set_setting("matching", false)
	main.records.set_setting("extra", true)
	main.new_game()
	# A further Kniffel.
	var col: RefCounted = main.players[0].col
	col.boxes[Rules.FIVE] = 50
	main.throws = 3
	tray.values = [2, 2, 2, 2, 2]
	main.refresh()
	click_box(Rules.LARGE)
	check(col.boxes[Rules.LARGE] == 40 and col.extras == 1 and col.total() == 140, "a further Kniffel earns 50 and fits any box")


## Many real throws, sped up: every one must end with five flat dice inside the tray.
func _throws(count: int):
	const FAST := 6
	Engine.time_scale = FAST
	Engine.physics_ticks_per_second = 120 * FAST
	Engine.max_physics_steps_per_frame = 120
	var tray: Node3D = main.tray
	tray.reset()
	var seen := [0, 0, 0, 0, 0, 0]
	var bad := 0
	var longest := 0.0
	var sum := 0.0
	for n in count:
		tray.clear_holds()
		var ticks := Engine.get_physics_frames()
		tray.throw()
		await until(func(): return not tray.busy)
		var took := (Engine.get_physics_frames() - ticks) / 120.0
		longest = maxf(longest, took)
		sum += took
		for i in 5:
			seen[tray.values[i] - 1] += 1
			var p: Vector3 = tray._dice[i].position
			if tray.busy or not tray._flat(i) or absf(p.x) > tray.HALF.x or absf(p.z) > tray.HALF.y:
				bad += 1
		for i in 5:
			for j in i:
				if tray._dice[i].position.distance_to(tray._dice[j].position) < .97:
					bad += 1
	Engine.time_scale = 1
	Engine.physics_ticks_per_second = 120
	var chi := 0.0
	for s in seen:
		chi += pow(s - count * 5 / 6.0, 2) / (count * 5 / 6.0)
	print("%d throws: numbers %s, chi squared %.1f, %.1f s on average, longest %.1f s" % [count, seen, chi, sum / count, longest])
	check(bad == 0, "every die lands flat in the tray")
	check(chi < 25.7, "no number comes up too often")          # one chance in 10,000 of failing by luck


## Quicker throws must end just as well, and leave the clock as it was.
func _hurried(hurry: int):
	var tray: Node3D = main.tray
	tray.hurry = hurry
	tray.reset()
	var bad := 0
	var start := Time.get_ticks_msec()
	for n in 15:
		tray.clear_holds()
		tray.held[n % 5] = n % 3 == 0
		tray.throw()
		await until(func(): return not tray.busy)
		for i in 5:
			if not tray.held[i] and not tray._flat(i):
				bad += 1
	print("throw speed %d takes %.1f s on average" % [hurry, (Time.get_ticks_msec() - start) / 15000.0])
	check(bad == 0 and Engine.time_scale == 1.0 and Engine.physics_ticks_per_second == 120, "quick throws land flat, speed %d" % hurry)
	tray.throw()
	await rest(.1)
	tray.reset()
	check(Engine.time_scale == 1.0, "a dropped quick throw leaves the clock alone")
	tray.hurry = 0


## Pictures of everything.
func _pictures():
	main.tray.quick = true
	main.rival = main.COMPUTER
	main.starter = 1
	main.new_game()
	await play_out(7)
	await until(my_move)
	main.tray.quick = false
	await rest(.6)
	click_on(main._roll)
	for k in 5:
		await rest(.4)
		await shot("10_throw_%d" % k)
	await until(my_move)
	click(main.tray.seen_at(1))
	await rest(.5)
	click_on(main._tip)
	await shot("11_tip")
	main.banner("Kniffel!", 1.7)
	main.fireworks.launch(5)
	await rest(1.4)
	await shot("12_kniffel")
	await rest(1.5)
	for p in [["show_setup", "20_new_game"], ["show_options", "21_options"], ["show_help", "22_rules"], ["show_records", "23_records"], ["show_credits", "24_credits"]]:
		main.call(p[0])
		await shot(p[1])
		var panel: Control = main._overlay.get_child(1).get_child(0)
		check(panel.size.y <= main._root.size.y and panel.size.x <= main._root.size.x, "%s fits the window" % p[1])
		main.close_overlay()
	main.tray.quick = true
	await play_out()
	main.tray.quick = false
	await until(func(): return main._overlay != null, 5)
	await rest(1.2)
	await shot("30_result")
	main.show_block()
	await shot("31_block")
	main.close_overlay()
	main.records.set_setting("english", true)
	for look in [["Red", "Blue"], ["Black", "Red"], ["Blue", "Grey"], ["Green", "Red"], ["Wood", "Green"]]:
		main.tray.set_dice(look[0])
		main.tray.set_felt(look[1])
		await shot("40_%s" % look[0])
