extends "res://tools/check_study_props.gd"
## Matched camera views for both versions, using the game's own lights,
## normal quality, no extra exposure and an isolated save.
const VIEWS := [
	[
		["edge", Vector3(-1.28, 1.56, -20.4), Vector3(-3.4, 3.54, -32.8), 50],
		["roots", Vector3(-1.5, 0.88, -27.76), Vector3(-3, 0.6, -29.5), 47],
		["bark", Vector3(-3.38, 1.08, -28.58), Vector3(-3, 1.07, -29.5), 48],
		["moon", Vector3(-4.8, 1.48, -17.5), Vector3(1.6, 8.48, -7.95), 56],
		["home", Vector3(2.51, 1.45, -5.7), Vector3(-1.7, 2.16, 5.2), 41],
		["embers", Vector3(-3.2, 1.53, -1.8), Vector3(-10, 1.22, -5.7), 42],
	],
	[
		["ruins", Vector3(-2.2, 1.48, -12.1), Vector3(-8.3, 1.74, -20.4), 38],
		["kiln", Vector3(-5.53, 1.05, -16.38), Vector3(-7.68, 0.72, -17.33), 37],
		["stack", Vector3(-2.36, 1.27, -14.4), Vector3(-8.18, 2.44, -17.30), 49],
		["brick", Vector3(-5.74, 1.26, -32.4), Vector3(-7.69, 0.93, -33.35), 41],
		["bread", Vector3(-6.07, 0.81, -25.33), Vector3(-7.78, 0.61, -25.6), 36],
		["chimney", Vector3(3.6, 1.46, -13.7), Vector3(7.2, 2.3, -18), 49],
		["case", Vector3(3.91, 0.73, -24.94), Vector3(5.29, 0.19, -25.5), 40],
		["wire", Vector3(7.7, 0.67, -44.3), Vector3(9.41, 0.2, -47.49), 44],
		["ashroad", Vector3(0.38, 1.45, -11.2), Vector3(0.02, 1.48, -21.5), 55],
		["canopy", Vector3(0.8, 1.25, -145.9), Vector3(0.3, 6.45, -153), 52],
	],
	[
		["path", Vector3(-0.46, 1.48, -3.86), Vector3(-0.44, 2.69, -16.88), 57],
		["log", Vector3(-1.38, 1.22, -9.25), Vector3(-3.36, 0.48, -11.9), 41],
		["tangle", Vector3(0.34, 1.05, -22.23), Vector3(3.92, 0.85, -24.21), 40],
		["pine", Vector3(4.11, 0.86, -8.07), Vector3(6.4, 0.56, -6), 43],
		["gate", Vector3(-0.75, 1.34, -36.5), Vector3(-0.45, 1.58, -45.5), 46],
		["escape", Vector3(1.4, 1.55, -111.1), Vector3(-1.92, 2.48, -127.6), 48],
		["night", Vector3(-3.4, 1.58, -23.7), Vector3(1.32, 7.88, -16.12), 54],
	],
]


func _run() -> void:
	GameState.settings["scenery"] = true
	GameState.settings["graphics_quality"] = 1
	for index in VIEWS.size():
		var views: Array = VIEWS[index]
		var first: Array = views[0]
		var level := _level(index, first[1], first[2], first[3])
		for view: Array in views:
			if view[0] == "wire":
				await _approach_wire(level, view[1])
			await _take(level, view[0], view[1], view[2], view[3])
		if not OS.get_cmdline_user_args().has("--baseline"):
			await _inspect(level, index)
		level.queue_free()
		await _frames(2)
	await get_tree().create_timer(0.45, true, false, true).timeout
	print("NIGHT failures ", failures)
	get_tree().quit(1 if failures else 0)


func _approach_wire(level: LevelBase, eye: Vector3) -> void:
	var mine := level.get_node("Layout/Minefield/Wire1") as TripwireMine
	level.player.global_position = Vector3(eye.x, 0.04, eye.z)
	level.player.is_crouching = false
	await _frames(3)
	_check(not mine.wire.visible and not mine.is_tripped, "standing keeps the live wire hidden")
	level.player.is_crouching = true
	await _frames(3)
	_check(mine.wire.is_visible_in_tree() and not mine.is_tripped, "wire visible when crouched nearby")


