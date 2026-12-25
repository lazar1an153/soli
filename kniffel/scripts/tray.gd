extends Node3D
## The table: a felt tray, five dice, a leather cup, and a ledge for the dice you hold.
## Throws are real physics. Each die starts with an evenly random turn, so by
## symmetry every number is equally likely; whatever lies on top is the result.

signal die_clicked(index: int)
signal knocked(kind: String, loudness: float)      # for sounds

const HALF := Vector2(4.7, 3.7)                    # inside of the tray, half its size
const LEDGE_Z := 5.35
const CUP_HOME := Vector3(3.9, 0, -5.95)
const FACES := [Vector3.UP, Vector3.BACK, Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.DOWN]
const DICE := {
	"Ivory": [Color("d8cdb2"), Color("0c0a08")], "Red": [Color("9a0f16"), Color("fff6e8")],
	"Black": [Color("1c1c20"), Color("f4f1ea")], "Blue": [Color("113a78"), Color("f4f6fb")],
	"Green": [Color("0d6b45"), Color("f7f3e3")], "Wood": [Color("96622f"), Color("2d1808")]}
const FELTS := {"Green": Color("14523a"), "Blue": Color("173a63"), "Red": Color("651924"), "Grey": Color("3a3e44")}

const DIE_SHADER := "
shader_type spatial;
uniform vec3 body : source_color;
uniform vec3 pip : source_color;
varying vec3 at;
const float GAP = 0.25;
const float R = 0.092;
float hit(vec2 p, vec2 c, inout vec2 dir) {
	float d = distance(p, c);
	if (d < length(dir)) dir = p - c;
	return d;
}
void vertex() { at = VERTEX; }
void fragment() {
	vec3 a = abs(at);
	vec2 p; vec3 u; vec3 v; int n;
	if (a.y > a.x && a.y > a.z) { p = at.xz; u = vec3(1,0,0); v = vec3(0,0,1); n = at.y > 0.0 ? 1 : 6; }
	else if (a.z > a.x) { p = at.xy; u = vec3(1,0,0); v = vec3(0,1,0); n = at.z > 0.0 ? 2 : 5; }
	else { p = at.zy; u = vec3(0,0,1); v = vec3(0,1,0); n = at.x > 0.0 ? 3 : 4; }
	vec2 dir = vec2(9.0);
	float d = 9.0;
	if (n % 2 == 1) d = min(d, hit(p, vec2(0.0), dir));
	if (n > 1) { d = min(d, hit(p, vec2(GAP), dir)); d = min(d, hit(p, vec2(-GAP), dir)); }
	if (n > 3) { d = min(d, hit(p, vec2(GAP, -GAP), dir)); d = min(d, hit(p, vec2(-GAP, GAP), dir)); }
	if (n == 6) { d = min(d, hit(p, vec2(GAP, 0.0), dir)); d = min(d, hit(p, vec2(-GAP, 0.0), dir)); }
	float edge = fwidth(d) + 0.004;
	float ink = 1.0 - smoothstep(R - edge, R + edge, d);
	ALBEDO = mix(body, pip, ink);
	ROUGHNESS = mix(0.28, 0.8, ink);
	SPECULAR = mix(0.5, 0.15, ink);
	vec3 dent = (u * dir.x + v * dir.y) / R * 0.75 * ink;
	NORMAL = normalize(NORMAL - (VIEW_MATRIX * MODEL_MATRIX * vec4(dent, 0.0)).xyz);
}"

const WOOD_SHADER := "
shader_type spatial;
uniform vec3 light : source_color;
uniform vec3 dark : source_color;
uniform float along = 0.0;
uniform float planks = 0.0;
varying vec3 at;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1,0)), f.x), mix(hash(i + vec2(0,1)), hash(i + vec2(1,1)), f.x), f.y);
}
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = along > 0.5 ? vec2(at.z, at.x + at.y) : vec2(at.x, at.z + at.y);
	float shade = 1.0;
	if (planks > 0.0) {
		float row = floor(p.y / planks);
		float f = fract(p.y / planks);
		p.x += hash(vec2(row, 3.0)) * 40.0;
		shade = mix(0.82, 1.08, hash(vec2(row, 9.0))) * (1.0 - 0.55 * (1.0 - smoothstep(0.0, 0.025, min(f, 1.0 - f))));
	}
	float wave = noise(vec2(p.x * 0.22, p.y * 1.3)) * 3.5 + noise(vec2(p.x * 0.9, p.y * 6.0)) * 0.8;
	float ring = 0.5 + 0.5 * sin((p.y * 2.2 + wave) * 3.0);
	float grain = noise(vec2(p.x * 2.5, p.y * 46.0));
	ALBEDO = mix(dark, light, clamp(ring * 0.4 + grain * 0.6, 0.0, 1.0)) * shade;
	ROUGHNESS = 0.55 + grain * 0.15;
	SPECULAR = 0.35;
}"

