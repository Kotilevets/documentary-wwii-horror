extends "res://tools/check_study_props.gd"
## Same meshes, skins, lights, camera transforms and input distances on both
## sides of the comparison. A neutral soundstage makes foot contact legible.
const Guard := preload("res://src/ai/enemy.tscn")
const RATE := 30.0
const STEP := 1.0 / RATE
var _camera := Camera3D.new()
var _stage := Node3D.new()


func _run() -> void:
	GameState.settings["graphics_quality"] = 1
	GameState.settings["reduce_motion"] = false
	Perception.set_act(0, 0)
	_studio()
	await _frames(3)
	if OS.get_cmdline_user_args().has("--motion"):
		await _track()
	else:
		await _portraits()
		_stage.queue_free()
		await _frames(3)
		await _field()
	await get_tree().create_timer(0.38, true, false, true).timeout
	print("CAST failures ", failures)
	get_tree().quit(1 if failures else 0)


func _studio() -> void:
	add_child(_stage)
	var atmosphere := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.24, 0.24, 0.24)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.69, 0.69, 0.69)
	env.ambient_light_energy = 0.43
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 4.8
	env.fog_depth_end = 17.0
	env.fog_density = 1.0
	env.fog_light_color = env.background_color
	env.ssao_enabled = true
	env.ssao_radius = 0.38
	atmosphere.environment = env
	_stage.add_child(atmosphere)
	get_viewport().msaa_3d = Viewport.MSAA_4X
	_key(Vector3(-32, 144, 0), 1.8)
	_key(Vector3(-31, -42, 0), 2.85)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(70, 70)
	plane.material = Surfaces.material("ground")
	ground.mesh = plane
	_stage.add_child(ground)
	var tick := BoxMesh.new()
	tick.size = Vector3(1.6, 0.002, 0.023)
	var chalk := StandardMaterial3D.new()
	chalk.albedo_color = Color(0.61, 0.61, 0.61)
	tick.material = chalk
	for i in range(-2, 22):
		var line := MeshInstance3D.new()
		line.mesh = tick
		line.position.z = -float(i) - 0.37
		line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_stage.add_child(line)
	_stage.add_child(_camera)
	_camera.near = 0.025
	_camera.current = true


func _key(angles: Vector3, energy: float) -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = angles
	sun.light_energy = energy
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 15.0
	_stage.add_child(sun)


func _actor(kind: int, shell := false) -> Enemy:
	var actor := Guard.instantiate() as Enemy
	actor.kind = kind
	actor.passive = shell
	actor.gravity = 0.0
	actor.has_armband = true
	if shell:
		var outer := InvestigatorShell.new()
		outer.name = "Shell"
		actor.get_node("Visual").add_child(outer)
	_stage.add_child(actor)
	actor.set_physics_process(false)
	actor.gait.set_physics_process(false)
	actor.gait._physics_process(STEP)
	return actor


func _aim(eye: Vector3, target: Vector3, lens: float) -> void:
	_camera.position = eye
	_camera.look_at(target)
	_camera.fov = lens


func _photo(id: String, eye: Vector3, target: Vector3, lens: float) -> void:
	_aim(eye, target, lens)
	await _frames(5)
	_still(id)


func _portraits() -> void:
	var soldier := _actor(Enemy.Kind.SOLDIER)
	await _photo("patrol", Vector3(-1.22, 1.21, -3.1), Vector3(0, 0.95, 0), 35)
	await _photo("helmet", Vector3(0.22, 1.58, -0.75), Vector3(0, 1.635, -0.07), 34)
	await _photo("coat", Vector3(-0.74, 1.37, -1.32), Vector3(0, 1.17, 0), 40)
	await _photo("boot", Vector3(-0.78, 0.29, -0.96), Vector3(0, 0.26, 0), 32)
	soldier.queue_free()
	await _frames(2)
	for role in [Enemy.Kind.FELDGENDARM, Enemy.Kind.POLIZEI, Enemy.Kind.OFFICER]:
		var man := _actor(role)
		await _photo(["", "gorget", "mask", "officer"][role], Vector3(-0.46, 1.48, -1.12),
				Vector3(0, 1.414, 0), 44)
		man.queue_free()
		await _frames(2)
	var chief := _actor(Enemy.Kind.OFFICER, true)
	var shell := chief.get_node("Visual/Shell") as InvestigatorShell
	await _photo("plaster", Vector3(0.25, 1.36, -1.33), Vector3(0, 1.48, 0), 38)
	shell.shatter(0.1)
	await _frames(49)
	await _photo("portrait", Vector3(-0.15, 1.48, -0.74), Vector3(0.0, 1.603, -0.073), 34)
	await _photo("hands", Vector3(0.55, 1.32, -1.15), Vector3(0, 1.121, -0.13), 34)
	chief.queue_free()
	await _frames(2)
	Perception.set_act(0.45, 1.0)
	var night := _actor(Enemy.Kind.FELDGENDARM)
	_check(night.has_node("Chthonic") and night.get_node("Chthonic").visible, "panic skin visible")
	await _photo("fear", Vector3(-1.11, 1.43, -4.7), Vector3(0, 1.43, 0), 38)
	await _photo("wrap", Vector3(0.62, 1.83, -1.83), Vector3(0, 1.90, 0), 43)
	Perception.set_act(0, 0)
	_check(night.get_node("Visual/Head").is_visible_in_tree() and not night.get_node("Chthonic").visible,
			"ordinary face restored when panic falls")


