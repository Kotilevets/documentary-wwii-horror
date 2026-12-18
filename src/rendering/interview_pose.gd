extends Node
## After the plaster hits the floor he lowers his eyes to the seated boy.
## Only the skin, cap and wire frames follow the head. All detached chips,
## the investigator's root and the player's gaze targets stay in place.

var _parts: Array[Node3D] = []
var _rest: Array[Transform3D] = []
var _coat: MeshInstance3D
var _elapsed := 0.0


func attach(visual: Node3D, shell: InvestigatorShell) -> void:
	name = "InterviewPose"
	_coat = visual.get_node("Coat")
	_parts.append(visual.get_node("Head"))
	_parts.append(visual.get_node("Cap"))
	for feature in shell._face:
		_parts.append(feature)
	for part in _parts:
		_rest.append(part.transform)
	var glasses := shell.get_node("Spectacles") as MeshInstance3D
	var frame := glasses.material_override as ShaderMaterial
	frame.set_shader_parameter("albedo", Color(0.21, 0.21, 0.21))
	frame.set_shader_parameter("roughness_value", 0.56)
	visual.add_child(self)
	set_process(false)
	shell.shattered.connect(_listen, CONNECT_ONE_SHOT)


func _listen() -> void:
	GameState.settings_changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	var still := GameState.flag("reduce_motion")
	set_process(not still)
	if still:
		_elapsed = maxf(_elapsed, 1.0)
		_pose(-0.177, 0.0, 0.0)


func _process(delta: float) -> void:
	_elapsed += delta
	var settle := smoothstep(0.0, 0.8, _elapsed)
	var breath := sin(_elapsed * 1.55)
	_pose((-0.177 + 0.018 * breath) * settle, 0.026 * sin(_elapsed * 0.92) * settle, breath * settle)


func _pose(pitch: float, yaw: float, breath: float) -> void:
	var neck := Vector3(0, 1.538, 0.014)
	var turn := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	var bend := Transform3D(turn, neck - turn * neck + Vector3.UP * 0.003 * breath)
	for i in _parts.size():
		_parts[i].transform = bend * _rest[i]
	_coat.scale.z = 1.0 + breath * 0.021