var values: Array = [1, 2, 3, 4, 5]
var held: Array = [false, false, false, false, false]
var busy := false
var quick := false                     # no animation, for tests
var hurry := 0                         # 0 is a good shake of the cup, 1 a short one, 2 throws by hand
var area := Rect2(0, 0, 760, 800)      # the part of the window the tray should fill

var _dice: Array = []
var _spots: Array = []                 # where each die last lay in the tray
var _marks: Array = []
var _cup: Node3D
var _camera := Camera3D.new()
var _die_mat := ShaderMaterial.new()
var _felt_mat := StandardMaterial3D.new()
var _epoch := 0                        # goes up when everything is reset; older animations then stop
var _tweens: Array = []
var _gliding: Array = [null, null, null, null, null]      # the move each die is making
var _rng := RandomNumberGenerator.new()
var _last_knock := 0
var _hurried := false


func _ready() -> void:
	_rng.randomize()
	_build_scene()
	_build_cup()
	_die_mat.shader = Shader.new()
	_die_mat.shader.code = DIE_SHADER
	set_dice("Ivory")
	var mesh := _die_mesh()
	var ring := TorusMesh.new()
	ring.inner_radius = .78
	ring.outer_radius = .9
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color("ffc93c")
	gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material = gold
	for i in 5:
		var d := RigidBody3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = Vector3.ONE
		d.add_child(shape)
		var m := MeshInstance3D.new()
		m.mesh = mesh
		m.material_override = _die_mat
		d.add_child(m)
		d.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		d.freeze = true
		d.gravity_scale = 1.0
		d.angular_damp = .7
		d.linear_damp = .15
		d.continuous_cd = true
		d.contact_monitor = true
		d.max_contacts_reported = 3
		d.physics_material_override = PhysicsMaterial.new()
		d.physics_material_override.friction = .55
		d.physics_material_override.bounce = .38
		d.body_entered.connect(func(other): _on_knock(d, other))
		add_child(d)
		_dice.append(d)
		_spots.append(Transform3D())
		var mark := MeshInstance3D.new()
		mark.mesh = ring
		mark.scale = Vector3(1, .3, 1)
		mark.visible = false
		add_child(mark)
		_marks.append(mark)
	reset()


# --- Building the table -------------------------------------------------------

