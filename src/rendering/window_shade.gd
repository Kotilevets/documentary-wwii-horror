extends Node3D
## Low light through IzbaA's two cut-outs. Only the player's post pass
## receives these projections. There are no lights or changes to Stealth.
const WALL := [Vector3(-0.2, 1.23, 8.3), Vector3(2.8, 1.23, 5.08)]
const POSE := [&"pane_north", &"pane_west"]
const PROFILE := [&"profile_north", &"profile_west"]
const SHOULDERS := [&"shoulders_north", &"shoulders_west"]
const SLEEVE := [&"sleeve_north", &"sleeve_west"]
const ELBOW := Vector3(0, 0.012, 0.023)
const GLOVE := Vector3(0, -0.335, -0.133)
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
		var cap := man.kind in [Enemy.Kind.POLIZEI, Enemy.Kind.OFFICER]
		_base.set_instance_shader_parameter(POSE[i], Vector4(x, offset.y, scale_on_wall, float(cap)))
		_base.set_instance_shader_parameter(PROFILE[i],
				Vector2(-skull.global_basis.z.dot(across), skull.global_basis.y.dot(across)))
		_sleeves(i, man, source, axis, across)
		best = gain
	# Never retain a silhouette when the guard disappears behind an obstacle.
	_strength[i] = minf(best, _strength[i] + delta * 5.0)


## Each shoulder and the glove are at a different distance from the pane.
## Project each separately, including the forearm bend from enemy_body.
func _sleeves(i: int, man: Enemy, source: Vector3, axis: Vector3, across: Vector3) -> void:
	var left := man.visual.get_node("ArmL") as Node3D
	var right := man.visual.get_node("ArmR") as MeshInstance3D
	var wall: Vector3 = WALL[i]
	var a := _project(left.to_global(Vector3(0.014, 0.259, 0)), source, wall, axis, across)
	var b := _project(right.to_global(Vector3(-0.014, 0.259, 0)), source, wall, axis, across)
	_base.set_instance_shader_parameter(SHOULDERS[i], Vector4(a.x, a.y, b.x, b.y))
	var joint: Variant = right.get_instance_shader_parameter(&"joint")
	var bend: float = joint.x if joint is Vector4 else 0.0
	var palm := ELBOW + (GLOVE - ELBOW).rotated(Vector3.RIGHT, bend)
	var elbow := _project(right.to_global(ELBOW), source, wall, axis, across)
	var hand := _project(right.to_global(palm), source, wall, axis, across)
	_base.set_instance_shader_parameter(SLEEVE[i], Vector4(elbow.x, elbow.y, hand.x, hand.y))


static func _project(point: Vector3, source: Vector3, wall: Vector3, axis: Vector3, across: Vector3) -> Vector2:
	var ray := point - source
	var offset := source + ray * ((wall - source).dot(axis) / ray.dot(axis)) - wall
	return Vector2(offset.dot(across), offset.y)
