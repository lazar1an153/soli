extends Node3D
## The 3D table: draws the tiles, animates them, and turns clicks into tiles.

const TILE_MESH := preload("res://assets/tiles/tile.obj")
const ATLAS := Vector2i(8, 6)
const BLANK := 47
const STEP := Vector3(0.51, 0.8, 0.662)       # half a tile across, a layer up, half a tile down
const PITCH := deg_to_rad(66)
const BACKS := {"Jade": Color(0.05, 0.36, 0.22), "Bamboo": Color(0.72, 0.45, 0.17),
	"Crimson": Color(0.5, 0.06, 0.08), "Midnight": Color(0.07, 0.13, 0.36)}
const TABLES := {"Green felt": Color(0.05, 0.25, 0.17), "Blue felt": Color(0.05, 0.13, 0.25),
	"Burgundy": Color(0.24, 0.05, 0.08), "Charcoal": Color(0.09, 0.095, 0.1)}

## Each style is a full set: tile pictures, tile colours and what's behind them.
const STYLES := {
	"Classic": {"faces": "res://assets/tiles/faces", "body": Color(0.86, 0.79, 0.64), "back": "Jade", "table": "Green felt"},
	"Garden": {"faces": "res://assets/styles/garden", "body": Color(0.88, 0.84, 0.7), "back": Color(0.2, 0.5, 0.16), "table": "res://assets/styles/garden_table.jpg"},
	"Ocean": {"faces": "res://assets/styles/ocean", "body": Color(0.8, 0.88, 0.9), "back": Color(0.03, 0.42, 0.55), "table": "res://assets/styles/ocean_table.jpg"},
	"Blossom": {"faces": "res://assets/tiles/faces", "tint": Color(1.0, 0.95, 0.96), "body": Color(0.92, 0.77, 0.79), "back": Color(0.66, 0.2, 0.36), "table": "res://assets/styles/blossom_table.jpg"},
	"Bakery": {"faces": "res://assets/styles/bakery", "body": Color(0.92, 0.82, 0.66), "back": Color(0.75, 0.3, 0.34), "table": "res://assets/styles/bakery_table.jpg"},
	"Midnight": {"faces": "res://assets/styles/midnight", "body": Color(0.035, 0.04, 0.065), "back": Color(0.62, 0.4, 0.09), "table": "res://assets/styles/midnight_table.jpg"},
}

signal tile_clicked(tile: int)
## Matched tiles have just met: where on screen, the combo, and whether a
## bonus tile went off.
signal clacked(at: Vector2, chain: int, big: bool)

enum Look { PLAIN, SHADED, SELECTED, BONUS, BONUS_SHADED }

var rules: RefCounted
var labels := false
var style := "Classic"
var shade_blocked := true
var quick := false                            # skip animations (tests)
var effects := true                           # the full match animation
var margins := [76.0, 56.0]                   # pixels kept clear above and below
var selected := -1

var _tiles: Array = []                        # MeshInstance3D per tile
var _shown: Array = []                        # last [face, look] per tile
var _moving := {}                             # tile -> Tween
var _heading := {}                            # tile -> where refresh() last sent it
var _glows := {}
var _leaving := {}                            # tiles on their way off the table
var _face_mats := {}
var _body := []
var _back := []
var _camera := Camera3D.new()
var _table := MeshInstance3D.new()
var _felt: NoiseTexture2D
var _scenery := false
var _tray := Node3D.new()
var _line := MeshInstance3D.new()
var _line_tween: Tween
var _tray_z := 0.0
var _origin := Vector3.ZERO