func _wood(light: Color, dark: Color, along := 0.0, planks := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = WOOD_SHADER
	m.set_shader_parameter("light", light)
	m.set_shader_parameter("dark", dark)
	m.set_shader_parameter("along", along)
	m.set_shader_parameter("planks", planks)
	return m


func _box(size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = BoxMesh.new()
	m.mesh.size = size
	m.material_override = mat
	m.position = at
	add_child(m)
	return m


func _wall(size: Vector3, at: Vector3, felt := false) -> void:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	c.shape.size = size
	b.add_child(c)
	b.position = at
	b.physics_material_override = PhysicsMaterial.new()
	b.physics_material_override.friction = .8 if felt else .2
	b.physics_material_override.bounce = .25 if felt else .45
	add_child(b)


func _build_scene() -> void:
	PhysicsServer3D.area_set_param(get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY, 42.0)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	var e := env.environment
	var sky := Sky.new()
	var look := ProceduralSkyMaterial.new()
	look.sky_top_color = Color("fff3dc")
	look.sky_horizon_color = Color("8a7560")
	look.ground_bottom_color = Color("2a1c12")
	look.ground_horizon_color = Color("6a543f")
	look.sun_angle_max = 0
	sky.sky_material = look
	e.sky = sky
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("2a1a10")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = .42
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58, -38, 0)
	sun.light_color = Color("fff1d9")
	sun.light_energy = .8
	sun.shadow_enabled = true
	sun.shadow_blur = 1.6
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 60
	add_child(sun)
	_camera.near = 1.0
	_camera.far = 200.0
	add_child(_camera)

	_box(Vector3(120, .2, 120), Vector3(0, -.3, 0), _wood(Color("4a2c1a"), Color("2c190e"), 0, 3.2))
	var noise := FastNoiseLite.new()
	noise.frequency = .35
	noise.fractal_octaves = 2
	var fluff := NoiseTexture2D.new()
	fluff.width = 256
	fluff.height = 256
	fluff.seamless = true
	fluff.noise = noise
	fluff.color_ramp = Gradient.new()
	fluff.color_ramp.set_color(0, Color(.8, .8, .8))
	fluff.color_ramp.set_color(1, Color(1.1, 1.1, 1.1))
	_felt_mat.albedo_texture = fluff
	_felt_mat.uv1_scale = Vector3(5, 4, 1)
	_felt_mat.roughness = 1.0
	_felt_mat.metallic_specular = .1
	set_felt("Green")
	var floor_ := MeshInstance3D.new()
	floor_.mesh = PlaneMesh.new()
	floor_.mesh.size = HALF * 2
	floor_.material_override = _felt_mat
	add_child(floor_)
	var side := _wood(Color("6e3b1c"), Color("3f1e0c"), 1)
	var front := _wood(Color("6e3b1c"), Color("3f1e0c"), 0)
	var rim := .55
	for s in [-1, 1]:
		_box(Vector3(rim, 1.2, HALF.y * 2 + rim * 2), Vector3(s * (HALF.x + rim / 2), .35, 0), side)
		_box(Vector3(HALF.x * 2, 1.2, rim), Vector3(0, .35, s * (HALF.y + rim / 2)), front)
	# The ledge, with a square of felt for each held die.
	_box(Vector3(HALF.x * 2 + rim * 2, .35, 1.75), Vector3(0, -.075, LEDGE_Z - .05), front)
	for i in 5:
		_box(Vector3(1.3, .04, 1.3), Vector3(_slot(i).x, .1, LEDGE_Z), _felt_mat)
	# What the dice bump into; the walls are taller than they look so nothing escapes.
	_wall(Vector3(30, 4, 30), Vector3(0, -2, 0), true)
	for s in [-1, 1]:
		_wall(Vector3(4, 40, 30), Vector3(s * (HALF.x + 2), 18, 0))
		_wall(Vector3(30, 40, 4), Vector3(0, 18, s * (HALF.y + 2)))


## A cube with rounded edges, one unit across.
func _die_mesh() -> ArrayMesh:
	const R := .13
	var line: Array = []
	for k in 6:
		line.append(-.5 + R * (1 - cos(PI / 2 * k / 5)) if k else -.5)
	for k in range(5, -1, -1):
		line.append(-line[k])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = line.size()
	var base := 0
	for face in FACES:
		var u: Vector3 = Vector3(face.y, face.z, face.x)
		var v: Vector3 = face.cross(u)
		for a in line:
			for b in line:
				var q: Vector3 = face * .5 + u * a + v * b
				var inner := q.clamp(Vector3.ONE * (R - .5), Vector3.ONE * (.5 - R))
				var normal := (q - inner).normalized()
				st.set_normal(normal)
				st.add_vertex(inner + normal * R)
		for i in n - 1:
			for j in n - 1:
				var k := base + i * n + j
				for x in [k, k + 1, k + n, k + 1, k + n + 1, k + n]:
					st.add_index(x)
		base += n * n
	return st.commit()


## Spins a profile of [radius, height] points into a solid of revolution.
func _lathe(profile: Array, mat: Material) -> MeshInstance3D:
	const AROUND := 56
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in profile.size() - 1:
		var a: Vector2 = profile[i]
		var b: Vector2 = profile[i + 1]
		var side := Vector2(b.y - a.y, a.x - b.x).normalized()
		for k in AROUND:
			var pts: Array = []
			for w in [[a, k], [b, k], [b, k + 1], [a, k], [b, k + 1], [a, k + 1]]:
				var t: float = TAU * w[1] / AROUND
				st.set_normal(Vector3(cos(t) * side.x, side.y, sin(t) * side.x))
				st.set_uv(Vector2(float(w[1]) / AROUND * 6, w[0].y))
				st.add_vertex(Vector3(cos(t) * w[0].x, w[0].y, sin(t) * w[0].x))
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = mat
	return m


func _build_cup() -> void:
	_cup = Node3D.new()
	add_child(_cup)
	var shape := Node3D.new()
	shape.scale = Vector3(.9, .8, .9)
	_cup.add_child(shape)
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.frequency = .09
	var grain := NoiseTexture2D.new()
	grain.seamless = true
	grain.width = 256
	grain.height = 256
	grain.noise = noise
	grain.as_normal_map = true
	grain.bump_strength = 3.0
	var leather := StandardMaterial3D.new()
	leather.albedo_color = Color("7a3d1c")
	leather.roughness = .55
	leather.normal_enabled = true
	leather.normal_texture = grain
	leather.normal_scale = .5
	leather.uv1_scale = Vector3(1, .8, 1)
	leather.cull_mode = BaseMaterial3D.CULL_DISABLED
	var trim: StandardMaterial3D = leather.duplicate()
	trim.albedo_color = Color("4a2110")
	var lining := StandardMaterial3D.new()
	lining.albedo_color = Color("3a2417")
	lining.roughness = 1.0
	lining.cull_mode = BaseMaterial3D.CULL_DISABLED
	var thread := StandardMaterial3D.new()
	thread.albedo_color = Color("e8cf9a")
	shape.add_child(_lathe([Vector2(0, 0), Vector2(1.22, 0), Vector2(1.3, .08), Vector2(1.5, 3.1)], leather))
	shape.add_child(_lathe([Vector2(1.5, 3.1), Vector2(1.47, 3.17), Vector2(1.4, 3.1), Vector2(1.18, .15), Vector2(0, .15)], lining))
	for band in [[.0, .42], [2.62, 3.12]]:
		var r0: float = 1.33 + band[0] * .065
		var r1: float = 1.33 + band[1] * .065
		shape.add_child(_lathe([Vector2(r0 - .08, band[0]), Vector2(r0, band[0] + .03), Vector2(r1, band[1] - .03), Vector2(r1 - .08, band[1])], trim))
	# Stitches along the bands.
	for y in [.36, 2.7]:
		var r: float = 1.345 + y * .065
		for k in 40:
			var s := MeshInstance3D.new()
			s.mesh = BoxMesh.new()
			s.mesh.size = Vector3(.03, .035, .12)
			s.material_override = thread
			var t := TAU * k / 40
			s.position = Vector3(cos(t) * r, y, sin(t) * r)
			s.rotation.y = -t
			shape.add_child(s)


func set_dice(name: String) -> void:
	var c: Array = DICE.get(name, DICE["Ivory"])
	_die_mat.set_shader_parameter("body", c[0])
	_die_mat.set_shader_parameter("pip", c[1])


func set_felt(name: String) -> void:
	_felt_mat.albedo_color = FELTS.get(name, FELTS["Green"])


## Places the camera so the tray, ledge and cup fill `area` of the window. The lens is
## shifted rather than the camera, so the tray looks straight wherever it is.
func frame() -> void:
	var view := get_viewport().get_visible_rect().size
	const PITCH := deg_to_rad(64)
	var tall := 2 * tan(deg_to_rad(15))
	var shift := (view / 2 - area.get_center()) / view.y * tall
	_camera.set_frustum(tall, Vector2(shift.x, -shift.y), 1.0, 200.0)
	_camera.rotation = Vector3(-PITCH, 0, 0)
	var back := Vector3(0, sin(PITCH), cos(PITCH))
	var up := Vector3(0, cos(PITCH), -sin(PITCH))
	var dist := 30.0
	var slide := 0.0
	for pass_ in 12:
		_camera.position = back * dist + up * slide
		var box := Rect2()
		var first := true
		for c in [Vector3(-5.3, 0, 6.2), Vector3(5.3, 0, 6.2), Vector3(-5.3, 1, -4.3), Vector3(5.3, 1, -4.6)]:
			var p := _camera.unproject_position(c)
			box = Rect2(p, Vector2.ZERO) if first else box.expand(p)
			first = false
		dist *= maxf(box.size.x / area.size.x, box.size.y / area.size.y)
		slide += (area.get_center().y - box.get_center().y) / view.y * tall * dist


# --- Dice at rest ---------------------------------------------------------------

func _slot(i: int) -> Vector3:
	return Vector3((i - 2) * 1.75, .62, LEDGE_Z)


## The number on top of a die lying this way.
static func top(b: Basis) -> int:
	var best := 0
	for i in 6:
		if (b * FACES[i]).y > (b * FACES[best]).y:
			best = i
	return best + 1


## The nearest way to lie square to the table.
static func square(b: Basis) -> Basis:
	var x := _axis(b.x, Vector3.ZERO)
	var y := _axis(b.y, x)
	return Basis(x, y, x.cross(y))


static func _axis(v: Vector3, not_this: Vector3) -> Vector3:
	var best := Vector3.UP
	var most := -INF
	for f in FACES:
		if absf(f.dot(not_this)) < .5 and v.dot(f) > most:
			most = v.dot(f)
			best = f
	return best


func _any_turn() -> Basis:
	var q := Quaternion(_rng.randfn(), _rng.randfn(), _rng.randfn(), _rng.randfn())
	return Basis(q.normalized())


func _tween() -> Tween:
	_tweens = _tweens.filter(func(t): return t.is_valid())
	var t := create_tween()
	_tweens.append(t)
	return t


## Stops everything and lays the dice out for a new game.
func reset() -> void:
	_epoch += 1
	for t in _tweens:
		t.kill()
	_tweens.clear()
	_set_tempo(1.0)
	busy = false
	_cup.transform = Transform3D(Basis(), CUP_HOME)
	unmark()
	for i in 5:
		held[i] = false
		values[i] = i + 1
		var b := Basis(FACES[i].cross(Vector3.UP).normalized(), FACES[i].angle_to(Vector3.UP)) if i else Basis()
		_spots[i] = Transform3D(Basis(Vector3.UP, _rng.randf_range(-.25, .25)) * b, Vector3((i - 2) * 1.6, .5, 0))
		_rest(i, _spots[i])


func _rest(i: int, at: Transform3D) -> void:
	var d: RigidBody3D = _dice[i]
	d.freeze = true
	d.visible = true
	d.transform = at


## Lifts a die in an arc to a new place.
func _glide(i: int, to: Transform3D, seconds: float, height := 1.4) -> Tween:
	var d: RigidBody3D = _dice[i]
	var from := d.transform
	d.freeze = true
	if _gliding[i] and _gliding[i].is_valid():
		_gliding[i].kill()             # a die can be thrown while it's still on its way back
	if quick:
		d.transform = to
	var q0 := from.basis.get_rotation_quaternion()
	var q1 := to.basis.get_rotation_quaternion()
	var t := _tween()
	_gliding[i] = t
	t.tween_method(func(k: float):
		d.transform = Transform3D(Basis(q0.slerp(q1, k)), from.origin.lerp(to.origin, k) + Vector3.UP * sin(PI * k) * height),
		0.0, 1.0, .001 if quick else seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return t


## Puts a die on the ledge, or back into the tray.
func hold(i: int, on: bool) -> void:
	if busy or held[i] == on:
		return
	held[i] = on
	_marks[i].visible = false
	if on:
		_glide(i, Transform3D(square(_dice[i].basis), _slot(i)), .26)
	else:
		_spots[i].origin = _free_spot(i)
		_glide(i, _spots[i], .26)
	knocked.emit("tap", 1.0)


## Its old place in the tray, or the nearest one with room.
func _free_spot(i: int) -> Vector3:
	var home: Vector3 = _spots[i].origin
	var best := home
	var least := INF
	for x in range(-8, 9):
		for z in range(-6, 7):
			var p := home if x == 0 and z == 0 else Vector3(x * .5, .5, z * .5)
			var gap := INF
			for j in 5:
				if j != i and not held[j]:
					gap = minf(gap, p.distance_to(_spots[j].origin))
			if gap > (1.02 if p == home else 1.5) and p.distance_to(home) < least:
				least = p.distance_to(home)
				best = p
	return best


## Rings around the dice at these places, for a tip.
func mark(which: Array) -> void:
	unmark()
	for i in which:
		_marks[i].position = Vector3(_dice[i].position.x, .14 if held[i] else .03, _dice[i].position.z)
		_marks[i].visible = true


func unmark() -> void:
	for m in _marks:
		m.visible = false


func clear_holds() -> void:
	for i in 5:
		held[i] = false


# --- Throwing ---------------------------------------------------------------------

## Collects every die that isn't held, shakes the cup and throws them. Awaitable.
func throw():
	busy = true
	unmark()
	var mine := _epoch
	var going: Array = range(5).filter(func(i): return not held[i])
	if quick:
		for n in going.size():
			var i: int = going[n]
			values[i] = _rng.randi_range(1, 6)
			var f: Vector3 = FACES[values[i] - 1]
			var b := Basis(f.cross(Vector3.UP).normalized(), f.angle_to(Vector3.UP)) if absf(f.y) < .5 else Basis(Vector3.RIGHT, 0.0 if f.y > 0 else PI)
			_spots[i] = Transform3D(b, Vector3((n - 2) * 1.7, .5, _rng.randf_range(-2, 2)))
			_rest(i, _spots[i])
		await get_tree().process_frame
		busy = false
		return
	var rush := hurry                  # it can be changed while the dice are in the air
	_set_tempo([1.0, 1.7, 2.4][rush])
	var pour := Vector3(3.0, 2.5, -2.2)
	var tilt := Basis(Vector3(.62, 0, .78).normalized(), deg_to_rad(112))
	var out := (tilt * Vector3.UP).normalized()
	if rush < 2:
		await _shake_cup(going, rush > 0)
		if mine != _epoch: return
		# Tip it towards the front left.
		_cup_to(Transform3D(tilt, pour), .17)
		await _wait(.1)
	else:
		for i in going:
			var ring := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 5) * .95
			_glide(i, Transform3D(_any_turn(), pour + out * 1.2 + ring), .2, 1.0)
		await _wait(.2)
	if mine != _epoch: return
	for n in going.size():
		var d: RigidBody3D = _dice[going[n]]
		var side := Vector3(out.z, 0, -out.x).normalized() * (n % 3 - 1) * .55
		d.transform = Transform3D(_any_turn(), pour + out * 2.5 + side + Vector3(0, _rng.randf_range(-.1, .5), 0))
		d.position = d.position.clamp(Vector3(-HALF.x + .9, .9, -HALF.y + .9), Vector3(HALF.x - .9, 6, HALF.y - .9))
		d.visible = true
		d.freeze = false
		d.sleeping = false
		d.linear_velocity = Vector3(out.x * _rng.randf_range(9, 15), _rng.randf_range(-3, 2), out.z * _rng.randf_range(7, 13)) + side * 2.5
		d.angular_velocity = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)).normalized() * _rng.randf_range(14, 26)
		await _wait(.055)
		if mine != _epoch: return
	await _wait(.12)
	if mine != _epoch: return
	if rush < 2:
		_cup_to(Transform3D(Basis(), CUP_HOME), .4)
	await _settle(going)
	if mine != _epoch: return
	for i in going:
		values[i] = top(_dice[i].basis)
		_spots[i] = _dice[i].transform
		_rest(i, _spots[i])
	_set_tempo(1.0)
	busy = false


