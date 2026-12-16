extends Node3D
## Cosmetic rig in camera space. Only listens to accepted actions. It never
## changes the viewpoint, interaction ray, inventory, clocks or gameplay.
## All meshes are made on demand. No processing between gestures.

enum Action { PICKUP, OPEN_LATCH, CLOSE_LATCH, EAT, BIND }

const SECONDS := 0.62
const SIDES := 24

var _boy: Player
var _wrist: Node3D
var _sleeve: MeshInstance3D
var _joints: Array[Node3D] = []
var _mirror: Node3D
var _left_wrist: Node3D
var _left_sleeve: Node3D
var _gauze: MeshInstance3D
var _props := {}
var _carried: Node3D
var _age := 0.0
var _action := Action.PICKUP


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
	boy.binding_started.connect(_bind_arm)
	if boy.hunger != null:
		boy.hunger.ate.connect(_eat)
	boy.archive_ui.opened.connect(_stop)
	GameState.settings_changed.connect(_refresh)


func _watch(node: Node) -> void:
	if not node is Interactable or node is HideSpot:
		return
	if not is_inside_tree() or not _boy.get_parent().is_ancestor_of(node):
		return
	var target := node as Interactable
	if not target is Pickup and target.visual_id != "door_latch":
		return
	var callback := _reach.bind(target)
	if not target.interacted.is_connected(callback):
		target.interacted.connect(callback)


func _refresh() -> void:
	if visible and GameState.flag("reduce_motion"):
		_stop()


func _blocked(action: Action) -> bool:
	if GameState.flag("reduce_motion") or _boy.is_hidden or _boy.is_seated or _boy.seized \
			or _boy.crawling or _boy.archive_ui.is_open:
		return true
	if action == Action.BIND:
		return _boy.satchel.is_open or _boy.wound == null or not _boy.wound.is_binding()
	return _boy.busy() or (_boy.satchel.is_open and action != Action.EAT)


func _reach(actor: Node, target: Interactable) -> void:
	if actor != _boy or visible:
		return
	var pickup := target as Pickup
	var action := Action.PICKUP
	var item_id := ""
	if pickup != null:
		# Documents go straight to the reader. Never hold up the archive.
		if pickup.item == null or not pickup.item.document_id.is_empty():
			return
		item_id = pickup.item.id
	else:
		var door := target.get_parent() as IzbaDoor
		if door == null or door.latch != target:
			return
		# The door's listener runs first and has already toggled is_open.
		action = Action.OPEN_LATCH if door.is_open else Action.CLOSE_LATCH
	var ray := _boy.interact_ray
	if ray.get_collider() == target:
		_begin(action, -_boy.camera.to_local(ray.get_collision_point()).z, item_id)


func _eat() -> void:
	if _boy.satchel.is_open and not _blocked(Action.EAT):
		_begin(Action.EAT, 0.36, "bread")


func _bind_arm() -> void:
	_begin(Action.BIND, 0.46)


func _begin(action: Action, depth: float, item_id := "") -> void:
	if _blocked(action) or depth < 0.16:
		return
	_stop()
	if _wrist == null:
		_build()
	_action = action
	_age = 0.0
	scale = Vector3.ONE * minf(1.0, depth / 0.54)
	if action == Action.BIND:
		if _mirror == null:
			_build_left()
		_mirror.show()
	elif item_id in ["bread", "bandage"]:
		_carried = _prop(item_id)
		if _carried != null:
			var width := 0.076 if item_id == "bandage" else 0.114
			if action == Action.EAT:
				width = 0.052
			_carried.scale = Vector3.ONE * width
			_carried.position = Vector3(-0.005, -0.035, -0.073)
	_pose(0.0)
	show()
	set_process(true)


func _stop() -> void:
	hide()
	set_process(false)
	if _mirror != null:
		_mirror.hide()
	if _carried != null:
		_carried.hide()
		_carried = null


