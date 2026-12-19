extends Node3D
## Low light through IzbaA's two cut-outs. Only the player's post pass
## receives these projections. There are no lights or changes to Stealth.
const WALL := [Vector3(-0.2, 1.23, 8.3), Vector3(2.8, 1.23, 5.08)]
const POSE := [&"pane_north", &"pane_west"]
var _room: CSGBox3D
var _windows: Array[Vector3] = []
var _base: MeshInstance3D
var _strength := Vector2.ZERO


static func attach(level: LevelBase) -> void:
	if level.has_node("WindowShade"):
		return
	var shade = new()
	shade.name = "WindowShade"
	level.add_child(shade)
	shade._setup(level)


func _setup(level: LevelBase) -> void:
	_room = level.get_node("IzbaA/Inner")
	_base = level.player.camera.get_node("PostProcess/BasePass")
	for side in ["WindowN", "WindowW"]:
		_windows.append((_room.get_parent().get_node(side) as CSGBox3D).global_position)
	Perception.suppression_changed.connect(_refresh)
	GameState.settings_changed.connect(_refresh)
	_quiet()


func _enabled() -> bool:
	return GameState.flag("scenery") and not GameState.flag("reduce_motion") \
			and not Perception.is_suppressed() and not Perception.in_safe_zone() and Perception.sepia <= 0.0


func _refresh() -> void:
	if not _enabled():
		_quiet()


func _exit_tree() -> void:
	_quiet()


func _quiet() -> void:
	if visible and is_instance_valid(_base):
		_base.set_instance_shader_parameter(&"pane_light", Vector2(-1, -1))
	hide()
	_strength = Vector2.ZERO


func _process(delta: float) -> void:
	var eye := get_viewport().get_camera_3d()
	if eye == null or eye != _base.get_parent().get_parent() or not _enabled():
		_quiet()
		return
	var local := _room.to_local(eye.global_position).abs()
	var half := _room.size * 0.5
	if local.x >= half.x or local.y >= half.y or local.z >= half.z:
		_quiet()
		return
	show()
	var people := get_tree().get_nodes_in_group("enemies")
	for i in _windows.size():
		_cast(i, people, delta)
	_base.set_instance_shader_parameter(&"pane_light", _strength)


func _cast(i: int, people: Array[Node], delta: float) -> void:
	var hole := _windows[i]
	var wall: Vector3 = WALL[i]
	var axis := Vector3.BACK if i == 0 else Vector3.RIGHT
	var across := Vector3.RIGHT if i == 0 else Vector3.BACK
	# Source, aperture and centre of the receiver are collinear. The source
	# is twice as far from the opening as the inside wall, so the aperture
	# projects at 1.5x and the figure enlarges with distance from the glass.
	var range_in := (wall - hole).dot(axis)
	var source := hole + 2.0 * (hole - wall)
	var best := 0.0
	for node in people:
		var man := node as Enemy
		if man == null or man.get_parent() != get_parent() or man.passive or not man.is_visible_in_tree() \
				or man.gait == null or man.gait.body != Gait.Body.HUMAN or not man.can_process():
			continue
		var skull := man.visual.get_node("Head") as Node3D
		var depth := (hole - skull.global_position).dot(axis)
		if depth < 0.1 or depth > 3.1:
			continue
		var scale_on_wall := 3.0 * range_in / (2.0 * range_in - depth)
		var offset := source + (skull.global_position - source) * scale_on_wall - wall
		var x := offset.dot(across)
		var reach := 0.60 + 0.28 * scale_on_wall
		if absf(x) >= reach or absf(offset.y) > 1.9:
			continue
		var gain := (1.0 - smoothstep(2.5, 3.1, depth)) * (1.0 - smoothstep(reach - 0.3, reach, absf(x)))
		var sample := hole + across * clampf(x / 1.5, -0.26, 0.26) + axis * 0.25
		if gain <= best or not man._can_look_at(sample):
			continue
		var facing := absf(man.global_basis.z.dot(axis))
		_base.set_instance_shader_parameter(POSE[i], Vector4(x, offset.y, scale_on_wall, facing))
		best = gain
	_strength[i] = move_toward(_strength[i], best, delta * 5.0)