## Gathers the dice in the cup and shakes it.
func _shake_cup(going: Array, short: bool):
	var mine := _epoch
	var brisk := .55 if short else 1.0
	var stand := Vector3(3.3, .9, -4.6)
	_move_cup(stand, Vector3.ZERO, .22 * brisk)
	for n in going.size():
		var i: int = going[n]
		var t := _glide(i, Transform3D(_any_turn(), stand + Vector3(0, 2.6, 0)), (.24 + n * .05) * brisk, 3.2)
		t.tween_callback(func():
			_dice[i].visible = false
			knocked.emit("tap", .6))
	await _wait(.5 * brisk + .03)
	if mine != _epoch: return
	# Shake.
	var over := Vector3(2.7, 3.0, -2.3)
	_move_cup(over, Vector3(.25, 0, .35), .18 * brisk)
	await _wait(.18 * brisk)
	if mine != _epoch: return
	knocked.emit("rattle", 1.0)
	var shakes := 3 if short else 6
	for k in shakes:
		var side := 1.0 if k % 2 else -1.0
		_move_cup(over + Vector3(side * .45, .35 * absf(side) * (k % 3 - 1), -side * .25), Vector3(.25 - side * .22, 0, .35 + side * .3), .095)
		await _wait(.095)
		if mine != _epoch: return


