extends "res://scripts/round_game.gd"
## What's Missing? One card is taken away while they are all face down.

var choices: Array = []
var _bench := 0.0                     # height kept free for the cards to choose from


func arrange() -> void:
	var n: int = [3, 4, 6, 8][config.level]
	var w := minf(150, (size.x - 80) / n - 14)
	var h := w / Card.shape(true)
	_bench = h + 22
	lay_out(TOP + _bench, 230)
	for i in choices.size():
		choices[i].size = Vector2(w, h)
		choices[i].position = Vector2(size.x / 2 + (i - n / 2.0) * (w + 14) + 7, TOP)
	queue_redraw()


func _draw() -> void:
	if not choices.is_empty():
		draw_rect(Rect2(0, TOP - 10, size.x, _bench), Color(UI.SHADE, .45))
		for y in [TOP - 10, TOP - 10 + _bench]:
			draw_line(Vector2(0, y), Vector2(size.x, y), Color(UI.BRASS, .6), 1)


func play_round():
	for c in choices:
		c.queue_free()
	choices = []
	var p := Puzzles.gone(config.level, round_, config.set, rng)
	deal(p.ids)
	main.sound("slide")
	await press("Study these %d cards" % p.ids.size(), "I'm ready")
	turn_all(false)
	say("One card is taken away")
	await main.rest(self, .8)
	if config.level < 2:
		card_of(p.gone).visible = false       # leaves its gap
	else:
		deal(Puzzles.some(p.ids.filter(func(id): return id != p.gone), 99, rng), false)
	main.sound("slide")
	await main.rest(self, .6)
	turn_all(true)
	for c in cards:
		c.disabled = true
	say("Which one is missing?")
	var right: Control
	for id in p.choices:
		var c := Card.new(id, true, true)
		c.pressed.connect(func(): chosen.emit(c))
		add_child(c)
		choices.append(c)
		if id == p.gone:
			right = c
	arrange()
	var guess: Control = await pick(right)
	for c in choices:
		c.disabled = true
	right.ring = UI.BRASS
	if guess == right:
		return true
	guess.ring = UI.RUST
	guess.shake(main.t(.3))
	lose_chance()
	if lives > 0:
		await press("It was: %s" % Pictures.label(p.gone), "Next")
	else:
		await main.rest(self, 2.0)
	return false
