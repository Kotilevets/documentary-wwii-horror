extends Node
## Fixed camera comparisons, independent of the mesh source. Run with
## --write-movie <directory>/frame.avi res://tools/check_kettle_view.tscn -- --stills

const Hamlet := preload("res://src/rendering/hamlet.gd")
const Study := preload("res://src/rendering/kettle_study.gd")
var failures := 0


func _ready() -> void:
	GameState.save_path = "user://kettle-view-check.json"
	GameState.reset()
	GameState.settings["act1_hints"] = false
	GameState.apply_settings()
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
	print("PASS " if ok else "FAIL ", label)


func _frames(count: int) -> void:
	for i in count:
		await RenderingServer.frame_post_draw


func _still(stem: String) -> void:
	var movie := Engine.get_write_movie_path()
	if movie.is_empty() or not OS.get_cmdline_user_args().has("--stills"):
		return
	var frame := get_viewport().get_texture().get_image()
	_check(frame.save_png(movie.get_base_dir().path_join(stem + ".png")) == OK, "saved " + stem)


func _run() -> void:
	await _profile()
	await _road()
	await _office()
	await get_tree().create_timer(0.45, true, false, true).timeout
	print("KETTLE VIEWS failures ", failures)
	get_tree().quit(1 if failures else 0)


## Render the exact batch builder used by both levels, with a neutral floor
## and a grazing key light. Keep the camera fixed even if the bounds change.
func _profile() -> void:
	var studio := Node3D.new()
	add_child(studio)
	var model := Hamlet.new()
	model._place(studio, "KettleProfile", Vector3.ZERO, 12.0, model._kettle.bind(Vector3.ZERO))
	var pot := studio.get_node("KettleProfile") as MeshInstance3D
	pot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var bounds := pot.get_aabb()
	_check(bounds.has_volume() and absf(bounds.position.y) < 0.015, "kettle stands on its base")
	print("Kettle bounds ", bounds, "   triangles ", pot.mesh.get_faces().size() / 3)
	var count := pot.mesh.get_faces().size() / 3
	_check(count > 556 and count <= Study.LIMIT if Study.wanted() else count == 556,
			"the selected version is actually visible and fits the triangle budget")
	if Study.wanted():
		var lip := Vector3(0, 0.274, -0.34)
		var axis := Vector3(0, 0.6333, -0.7739)
		var rim := 0
		var blocked := false
		for v in pot.mesh.get_faces():
			var r := (v - lip).slide(axis).length()
			if absf((v - lip).dot(axis)) < 0.003:
				if r < 0.021:
					blocked = true
				elif r < 0.036:
					rim += 1
		_check(rim >= 12 and not blocked, "the open spout surrounds the steam emitter")
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.48, 0.48, 0.48)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.52
	world.environment = env
	studio.add_child(world)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(32, 32)
	var matte := StandardMaterial3D.new()
	matte.albedo_color = Color(0.46, 0.46, 0.46)
	matte.roughness = 1.0
	plane.material = matte
	floor_mesh.mesh = plane
	floor_mesh.position.y = -0.001
	studio.add_child(floor_mesh)
	var key := DirectionalLight3D.new()
	key.light_energy = 1.7
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 3.2
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.shadow_bias = 0.02
	key.shadow_normal_bias = 0.35
	key.shadow_blur = 1.8
	studio.add_child(key)
	key.look_at(Vector3(0.65, -1.0, 0.5))
	var rim := OmniLight3D.new()
	rim.position = Vector3(0.45, 0.52, 0.18)
	rim.omni_range = 1.15
	rim.light_energy = 0.5
	studio.add_child(rim)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 0.55
	camera.position = Vector3(-1.5, 0.418, -0.27)
	studio.add_child(camera)
	camera.look_at(Vector3(0, 0.192, -0.073))
	camera.make_current()
	await _frames(4)
	_still("KettleProfile")
	studio.queue_free()
	await _frames(2)


## Keep the live film passes and the objects in the actual levels. Freeze
## locomotion and checkpoint updates, but let the kettle and audio run.
func _level(index: int, eye: Vector3, target: Vector3, fov: float) -> LevelBase:
	var scene := load(str(GameState.ACTS[index].scene)) as PackedScene
	var level := scene.instantiate() as LevelBase
	level.play_intro = false
	add_child(level)
	level.set_physics_process(false)
	for enemy in get_tree().get_nodes_in_group("enemies"):
		enemy.process_mode = Node.PROCESS_MODE_DISABLED
		enemy.hide()
	var boy := level.player
	boy.set_physics_process(false)
	boy.set_process(false)
	boy.global_position = Vector3(eye.x, 0.04, eye.z)
	boy.camera.top_level = true
	boy.camera.global_position = eye
	boy.camera.look_at(target)
	boy.camera.fov = fov
	boy.camera.make_current()
	return level


func _road() -> void:
	var level := _level(1, Vector3(6.76, 1.39, -25.91), Vector3(7.87, 1.43, -25.47), 48.0)
	var memory := level.get_node("KettleMemory")
	memory.set_physics_process(false)
	level.set("saw_toy", true)
	await _frames(4)
	_check(level.get_node("FieldScenery/Hearths").is_visible_in_tree() and not memory.has_node("Steam"),
			"the road starts with a cold stove")
	_still("KettleRoad")
	var hearth := level.get_node("FieldScenery/Hearths") as MeshInstance3D
	_check(hearth.mesh.get_surface_count() == 1 and hearth.mesh.get_faces().size() <= 4096 * 3,
			"the hearth stays within its budget as one batch")
	memory.set_physics_process(true)
	# At any movie frame rate, allow the gaze to register and the real
	# particles to rise for about one second before taking the second shot.
	await get_tree().create_timer(1.34).timeout
	await _frames(1)
	var steam := memory.get_node_or_null("Steam") as CPUParticles3D
	_check(steam != null and steam.is_visible_in_tree() and steam.emitting, "the remembered kettle is steaming")
	_still("KettleSteam")
	level.queue_free()
	await _frames(2)


func _office() -> void:
	var level := _level(2, Vector3(80.55, 0.97, -58.73), Vector3(81.3, 0.714, -58.54), 31.0)
	await _frames(4)
	var kettle := level.get_node("Layout/Office/Kettle") as Node3D
	if Study.wanted():
		var enamel := kettle.get_node("Enamel") as MeshInstance3D
		var box := enamel.transform * enamel.get_aabb()
		_check(box.end.z < 0.09 and box.position.z > -0.25, "kettle clears the pipe and stays on the stove")
	_check(kettle.is_visible_in_tree() and level.player.camera.is_position_in_frustum(kettle.global_position),
			"the actual office kettle is in frame")
	_still("KettleOffice")
	# The second exposure deliberately adds one soft light in this test only.
	var fill := OmniLight3D.new()
	fill.position = Vector3(80.79, 1.3, -58.98)
	fill.omni_range = 1.8
	fill.light_energy = 1.45
	level.add_child(fill)
	await _frames(3)
	_still("KettleOfficeLit")
	level.queue_free()
	await _frames(2)
