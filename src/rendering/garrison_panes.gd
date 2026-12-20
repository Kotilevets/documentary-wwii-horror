extends Node3D
## East face of the command post. Hamlet._office_window supplies the black
## recess, lintel and stone sill. One mesh per opening contains both leaves,
## the fixed fanlight, six panes and an iron pull loose on its pin.
const Wear := preload("res://src/rendering/road_wear.gd")
const SASH := preload("res://src/rendering/shaders/garrison_panes.gdshader")
const WOOD := 0.0
const IRON := 1.0
const GLASS := 2.0
const PULL := 3.0
const PIVOT := Vector3(-0.024, -0.036, 0.126)
static var _window: ArrayMesh
static var _broken: ArrayMesh
var _openings: Array[MeshInstance3D] = []
var _tool: SurfaceTool
var _leaf := 0.0
var _age := 0.0
var _force := 0.0
var active := false
var displacement := 0.0


func _ready() -> void:
	if _window == null:
		_window = _assemble()
		_broken = _assemble(true)
	# Leave the boarded windows alone. Two rooms on the south facade
	# can be seen over the sandbags on the way up the street.
	for z: float in [-95.0, -97.54]:
		for y: float in [1.39, 3.684]:
			_open(Vector3(-6, y, z), PI * 0.5)
	_open(Vector3(-7.32, 3.684, -91), 0.0)
	_open(Vector3(-9.5, 1.39, -91), 0.0)
	watch(-1.0)


func _open(at: Vector3, yaw: float) -> void:
	var sash := MeshInstance3D.new()
	sash.mesh = _window
	sash.position = at
	sash.rotation.y = yaw
	sash.extra_cull_margin = 0.06
	sash.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	sash.visibility_range_end = 42.0
	sash.visibility_range_end_margin = 2.0
	add_child(sash)
	_openings.append(sash)


# Both intact and broken meshes are shared between levels. Keep the
# weather local to this opening and use the street's pausable clock.
func wet(rain: float, moisture: float, seconds: float) -> void:
	for i in _openings.size():
		_openings[i].set_instance_shader_parameter(&"rain_glass", Vector4(rain, moisture, seconds, i))


# One man ducks after the first shot. A second pulls a curtain during
# the burst. Each window has its own recovery time and direction.
func watch(age: float) -> void:
	for i in 2:
		var upstairs := i == 0
		var cue := 0.79 if upstairs else 2.57
		var restore := 11.35 if upstairs else 8.67
		var start := smoothstep(cue, cue + 0.24, age)
		var dip := smoothstep(cue + 0.14, cue + 0.69, age)
		var curtain := smoothstep(cue + 0.43, cue + 1.28, age)
		var reveal := smoothstep(restore, restore + 1.48, age)
		var look := smoothstep(restore + 1.12, restore + 2.41, age)
		var settle := smoothstep(restore + 2.97, restore + 4.65, age)
		var side := 1.0 if upstairs else -1.0
		var x := 0.18 + 0.065 * start - 0.39 * dip
		x += 0.28 * look + 0.045 * settle
		var y := 0.032 * start - 0.92 * dip + 0.82 * look + 0.068 * settle
		var value := Vector4(1.0 - curtain + reveal, side*x, y, side)
		_openings[4 + i].set_instance_shader_parameter(&"watch", value)


func damage(broken: bool) -> float:
	var sash := _openings[0]
	var mesh := _broken if broken else _window
	if sash.mesh != mesh:
		sash.mesh = mesh
	var motion = sash.get_instance_shader_parameter(&"motion")
	return motion.y if motion is Vector4 else 0.0


func strike(strength: float) -> void:
	if strength <= 0.0:
		return
	_force = clampf(strength + _force * exp(-4.2 * _age), 0.0, 1.0)
	_age = 0.0
	active = true
	advance(0.0)


func reset() -> void:
	active = false
	displacement = 0.0
	_force = 0.0
	_age = 0.0
	for sash in _openings:
		sash.set_instance_shader_parameter(&"motion", Vector4.ZERO)


