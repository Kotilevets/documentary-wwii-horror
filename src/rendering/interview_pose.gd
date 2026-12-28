extends Node
## After the plaster hits the floor he lowers his eyes to the seated boy.
## Only the skin, cap and wire frames follow the head. All detached chips,
## the investigator's root and the player's gaze targets stay in place.

const Motion := preload("res://src/rendering/motion83.gd")
var _parts: Array[Node3D] = []
var _rest: Array[Transform3D] = []
var _coat: MeshInstance3D
var _elapsed := 0.0
var _reading := 0.0
var _last_keys := -2.


func attach(visual: Node3D, shell: InvestigatorShell) -> void:
	name = "InterviewPose"
	_coat = visual.get_node("Coat")
	# Both bent sleeves are baked into the seated investigator's mesh.
	_coat.set_instance_shader_parameter(&"glove_basis",Vector4(.21,.06,.24,1.08))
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
		_last_keys = -2.
		_reading = 0.
		if has_meta(&"_cervical104"): remove_meta(&"_cervical104")
		_coat.set_instance_shader_parameter(&"grasp",Vector4.ZERO)
		_pose(-0.177, 0.0, 0.0)


func read_line() -> void:
	if is_processing():
		_last_keys = _elapsed


func _process(delta: float) -> void:
	_elapsed += delta
	var settle := smoothstep(0.0, 0.8, _elapsed)
	var air := preload("res://src/rendering/respiration103.gd").solve(self,_elapsed,.47,.12,_reading,false,false)
	set_meta(&"_air103",air*settle)
	_coat.set_instance_shader_parameter(&"grasp",Vector4(air.x*settle,air.y*settle,0.,0.))
	var breath := 1.76*air.x-.61
	# The keys are below and to his left. Turn back before the next question.
	var age := _elapsed - _last_keys
	_reading = smoothstep(.035,.27,age)*(1.-smoothstep(.62,1.01,age))
	var settle_keys := smoothstep(.2,.3,age)-smoothstep(.32,.54,age)
	var lift := smoothstep(.71,.95,age)-smoothstep(1.,1.24,age)
	var pitch := -.177+.018*breath-.269*_reading-.026*settle_keys+.024*lift
	var yaw := .026*sin(_elapsed*.92)+.301*_reading
	_pose(pitch*settle, yaw*settle, breath*settle,-.046*_reading*settle)


func _pose(pitch: float, yaw: float, breath: float, roll := .0) -> void:
	var neck := Vector3(0, 1.538, 0.014)
	var turn := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK,roll)
	var bend := Transform3D(turn, neck - turn * neck + Vector3.UP * 0.003 * breath)
	for i in _parts.size():
		_parts[i].transform = bend * _rest[i]
	preload("res://src/rendering/throat97.gd").uniform103(_parts[0],_coat,self if is_processing() else null)
	_focus(breath)


# This man has no patrol expression. Only the uncovered head follows the
# keys. The eyes reach the paper just before the cheek clears the glasses.
func _focus(breath: float) -> void:
	var face := _parts[0] as MeshInstance3D
	var blink := Motion.Blink.sample(_elapsed,.92,4.67,3.82) if is_processing() else .0
	var age := _elapsed-_last_keys
	var look := smoothstep(.0,.093,age)-smoothstep(.56,.73,age)
	var gaze := Motion.fixation(_elapsed,.92)*(.72-.55*look) if is_processing() else Vector2.ZERO
	if is_processing():
		var micro := preload("res://src/rendering/performance84.gd").micro88(_elapsed,.92,look,GameState.flag("reduce_motion"))
		gaze += Vector2(micro.x,micro.y)*(1.-blink)
	var x := gaze.x-3.21*look
	var y := -.32+.17*breath-1.65*look+gaze.y
	face.set_instance_shader_parameter(&"eyes",Vector4(x,y,blink,.07))
	face.set_instance_shader_parameter(&"effort",Vector4(.32+.17*look,.23,.57+.3*breath,1.))