func _inspect(level: LevelBase, index: int) -> void:
	var world := level.get_node("Environment") as WorldEnvironment
	var env := world.environment
	var moon := level.get_node("Moon") as DirectionalLight3D
	var field := level.get_node("FieldScenery") as Node3D
	var layout := level.get_node("Forest" if index == 0 else "Layout")
	var count := field.get_child_count()
	var energy := moon.light_energy
	var trees: Array[CSGCylinder3D] = []
	for child in layout.get_children():
		if child is CSGCylinder3D and child.height >= 9 and child.use_collision:
			trees.append(child)
	_check(trees.size() == [8, 170, 124][index], "trunk count and collision")
	var rooted := 0
	for stand: MultiMeshInstance3D in field.get_node("Woodland").get_children():
		rooted += stand.multimesh.instance_count
	_check(rooted == trees.size(), "one root system per trunk")
	if index == 2:
		_check(field.get_node("Windfall").get_child_count() == 3, "three forest obstacles dressed")
	if index == 0:
		var present := level.get_node("BurnedHouse/Smoke") as Node3D
		var house := field.get_node("BurnedHomestead") as Node3D
		present.hide()
		_check(not house.is_visible_in_tree(), "fire damage is hidden in the memory")
		present.show()
		_check(house.is_visible_in_tree(), "fire damage returns after the memory")
	if index == 1:
		var sites := field.find_children("Scorched*", "MeshInstance3D", false, false)
		_check(sites.size() == 8, "eight sites, one mesh per foundation")
		for mesh: MeshInstance3D in sites:
			_check(mesh.mesh.get_surface_count() == 1 and
					mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
					"ruin stays out of the shadow atlas")
	var beyond := 0
	for stand: MultiMeshInstance3D in field.get_node("Treeline").get_children():
		beyond += stand.multimesh.instance_count
	_check(beyond > 240, "distant forest beyond the playable area")
	print("TREES ", index, ": ", rooted, " rooted and ", beyond, " distant")
	_check(field.find_children("*", "Light3D", true, false).is_empty() and
			field.find_children("*", "CollisionObject3D", true, false).is_empty(), "visual meshes only")
	_check(env.sky != null and env.background_mode == Environment.BG_SKY, "night sky")
	if env.sky != null:
		var material := env.sky.sky_material as ShaderMaterial
		var disc: Vector3 = material.get_shader_parameter("moon_dir")
		_check(disc.is_equal_approx(moon.global_basis.z.normalized()), "moon follows shadow direction")
	for active in [false, true]:
		GameState.set_setting("scenery", active)
		await _frames(2)
		_check((env.sky != null) == active and field.visible == active, "mist and forest toggle")
		_check(field.get_child_count() == count and moon.light_energy == energy, "no duplicate geometry or new light")
		var changed := 0
		for tree in trees:
			if tree.material_override != null:
				changed += 1
		_check(changed == (trees.size() if active else 0), "reversible bark on every tree")
		if index == 2:
			for child in layout.get_children():
				if child is CSGBox3D and child.has_meta(&"trail"):
					_check((child.material_override != null) == active, "trail follows the detail setting")
				if child is CSGBox3D and child.has_meta(&"windfall") and child.size.x < 3.0:
					var hidden: bool = child.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
					_check(hidden == active and child.use_collision, "bush keeps collider and shadow")
	var density := env.fog_density
	GameState.set_setting("reduce_motion", true)
	for quality in [2, 0, 1]:
		GameState.set_setting("graphics_quality", quality)
		await _frames(3)
		_check(not field.is_processing() and not env.volumetric_fog_temporal_reprojection_enabled,
				"reduced motion is respected")
	GameState.set_setting("reduce_motion", false)
	_check(is_equal_approx(density, env.fog_density), "stable fog after switching presets")
