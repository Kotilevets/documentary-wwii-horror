extends "res://tools/check_kettle_view.gd"
## Capture the real scene lighting. Run a second time with --stock-props
## to check the original art, including lamp support and stove collision.

const Studies := preload("res://src/rendering/study_props.gd")
var stock := false


func _run() -> void:
	stock = OS.get_cmdline_user_args().has("--stock-props")
	GameState.settings["scenery"] = true
	await _home()
	await _camp()
	await _garrison()
	await get_tree().create_timer(0.45, true, false, true).timeout
	print("STUDY PROPS failures ", failures)
	get_tree().quit(1 if failures else 0)


func _verify(level: LevelBase, where: String, key: String, base: float) -> void:
	var holder := level.get_node(where)
	var part := holder.get_node_or_null(key.capitalize()) as MeshInstance3D
	if stock:
		_check(part == null, key + " absent in stock mode")
		return
	_check(part != null and part.is_visible_in_tree(), key + " in " + where)
	if part == null:
		return
	var bbox := part.global_transform * part.get_aabb()
	print(key, " ", bbox, " triangles ", part.mesh.get_faces().size() / 3)
	_check(absf(bbox.position.y - base) < 0.002, key + " sits on its support")
	_check(part.mesh.get_surface_count() == 1 and part.mesh.get_faces().size() <= 4096 * 3
			and part.mesh.get_faces().size() > 0 and part.get_child_count() == 0,
			key + " is one bounded visual mesh")
	var colors: PackedColorArray = part.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var glow := false
	for c in colors:
		if c.r != c.g or c.g != c.b:
			_check(false, key + " must remain monochrome")
			return
		glow = glow or c.a < 0.5
	_check(glow == (key == "lantern"), key + " correct glow mask")


func _take(level: LevelBase, key: String, eye: Vector3, aim: Vector3, fov: float) -> void:
	var camera := level.player.camera
	camera.global_position = eye
	camera.look_at(aim)
	camera.fov = fov
	camera.make_current()
	await _frames(6)
	_still(key)


func _home() -> void:
	var level := _level(0, Vector3(-0.4, 1.44, 6.7), Vector3(-1.4, 1.2, 7.2), 34)
	_verify(level, "FieldScenery", "lantern", 1.2 - Studies.LANTERN_CENTRE)
	_verify(level, "FieldScenery", "bowl", 1.6)
	_verify(level, "FieldScenery", "bottle", 1.6)
	var light := level.get_node("IzbaA/Lamp") as OmniLight3D
	var lamp := level.get_node_or_null("FieldScenery/Lantern") as Node3D
	if lamp != null:
		_check(light.global_position.distance_to(lamp.global_position + Vector3.UP * Studies.LANTERN_CENTRE)
				< 0.001, "globe surrounds the existing light")
	await _take(level, "lantern", Vector3(-0.711, 1.334, 6.345), Vector3(-1.4, 1.16, 7.2), 35)
	await _take(level, "bottle", Vector3(-0.52, 1.849, 4.65), Vector3(-0.151, 1.723, 3.86), 26)
	await _take(level, "bowl", Vector3(-0.133, 1.915, 4.405), Vector3(-0.312, 1.646, 3.863), 23)
	level.queue_free()
	await _frames(2)


func _camp() -> void:
	var level := _level(1, Vector3(-4.7, 1.28, -110.69), Vector3(-5.71, 0.72, -110.63), 36)
	_verify(level, "FieldScenery", "mug", 0.656)
	var memory := level.get_node("KettleMemory")
	memory.set_physics_process(false)
	await _take(level, "mug", Vector3(-5.216, 0.955, -110.393), Vector3(-5.702, 0.71, -110.704), 28)
	level.set("saw_toy", true)
	level.player.global_position = Vector3(6.76, 0.04, -25.91)
	await _take(level, "hearth", Vector3(6.76, 1.39, -25.91), Vector3(7.87, 1.43, -25.47), 42)
	memory.set_physics_process(true)
	await get_tree().create_timer(1.34).timeout
	_check(memory.has_node("Steam"), "steam from the remembered kettle")
	_still("kettle")
	level.queue_free()
	await _frames(2)


func _garrison() -> void:
	var level := _level(2, Vector3(-0.74, 1.03, 9.91), Vector3(-1.702, 0.635, 10.321), 30)
	_verify(level, "FieldScenery", "messkit", 0.5575)
	_verify(level, "FieldScenery", "can", 0.0)
	_verify(level, "Layout/Office", "stove", 0.0)
	_verify(level, "Layout/Office", "phone", 0.785)
	var office := level.get_node("Layout/Office") as Node3D
	var collider := false
	for part in office.get_children():
		if part is CSGBox3D and part.position.is_equal_approx(Vector3(1.3, 0.3, 1.5)):
			collider = part.use_collision and part.visible == stock
	_check(collider, "original collision remains, only one stove is visible")
	# CSG builds its collision after the layout has entered the tree.
	await _frames(5)
	await get_tree().physics_frame
	var floor_ray := PhysicsRayQueryParameters3D.create(office.to_global(Vector3(1.3, 1.4, 1.5)),
			office.to_global(Vector3(1.3, 0.1, 1.5)))
	var hit := office.get_world_3d().direct_space_state.intersect_ray(floor_ray)
	print("Stove collision ", hit.get("position", "missing"))
	_check(not hit.is_empty() and absf(hit.position.y - 0.6) < 0.002, "stove stops a ray at 60 cm")
	var iron := office.get_node_or_null("Stove") as MeshInstance3D
	if iron != null:
		var enamel := office.get_node("Kettle/Enamel") as MeshInstance3D
		var point := iron.transform * Vector3(0, 0, -0.18)
		var gap := INF
		var low := INF
		for v in enamel.mesh.get_faces():
			var p := office.to_local(enamel.to_global(v))
			gap = minf(gap, Vector2(p.x - point.x, p.z - point.z).length() - 0.055)
			low = minf(low, p.y)
		_check(gap > 0.004 and absf(low - 0.6) < 0.002, "kettle sits level and clears collar")
	await _take(level, "messkit", Vector3(-1.086, 0.903, 10.26), Vector3(-1.709, 0.618, 10.31), 27)
	await _take(level, "can", Vector3(-1.228, 0.693, 7.72), Vector3(-1.90, 0.20, 6.86), 33)
	await _take(level, "phone", Vector3(80.036, 1.19, -59.938), Vector3(80.526, 0.884, -60.246), 28)
	await _take(level, "stove", Vector3(79.931, 1.015, -59.02), Vector3(81.3, 0.435, -58.50), 43)
	level.queue_free()
	await _frames(2)
