extends "res://tools/check_study_props.gd"
## Reuse the same camera transforms in both revisions. Only --baseline skips
## assertions about the new surfaces. --stills writes one frame per view.


func _run() -> void:
	GameState.settings["scenery"] = true
	if not OS.get_cmdline_user_args().has("--baseline") and Studies.enabled():
		_models()
	var home := _level(0, Vector3(5.33, 1.13, 3.0), Vector3(6, 0.24, -1.7), 52)
	_surfaces(home, 1, 5)
	await _take(home, "lane", Vector3(5.33, 1.13, 3.0), Vector3(6, 0.24, -1.7), 52)
	await _take(home, "cart", Vector3(9.26, 1.41, 3.91), Vector3(11.47, 0.635, 0.52), 33)
	await _take(home, "well", Vector3(-5.96, 1.515, -0.544), Vector3(-4.81, 1.16, 4.12), 41)
	await _take(home, "fence", Vector3(-7.324, 1.103, 1.037), Vector3(-8.74, 0.615, 3.92), 36)
	home.queue_free()
	await _frames(2)

	var road := _level(1, Vector3(1.24, 1.46, -16.61), Vector3(5.33, 1.1, -18), 44)
	_surfaces(road, 2, 4)
	await _take(road, "ruin", Vector3(1.24, 1.46, -16.61), Vector3(5.33, 1.1, -18), 44)
	await _take(road, "ash", Vector3(4.09, 1.28, -15.21), Vector3(5.74, 0.31, -16.67), 39)
	await _take(road, "road", Vector3(0.72, 1.2, -19), Vector3(0.02, 0.54, -25), 53)
	await _take(road, "cross", Vector3(-3.85, 1.53, -127.18), Vector3(0.13, 0.19, -129.37), 49)
	road.queue_free()
	await _frames(2)

	var street := _level(2, Vector3(0.53, 1.21, -56), Vector3(-0.14, 0.42, -61), 52)
	_surfaces(street, 1, 5)
	await _take(street, "street", Vector3(0.53, 1.21, -56), Vector3(-0.14, 0.42, -61), 52)
	street.queue_free()
	await _frames(2)
	await get_tree().create_timer(0.45, true, false, true).timeout
	print("LANDSCAPE failures ", failures)
	get_tree().quit(1 if failures else 0)


func _models() -> void:
	var yard := preload("res://src/rendering/yard.gd")
	var items: Array = Studies.SIZES.keys() + yard.SIZES.keys() + ["kettle"]
	_check(items.size() == 21, "complete prop inventory")
	for key: String in items:
		var path := Studies.DIR + key + ".glb"
		var packed := ResourceLoader.load(path, "PackedScene") as PackedScene
		_check(packed != null and packed.can_instantiate(), "imported " + key)


func _surfaces(level: LevelBase, count: int, patches: int) -> void:
	if OS.get_cmdline_user_args().has("--baseline"):
		return
	var field := level.get_node("FieldScenery") as Node3D
	var lanes: Array = field.get("_lanes")
	_check(lanes.size() == count, "all road boxes marked")
	var verge := field.get_node_or_null("Verge")
	_check(verge != null and verge.get_child_count() == patches, "verge sections")
	var pads: Array = field.get("_pads")
	if count == 2:
		_check(pads.size() == 8 and field.find_children("Debris*", "MeshInstance3D", false,
				false).size() == 6, "eight foundations, two memory scenes left clear")
	elif level.has_node("Yard/Well"):
		_check(field.has_node("WellStones"), "well has a stone apron")
	_check(field.find_children("*", "CollisionObject3D", true, false).is_empty() and
			field.find_children("*", "Light3D", true, false).is_empty(), "visual detail only")
	var original_count := field.get_child_count()
	var shared := field.get("_track") as ShaderMaterial
	_check(shared != null and shared.shader != null, "road shader loaded")
	for state in [false, true]:
		GameState.settings["scenery"] = state
		field.call("_apply_settings")
		_check(field.visible == state and field.get_child_count() == original_count,
				"toggle without replanting")
		for lane: CSGBox3D in lanes:
			_check(lane.material_override == (shared if state else null) and
					lane.material is StandardMaterial3D, "road restores its original material")
		for pad: CSGBox3D in pads:
			_check((pad.material_override is ShaderMaterial) == state and
					pad.material is StandardMaterial3D, "ash restores its original material")
