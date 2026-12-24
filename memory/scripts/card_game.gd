extends Control
## The table for Pairs, Threes, Wandering Cards, Animal Homes and Car Spotter.

const Deck = preload("res://scripts/deck.gd")
const Card = preload("res://scripts/card.gd")
const Pictures = preload("res://scripts/pictures.gd")
const UI = preload("res://scripts/ui.gd")
const GAP := 12.0

signal finished(result: Dictionary)

var main: Node
var config: Dictionary                # {mode, set, level, players, look}
var deck := Deck.new()
var nodes: Array = []
var elapsed := 0.0
var running := false
var busy := true
var helped := false
var over := false
var _miss_timer: Tween
var _caption := true


func start() -> void:
	deck.deal(config.mode, config.set, config.level, config.players, randi())
	_caption = main.records.setting("names", true) if config.mode != "cars" else config.level < 2
	for c in deck.cards:
		var n := Card.new(c.id, false, _caption)
		n.pressed.connect(_on_card.bind(nodes.size()))
		add_child(n)
		nodes.append(n)
	resized.connect(_arrange)
	_arrange()
	main.sound("slide")
	for i in nodes.size():
		nodes[i].modulate.a = 0.0
		create_tween().tween_property(nodes[i], "modulate:a", 1.0, main.t(.25)).set_delay(main.t(.018 * i))
	await main.rest(self, .3 + .018 * nodes.size())
	if config.look:
		await _show_all(2.0 + nodes.size() * .15)
	busy = false
	_say_turn()


func _aspect() -> float:
	return 4.0 / 3.0 if config.mode == "cars" else Pictures.aspect(config.set)


func _arrange() -> void:
	var space := Rect2(Vector2(28, 14), size - Vector2(56, 34))
	var grid := Deck.layout(nodes.size(), space.size, Card.shape(_aspect(), _caption), GAP)
	# A dozen cards needn't be enormous.
	var most := 230.0 * (1.25 if _aspect() > 1.0 else 1.0)
	if grid.size.x > most:
		grid.size *= most / grid.size.x
	for i in nodes.size():
		nodes[i].size = grid.size
		nodes[i].position = Deck.place(i, nodes.size(), grid, space, GAP)


func _process(delta: float) -> void:
	if running and not over and main.focused and not main.covered():
		elapsed += delta


## Clicking the empty table also turns a missed pair back.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and not busy and deck.missed():
		_end_miss()


func _on_card(i: int) -> void:
	if busy or over:
		return
	if deck.missed():
		await _end_miss()
		if config.mode == "wander" or busy:
			return
	running = true
	var picked := deck.picked + [i]
	var result := deck.pick(i)
	if result == Deck.IGNORED:
		return
	nodes[i].turn(true, main.t(.28))
	main.sound("flip")
	main.refresh()
	if result == Deck.TURNED:
		return
	busy = true
	await main.rest(self, .34)
	busy = false
	if result == Deck.MATCH:
		main.sound("match")
		for p in picked:
			nodes[p].ring = UI.GREEN
			nodes[p].hop(main.t(.5))
		main.toast(_match_words(picked))
		_fade(picked)
		main.refresh()
		if deck.won():
			over = true
			await main.rest(self, 1.1)
			finished.emit({"won": true, "turns": deck.turns, "seconds": elapsed, "helped": helped, "scores": deck.scores})
		return
	main.sound("miss")
	for p in picked:
		nodes[p].shake(main.t(.3))
	var stay: float = [0.0, 2.5, 1.2][main.records.setting("stay", 1)]
	if stay == 0.0:
		main.toast("Click anywhere to turn them back", 60.0)
	else:
		_miss_timer = create_tween()
		_miss_timer.tween_interval(main.t(stay))
		_miss_timer.tween_callback(_end_miss)


func _match_words(picked: Array) -> String:
	var a: String = deck.cards[picked[0]].id
	var b: String = deck.cards[picked[1]].id
	if config.mode == "homes":
		if a.begins_with("scenes/"):
			a = b
		for h in Pictures.HOMES:
			if a == "pictures/" + h[0]:
				return "%s: %s" % [Pictures.label(a), Pictures.label("scenes/" + h[1])]
	return Pictures.label(a)


func _fade(picked: Array) -> void:
	await main.rest(self, .9)
	for p in picked:
		nodes[p].ring = Color.TRANSPARENT
		nodes[p].disabled = true
		nodes[p].settle()
		nodes[p].mouse_default_cursor_shape = CURSOR_ARROW
		create_tween().tween_property(nodes[p], "dim", .55, main.t(.3))


func _end_miss() -> void:
	if not deck.missed():
		return
	if _miss_timer:
		_miss_timer.kill()
	main.hide_toast()
	for p in deck.picked:
		nodes[p].turn(false, main.t(.24))
	main.sound("flip")
	var swaps := deck.end_miss()
	if swaps.size():
		busy = true
		await main.rest(self, .35)
		main.sound("slide")
		for s in swaps:
			var a: Control = nodes[s[0]]
			var b: Control = nodes[s[1]]
			for pair in [[a, b.position], [b, a.position]]:
				pair[0].z_index = 3
				create_tween().tween_property(pair[0], "position", pair[1], main.t(.75)).set_trans(Tween.TRANS_SINE)
		await main.rest(self, .85)
		# The cards have moved; now let each node stand for its own place again.
		for s in swaps:
			for i in s:
				nodes[i].z_index = 0
				nodes[i].set_id(deck.cards[i].id)
		_arrange()
		busy = false
	main.refresh()
	_say_turn()


func _say_turn() -> void:
	main.refresh()
	if config.players == 2:
		main.toast("Player %d's turn" % (deck.player + 1))


func _show_all(seconds: float) -> void:
	for i in nodes.size():
		nodes[i].turn(true, main.t(.28))
	main.sound("flip")
	await main.rest(self, seconds)
	for i in nodes.size():
		nodes[i].turn(deck.cards[i].done or deck.picked.has(i), main.t(.28))
	main.sound("flip")
	await main.rest(self, .3)


func can_look() -> bool:
	return not busy and not over and config.players == 1 and not deck.missed()


## Shows every card for a moment. The game no longer counts for a record.
func quick_look() -> void:
	if not can_look():
		return
	helped = true
	busy = true
	main.refresh()
	await _show_all(2.5)
	busy = false
	main.refresh()


func status() -> String:
	if config.players == 2:
		return "Player 1: %d     Player 2: %d" % deck.scores
	return "%d turn%s     %d to find" % [deck.turns, "" if deck.turns == 1 else "s", deck.matches_left()]


func hearts() -> int:
	return -1