func _process(delta: float) -> void:
	if _blocked(_action):
		_stop()
		return
	if _action == Action.BIND:
		# A pause or an interrupted binding cannot desynchronise the hands.
		_pose(clampf(1.0 - _boy.wound.binding / Wound.BIND_TIME, 0.0, 1.0))
		return
	_age += delta
	if _age >= SECONDS:
		_stop()
		return
	_pose(_age / SECONDS)


func _pose(t: float) -> void:
	# Leave the horizon clear under the narrow panic FOV as well.
	var fit := minf(1.0, tan(deg_to_rad(_boy.camera.fov) * 0.5) / tan(deg_to_rad(30.0)))
	if _action == Action.BIND:
		_wrap(t, fit)
		return
	var reach := smoothstep(0.0, 0.38, t) * (1.0 - smoothstep(0.48, 1.0, t))
	var grip := smoothstep(0.31, 0.56, t) * (1.0 - smoothstep(0.73, 1.0, t))
	var arc := sin(PI * reach)
	var flex := 0.28 * (1.0 - reach) + grip * 0.80
	var end := Vector3(0.072, -0.075 * fit, -0.33)
	var turn := 0.0
	if _action == Action.OPEN_LATCH or _action == Action.CLOSE_LATCH:
		# Index finger catches, wrist rotates, then opens before retreating.
		var sign_turn := 1.0 if _action == Action.OPEN_LATCH else -1.0
		turn = sign_turn * grip
		end += Vector3(0.036 * turn, 0.025 * grip, -0.016 * turn)
		flex = 0.24 * (1.0 - reach) + 0.54 * grip
	elif _action == Action.EAT:
		# A small piece, carried up from the bag to just below the mouth.
		end = Vector3(0.048, -0.109 * fit, -0.156)
		flex = 0.73
	_wrist.position = Vector3(0.18, -0.39, -0.11).lerp(end, reach)
	_wrist.position += Vector3(0.024 * arc, 0.026 * arc, 0.023 * grip)
	_wrist.rotation_degrees = Vector3(-12.0 + 40.0 * reach - 7.0 * grip,
			13.0 + 10.0 * reach, 24.0 - 20.0 * reach + 9.0 * grip + 33.0 * turn)
	if _action == Action.EAT:
		_wrist.rotation_degrees += Vector3(37.0, 0.0, -31.0) * reach
	_arm(_sleeve, _wrist, Vector3(0.245, -0.405, -0.058))
	_curl(flex)
	if _carried != null:
		_carried.visible = t < 0.42 if _action == Action.EAT else t >= 0.32


func _arm(cloth: Node3D, wrist: Node3D, elbow: Vector3) -> void:
	cloth.position = wrist.position
	cloth.basis = Basis.looking_at(wrist.position - elbow, Vector3.UP)


func _wrap(t: float, fit: float) -> void:
	# Left forearm across the lower view. The right hand draws the cloth
	# taut twice and tucks in the end before both arms are lowered.
	var lift := smoothstep(0.0, 0.22, t) * (1.0 - smoothstep(0.83, 1.0, t))
	var wind := smoothstep(0.21, 0.76, t)
	var tuck := smoothstep(0.72, 0.84, t) * (1.0 - smoothstep(0.84, 0.92, t))
	var pull := sin(TAU * 2.0 * wind)
	var roll := 0.5 - 0.5 * cos(TAU * 2.0 * wind)
	var high := -0.119 * fit
	_left_wrist.position = Vector3(0.19, -0.43, -0.13).lerp(
			Vector3(0.031, high + 0.007 * pull, -0.341), lift)
	_left_wrist.rotation_degrees = Vector3(14.0, 61.0, 24.0 + 17.0 * pull)
	_arm(_left_sleeve, _left_wrist, Vector3(0.368, -0.31, -0.177))
	_gauze.visible = wind > 0.0
	_gauze.scale.z = 0.08 + 0.92 * wind
	_gauze.position.z = 0.013 * (1.0 - _gauze.scale.z)
	var press := smoothstep(0.08, 0.26, t) * (1.0 - smoothstep(0.80, 0.96, t))
	var target := Vector3(0.050 + 0.025 * pull - 0.012 * tuck,
			high + 0.041 - 0.044 * roll, -0.255 + 0.026 * roll - 0.012 * tuck)
	_wrist.position = Vector3(0.24, -0.42, -0.115).lerp(target, press)
	_wrist.rotation_degrees = Vector3(-12.0 + 18.0 * roll, 56.0 + 7.0 * pull, 12.0 + 30.0 * roll)
	_arm(_sleeve, _wrist, Vector3(0.39, -0.32, -0.071))
	_curl(0.34 + 0.23 * roll + 0.21 * tuck)


