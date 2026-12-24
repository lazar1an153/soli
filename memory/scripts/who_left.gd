extends "res://scripts/landscape_game.gd"
## Who Left? One animal slips away in the night.

var night := ColorRect.new()
var choices: Array = []


func setup() -> void:
	super()
	night.color = Color("0c1838", 0.0)
	night.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	night.mouse_filter = MOUSE_FILTER_IGNORE
	night.z_index = 10
	add_child(night)


func arrange() -> void:
	super()
	if choices.is_empty():
		return
	var w := minf(118, (size.x - 80) / choices.size() - 14)
	var h := w / Card.shape(1.0, true)
	for i in choices.size():
		choices[i].size = Vector2(w, h)
		choices[i].position = Vector2(size.x / 2 + (i - choices.size() / 2.0) * (w + 14) + 7, TOP + 4)


func play_round():
	for c in choices:
		c.queue_free()
	choices = []
	var p := Puzzles.gone(config.level, round_, rng)
	gather(p.animals, p.spots, false)
	main.sound("slide")
	await press("Take a good look at everyone", "Good night")
	say("Night falls...")
	create_tween().tween_property(night, "color:a", 1.0, main.t(.8))
	await main.rest(self, 1.3)
	var rest_: Array = p.animals.filter(func(a): return a != p.left)
	var places: Array = []
	for i in p.animals.size():
		if p.animals[i] != p.left:
			places.append(p.later[i])
	gather(rest_, places, false)
	create_tween().tween_property(night, "color:a", 0.0, main.t(.8))
	await main.rest(self, .8)
	say("Who left?")
	var right: Control
	for id in p.choices:
		var c := Card.new(id, true, true)
		c.pressed.connect(func(): chosen.emit(c))
		c.z_index = 12
		add_child(c)
		choices.append(c)
		if id == p.left:
			right = c
	arrange()
	answer = right
	var pick: Control = await chosen
	while main.covered():
		pick = await chosen
	answer = null
	for c in choices:
		c.disabled = true
	right.ring = UI.GREEN
	if pick == right:
		return true
	pick.ring = UI.CORAL
	pick.shake(main.t(.3))
	lose_heart()
	if lives > 0:
		await press("It was the %s" % Pictures.label(p.left).to_lower(), "Try another")
	else:
		await main.rest(self, 2.0)
	return false
