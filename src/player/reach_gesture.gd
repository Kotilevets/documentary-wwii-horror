extends Node3D
## A short, camera-local reach. Observe completed interactions only: this rig
## never reads input, changes the ray, moves the camera or delays a pickup.

const SECONDS := 0.62
const SIDES := 16

var _boy: Player
var _wrist: Node3D
var _sleeve: MeshInstance3D
var _joints: Array[Node3D] = []
var _age := 0.0
var _picking := false


func attach(boy: Player) -> void:
	_boy = boy
	name = "ReachGesture"
	visible = false
	process_mode = Node.PROCESS_MODE_PAUSABLE
	boy.camera.add_child(self)
	set_process(false)
	var level := boy.get_parent()
	for target in level.find_children("*", "Interactable", true, false):
		_watch(target)
	get_tree().node_added.connect(_watch)


func _watch(node: Node) -> void:
	if not node is Interactable or node is HideSpot:
		return
	if not is_inside_tree() or not _boy.get_parent().is_ancestor_of(node):
		return
	var target := node as Interactable
	var callback := _reach.bind(target)
	if not target.interacted.is_connected(callback):
		target.interacted.connect(callback)


func _blocked() -> bool:
	return GameState.flag("reduce_motion") or _boy.is_hidden or _boy.is_seated \
			or _boy.is_input_locked() or _boy.busy() or _boy.archive_ui.is_open


func _reach(actor: Node, target: Interactable) -> void:
	if actor != _boy or visible or _blocked():
		return
	var pickup := target as Pickup
	_picking = pickup != null
	if _picking and pickup.item != null and not pickup.item.document_id.is_empty():
		# The inspection screen opens immediately and pauses the world.
		return
	# Keep the entire gesture in front of nearby surfaces, including latches.
	var ray := _boy.interact_ray
	if ray.get_collider() != target:
		return
	var depth := -_boy.camera.to_local(ray.get_collision_point()).z
	if depth < 0.16:
		return
	if _wrist == null:
		_build()
	scale = Vector3.ONE * minf(1.0, depth / 0.54)
	_age = 0.0
	_pose(0.0)
	visible = true
	set_process(true)


func _process(delta: float) -> void:
	_age += delta
	if _age >= SECONDS or _blocked():
		visible = false
		set_process(false)
		return
	_pose(_age / SECONDS)


func _pose(t: float) -> void:
	# Extend, close the fingers a moment later, then draw the hand back.
	var reach := smoothstep(0.0, 0.38, t) * (1.0 - smoothstep(0.48, 1.0, t))
	var grip := smoothstep(0.31, 0.56, t) * (1.0 - smoothstep(0.73, 1.0, t))
	var arc := sin(PI * reach)
	var flex := 0.28 * (1.0 - reach) + grip * (0.94 if _picking else 0.58)
	var elbow := Vector3(0.245, -0.405, -0.058)
	_wrist.position = Vector3(0.18, -0.39, -0.11).lerp(Vector3(0.072, -0.075, -0.33), reach)
	_wrist.position += Vector3(0.024 * arc, 0.026 * arc, 0.023 * grip)
	_wrist.rotation_degrees = Vector3(-12.0 + 40.0 * reach - 7.0 * grip,
			13.0 + 10.0 * reach, 24.0 - 20.0 * reach + 9.0 * grip)
	_sleeve.position = _wrist.position
	_sleeve.basis = Basis.looking_at(_wrist.position - elbow, Vector3.UP)
	for i in 4:
		var curl := flex * (0.84 + i * 0.07)
		_joints[i * 3].rotation_degrees = Vector3(-4.0 - 40.0 * curl,
				(1.5 - i) * (4.0 - 3.0 * flex), 0.0)
		_joints[i * 3 + 1].rotation_degrees.x = -7.0 - 60.0 * curl
		_joints[i * 3 + 2].rotation_degrees.x = -5.0 - 33.0 * curl
	_joints[12].rotation_degrees = Vector3(-17.0 - 29.0 * flex, 48.0 - 22.0 * flex, 19.0)
	_joints[13].rotation_degrees.y = -24.0 - 42.0 * flex
	_joints[14].rotation_degrees.y = -9.0 - 19.0 * flex


