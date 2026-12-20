extends Node3D
## The two hands and both visual forms share this frame. Movement here is
## relative to the coat. It never writes to the character or the torch.
const Prop := preload("res://src/rendering/patrol_prop.gd")
const Leather := preload("res://src/rendering/shaders/patrol_sling.gdshader")
const FORE := Vector3(0, 0, -0.355)
const SECTIONS := 36
static var _strap: ArrayMesh
static var _leather: ShaderMaterial
var wood: MeshInstance3D
var belt: MeshInstance3D
var readiness := 0.0
var sway := 0.0
var _rate := 0.0
var _last_heading := 0.0
var _last_pitch := 0.0
var _idling := 0.0
var _quiet := false


func _ready() -> void:
	wood = Prop.build()
	add_child(wood)
	if _strap == null:
		_weave()
	belt = MeshInstance3D.new()
	belt.name = "Sling"
	belt.mesh = _strap
	belt.material_override = _leather
	add_child(belt)
	for part in [wood, belt]:
		part.extra_cull_margin = 2.0
	# These nodes belong to the guard, never to the protagonist's hands.
	_idling = fposmod(global_position.z + 1.41 * global_position.x, TAU)
	_last_heading = get_parent_node_3d().rotation.y


func distortion(feet: Vector3, strength: float, ceiling: float) -> void:
	for part in [wood, belt]:
		part.set_instance_shader_parameter(&"feet_origin", feet)
		part.set_instance_shader_parameter(&"grotesque", strength)
		part.set_instance_shader_parameter(&"stretch_cap", ceiling)


func switch_form(on: bool) -> void:
	for part in [wood, belt]:
		part.set_instance_shader_parameter(&"feared", on)


func advance(delta: float, target: float, phase: float, walking: float,
		released: float, chest: Transform3D, reset: bool, check := Vector2.ZERO) -> Transform3D:
	_quiet = GameState.flag("reduce_motion")
	# Take the weight promptly, let it down slowly. A command or a raised
	# forearm is supported on the left instead of tugging the signal down.
	var dt := minf(0.10, delta)
	readiness = move_toward(readiness, target, dt * (2.42 if target > readiness else 1.12))
	var up := smoothstep(0.0, 1.0, readiness) * (1.0 - released)
	var beat := phase * TAU
	var bob := 0.0 if _quiet else walking
	if not _quiet:
		_idling = fposmod(_idling + dt * 1.54, TAU)
	var rise := 0.0 if _quiet else 0.005 * sin(_idling) * (1.0 - walking)
	var pitch := lerpf(0.36, 0.024, up) + 0.19 * released
	var yaw := lerpf(1.25, 0.766, up) + 0.12 * released
	var roll := -0.085 - 0.074 * released
	pitch += 0.044 * bob * sin(beat * 2.0 - 0.85) + rise * 2.4
	yaw += 0.064 * bob * cos(beat - 0.28)
	roll += 0.045 * bob * sin(beat)
	var grip := Vector3(0.156, 1.112, -0.245).lerp(Vector3(0.137, 1.310, -0.259), up)
	grip += Vector3(-0.094, -0.081, -0.024) * released
	grip += Vector3(0.015 * bob * cos(beat), rise - 0.019 * bob * sin(2.0 * beat), 0.012 * bob * sin(beat))
	grip += Vector3(0.024, 0.205, -0.073) * check.x
	yaw += 0.23 * check.x
	pitch -= 0.23 * check.x
	roll += 0.16 * check.x - 0.72 * check.y
	var basis_held := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, roll)
	var frame := chest * Transform3D(basis_held, grip)
	_swing(dt, frame, beat, bob, reset)
	return frame


## Follow the vertical in the moving frame. A damped pendulum keeps
## travelling briefly after a halt, with no energy carried across a warp.
func _swing(dt: float, frame: Transform3D, beat: float, walking: float, reset: bool) -> void:
	var heading := get_parent_node_3d().rotation.y
	var pitch := frame.basis.z.y
	if reset or _quiet:
		sway = 0.0
		_rate = 0.0
	elif dt > 0.0:
		var turn := clampf(angle_difference(_last_heading, heading) / dt, -3.2, 3.2)
		var lifting := clampf((pitch - _last_pitch) / dt, -1.7, 1.7)
		var target := 0.21 * walking * sin(beat + 0.43) - 0.067 * turn + 0.073 * lifting
		var steps := ceili(dt * 120.0)
		var h := dt / steps
		for i in steps:
			_rate += (95.0 * (target - sway) - 8.8 * _rate) * h
			sway = clampf(sway + _rate * h, -0.41, 0.41)
	if dt > 0.0 or reset:
		_last_heading = heading
		_last_pitch = pitch
	var chord := Prop.REAR.direction_to(Prop.FRONT)
	var gravity := (frame.basis.inverse() * Vector3.DOWN).slide(chord).normalized()
	var droop := gravity.rotated(chord, sway - 0.095)
	belt.set_instance_shader_parameter(&"bow", droop * 0.196)


## One indexed leather ribbon shared by all patrols. The shader deforms it
## about the exact eyelets. No per-frame surface allocation or resubmission.
static func _weave() -> void:
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var index := PackedInt32Array()
	for i in SECTIONS + 1:
		var t := float(i) / SECTIONS
		for edge in 2:
			vertices.append(Prop.REAR.lerp(Prop.FRONT, t) + Vector3.RIGHT * (edge - 0.5) * 0.03)
			uvs.append(Vector2(float(edge), t))
		if i != SECTIONS:
			var k := 2 * i
			index.append_array([k, k + 1, k + 2, k + 2, k + 1, k + 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = index
	_strap = ArrayMesh.new()
	_strap.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_leather = ShaderMaterial.new()
	_leather.shader = Leather
	_leather.set_shader_parameter(&"chord", Prop.FRONT - Prop.REAR)
