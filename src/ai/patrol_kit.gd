extends Node3D
## The anchor is the existing coat, after its breathing, stride and brace.
## Keep all secondary motion in that frame. No rigid bodies or extra timers.
const Flask := preload("res://src/rendering/field_flask.gd")
const Pattern := preload("res://src/rendering/leather_pouch.gd")
const Finish := preload("res://src/rendering/shaders/patrol_kit.gdshader")
const HIP := Vector3(0.145, 0.091, 0.093)
const LEFT := Vector3(-0.109, 0.083, -0.122)
const RIGHT := Vector3(0.109, 0.083, -0.122)
static var _surface: ShaderMaterial
var bottle: MeshInstance3D
var bags: Array[MeshInstance3D] = []
var belt: MeshInstance3D
var _parts: Array[MeshInstance3D] = []
var _body: Node3D
var _visual: Node3D
var _coat: MeshInstance3D
var _feared := false
var _compact := false
var _last_heading := 0.0
var _last_speed := 0.0
var _motion := Vector4.ZERO
var _rate := Vector4.ZERO
var _wait := -1.0
var _level := 0.0


func bind(visual: Node3D, role: int) -> void:
	_body = get_parent_node_3d()
	_visual = visual
	_coat = visual.get_node("Coat")
	_coat.set_instance_shader_parameter(&"issued", true)
	_compact = role != Enemy.Kind.SOLDIER
	if _surface == null:
		_surface = ShaderMaterial.new()
		_surface.shader = Finish
	bottle = Flask.build()
	_parts.append(bottle)
	for i in (1 if role == Enemy.Kind.POLIZEI else 2):
		var bag := MeshInstance3D.new()
		bag.name = "PouchLeft" if i == 0 else "PouchRight"
		bag.mesh = Pattern.new().pouch()
		bags.append(bag)
		_parts.append(bag)
	belt = MeshInstance3D.new()
	belt.mesh = Pattern.new().waist()
	belt.name = "Waist"
	belt.hide()
	_parts.append(belt)
	for part in _parts:
		part.material_override = _surface
		part.extra_cull_margin = 1.65
		add_child(part)


func switch_form(on: bool) -> void:
	_feared = on
	belt.visible = on
	for part in _parts:
		part.set_instance_shader_parameter(&"feared", on)
	_anchor()


func distortion(feet: Vector3, strength: float, ceiling: float) -> void:
	for part in _parts:
		part.set_instance_shader_parameter(&"feet_origin", feet)
		part.set_instance_shader_parameter(&"grotesque", strength)
		part.set_instance_shader_parameter(&"stretch_cap", ceiling)


func _anchor() -> void:
	transform = _visual.transform * _coat.transform
	if _feared:
		# The ribs taper at the waist of the alternate silhouette.
		transform = transform.scaled_local(Vector3(0.76, 0.94, 0.81))


func advance(delta: float, phase: float, walking: float, speed: float, reset: bool) -> void:
	_anchor()
	var dt := minf(0.1, delta)
	var heading := _body.rotation.y
	if reset:
		_wait = -1.0
	var quiet := GameState.flag("reduce_motion")
	if reset or quiet:
		_motion = Vector4.ZERO
		_rate = Vector4.ZERO
	elif dt > 0.0:
		var turn := clampf(angle_difference(_last_heading, heading) / dt, -3.2, 3.2)
		var brake := clampf((_last_speed - speed) / dt, -4.5, 4.5)
		var beat := TAU * phase
		var pull := walking * (1.0 + 0.35 * smoothstep(1.3, 3.4, speed))
		# Different mass and suspension lengths. The flask trails a turn,
		# the two short loops answer opposite knees and the hem follows last.
		var target := Vector4(
			0.19 * pull * sin(beat - 0.15) - 0.088 * turn + 0.041 * brake,
			0.113 * pull * cos(beat) + 0.017 * brake + 0.028 * turn,
			-0.090 * pull * cos(beat - 0.12) + 0.016 * brake - 0.024 * turn,
			0.88 * pull * sin(beat - 0.48) - 0.24 * turn)
		var ticks := ceili(dt * 120.0)
		var h := dt / ticks
		for i in ticks:
			_rate += ((target - _motion) * Vector4(110, 269, 299, 87) - _rate * Vector4(8.7, 17, 18, 9.5)) * h
			_motion += _rate * h
	if reset or dt > 0.0:
		_last_heading = heading
		_last_speed = speed
	var lag := clampf(_motion.x, -0.42, 0.42)
	var lean := 0.128 + absf(lag) * 0.29
	var harness := Basis(Vector3.UP, -2.28) * Basis(Vector3.RIGHT, lean) * Basis(Vector3.BACK, lag)
	bottle.transform = Transform3D(harness, HIP)
	for i in bags.size():
		var side := -1.0 if i == 0 else 1.0
		var rise := clampf(_motion[i + 1], -0.14, 0.21)
		var axes := Basis(Vector3.UP, -side * 0.64) * Basis(Vector3.RIGHT, 0.095 + rise)
		axes *= Basis(Vector3.BACK, side * 0.039 + 0.42 * lag)
		if _compact:
			axes = axes.scaled_local(Vector3(0.82, 0.94, 0.90))
		bags[i].transform = Transform3D(axes, LEFT if i == 0 else RIGHT)
	var cloth := Vector4(_motion.y, _motion.z, clampf(_motion.w, -1.4, 1.4), lag)
	_coat.set_instance_shader_parameter(&"drape", cloth)


## Advance the previous contact before a new heel lands. Counting the
## landing frame itself makes the delay shorter at low frame rates.
func tick_audio(dt: float) -> void:
	if _wait < 0.0:
		return
	_wait -= dt
	if _wait > 0.0:
		return
	_wait = -1.0
	var listener := Stealth.player as Node3D
	if listener and _body.is_visible_in_tree() and listener.global_position.distance_squared_to(global_position) < 100.0:
		Sfx.play_at("kit_clasp", bottle.global_position, _level, _body)


## Use the contact count rather than the animation clock. A short catch
## on the buckle falls just after one heel in four. On boards leave more
## room for the floor creak. No reports to the stealth system.
func contact(step: int, loud: float, boards: bool) -> void:
	if not _body.is_visible_in_tree():
		return
	var volume := loud * (0.76 if boards else 1.0)
	if step % 2 == 1:
		Sfx.play_at("kit_rustle", _body.global_position + Vector3.UP, volume, _body)
	elif step % 4 == 2:
		_wait = 0.063
		_level = volume
