extends Control
## A few seconds of fireworks, drawn over everything. Ignores the mouse.

const COLORS := [Color("e9c46a"), Color("f4e3b2"), Color("d99a5b"), Color("c9a86a"), Color("9fc9b4"), Color("f7f3ea")]
const GRAVITY := 190.0
const SPARKS := 110

signal burst

var _rockets: Array = []
var _sparks: Array = []          # [pos, vel, age, life, color, size]
var _left := 0
var _wait := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m
	set_process(false)


func launch(shells := 12) -> void:
	_left = shells
	_wait = 0.0
	set_process(true)


func stop() -> void:
	_left = 0
	_rockets.clear()
	_sparks.clear()
	set_process(false)
	queue_redraw()


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_wait -= delta
	if _left > 0 and _wait <= 0.0:
		_left -= 1
		_wait = _rng.randf_range(0.12, 0.42)
		var x := size.x * _rng.randf_range(0.12, 0.88)
		_rockets.append([Vector2(x, size.y), Vector2(_rng.randf_range(-40, 40), -size.y * _rng.randf_range(1.0, 1.35)),
			size.y * _rng.randf_range(0.14, 0.38), COLORS[_rng.randi() % COLORS.size()]])
	for r in _rockets.duplicate():
		r[0] += r[1] * delta
		if r[0].y <= r[2]:
			_rockets.erase(r)
			_explode(r[0], r[3])
	var alive: Array = []
	for s in _sparks:
		s[2] += delta
		if s[2] < s[3]:
			s[1] = s[1] * (1.0 - 1.5 * delta) + Vector2(0, GRAVITY * delta)
			s[0] += s[1] * delta
			alive.append(s)
	_sparks = alive
	queue_redraw()
	if _left == 0 and _rockets.is_empty() and _sparks.is_empty():
		set_process(false)


func _explode(at: Vector2, color: Color) -> void:
	burst.emit()
	var second: Color = COLORS[_rng.randi() % COLORS.size()]
	var ring := _rng.randf() < 0.35
	var reach := size.y * _rng.randf_range(0.45, 0.8)
	for i in SPARKS:
		var dir := Vector2.from_angle(TAU * i / SPARKS + _rng.randf_range(-0.05, 0.05))
		var speed := reach * (_rng.randf_range(0.92, 1.0) if ring else sqrt(_rng.randf()))
		_sparks.append([at, dir * speed, 0.0, _rng.randf_range(0.9, 1.7),
			color if i % 3 else second, _rng.randf_range(2.2, 4.2)])


func _draw() -> void:
	for r in _rockets:
		draw_line(r[0], r[0] - r[1] * 0.05, Color(1, 0.85, 0.6, 0.8), 2.5, true)
	for s in _sparks:
		var fade: float = 1.0 - s[2] / s[3]
		var c: Color = s[4]
		c.a = fade
		draw_line(s[0], s[0] - s[1] * 0.09, Color(c, fade * 0.6), s[5], true)
		draw_circle(s[0], s[5] * (0.5 + fade * 0.5), c.lerp(Color.WHITE, fade * 0.35))
