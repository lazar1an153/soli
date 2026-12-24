extends "res://scripts/round_game.gd"
## Animals standing about in a landscape. Shared by Hide and Seek and Who Left?

const Spot = preload("res://scripts/spot.gd")
const BACKDROPS := ["savanna", "meadow", "mountains", "gum_forest", "outback"]


var spots: Array = []
var backdrop := TextureRect.new()
var _scenes: Array = []


func setup() -> void:
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	backdrop.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	backdrop.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(backdrop)
	_scenes = Puzzles.some(BACKDROPS, BACKDROPS.size(), rng)


## Three rows of five, staggered, nearer ones larger.
func _stand(s: Spot) -> void:
	var row := s.spot / 5
	var w := minf(size.y * [.19, .215, .24][row], size.x / 5.9)
	s.size = Vector2(w, w * .8)
	var x: float = size.x * (.12 + .17 * (s.spot % 5) + [.0, .085, .0][row])
	s.position = Vector2(x - w / 2, size.y * [.665, .815, .96][row] - s.size.y)
	s.z_index = row


func arrange() -> void:
	for s in spots:
		_stand(s)


func gather(animals: Array, places: Array, clickable: bool) -> void:
	for s in spots:
		s.queue_free()
	spots = []
	backdrop.texture = load("res://assets/wide/%s.jpg" % _scenes[round_ % _scenes.size()])
	for i in animals.size():
		var s := Spot.new()
		s.id = animals[i]
		s.spot = places[i]
		s.named = names()
		s.disabled = not clickable
		s.pressed.connect(func(): chosen.emit(s))
		add_child(s)
		spots.append(s)
	arrange()
