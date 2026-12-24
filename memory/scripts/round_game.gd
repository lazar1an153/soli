extends Control
## What the five round games share: a prompt, three hearts and a run of rounds.
## A game overrides play_round(), which returns whether the round was solved. It
## has no return type on purpose: in Godot 4.7.2, awaiting a coroutine declared
## "-> bool" leaves its unfinished state where the caller keeps other bools.

const Card = preload("res://scripts/card.gd")
const Deck = preload("res://scripts/deck.gd")
const Pictures = preload("res://scripts/pictures.gd")
const Puzzles = preload("res://scripts/puzzles.gd")
const Modes = preload("res://scripts/modes.gd")
const UI = preload("res://scripts/ui.gd")
const PRAISE := ["Well done!", "Spot on!", "Lovely!", "That's right!", "Beautifully done!"]
const TOP := 92.0                     # room for the prompt

signal finished(result: Dictionary)
signal action
signal chosen(what: Variant)

var main: Node
var config: Dictionary
var rng := RandomNumberGenerator.new()
var round_ := 0
var lives := 3
var elapsed := 0.0
var over := false
var answer: Variant                   # what a perfect player would click next; for the self-test
var _panel := PanelContainer.new()
var _prompt: Label
var _picture := TextureRect.new()
var _button: Button


func start() -> void:
	rng.randomize()
	setup()
	_prompt = UI.label("", 25)
	_prompt.add_theme_font_override("font", UI.font(800))
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.custom_minimum_size = Vector2(54, 54)
	_picture.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_button = UI.button("", func(): action.emit(), true)
	_panel.add_theme_stylebox_override("panel", UI.box(Color(UI.CREAM, .96), 20, Color.TRANSPARENT, Vector2(24, 8)))
	var row := UI.row([_picture, _prompt, _button], 18)
	row.custom_minimum_size.y = 58
	_panel.add_child(row)
	_panel.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	_panel.grow_horizontal = GROW_DIRECTION_BOTH
	_panel.offset_top = 10
	_panel.z_index = 20
	add_child(_panel)
	resized.connect(arrange)
	say("")
	main.refresh()
	_run()


func _run() -> void:
	var rounds: int = Modes.INFO[config.mode].rounds
	while round_ < rounds and lives > 0:
		var good: bool = await play_round()
		answer = null
		if good:
			round_ += 1
			main.sound("match")
			say(PRAISE[rng.randi() % PRAISE.size()])
			main.refresh()
			await main.rest(self, 1.1)
	over = true
	finished.emit({"won": round_ >= rounds, "rounds": round_, "lives": lives, "seconds": elapsed})


func _process(delta: float) -> void:
	if not over and main.focused and not main.covered():
		elapsed += delta


func setup() -> void:
	pass


func arrange() -> void:
	pass


func play_round():
	return false


## Shows the prompt, with a picture and a button if given.
func say(text: String, button := "", picture := "") -> void:
	_prompt.text = text
	_panel.visible = text != ""
	_button.visible = button != ""
	_button.text = button
	_picture.visible = picture != ""
	if picture != "":
		_picture.texture = Pictures.texture(picture)
	_panel.reset_size()
	_panel.position.x = (size.x - _panel.size.x) / 2


## Waits for the prompt's button. Space and Return press it too.
func press(text: String, button: String) -> void:
	say(text, button)
	answer = "button"
	await action
	answer = null
	main.sound("click")


func lose_heart() -> void:
	lives -= 1
	main.sound("miss")
	main.refresh()


## Lays cards out in the space under the prompt.
func lay_out(cards: Array, aspect := 1.0, most := 190.0) -> void:
	var space := Rect2(Vector2(40, TOP), size - Vector2(80, TOP + 24))
	if cards.is_empty():
		return
	var grid := Deck.layout(cards.size(), space.size, Card.shape(aspect, cards[0].caption), 16)
	if grid.size.x > most:
		grid.size *= most / grid.size.x
	for i in cards.size():
		cards[i].size = grid.size
		cards[i].position = Deck.place(i, cards.size(), grid, space, 16)


func names() -> bool:
	return main.records.setting("names", true)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.echo and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER] and _button and _button.visible and not main.covered():
		get_viewport().set_input_as_handled()
		action.emit()


func can_look() -> bool:
	return false


func status() -> String:
	return "Round %d of %d" % [mini(round_ + 1, Modes.INFO[config.mode].rounds), Modes.INFO[config.mode].rounds]


func hearts() -> int:
	return lives