func advance(dt: float) -> void:
	if not active:
		return
	_age += dt
	if _age >= 2.15:
		reset()
		return
	displacement = 0.0
	for i in _openings.size():
		# The two leaves meet at the centre but have different hinge
		# tension. The little pull strikes its backstop and swings out again.
		var t := maxf(0.0, _age - 0.006 * i)
		var k := _force * (1.0 - 0.073 * i)
		var pulse := k * exp(-4.2 * t)
		var left := -0.061 * pulse * sin((36.0 + 1.3 * i) * t)
		var right := -0.044 * pulse * sin((43.0 - 0.9 * i) * t)
		var glass := 0.0048 * k * exp(-6.0 * t) * sin((78.0 + 2.1 * i) * t)
		var pull := 0.49 * k * exp(-2.6 * t) * absf(sin((11.8 + i * 0.4) * t))
		_openings[i].set_instance_shader_parameter(&"motion", Vector4(left, right, glass, pull))
		var edge := 0.43 * maxf(absf(sin(left)), absf(sin(right)))
		var grip := absf(0.408 * sin(left) + 0.104 * sin(pull))
		displacement = maxf(displacement, maxf(edge, maxf(grip, absf(glass))))


func _assemble(broken := false) -> ArrayMesh:
	_tool = SurfaceTool.new()
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := ShaderMaterial.new()
	mat.shader = SASH
	mat.set_shader_parameter(&"grain", Wear.noise_tile())
	_tool.set_material(mat)
	# The original stone sill projects 151.5 mm. A thin drip edge
	# under it and the jambs stay still as the leaves shake.
	_bar(Vector3(0, -0.735, 0.148), Vector3(1.113, 0.019, 0.029), 0.092, IRON)
	_bar(Vector3(0, -0.64, 0.078), Vector3(0.954, 0.034, 0.068), 0.136)
	_bar(Vector3(0, 0.209, 0.063), Vector3(0.926, 0.058, 0.084), 0.122)
	_bar(Vector3(0, 0.227, 0.107), Vector3(0.949, 0.014, 0.019), 0.219)
	_bar(Vector3(0, 0.632, 0.064), Vector3(0.94, 0.04, 0.067), 0.114)
	_bar(Vector3(0, 0.424, 0.079), Vector3(0.056, 0.378, 0.043), 0.188)
	for s: float in [-1.0, 1.0]:
		_bar(Vector3(0.462 * s, 0, 0.062), Vector3(0.055, 1.303, 0.099), 0.147)
		_bar(Vector3(0.485 * s, 0, 0.108), Vector3(0.015, 1.303, 0.022), 0.212)
		_glass(Vector3(0.231 * s, 0.425, 0.069), 0.419, 0.386)
		_leaf = s
		_casement(s, broken and s > 0)
		_leaf = 0.0
	_leaf = -1.0
	_handle()
	_leaf = 0.0
	_tool.index()
	var result := _tool.commit()
	_tool = null
	return result


func _casement(s: float, broken: bool) -> void:
	var x := 0.219 * s
	for rail in [0.024, 0.414]:
		_bar(Vector3(rail * s, -0.221, 0.08), Vector3(0.038, 0.798, 0.034), 0.16)
	for rail in [-0.597, 0.155]:
		_bar(Vector3(x, rail, 0.079), Vector3(0.354, 0.045, 0.032), 0.139)
	_bar(Vector3(x, -0.221, 0.08), Vector3(0.356, 0.025, 0.031), 0.185)
	for y in [-0.404, -0.038]:
		if not broken:
			_glass(Vector3(x, y, 0.072), 0.369, 0.358)
		# Thin strips of light putty cover the cut edges of the glass.
		for j: float in [-1.0, 1.0]:
			_bar(Vector3(x + j * 0.173, y, 0.084), Vector3(0.009, 0.338, 0.016), 0.249)
			_bar(Vector3(x, y + j * 0.167, 0.084), Vector3(0.34, 0.008, 0.014), 0.231)
	for y in [-0.503, 0.061]:
		var pin := Vector3(0.434 * s, y, 0.114)
		_bar(pin + Vector3(-s * 0.019, 0, -0.014), Vector3(0.038, 0.041, 0.007), 0.049, IRON)
		_rod(pin - Vector3.UP * 0.043, pin + Vector3.UP * 0.043, 0.009, 0.104)
		for offset: float in [-0.011, 0.011]:
			var rivet := pin + Vector3(-s * 0.024, offset, -0.011)
			_rod(rivet, rivet + Vector3.BACK * 0.004, 0.004, 0.175)