func _curl(flex: float) -> void:
	for i in 4:
		var curl := flex * (0.84 + i * 0.07)
		_joints[i * 3].rotation_degrees = Vector3(-4.0 - 40.0 * curl,
				(1.5 - i) * (4.0 - 3.0 * flex), 0.0)
		_joints[i * 3 + 1].rotation_degrees.x = -7.0 - 60.0 * curl
		_joints[i * 3 + 2].rotation_degrees.x = -5.0 - 33.0 * curl
	_joints[12].rotation_degrees = Vector3(-17.0 - 29.0 * flex, 48.0 - 22.0 * flex, 19.0)
	_joints[13].rotation_degrees.y = -24.0 - 42.0 * flex
	_joints[14].rotation_degrees.y = -9.0 - 19.0 * flex


func _build_left() -> void:
	# Mirror the neutral pose once, sharing geometry. Only copy finger
	# branches, never the objects already held in the right hand.
	_mirror = Node3D.new()
	_mirror.name = "LeftArm"
	_mirror.basis = Basis.from_scale(Vector3(-1, 1, 1))
	add_child(_mirror)
	_left_wrist = _part(_mirror, (_wrist as MeshInstance3D).mesh)
	_left_sleeve = _part(_mirror, _sleeve.mesh)
	_curl(0.28)
	for i in 5:
		_left_wrist.add_child(_joints[i * 3].duplicate(0))
	_gauze = _part(_left_sleeve, _loft([
		Vector3(-58, 34, 30), Vector3(-58, 45, 43), Vector3(-55, 45, 43),
		Vector3(-48, 40, 37), Vector3(-48, 42, 39), Vector3(-44, 41, 38),
		Vector3(-35, 38, 35), Vector3(-35, 40, 37), Vector3(-31, 39, 36),
		Vector3(-23, 37, 34), Vector3(-23, 39, 36), Vector3(-18, 38, 35),
		Vector3(-13, 36, 34), Vector3(-13, 30, 26)
	], 0.78, false, "linen"))


## Reuse the authored mesh of the object, without its game node or any
## collision. Fit imported meshes in hand space, regardless of source units.
func _prop(id: String) -> Node3D:
	if _props.has(id):
		return _props[id] as Node3D
	var model := PropVisual.create(id, 1)
	if model == null:
		return null
	var hold := Node3D.new()
	hold.name = "Held_" + id
	_wrist.add_child(hold)
	hold.add_child(model)
	var nodes: Array[Node] = [model]
	nodes.append_array(model.find_children("*", "MeshInstance3D", true, false))
	var box := AABB()
	var inverse := hold.global_transform.affine_inverse()
	for node in nodes:
		var part := node as MeshInstance3D
		if part == null:
			continue
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		var b := (inverse * part.global_transform) * part.get_aabb()
		box = b if box.size == Vector3.ZERO else box.merge(b)
	if box.get_longest_axis_size() < 0.0001:
		hold.queue_free()
		return null
	model.position -= box.get_center()
	var ratio := 1.0 / box.get_longest_axis_size()
	model.scale *= ratio
	model.position *= ratio
	if id == "bandage":
		hold.rotation_degrees.z = 90.0
	_props[id] = hold
	return hold