## Runs the table faster during a hurried throw. The physics takes more steps of the
## same length, so the dice fall just as they would at the usual pace.
func _set_tempo(k: float) -> void:
	if k == 1.0 and not _hurried:
		return
	_hurried = k != 1.0
	Engine.time_scale = k
	Engine.physics_ticks_per_second = roundi(120 * k)


## Waits until the dice lie still and flat, giving any that lean a push.
func _settle(going: Array):
	var mine := _epoch
	var still := 0
	var ticks := 0
	while still < 8:
		await get_tree().physics_frame
		if mine != _epoch: return
		ticks += 1
		var moving := false
		for i in going:
			var d: RigidBody3D = _dice[i]
			if d.linear_velocity.length() > .12 or d.angular_velocity.length() > .15:
				moving = true
		still = 0 if moving else still + 1
		if still == 8 or ticks % 480 == 0:
			var leaning := going.filter(func(i): return not _flat(i))
			if leaning.size() and ticks < 1200:
				still = 0
				for i in leaning:
					var d: RigidBody3D = _dice[i]
					d.sleeping = false
					d.linear_velocity = Vector3(-signf(d.position.x) * 3, 7, -signf(d.position.z) * 3)
					d.angular_velocity = Vector3(_rng.randf_range(-9, 9), _rng.randf_range(-9, 9), _rng.randf_range(-9, 9))
			elif ticks >= 1200:
				# Never seen in practice: lay whatever still leans on its nearest side.
				for i in leaning:
					_spots[i] = Transform3D(square(_dice[i].basis), _dice[i].position)
					_rest(i, Transform3D(_spots[i].basis, _free_spot(i)))
				return