func _handle() -> void:
	_bar(PIVOT - Vector3.BACK * 0.026, Vector3(0.032, 0.104, 0.007), 0.041, IRON)
	for s: float in [-1.0, 1.0]:
		var screw := PIVOT + Vector3(0.0, 0.042 * s, -0.024)
		_rod(screw, screw + Vector3.BACK * 0.006, 0.0044, 0.21)
		_bar(PIVOT + Vector3(0.013 * s, 0, -0.009), Vector3(0.005, 0.015, 0.031), 0.102, IRON)
	_rod(PIVOT - Vector3.RIGHT * 0.019, PIVOT + Vector3.RIGHT * 0.019, 0.005, 0.147)
	# Wrought loop. The ears stay on the pin as the grip lifts away.
	var last := PIVOT + Vector3(-0.007, 0, 0)
	for j in 17:
		var a := lerpf(-2.84, 2.84, j / 16.0)
		var p := PIVOT + Vector3(0.024 * sin(a), -0.059 - 0.045 * cos(a), 0.003)
		_rod(last, p, 0.004, 0.12, PULL)
		last = p
	_rod(last, PIVOT + Vector3(0.007, 0, 0), 0.004, 0.12, PULL)


func _glass(p: Vector3, w: float, h: float) -> void:
	_tool.set_uv(Vector2(_leaf, GLASS))
	_face(p, Vector3.RIGHT * (0.5 * w), Vector3.UP * (0.5 * h), 0.019)


func _bar(p: Vector3, size: Vector3, value: float, kind := WOOD) -> void:
	_tool.set_uv(Vector2(_leaf, kind))
	var u := Vector3.RIGHT * (size.x * 0.5)
	var v := Vector3.UP * (size.y * 0.5)
	var w := Vector3.BACK * (size.z * 0.5)
	_face(p + w, u, v, value)
	_face(p + u, v, w, value * 0.84)
	_face(p - u, w, v, value * 0.84)
	_face(p + v, w, u, value * 1.16)
	_face(p - v, u, w, value * 0.61)


func _face(p: Vector3, u: Vector3, v: Vector3, value: float) -> void:
	_tool.set_color(Color(value, value, value))
	_tool.set_normal(u.cross(v).normalized())
	for uv: Vector2 in [Vector2.ZERO, Vector2.DOWN, Vector2.ONE,
			Vector2.ZERO, Vector2.ONE, Vector2.RIGHT]:
		_tool.set_uv2(uv)
		_tool.add_vertex(p + (2.0 * uv.x - 1.0) * u + (2.0 * uv.y - 1.0) * v)


func _rod(a: Vector3, b: Vector3, radius: float, value: float, kind := IRON) -> void:
	_tool.set_uv(Vector2(_leaf, kind))
	_tool.set_color(Color(value, value, value))
	var axis := a.direction_to(b)
	var start := Basis(Quaternion(Vector3.UP, axis)).x * radius
	var r := start
	for j in 8:
		var next := start.rotated(axis, (j + 1) * TAU / 8.0)
		_tool.set_normal((r + next).normalized())
		for p: Vector3 in [a + r, b + r, b + next, a + r, b + next, a + next]:
			_tool.add_vertex(p)
		_tool.set_normal(axis)
		for p: Vector3 in [b, b + next, b + r]:
			_tool.add_vertex(p)
		_tool.set_normal(-axis)
		for p: Vector3 in [a, a + r, a + next]:
			_tool.add_vertex(p)
		r = next
