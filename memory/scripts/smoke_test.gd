extends Node
## A self-check of the packaged game: plays every mode with real mouse clicks,
## takes screenshots, and exits with an error code on any problem.
##   "Soli Memory" -- --smoke-test --out=/some/folder
## Add --part=play, --part=edges or --part=pictures to run just that third.

const Modes = preload("res://scripts/modes.gd")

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


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func rest(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func shot(name: String) -> void:
	await frames(3)
	await RenderingServer.frame_post_draw
	if out != "":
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


func button(text: String, from: Node = null) -> Button:
	for b in (from if from else main._root).find_children("*", "Button", true, false):
		if b.text == text and b.is_visible_in_tree() and not b.is_queued_for_deletion():
			return b
	return null


## Waits for the results to come up.
func result() -> void:
	for i in 300:
		if main.covered():
			return
		await frames(1)


## Finishes the card game on the table, remembering everything.
func play_cards(stop_after := 999) -> void:
	var g: Control = main.game
	var guard := 0
	while is_instance_valid(g) and not g.over and guard < 2000:
		guard += 1
		await frames(1)
		if g.busy or g.deck.missed():
			continue
		var group := -1
		if g.deck.picked.size():
			group = g.deck.cards[g.deck.picked[0]].group
		for i in g.deck.cards.size():
			var c: Dictionary = g.deck.cards[i]
			if not c.done and not g.deck.picked.has(i) and (group < 0 or c.group == group):
				click_on(g.nodes[i])
				break
		if g.deck.turns >= stop_after:
			return


## Answers a round game: right every time, or wrong every time.
func play_rounds(right: bool, until := 999) -> void:
	var g: Control = main.game
	var guard := 0
	while is_instance_valid(g) and not g.over and guard < 20000 and g.round_ < until:
		guard += 1
		await frames(1)
		var want: Variant = g.answer
		if want == null:
			continue
		if want is String:
			click_on(g._button)
		elif right:
			click_on(want)
		else:
			for c in want.get_parent().get_children():
				if c is BaseButton and c != want and not c.is_queued_for_deletion() and not c.disabled and c.get("badge") in ["", null] and (main.config.mode != "hide" or not c.up) and (main.config.mode != "gone" or main.game.choices.has(c)):
					click_on(c)
					break



func _run() -> void:
	print("Soli Memory %s on %s %s, %s, scale %s" % [ProjectSettings.get_setting("application/config/version"),
		OS.get_name(), Engine.get_architecture_name(), RenderingServer.get_video_adapter_name(), get_window().content_scale_factor])
	await frames(5)
	await shot("01_home")
	var img := get_viewport().get_texture().get_image()
	check(img.get_pixel(img.get_width() / 2, 3).g > img.get_pixel(img.get_width() / 2, 3).r, "the table is drawn")
	click_on(main.home.tiles[0])
	await frames(2)
	check(main.covered(), "a tile opens its game")
	await shot("02_setup")
	click_on(button("Medium"))
	await frames(1)
	click_on(button("Play"))
	await frames(2)
	check(main.game != null and main.game.deck.cards.size() == 20, "Play deals the chosen level")

	if part in ["", "play"]:
		await _play_all()
	if part in ["", "edges"]:
		await _edges()
	if part in ["", "pictures"]:
		await _pictures()
	print("smoke test: %d failed" % fails)
	get_tree().quit(1 if fails else 0)


## Every mode, won and lost.
func _play_all() -> void:
	main.speed = .03
	for mode in Modes.ORDER:
		main.play(mode, "animals", 0)
		if Modes.is_cards(mode):
			await play_cards()
			await result()
			check(main.covered() and main.records.best(mode, 0).get("turns") == Modes.INFO[mode].sizes[0] / main.game.deck.need, mode + " is won by clicking")
		else:
			await play_rounds(true)
			await result()
			check(main.covered() and main.records.best(mode, 0).get("rounds") == Modes.INFO[mode].rounds, mode + " is won by clicking")
			main.play(mode, "animals", 3)
			await play_rounds(true)
			await result()
			check(main.records.best(mode, 3).get("rounds") == Modes.INFO[mode].rounds, mode + " is won on Expert")
			main.play(mode, "animals", 1)
			await play_rounds(false)
			await result()
			check(main.covered() and main.game.lives == 0 and main.game.round_ == 0, mode + " ends after three mistakes")
	main.play("cars", "", 3)
	await play_cards()
	await result()
	check(main.records.best("cars", 3).get("turns") == 18, "Car Spotter is won on Expert")


func _edges() -> void:
	main.speed = .03
	# Misses, for every way of turning cards back.
	for stay in 3:
		main.records.set_setting("stay", stay)
		main.play("wander", "places", 3)
		var g: Control = main.game
		while g.busy:
			await frames(1)
		var before: Array = g.deck.cards.map(func(c): return c.id)
		var other: int = range(1, 30).filter(func(i): return g.deck.cards[i].group != g.deck.cards[0].group)[0]
		click_on(g.nodes[0])
		await frames(1)
		click_on(g.nodes[other])
		await frames(1)
		check(g.deck.missed(), "a miss shows both cards")
		await rest(.25)
		if stay == 0:
			check(g.deck.missed(), "cards wait for a click")
			click(g.get_global_rect().position + Vector2(5, 5))
		for k in 300:
			if not g.deck.missed() and not g.busy and g.nodes.all(func(n): return not n.up):
				break
			await frames(1)
		check(not g.deck.missed() and not g.busy and g.nodes.all(func(n): return not n.up), "cards turn back")
		var now: Array = g.deck.cards.map(func(c): return c.id)
		check(before != now and g.nodes.map(func(n): return n.id) == now, "wandering cards moved, and the table agrees")
	main.records.set_setting("stay", 1)

	# Leaving in the middle of anything must be safe.
	for mode in Modes.ORDER:
		main.play(mode, "cars", 1)
		await frames(6)
		main.go_home()
		await frames(2)
	check(main.home != null, "games can be left at any time")

	# Arrow keys and Space.
	main.play("pairs", "animals", 0)
	while main.game.busy:
		await frames(1)
	for key in [KEY_RIGHT, KEY_RIGHT, KEY_SPACE]:
		for down in [true, false]:
			var e := InputEventKey.new()
			e.keycode = key
			e.physical_keycode = key
			e.pressed = down
			get_viewport().push_input(e)
		await frames(2)
	check(main.game.deck.picked == [1], "cards can be turned from the keyboard")

	# Two players.
	var held: Dictionary = main.records.best("pairs", 0)
	main.play("pairs", "flowers", 0, 2)
	await play_cards()
	await result()
	check(main.covered() and main.records.best("pairs", 0) == held, "two players finish, with no record")


## Pictures of everything in the middle of a game.
func _pictures() -> void:
	for s in [["pairs", "places", 1, 4], ["homes", "", 1, 3], ["cars", "", 1, 4], ["threes", "flowers", 1, 3], ["wander", "animals", 2, 4], ["pairs", "cars", 3, 5]]:
		main.speed = .03
		main.play(s[0], s[1], s[2])
		await play_cards(s[3])
		main.speed = 1.0
		await rest(.4)
		for i in range(main.game.nodes.size()).filter(func(i): return not main.game.deck.cards[i].done).slice(0, 2 if s[0] != "cars" else 5):
			main.game.nodes[i].turn(true, 0)
		await rest(1.2)
		await shot("10_%s_%s" % [s[0], s[1]])
	for s in [["hide", 2, "landmarks"], ["gone", 2, "animals"], ["gone", 1, "cars"], ["arrival", 2, "flowers"], ["trip", 1, "places"], ["follow", 2, "animals"]]:
		main.speed = .03
		main.play(s[0], s[2], s[1])
		await play_rounds(true, 2)
		main.speed = 1.0
		while main.game.answer == null or main.game.answer is String:
			await frames(1)
			if main.game.answer is String:
				await rest(.4)
				await shot("20_%s%d_look" % [s[0], s[1]])
				click_on(main.game._button)
				await frames(2)
		await rest(1.0)
		await shot("20_%s%d_ask" % [s[0], s[1]])
	main.records.clear()
	main.speed = .03
	main.play("homes", "", 0)
	await play_cards()
	main.speed = 1.0
	await rest(1.6)
	await shot("30_result")
	main.show_help()
	await shot("31_help")
	main.show_options()
	await shot("32_options")
	main.show_records()
	await shot("33_records")
	main.show_credits()
	await shot("34_credits")
	main.close_overlay()