func _flat(i: int) -> bool:
	var b: Basis = _dice[i].basis
	return absf(_dice[i].position.y - .5) < .06 and (b * FACES[top(b) - 1]).y > .995


func _wait(seconds: float):
	await get_tree().create_timer(maxf(seconds, .001)).timeout


func _move_cup(at: Vector3, turn: Vector3, seconds: float) -> void:
	_cup_to(Transform3D(Basis.from_euler(turn), at), seconds)


func _cup_to(to: Transform3D, seconds: float) -> void:
	var from := _cup.transform
	var t := _tween()
	t.tween_method(func(k: float): _cup.transform = from.interpolate_with(to, k), 0.0, 1.0, maxf(seconds, .01)) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _on_knock(d: RigidBody3D, other: Node) -> void:
	var now := Time.get_ticks_msec()
	var force := d.linear_velocity.length()
	if d.freeze or force < 1.2 or now - _last_knock < 22:
		return
	_last_knock = now
	knocked.emit("clack" if other is RigidBody3D else "hit", clampf(force / 14.0, .12, 1.0))


# --- The mouse ----------------------------------------------------------------------

## The die under a point of the window, or -1.
func die_at(at: Vector2) -> int:
	var best := -1
	var nearest := INF
	for i in 5:
		var seen := seen_at(i)
		var reach := seen.distance_to(_camera.unproject_position(_dice[i].position + Vector3(.8, 0, 0)))
		var gap := seen.distance_to(at)
		if _dice[i].visible and gap < reach and gap < nearest:
			nearest = gap
			best = i
	return best


## Where a die is in the window.
func seen_at(i: int) -> Vector2:
	return _camera.unproject_position(_dice[i].position)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not busy:
		var i := die_at(event.position)
		if i >= 0:
			get_viewport().set_input_as_handled()
			die_clicked.emit(i)