func _field() -> void:
	var level := _level(2, Vector3(79.99, 1.28, -59.55), Vector3(81.3, 1.5, -60), 38)
	var investigator := level.get_node("OfficeScene/Investigator") as Enemy
	investigator.process_mode = Node.PROCESS_MODE_INHERIT
	investigator.set_physics_process(false)
	investigator.show()
	var shell := investigator.get_node("Visual/Shell") as InvestigatorShell
	investigator.grotesque = 0.0
	investigator.call("_update_visual_params")
	shell.shatter(0.1)
	await _frames(46)
	await _take(level, "office", Vector3(80.25, 1.31, -59.76), Vector3(81.3, 1.516, -60), 36)
	var sentry := level.get_node("YardGuard") as Enemy
	sentry.show()
	var pos := sentry.global_position
	await _take(level, "post", pos + Vector3(-2.87, 1.41, 1.07), pos + Vector3.UP, 39)
	level.queue_free()
	await _frames(2)


func _track() -> void:
	var man := _actor(Enemy.Kind.SOLDIER)
	var gait := man.gait
	var last := 0.0
	var forward := true
	var supports := 0
	var peak := 0.0
	var slip := 0.0
	var contact_error := 0.0
	var prior := [INF, INF]
	var legs: Array[MeshInstance3D] = [man.visual.get_node("LegL"), man.visual.get_node("LegR")]
	var points: PackedVector3Array = legs[0].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var heel := -INF
	var toe := INF
	# Measure the real mesh at the sole, including its leather rim.
	for v in points:
		if v.y < -0.2499:
			heel = maxf(heel, v.z)
			toe = minf(toe, v.z)
	var motion := OS.get_cmdline_user_args().has("--stills")
	for frame in 240:
		var speed := 0.0
		if frame < 111:
			speed = 1.3 * smoothstep(5, 23, frame)
		elif frame < 210:
			speed = 1.3 + 2.1 * smoothstep(111, 130, frame)
		else:
			speed = 3.4 * (1.0 - smoothstep(210, 230, frame))
		man.position.z -= speed * STEP
		gait._physics_process(STEP)
		var focus := man.position + Vector3(0, 0.95, -0.08)
		_aim(focus + Vector3(-3.48, 0.12, -0.76), focus, 33)
		if frame == 100:
			_check(gait.steps in [5, 6], "walk cadence follows distance")
		forward = forward and (speed <= 1.0 or man.position.z < last)
		# Use the actual ankle transform and relative shoe rotation sent to
		# the vertex shader. Ignore acceleration when measuring floor slip.
		var steady := (frame >= 39 and frame <= 108) or (frame >= 151 and frame <= 207)
		for i in 2:
			var leg := legs[i]
			var joint: Vector4 = leg.get_instance_shader_parameter(&"joint")
			var pitch := leg.rotation.x + joint.y
			var at := leg.global_transform * Vector3(0, -0.125, 0)
			var end := heel if pitch > 0 else toe
			var clearance := at.y - 0.125 * cos(pitch) - end * sin(pitch)
			var t := fposmod(gait.cycle_fraction() + 0.5 * i, 1.0)
			var stance := 0.5 if frame < 111 else 0.341
			if steady and t <= stance:
				supports += 1
				contact_error = maxf(contact_error, absf(clearance))
				var z := at.z - 0.125 * sin(pitch) + end * (cos(pitch) - 1.0)
				if is_finite(prior[i]):
					slip = maxf(slip, absf(z - prior[i]))
				prior[i] = z
			else:
				prior[i] = INF
				peak = maxf(peak, clearance)
		last = man.position.z
		await _frames(1)
		if motion:
			_still("step%03d" % frame)
	print("Footfalls ", gait.steps, " Distance ", -man.position.z)
	_check(forward and gait.steps == 16, "same 16 footfalls over the reference path")
	print("Supports ", supports, " Max vertical error mm ", contact_error * 1000.0,
			" Max slip mm/frame ", slip * 1000.0, " Clearance mm ", peak * 1000.0)
	_check(supports >= 80 and contact_error < 0.003, "loaded sole stays on level ground")
	_check(slip < 0.004, "support foot holds its place during heel and toe roll")
	_check(peak > 0.10, "free foot lifts during the running phase")
	for i in 30:
		gait._physics_process(STEP)
	_check(gait.swing == 0.0, "returns to rest")
	_check(legs[0].get_instance_shader_parameter(&"joint") == Vector4.ZERO and
			legs[1].get_instance_shader_parameter(&"joint") == Vector4.ZERO, "ankles reset at rest")
	var coat := man.visual.get_node("Coat") as Node3D
	var initial := coat.position.y
	for i in 30:
		gait._physics_process(STEP)
	_check(absf(initial - coat.position.y) > 0.0001 and absf(coat.position.y - 0.975) <= 0.0031,
			"sentry breathes without moving his feet")
	GameState.settings["reduce_motion"] = true
	gait._physics_process(STEP)
	_check(is_equal_approx(coat.position.y, 0.975), "reduced motion stops idle breathing")
	GameState.settings["reduce_motion"] = false
	man.position.z -= Gait.TELEPORT + 1
	gait._physics_process(STEP)
	_check(gait.steps == 16 and gait.swing == 0.0, "teleport does not create an extra step")