func _ready() -> void:
	_camera.fov = 20
	_camera.near = 1.0
	_camera.far = 200.0
	_camera.rotation = Vector3(-PITCH, 0, 0)
	add_child(_camera)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -40, 0)
	sun.light_color = Color(1, 0.95, 0.86)
	sun.light_energy = 0.64
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.75
	sun.shadow_blur = 1.4
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 90
	add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.08, 0.06)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.82, 0.88, 1.0)
	env.ambient_light_energy = 0.33
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var plane := PlaneMesh.new()
	plane.size = Vector2(160, 160)
	_table.mesh = plane
	add_child(_table)
	add_child(_tray)
	add_child(_line)
	for look in Look.size():
		_body.append(_plain_material(Color.WHITE, look, 0.4))
		_back.append(_plain_material(Color.WHITE, look, 0.28))
	set_style("Classic")
	get_viewport().size_changed.connect(frame_board)


func _plain_material(c: Color, look: int, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.roughness = rough
	_tint(m, c, look)
	return m


func _tint(m: StandardMaterial3D, c: Color, look: int) -> void:
	m.albedo_color = c * [Color.WHITE, Color(0.66, 0.67, 0.7), Color(1.0, 0.86, 0.5), Color(1.0, 0.8, 0.32), Color(0.72, 0.56, 0.24)][look]
	if look == Look.SELECTED:
		m.emission_enabled = true
		m.emission = Color(0.35, 0.22, 0.02)


## `back` and `table` replace the style's own when they aren't empty.
func set_style(name: String, back := "", table := "") -> void:
	style = name if STYLES.has(name) else "Classic"
	var st: Dictionary = STYLES[style]
	var under = back if back != "" else st.back
	for look in Look.size():
		var bonus: bool = look >= Look.BONUS
		_tint(_body[look], Color(0.95, 0.66, 0.16) if bonus else st.body, look % 3 if not bonus else 0)
		if look == Look.BONUS_SHADED:
			_body[look].albedo_color = Color(0.6, 0.42, 0.12)
		_tint(_back[look], under if under is Color else BACKS.get(under, BACKS.Jade), look)
	_set_table(table if table != "" else st.table)
	_face_mats.clear()
	_shown.fill(null)
	refresh()


func _set_table(name: String) -> void:
	var m := StandardMaterial3D.new()
	m.roughness = 1.0
	m.metallic_specular = 0.1
	_scenery = name.begins_with("res://")
	if _scenery:
		m.albedo_texture = load(name)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	else:
		if _felt == null:
			var noise := FastNoiseLite.new()
			noise.frequency = 0.35
			noise.fractal_octaves = 2
			_felt = NoiseTexture2D.new()
			_felt.width = 256
			_felt.height = 256
			_felt.seamless = true
			_felt.noise = noise
			var ramp := Gradient.new()
			ramp.set_color(0, Color(0.82, 0.82, 0.82))
			ramp.set_color(1, Color(1.12, 1.12, 1.12))
			_felt.color_ramp = ramp
		m.albedo_color = TABLES.get(name, TABLES["Green felt"])
		m.albedo_texture = _felt
	_table.material_override = m
	_fit_table()


## Lays the table plane so that it just covers the view, which puts the whole
## background picture on screen.
func _fit_table() -> void:
	var view := get_viewport().get_visible_rect().size
	var box := Rect2()
	for k in 4:
		var corner := Vector2(view.x * (k % 2), view.y * (k / 2))
		var from := _camera.project_ray_origin(corner)
		var dir := _camera.project_ray_normal(corner)
		var hit := from - dir * (from.y / dir.y) if absf(dir.y) > 0.01 else Vector3.ZERO
		var p := Vector2(hit.x, hit.z)
		box = Rect2(p, Vector2.ZERO) if k == 0 else box.expand(p)
	box = box.grow(1.0)
	_table.mesh.size = box.size
	_table.position = Vector3(box.get_center().x, 0, box.get_center().y)
	_table.material_override.uv1_scale = Vector3.ONE if _scenery else Vector3(box.size.x / 4, box.size.y / 4, 1)


func set_labels(on: bool) -> void:
	labels = on
	_face_mats.clear()
	_shown.fill(null)
	refresh()


func _face_material(face: int, look: int) -> StandardMaterial3D:
	var key := face * Look.size() + look
	if not _face_mats.has(key):
		var st: Dictionary = STYLES[style]
		var classic: bool = st.faces == "res://assets/tiles/faces"
		var path: String = st.faces + ("_labels" if classic and labels else "")
		var m := _plain_material(st.get("tint", Color.WHITE) * 0.98, look, 0.45)
		m.albedo_color.a = 1.0
		m.albedo_texture = load(path + ".png")
		if classic:
			m.normal_enabled = true
			m.normal_texture = load(path + "_normal.png")
			m.normal_scale = 0.8
		if style == "Midnight" and look >= Look.BONUS:
			m.emission_enabled = true
			m.emission = Color(0.3, 0.19, 0.02) if look == Look.BONUS else Color(0.12, 0.08, 0.01)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.uv1_scale = Vector3(1.0 / ATLAS.x, 1.0 / ATLAS.y, 1)
		m.uv1_offset = Vector3(float(face % ATLAS.x) / ATLAS.x, float(face / ATLAS.x) / ATLAS.y, 0)
		_face_mats[key] = m
	return _face_mats[key]


# --- Setting up a board -------------------------------------------------------

func show_board(r: RefCounted) -> void:
	rules = r
	selected = -1
	for t in _moving.values():
		t.kill()
	_moving.clear()
	_heading.clear()
	_leaving.clear()
	for t in _tiles:
		t.queue_free()
	_tiles = []
	_shown = []
	_camera.h_offset = 0.0
	var top := Vector3i.ZERO
	for s in rules.slots:
		top = Vector3i(maxi(top.x, s.x), maxi(top.y, s.y), maxi(top.z, s.z))
	_origin = Vector3(-top.x * STEP.x / 2, 0, -top.y * STEP.z / 2)
	_tray_z = top.y * STEP.z / 2 + 1.75
	if rules.variant == rules.Variant_.BLAST:
		_tray_z = -top.y * STEP.z / 2 - 2.05 - top.z * 0.36        # behind, clear of the stacks
	for i in rules.slots.size():
		var n := MeshInstance3D.new()
		n.mesh = TILE_MESH
		add_child(n)
		if rules.bonus.size() > i and rules.bonus[i]:
			n.add_child(_star())
		_tiles.append(n)
		_shown.append(null)
	_build_tray()
	frame_board()
	refresh(false)
	if quick:
		return
	for i in _tiles.size():
		if not _tiles[i].visible or not rules.alive[i]:
			continue
		var to: Vector3 = place(i)
		var tw := create_tween()
		_tiles[i].position = to + Vector3(0, 9, 0)
		_tiles[i].visible = false
		tw.tween_interval(rules.slots[i].z * 0.13 + (rules.slots[i].x + rules.slots[i].y) * 0.007)
		tw.tween_callback(_tiles[i].show)
		tw.tween_property(_tiles[i], "position", to, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_track(i, tw)


## The badge on a bonus tile.
func _star() -> MeshInstance3D:
	var q := MeshInstance3D.new()
	q.mesh = QuadMesh.new()
	q.mesh.size = Vector2(0.4, 0.4)
	q.material_override = _glow_material(preload("res://assets/styles/bonus.png"), Color.WHITE)
	q.rotation.x = -PI / 2
	q.position = Vector3(0.27, 0.815, -0.42)
	return q


func _build_tray() -> void:
	for c in _tray.get_children():
		c.queue_free()
	_tray.visible = rules.tray_size() > 0
	if not _tray.visible:
		return
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.23, 0.115, 0.05)
	wood.roughness = 0.55
	var inlay := StandardMaterial3D.new()
	inlay.albedo_color = Color(0.09, 0.05, 0.03)
	inlay.roughness = 0.9
	var w: float = rules.tray_size() * 1.1
	for b in [[Vector3(w + 0.5, 0.12, 1.85), Vector3(0, 0.06, 0), wood],
			[Vector3(w + 0.5, 0.34, 0.16), Vector3(0, 0.17, -0.85), wood], [Vector3(w + 0.5, 0.34, 0.16), Vector3(0, 0.17, 0.85), wood],
			[Vector3(0.16, 0.34, 1.85), Vector3(-w / 2 - 0.18, 0.17, 0), wood], [Vector3(0.16, 0.34, 1.85), Vector3(w / 2 + 0.18, 0.17, 0), wood]]:
		_box(b[0], b[1], b[2])
	for k in rules.tray_size():
		_box(Vector3(1.02, 0.02, 1.34), Vector3(_space(k), 0.125, 0), inlay)
	_tray.position = Vector3(0, 0, _tray_z)


func _box(size: Vector3, at: Vector3, m: Material) -> void:
	var n := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	n.mesh = b
	n.position = at
	n.material_override = m
	_tray.add_child(n)


func _space(k: int) -> float:
	return (k - (rules.tray_size() - 1) / 2.0) * 1.1


## Where a tile rests, on the board or in the tray.
func place(i: int) -> Vector3:
	var k: int = rules.tray.find(i)
	if k >= 0:
		return Vector3(_space(k), 0.13, _tray_z)
	var s: Vector3i = rules.slots[i]
	return _origin + Vector3(s.x, s.z, s.y) * STEP


## Moves the camera so the whole board fits between the bars.
func frame_board() -> void:
	if rules == null:
		return
	var pts: Array = []
	for s in rules.slots:
		var p := _origin + Vector3(s.x, s.z, s.y) * STEP
		for c in [Vector3(-0.5, 0, -0.65), Vector3(0.5, 0, -0.65), Vector3(-0.5, 0, 0.65), Vector3(0.5, 0, 0.65)]:
			pts.append(p + c)
			pts.append(p + c + Vector3(0, 0.8, 0))
	if rules.tray_size() > 0:
		var half: float = rules.tray_size() * 0.55 + 0.35
		for x in [-half, half]:
			for z in [-0.95, 0.95]:
				pts.append(Vector3(x, 0.2, _tray_z + z))
	var view := get_viewport().get_visible_rect().size
	var tan_y := tan(deg_to_rad(_camera.fov) / 2)
	var tan_x := tan_y * view.x / view.y
	var hi: float = 1.0 - 2.0 * (margins[0] + 14.0) / view.y
	var lo: float = -1.0 + 2.0 * (margins[1] + 14.0) / view.y
	var b := _camera.basis
	var at := Vector2.ZERO
	var dist := 10.0
	# A few rounds settle both the distance and the centring.
	for pass_ in 12:
		var need := 0.0
		for p in pts:
			var x: float = p.dot(b.x) - at.x
			var y: float = p.dot(b.y) - at.y
			var z: float = p.dot(b.z)
			need = maxf(need, z + absf(x) / (tan_x * 0.95))
			need = maxf(need, z + (y / (tan_y * hi) if y > 0 else y / (tan_y * lo)))
		dist = need
		var top := -INF
		var bottom := INF
		for p in pts:
			var v: float = (p.dot(b.y) - at.y) / ((dist - p.dot(b.z)) * tan_y)
			top = maxf(top, v)
			bottom = minf(bottom, v)
		at.y += ((top + bottom) - (hi + lo)) / 2 * dist * tan_y
	_camera.position = b.x * at.x + b.y * at.y + b.z * dist
	_fit_table()


# --- Keeping up with the game -------------------------------------------------

func _stop(i: int) -> void:
	if _moving.has(i):
		_moving[i].kill()
		_moving.erase(i)


func _track(i: int, tw: Tween) -> void:
	_stop(i)
	_moving[i] = tw
	tw.finished.connect(func():
		if _moving.get(i) == tw:
			_moving.erase(i))


## Makes every tile look the way the rules say it should.
func refresh(animate := true) -> void:
	if rules == null:
		return
	for i in _tiles.size():
		var in_tray: bool = rules.tray.has(i)
		var there: bool = rules.alive[i] or in_tray
		if not there:
			if not _leaving.has(i):
				_stop(i)
				_tiles[i].visible = false
			continue
		if _leaving.has(i):
			# Undone while it was still being lifted away.
			_leaving.erase(i)
			_stop(i)
			_tiles[i].visible = false
		var open: bool = in_tray or rules.is_free(i)
		var face: int = rules.faces[i]
		if rules.variant == rules.Variant_.HIDDEN and not open:
			face = BLANK
		var look := Look.PLAIN if open or not shade_blocked else Look.SHADED
		if rules.bonus.size() > i and rules.bonus[i]:
			look = Look.BONUS if look == Look.PLAIN else Look.BONUS_SHADED
		if i == selected:
			look = Look.SELECTED
		if _shown[i] != [face, look]:
			_shown[i] = [face, look]
			_tiles[i].set_surface_override_material(0, _body[look])
			_tiles[i].set_surface_override_material(1, _back[look])
			_tiles[i].set_surface_override_material(2, _face_material(face, look))
		var to := place(i) + (Vector3(0, 0.22, 0) if i == selected else Vector3.ZERO)
		if not _tiles[i].visible or _tiles[i].scale != Vector3.ONE or _tiles[i].rotation != Vector3.ZERO:
			_stop(i)
			_tiles[i].visible = true
			_tiles[i].scale = Vector3.ONE
			_tiles[i].rotation = Vector3.ZERO
			_tiles[i].position = to
		elif _heading.get(i, to) != to and _moving.has(i) and _tiles[i].position.is_equal_approx(to):
			_stop(i)                               # called back before it set off
			_heading.erase(i)
		elif not _tiles[i].position.is_equal_approx(to):
			if quick or not animate:
				_tiles[i].position = to
			else:
				var far: float = _tiles[i].position.distance_to(to)
				var tw := create_tween()
				if far > 1.5:
					var mid: Vector3 = (_tiles[i].position + to) / 2 + Vector3(0, 1.5, 0)
					tw.tween_property(_tiles[i], "position", mid, 0.11).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
					tw.tween_property(_tiles[i], "position", to, 0.11).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
				else:
					tw.tween_property(_tiles[i], "position", to, 0.09)
				_track(i, tw)
				_heading[i] = to


## Takes matched tiles off the table: they fly up to face the player, clack
## together in a burst of sparks and spin away. Call after the rules have
## removed them. `chain` makes the burst grow with quick matches in a row.
func take_away(tiles: Array, wait := 0.0, chain := 1, big := false) -> void:
	if quick:
		return
	var order := tiles.duplicate()
	order.sort_custom(func(a, b): return _tiles[a].position.x < _tiles[b].position.x)
	var middle := Vector3.ZERO
	for i in order:
		middle += _tiles[i].position / order.size()
	# Towards the camera and a little towards the centre, to stay in view.
	middle = middle.lerp(Vector3.ZERO, 0.2) + _camera.basis.z * 3.2
	var color: Color = _spark_color(rules.faces[order[0]])
	for k in order.size():
		var i: int = order[k]
		_leaving[i] = true
		var n: MeshInstance3D = _tiles[i]
		var tw := create_tween()
		if wait > 0.0:
			tw.tween_interval(wait)
		if not effects:
			if k == 0:
				tw.tween_callback(func(): clacked.emit(_camera.unproject_position(middle), chain, big))
			tw.tween_property(n, "position", n.position + Vector3(0, 1.2, 0), 0.14)
			tw.tween_property(n, "scale", Vector3.ONE * 0.05, 0.1)
			tw.tween_callback(n.hide)
			_track(i, tw)
			continue
		var side: float = k - (order.size() - 1) / 2.0
		var lean := PI / 2 - PITCH                # square to the camera
		# Up and apart, tilting outwards...
		tw.tween_property(n, "position", middle + Vector3(side * 2.5, 0, 0), 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(n, "rotation", Vector3(lean, 0, -side * 0.7), 0.24)
		tw.parallel().tween_property(n, "scale", Vector3.ONE * 1.25, 0.24)
		# ...then together with a clack...
		tw.tween_property(n, "position", middle + Vector3(side * 1.27, 0, 0), 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(n, "rotation", Vector3(lean, 0, 0), 0.09)
		if k == 0:
			tw.tween_callback(func():
				clacked.emit(_camera.unproject_position(middle), chain, big)
				_burst(middle, color, chain)
				if big:
					_burst(middle, Color(1.0, 0.66, 0.08), 40)
					_shake_view())
		tw.tween_property(n, "scale", Vector3.ONE * 1.42, 0.05)
		tw.tween_property(n, "scale", Vector3.ONE * 1.25, 0.07)
		# ...and away in a spin.
		tw.tween_property(n, "position", middle + _camera.basis.y * 1.6, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(n, "rotation:z", -TAU * 0.75, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(n, "scale", Vector3.ONE * 0.04, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(n.hide)
		_track(i, tw)


func _shake_view() -> void:
	var tw := create_tween()
	for d in [0.16, -0.13, 0.09, -0.05, 0.0]:
		tw.tween_property(_camera, "h_offset", d, 0.045)


static func _spark_color(face: int) -> Color:
	if face < 9: return Color(0.95, 0.2, 0.08)
	if face < 18: return Color(0.05, 0.75, 0.35)
	if face < 27: return Color(0.12, 0.4, 1.0)
	return Color(1.0, 0.5, 0.05) if face < 34 else Color(0.95, 0.2, 0.6)


## Flash, ring and sparks at the point where matched tiles meet.
func _burst(at: Vector3, color: Color, chain: int) -> void:
	var fx := Node3D.new()
	fx.basis = _camera.basis
	fx.position = at
	add_child(fx)
	var power := clampf(0.8 + chain * 0.05, 0.85, 2.0)
	var tw := fx.create_tween().set_parallel()
	for part in [[_glow_texture(false), Color(1, 0.86, 0.45, 1.0), 6.5, 0.34], [_glow_texture(true), color, 9.5, 0.46]]:
		var q := MeshInstance3D.new()
		q.mesh = QuadMesh.new()
		q.material_override = _glow_material(part[0], part[1])
		q.position.z = -0.6                     # behind the tiles
		q.scale = Vector3.ONE * 0.5
		fx.add_child(q)
		tw.tween_property(q, "scale", Vector3.ONE * part[2] * power, part[3]).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(q.material_override, "albedo_color:a", 0.0, part[3]).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	for tint in [color, Color(1.0, 0.66, 0.08)]:
		var p := CPUParticles3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(0.42, 0.42)
		p.mesh = quad
		p.material_override = _glow_material(_glow_texture(false), Color.WHITE)
		p.material_override.vertex_color_use_as_albedo = true
		p.amount = int(34 * power)
		p.lifetime = 0.9
		p.one_shot = true
		p.explosiveness = 1.0
		p.direction = Vector3(0, 0.35, 0)
		p.spread = 180.0
		p.flatness = 0.55
		p.initial_velocity_min = 4.0 * power
		p.initial_velocity_max = 13.0 * power
		p.damping_min = 6.0
		p.damping_max = 9.0
		p.gravity = Vector3(0, -5.0, 0)
		p.scale_amount_min = 0.5
		p.scale_amount_max = 1.5
		var shrink := Curve.new()
		shrink.add_point(Vector2(0, 1))
		shrink.add_point(Vector2(0.6, 0.75))
		shrink.add_point(Vector2(1, 0))
		p.scale_amount_curve = shrink
		p.color = tint
		fx.add_child(p)
		p.emitting = true
	get_tree().create_timer(1.2).timeout.connect(fx.queue_free)


func _glow_material(tex: Texture2D, color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.render_priority = 1
	m.albedo_texture = tex
	m.albedo_color = color
	return m


## A soft dot, or a soft ring. Made once.
func _glow_texture(ring: bool) -> Texture2D:
	if not _glows.has(ring):
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.72, 0.88, 1.0] if ring else [0.0, 0.4, 0.62, 1.0])
		var alphas := [0.0, 0.0, 1.0, 0.0] if ring else [1.0, 0.95, 0.3, 0.0]
		g.colors = PackedColorArray(alphas.map(func(a): return Color(1, 1, 1, a)))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 128
		t.height = 128
		_glows[ring] = t
	return _glows[ring]


## Sends a tile to the tray spot where it completes a set, then clears the set.
func clear_triple(tiles: Array, last_from: int, chain := 1, big := false) -> void:
	if quick:
		return
	var spot := Vector3.ZERO
	for i in tiles:
		_leaving[i] = true
		if i != last_from:
			spot = _tiles[i].position
	var tw := create_tween()
	tw.tween_property(_tiles[last_from], "position", spot + Vector3(0, 0.9, 0), 0.18).set_trans(Tween.TRANS_SINE)
	_track(last_from, tw)
	tw.finished.connect(func(): take_away(tiles, 0.0, chain, big))
	for i in tiles:
		if i != last_from:
			var hold := create_tween()
			hold.tween_interval(0.25)
			_track(i, hold)


func shake(i: int) -> void:
	if quick or _moving.has(i):
		return
	var home := place(i)
	var tw := create_tween()
	for d in [0.07, -0.07, 0.04, 0.0]:
		tw.tween_property(_tiles[i], "position", home + Vector3(d, 0, 0), 0.04)
	_track(i, tw)


func bounce(tiles: Array) -> void:
	if quick:
		return
	for i in tiles:
		var home := place(i)
		var tw := create_tween()
		for k in 3:
			tw.tween_property(_tiles[i], "position", home + Vector3(0, 0.5, 0), 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			tw.tween_property(_tiles[i], "position", home, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		_track(i, tw)


## The connecting line in Four Rivers.
func draw_path(cells: Array) -> void:
	var m := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.8, 0.25)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.no_depth_test = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.surface_begin(Mesh.PRIMITIVE_TRIANGLES, mat)
	for k in cells.size() - 1:
		var a := _origin + Vector3(cells[k].x * STEP.x, 0.85, cells[k].y * STEP.z)
		var b := _origin + Vector3(cells[k + 1].x * STEP.x, 0.85, cells[k + 1].y * STEP.z)
		var lo := Vector3(minf(a.x, b.x) - 0.07, 0.85, minf(a.z, b.z) - 0.07)
		var hi := Vector3(maxf(a.x, b.x) + 0.07, 0.85, maxf(a.z, b.z) + 0.07)
		for v in [lo, Vector3(hi.x, 0.85, lo.z), hi, lo, hi, Vector3(lo.x, 0.85, hi.z)]:
			m.surface_add_vertex(v)
	m.surface_end()
	_line.mesh = m
	if _line_tween:
		_line_tween.kill()
	_line_tween = create_tween()
	_line_tween.tween_interval(0.18)
	_line_tween.tween_property(mat, "albedo_color:a", 0.0, 0.3)
	_line_tween.tween_callback(func(): _line.mesh = null)


# --- Clicking -----------------------------------------------------------------

func tile_at(screen: Vector2) -> int:
	var from := _camera.project_ray_origin(screen)
	var dir := _camera.project_ray_normal(screen)
	var best := -1
	var best_d := INF
	for i in _tiles.size():
		if not rules.alive[i]:
			continue
		var hit = AABB(place(i) + Vector3(-0.5, 0, -0.65), Vector3(1, 0.8, 1.3)).intersects_ray(from, dir)
		if hit != null and from.distance_squared_to(hit) < best_d:
			best_d = from.distance_squared_to(hit)
			best = i
	return best


## The first screen line below the Blast tray, or 0 without one.
func below_tray() -> float:
	if rules == null or rules.variant != rules.Variant_.BLAST:
		return 0.0
	return _camera.unproject_position(Vector3(0, 0, _tray_z + 1.0)).y


func screen_position(i: int) -> Vector2:
	return _camera.unproject_position(place(i) + Vector3(0, 0.8, 0))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and rules:
		tile_clicked.emit(tile_at(event.position))
