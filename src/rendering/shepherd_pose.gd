extends RefCounted
## Pure local pose, evaluated from the rest transforms every tick. Yaw left,
## pitch up. The shoulder, skull and ear joints rotate in that order. Feet,
## torso bob, player detection and the capsule remain with Gait and Dog.
const NECK := Vector3(0, 0.56, -0.32)
const EAR_BASE := Vector3(0, -0.073, 0)
const TAIL_BASE := Vector3(0, -0.014, -0.198)
const NOSE_TIP := Vector3(0, 0.006, -0.104)
## Optional delayed lateral input, in radians. A controller that has no
## history can leave this unset and still get flexion along the brush.
var tip_sway := INF
var _head: MeshInstance3D
var _snout: MeshInstance3D
var _torso: MeshInstance3D
var _tail: MeshInstance3D
var _ears: Array[MeshInstance3D] = []
var _rest: Array[Transform3D] = []
var _tail_rest: Transform3D


func bind(visual: Node3D) -> void:
	if is_instance_valid(_head):
		reset()
	_head = visual.get_node("Head")
	_snout = visual.get_node("Snout")
	_torso = visual.get_node("Torso")
	_tail = visual.get_node("Tail")
	_ears.assign([visual.get_node("EarL"), visual.get_node("EarR")])
	_rest.assign([_head.transform, _snout.transform, _ears[0].transform, _ears[1].transform])
	_tail_rest = _tail.transform
	# The coat and the jaw are posed on the GPU. Their local bounding
	# boxes must still enclose the low neck, open jaw and swept tail.
	_torso.extra_cull_margin = maxf(_torso.extra_cull_margin, 0.36)
	_snout.extra_cull_margin = maxf(_snout.extra_cull_margin, 0.09)
	_tail.extra_cull_margin = maxf(_tail.extra_cull_margin, 0.28)


func reset() -> void:
	tip_sway = INF
	if not is_instance_valid(_head):
		return
	_head.transform = _rest[0]
	_snout.transform = _rest[1]
	_ears[0].transform = _rest[2]
	_ears[1].transform = _rest[3]
	_tail.transform = _tail_rest
	_torso.set_instance_shader_parameter(&"canine_pose", Vector4.ZERO)
	_snout.set_instance_shader_parameter(&"canine_pose", Vector4.ZERO)
	_tail.set_instance_shader_parameter(&"canine_pose", Vector4.ZERO)


func nose_position() -> Vector3:
	return _snout.to_global(NOSE_TIP)


func pose(yaw: float, pitch: float, nose: float, ears: Vector2, tail: Vector2,
		jaw: float, brace: float) -> void:
	if not is_instance_valid(_head):
		return
	# PatrolCloth can swap the fitted coat back to the simple primitives
	# on any frame. The box dog has no deformable neck between its parts.
	var fitted := _torso.mesh is ArrayMesh
	nose = clampf(nose, 0.0, 1.0)
	brace = clampf(brace, 0.0, 1.0)
	var tension := brace * (1.0 - nose)
	var limit := lerpf(1.15, 0.55, nose)
	yaw = clampf(yaw, -limit, limit)
	pitch = clampf(pitch, -0.50, 0.55) * (1.0 - nose * 0.95)
	var skull := _rest[0].origin
	if fitted:
		# Matches the corresponding shoulder and ruff in enemy_body.
		# The dog reaches slightly forwards as the neck rolls down.
		var turn := yaw * 0.53
		var bend := pitch * 0.29 - PI * 0.5 * nose
		var reach := Basis(Vector3.RIGHT, bend) * (skull - NECK)
		reach.z -= 0.076 * nose
		var shift := Vector3(0.0, -0.074 * nose - 0.021 * tension, -0.042 * nose + 0.012 * tension)
		skull = NECK + shift + Basis(Vector3.UP, turn) * reach
		_torso.set_instance_shader_parameter(&"canine_pose", Vector4(turn, bend, nose, tension))
		pitch -= 0.965 * nose
	else:
		yaw = clampf(yaw, -0.64, 0.64)
		skull += Vector3(0, -0.14 * nose - 0.016 * tension, -0.028 * nose)
		pitch -= 0.46 * nose
	var head_basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	var head := Transform3D(head_basis, skull - head_basis * _rest[0].origin)
	_head.transform = head * _rest[0]
	_snout.transform = head * _rest[1]
	var gape := clampf(jaw, 0.0, 1.0) * (1.0 - 0.72 * nose)
	_snout.set_instance_shader_parameter(&"canine_pose", Vector4(-0.49 * gape, 0, 0, 0))
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var ear := clampf(ears[i], -1.0, 1.0)
		var pin := maxf(-ear, 0.0)
		var listen := maxf(ear, 0.0)
		var aim := Basis(Vector3.UP, side * (0.25 * listen - 0.52 * pin))
		aim *= Basis(Vector3.FORWARD, side * (0.39 * pin - 0.10 * listen))
		aim *= Basis(Vector3.RIGHT, 1.03 * pin - 0.27 * listen)
		_ears[i].transform = head * _rest[i + 2] * _about(EAR_BASE, aim)
	_brush(tail, fitted)


func _brush(tail: Vector2, fitted: bool) -> void:
	var turn := clampf(tail.x, -0.56, 0.56)
	var tip := clampf(tip_sway, -0.56, 0.56) if is_finite(tip_sway) else turn
	var level := clampf(tail.y, -1.0, 1.0)
	var pitch := -level * (0.82 if level > 0 else 0.53)
	var root := Basis(Vector3.UP, turn * 0.63) * Basis(Vector3.RIGHT, pitch * 0.58)
	var pivot := TAIL_BASE if fitted else Vector3(0, 0, -0.18)
	_tail.transform = _tail_rest * _about(pivot, root)
	var bend := Vector4(0.57 * tip, 0.42 * pitch, 0, 0)
	_tail.set_instance_shader_parameter(&"canine_pose", bend)


static func _about(pivot: Vector3, basis: Basis) -> Transform3D:
	return Transform3D(basis, pivot - basis * pivot)