func _build() -> void:
	# Profiles in millimetres. Each ring is (distance towards fingertips,
	# horizontal radius, vertical radius). Folds sit behind the cuff.
	_sleeve = _part(self, _loft([
		Vector3(-365, 61, 58), Vector3(-177, 52, 50), Vector3(-166, 56, 55),
		Vector3(-148, 48, 45), Vector3(-127, 54, 51), Vector3(-113, 48, 45),
		Vector3(-104, 51, 49), Vector3(-87, 43, 41), Vector3(-77, 47, 45),
		Vector3(-62, 39, 38), Vector3(-56, 43, 41), Vector3(-48, 32, 30),
		Vector3(-46, 35, 32), Vector3(-43, 35, 32), Vector3(-41, 33, 30),
		Vector3(-16, 31, 28), Vector3(-14, 33, 30), Vector3(-10, 32, 29),
		Vector3(-10, 25, 22), Vector3(-22, 24, 21)
	], 0.29, true))
	_wrist = _part(self, _loft([
		Vector3(-50, 25, 22), Vector3(-12, 24, 19), Vector3(6, 24, 16),
		Vector3(28, 30, 17), Vector3(51, 35, 15), Vector3(64, 34, 13),
		Vector3(73, 29, 10), Vector3(78, 14, 6), Vector3(79, 0.1, 0.1)
	], 0.60))
	var bone := _loft([
		Vector3(-6, 0.1, 0.1), Vector3(-4, 6, 6), Vector3(1, 8.5, 8.8),
		Vector3(8, 8, 8), Vector3(19, 7.2, 7.5), Vector3(24, 7.6, 8),
		Vector3(28, 6, 6), Vector3(30, 0.1, 0.1)
	], 0.60)
	var tip := _loft([
		Vector3(-5, 0.1, 0.1), Vector3(-2, 7, 7), Vector3(3, 8, 8),
		Vector3(14, 7.4, 6.7), Vector3(20, 6, 5), Vector3(23, 4, 3),
		Vector3(24, 0.1, 0.1)
	], 0.58)
	_digit(Vector3(-24, 0, -66), Vector3(33, 21, 17), 1.0, bone, tip)
	_digit(Vector3(-8, 1, -70), Vector3(36, 24, 18), 1.0, bone, tip)
	_digit(Vector3(8, 0, -68), Vector3(34, 22, 17), 0.95, bone, tip)
	_digit(Vector3(23, -2, -61), Vector3(27, 17, 15), 0.85, bone, tip)
	_digit(Vector3(-20, -4, -26), Vector3(31, 24, 19), 1.23, bone, tip)


func _digit(base: Vector3, lengths: Vector3, width: float, bone: Mesh, tip: Mesh) -> void:
	var parent := _wrist
	for i in 3:
		var joint := Node3D.new()
		parent.add_child(joint)
		joint.position = (base if i == 0 else Vector3.FORWARD * lengths[i - 1]) * 0.001
		var segment := _part(joint, tip if i == 2 else bone)
		var radius := width * (1.0 - i * 0.065)
		segment.scale = Vector3(radius, radius, lengths[i] / 24.0)
		_joints.append(joint)
		parent = joint


func _part(parent: Node3D, shape: Mesh) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = shape
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(part)
	return part


func _loft(rings: Array[Vector3], grey: float, cloth := false) -> ArrayMesh:
	var matte := StandardMaterial3D.new()
	matte.albedo_color = Color(grey, grey, grey)
	matte.roughness = 0.96 if cloth else 0.77
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(matte)
	for i in rings.size():
		var ring := rings[i]
		for j in SIDES:
			var theta := TAU * j / SIDES
			var z := -ring.x
			if cloth and z > 47.0:
				z += 5.0 * sin(theta * 2.0 + i * 0.45)
			surface.add_vertex(Vector3(ring.y * cos(theta), ring.z * sin(theta), z) * 0.001)
	for i in range(1, rings.size()):
		for j in SIDES:
			var a := (i - 1) * SIDES + j
			var b := (i - 1) * SIDES + (j + 1) % SIDES
			surface.add_index(a)
			surface.add_index(b)
			surface.add_index(a + SIDES)
			surface.add_index(b)
			surface.add_index(b + SIDES)
			surface.add_index(a + SIDES)
	surface.generate_normals()
	return surface.commit()
