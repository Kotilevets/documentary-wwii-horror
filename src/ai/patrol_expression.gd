extends RefCounted
## A visual response to the same evidence that already turned the head.
## Positions are in millimetres on the cornea. No world target or AI timer
## is written here. Each actor has a private sequence even on the same mesh.
var eyes := Vector4.ZERO     # iris xy, lid travel, first sight
var effort := Vector4.ZERO   # knitted brows, jaw, signed inhale, enabled
var _head: MeshInstance3D
var _rng := RandomNumberGenerator.new()
var _next := 0.0
var _duration := 0.0
var _shift := Vector2.ZERO
var _fixation := 0.0
var _seen := false
var _age := 1.0
var _glance := 1.0
var _mouth := 0.0
var _ocular_clock := .0
var _tracking := Vector2.ZERO
var _phase := .0
const Acting := preload("res://src/rendering/performance84.gd")
const Hair102 := preload("res://src/rendering/tresses85.gd")
var _locks102 := Hair102.new()
var _strain := Acting.Mood.Motion.new()


func _init(head: MeshInstance3D, guard: Enemy, glance := 1.0) -> void:
	_glance = glance
	_head = head
	_rng.seed = hash([String(guard.name), guard.position, guard.kind])
	_phase = float(_rng.seed % 1009)*.013
	_rest()


func _rest() -> void:
	_strain.reset()
	var face := _head.material_override as ShaderMaterial
	if face:
		Acting.Contact.reset(face)
		_locks102.advance(.0,_head.global_transform if _head.is_inside_tree() else _head.transform,true,.0)
		_locks102.bind102(face)
	_ocular_clock = .0
	_next = _rng.randf_range(0.65, 3.8)
	_duration = 0.0
	_shift = Vector2.ZERO
	_fixation = _rng.randf_range(0.35, 1.15)
	_age = 1.0
	_seen = false


func _blink(delta: float, focused: bool) -> float:
	# Finish a blink already in progress, but keep the first sight clear.
	if _next > 0.0 and _age < 0.84:
		_next = maxf(_next, 0.22)
		return 0.0
	_next -= delta
	if _next > 0.0:
		return 0.0
	if _duration == 0.0:
		_duration = _rng.randf_range(0.188, 0.241)
	var t := -_next / _duration
	if t >= 1.0:
		_next += _duration + _rng.randf_range(2.15, 5.2) + (1.72 if focused else 0.0)
		_duration = 0.0
		return 0.0
	var down := .31+.022*sin(_phase)
	return Acting.Gaze.Blink.travel(t-down,down,.195,.805-down)


func advance(delta: float, guard: Enemy, goal: Vector2, head: Vector2, inhale: float, reset: bool) -> void:
	var mouth := guard.gait.idle.mouth
	if mouth != _mouth:
		_mouth = mouth
		# The head has no sleeve joint, so use its first component for lip travel.
		_head.set_instance_shader_parameter(&"joint", Vector4(mouth, 0, 0, 0))
	if reset or guard.passive or guard._caught:
		if effort.w > 0.0:
			_rest()
			_apply(Vector4.ZERO, Vector4.ZERO)
		return
	var contact := guard._attention.tracking()
	_ocular_clock += delta
	# A held vowel can have a constant aperture while its soft tissue
	# settles. Only the joint write above can be skipped in that case.
	var face := _head.material_override as ShaderMaterial
	if face:
		var frame := _head.global_transform if _head.is_inside_tree() else _head.transform
		_locks102.advance(_ocular_clock,frame,GameState.flag("reduce_motion"),.25)
		_locks102.bind102(face)
	if face and (mouth>.0001 or face.has_meta(Acting.Contact.STATE)):
		Acting.Contact.drive(face,_ocular_clock,Vector4.ZERO,mouth,16.)
	var focused := guard._attention.occupied() or guard.is_inspecting() or guard.is_listening()
	_age = 0.0 if contact and not _seen else _age + delta
	_seen = contact
	var lift := smoothstep(0.0, 0.098, _age) * (1.0 - smoothstep(0.125, 0.39, _age))
	var blink := maxf(_blink(delta, focused), guard.gait.idle.squint)
	# Short, held glances, suppressed while following evidence. A rapid
	# movement takes up the angular error before the neck finishes turning.
	_fixation -= delta
	if focused:
		_shift = Vector2.ZERO
		_fixation = 0.36
	elif _fixation <= 0.0:
		_fixation = _rng.randf_range(0.44, 1.64) / _glance
		_shift = Vector2(_rng.randf_range(-2.2, 2.2), _rng.randf_range(-0.74, 0.62)) * _glance
	var aim := (goal - head) * Vector2(-14.0, 12.0) + _shift
	aim += goal * Vector2(-2.3, 1.65) * (0.0 if contact else 1.0)
	aim = aim.clamp(Vector2(-5.65, -2.05), Vector2(5.65, 2.05))
	var iris := _tracking.lerp(aim, 1.0 - exp(-44.0 * delta))
	const LOAD := [0.0, 0.43, 0.68, 1.0]
	var strain := maxf(LOAD[guard.state], guard.suspicion)
	strain = maxf(strain, guard.gait.brace.y * 0.71)
	var response := _strain.sample(_ocular_clock,Vector4(strain,strain*strain,strain,0.),
			Vector4(22.,14.,8.1,1.),Vector4(9.,6.5,6.4,1.))
	# Keep the release in the face. Attention, aim and pursuit use the
	# original guard state. First contact retains its own stronger beat.
	if not GameState.flag("reduce_motion"):
		lift = clampf(lift+.62*(response.x-response.z)*(1.-lift),-.14,1.)
	var brow := clampf(response.x,.0,1.)
	var jaw := clampf(response.y,.0,1.)
	_apply(Vector4(iris.x, iris.y, blink, lift), Vector4(brow, jaw, inhale, 1.0))


func _apply(gaze: Vector4, muscles: Vector4) -> void:
	_tracking = Vector2(gaze.x,gaze.y)
	eyes = gaze
	effort = muscles
	# Don't feed tremor into the aiming filter, AI or pursuit target.
	if muscles.w>.0:
		var movement := Acting.micro88(_ocular_clock,_phase,muscles.x,GameState.flag("reduce_motion"))
		eyes.x = clampf(eyes.x+movement.x*(1.-eyes.z),-5.65,5.65)
		eyes.y = clampf(eyes.y+movement.y*(1.-eyes.z),-2.05,2.05)
	_head.set_instance_shader_parameter(&"eyes", eyes)
	_head.set_instance_shader_parameter(&"effort", effort)
