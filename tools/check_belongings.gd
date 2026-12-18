extends "res://tools/check_study_props.gd"
## Fixed pairs of stills for three places. The same test can be copied to
## the previous source tree and run with --baseline to photograph it.

var previous := false


func _run() -> void:
	previous = OS.get_cmdline_user_args().has("--baseline")
	stock = previous or OS.get_cmdline_user_args().has("--stock-props")
	GameState.settings["scenery"] = true
	await _sill()
	await _luggage()
	await _passes()
	await get_tree().create_timer(0.45, true, false, true).timeout
	print("BELONGINGS failures ", failures)
	get_tree().quit(1 if failures else 0)


func _pair(level: LevelBase, keys: Array, height: float, support: Rect2, target: Vector3, eye: Vector3) -> void:
	var field := level.get_node("FieldScenery") as Node3D
	var boxes: Array[AABB] = []
	for key in keys:
		_verify(level, "FieldScenery", key, height)
		var item := field.get_node_or_null(str(key).capitalize()) as MeshInstance3D
		if item == null:
			continue
		var bounds := item.global_transform * item.get_aabb()
		var floor_box := Rect2(bounds.position.x, bounds.position.z, bounds.size.x, bounds.size.z)
		_check(support.encloses(floor_box), key + " inside supporting surface")
		_check(not bounds.has_point(target) and bounds.intersects_segment(eye, target) == null,
				key + " leaves sight line clear")
		for other in boxes:
			_check(not bounds.intersects(other), key + " separate from neighbouring object")
		boxes.append(bounds)
	var count := field.get_child_count()
	_check(field.find_children("*", "CollisionObject3D", true, false).is_empty()
			and field.find_children("*", "Light3D", true, false).is_empty(),
			"no additional cover, collision or lights")
	GameState.settings["scenery"] = false
	field.call("_apply_settings")
	_check(not field.is_visible_in_tree(), "all details can be hidden")
	GameState.settings["scenery"] = true
	field.call("_apply_settings")
	_check(field.is_visible_in_tree() and count == field.get_child_count(), "the same set returns once")


func _sill() -> void:
	var level := _level(0, Vector3(-1.32, 1.48, 4.65), Vector3(-1.5, 1.25, 3.81), 38)
	_pair(level, ["iron", "spool"], 1.2, Rect2(-1.9, 3.639, 0.8, 0.297),
			Vector3(-1.5, 1.49, 3.21), Vector3(-1.53, 1.44, 5.32))
	await _take(level, "iron", Vector3(-1.32, 1.472, 4.298), Vector3(-1.586, 1.244, 3.815), 25)
	await _take(level, "spool", Vector3(-1.216, 1.355, 4.087), Vector3(-1.341, 1.224, 3.833), 29)
	level.queue_free()
	await _frames(2)


func _luggage() -> void:
	var level := _level(1, Vector3(4.42, 0.87, -25.19), Vector3(5.3, 0.14, -25.59), 42)
	level.get_node("KettleMemory").set_physics_process(false)
	_pair(level, ["case", "shoe"], 0.04, Rect2(4.75, -28.25, 5.5, 4.5),
			Vector3(7.9, 1.26, -25.5), Vector3(3.0, 1.43, -25.5))
	await _take(level, "case", Vector3(4.38, 0.855, -25.08), Vector3(5.31, 0.12, -25.521), 30)
	await _take(level, "shoe", Vector3(4.776, 0.307, -24.853), Vector3(5.128, 0.108, -25.149), 28)
	level.queue_free()
	await _frames(2)


func _passes() -> void:
	var level := _level(2, Vector3(0.76, 1.24, 10.1), Vector3(1.16, 0.89, 9.18), 35)
	_pair(level, ["glasses", "flask"], 0.78, Rect2(0.7, 9.0, 1.4, 0.8),
			level.get_node("Bundle").global_position, Vector3(0.57, 1.43, 9.78))
	for key in ["Glasses", "Flask"]:
		var item := level.get_node_or_null("FieldScenery/" + key) as MeshInstance3D
		if item == null:
			continue
		var box := item.global_transform * item.get_aabb()
		if key == "Glasses":
			var uv: PackedVector2Array = item.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
			_check(uv.has(Vector2.RIGHT) and uv.has(Vector2.ZERO), "only optical glass reflects the room")
		var sample := level.get_node("Sample") as MeshInstance3D
		_check(not box.intersects(sample.global_transform * sample.get_aabb()),
				key + " clear of the reference pass")
		var shape := level.get_node("Bundle/Shape") as CollisionShape3D
		_check(not box.intersects(shape.global_transform * shape.shape.get_debug_mesh().get_aabb()),
				key + " clear of the pass pickup")
	await _take(level, "glasses", Vector3(0.758, 1.069, 9.49), Vector3(0.961, 0.814, 9.22), 29)
	await _take(level, "flask", Vector3(0.902, 1.151, 9.753), Vector3(1.218, 0.891, 9.121), 31)
	await _take(level, "papers", Vector3(0.64, 1.374, 10.1), Vector3(1.368, 0.84, 9.358), 40)
	level.queue_free()
	await _frames(2)