func _build() -> void:
	# Profiles in millimetres. Each ring is (distance towards fingertips,
	# horizontal radius, vertical radius). Folds sit behind the cuff.
	_sleeve = _part(self, _loft([
		Vector3(-365, 61, 58), Vector3(-177, 52, 50), Vector3(-166, 56, 55),
		Vector3(-148, 48, 45), Vector3(-127, 54, 51), Vector3(-113, 48, 45),
		Vector3(-104, 51, 49), Vector3(-87, 43, 41), Vector3(-77, 47, 45),
		Vector3(-62, 39, 38), Vector3(-56, 43, 41), Vector3(-48, 32, 30),
		Vector3(-46, 35, 32), Vector3(-43, 35, 32), Vector3(-41, 33, 30),
		Vector3(-21, 31, 28), Vector3(-19, 32, 29), Vector3(-17, 32, 29),
		Vector3(-16, 31, 28), Vector3(-14, 33, 30), Vector3(-10, 32, 29),
		Vector3(-10, 25, 22), Vector3(-22, 24, 21)
	], 0.29, true))
	_wrist = _part(self, _loft([
		Vector3(-50, 25, 22), Vector3(-12, 24, 19), Vector3(6, 24, 16),
		Vector3(28, 30, 17), Vector3(51, 35, 15), Vector3(64, 34, 13),
		Vector3(73, 29, 10), Vector3(78, 14, 6), Vector3(79, 0.1, 0.1)
	], 0.60, false, "palm"))
	var bone := _loft([
		Vector3(-6, 0.1, 0.1), Vector3(-4, 6, 6), Vector3(1, 8.5, 8.8),
		Vector3(8, 8, 8), Vector3(19, 7.2, 7.5), Vector3(21, 7.0, 7.2),
		Vector3(22, 7.2, 7.4), Vector3(24, 7.6, 8),
		Vector3(28, 6, 6), Vector3(30, 0.1, 0.1)
	], 0.60, false, "joint")
	var tip := _loft([
		Vector3(-5, 0.1, 0.1), Vector3(-2, 7, 7), Vector3(3, 8, 8),
		Vector3(7, 7.7, 7.4), Vector3(8, 7.6, 7.4), Vector3(14, 7.4, 6.7),
		Vector3(19, 6.6, 5.3), Vector3(20, 6, 5), Vector3(23, 4, 3),
		Vector3(24, 0.1, 0.1)
	], 0.58, false, "tip")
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


func _loft(rings: Array[Vector3], grey: float, cloth := false, detail := "") -> ArrayMesh:
	var matte := StandardMaterial3D.new()
	matte.albedo_color = Color(grey, grey, grey)
	matte.vertex_color_use_as_albedo = true
	matte.roughness = 0.96 if cloth else 0.77
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(matte)
	for i in rings.size():
		var ring := rings[i]
		for j in SIDES:
			var theta := TAU * j / SIDES
			var z := -ring.x
			var x := ring.y * cos(theta)
			var y := ring.z * sin(theta)
			var value := 0.88
			if cloth:
				# Sloping folds, seam at the back and two rows of cuff stitches.
				var fold := sin(theta * 2.0 + i * 0.45)
				if z > 47.0:
					z += 5.0 * fold
				value = 0.76 + 0.16 * fold
				if j == 7 or ((i == 13 or i == 16) and j % 2 == 0):
					value = 1.0
			elif detail == "palm":
				# The pad at the thumb and four knuckles break up the oval.
				if i in [3, 4] and x < 0:
					x *= 1.12
					y -= 0.10 * absf(x)
				if i == 5 and y > 0.0:
					y += 1.4 * cos((x + 8.0) * PI / 8.0)
			elif detail == "joint" and i == 5:
				value = 0.68
			elif detail == "tip" and y > 0.0 and absf(x) <= 5.0 and i in [4, 5, 6]:
				# The nail is the slightly raised, flatter part of the tip.
				y = 0.96 * ring.z + 0.45
				value = 1.0 if i < 6 else 0.76
			elif detail == "linen":
				z += sin(theta + float(i) * 0.4) * 2.4
				value = 0.71 if i % 3 == 0 else 0.97
			surface.set_color(Color(value, value, value))
			surface.add_vertex(Vector3(x, y, z) * 0.001)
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
