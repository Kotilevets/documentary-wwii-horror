extends "res://tools/check_kettle_view.gd"
## Staged camera and source locations. Sound, posture, scent sampling,
## the jaw and the patrol's reaction to a bark all use real game code.
const HOME := Vector3(6.08, 0, 3.75)
const FAR := Vector3(19, 0, 23)
const SIDE := [Vector3(1.98, 0.53, -0.44), Vector3(0, 0.48, -0.06), 35.0]
const FRONT := [Vector3(0.61, 0.69, -1.65), Vector3(0, 0.79, -0.41), 36.0]
const LOW := [Vector3(1.32, 0.26, -1.45), Vector3(0, 0.33, -0.46), 36.0]
const PROFILE := [Vector3(1.28, 0.68, -0.71), Vector3(0, 0.758, -0.48), 33.0]
const REAR := [Vector3(1.10, 0.60, 1.85), Vector3(0, 0.49, 0.04), 38.0]
const BARK := [Vector3(1.0, 0.72, -1.33), Vector3(0, 0.78, -0.50), 34.0]
const DT := 1.0 / 30.0
var level: LevelBase
var dog: Dog
var guard: Enemy
var field: Node3D
var fill := OmniLight3D.new()
var calls: Array[String] = []


func _run() -> void:
	GameState.settings["graphics_quality"] = 1
	GameState.settings["scenery"] = true
	GameState.settings["reduce_motion"] = false
	GunfireAmbience.muted = true
	level = _level(0, HOME + SIDE[0], HOME + SIDE[1], 40.0)
	level.get_node("SignalFlare").autofire = false
	level.get_node("BurnedHouse/Memory").set_physics_process(false)
	level.player.global_position = FAR
	level.player.breath.set_physics_process(false)
	field = level.get_node("FieldScenery")
	field.set_process(false)
	guard = level.get_node("SoldierRoad")
	dog = level.get_node("Shepherd")
	dog.process_mode = Node.PROCESS_MODE_INHERIT
	dog.set_physics_process(false)
	dog.gait.set_physics_process(false)
	dog.handler = null
	dog.grotesque = 0.0
	dog.show()
	Perception.set_act(0, 0)
	fill.set_meta(&"visual_bounce", true)
	fill.omni_range = 5.2
	fill.light_size = 0.8
	fill.light_energy = 0.94
	level.add_child(fill)
	for i in 10:
		await get_tree().physics_frame
	field._process(4.0)
	Sfx.played.connect(_cue)
	_after_setup()
	if not Engine.get_write_movie_path().is_empty():
		if OS.get_cmdline_user_args().has("--roll"):
			await _film()
		elif OS.get_cmdline_user_args().has("--stills"):
			await _views()
	await _checks()
	Sfx.played.disconnect(_cue)
	# The assertions step AI much faster than the mixer. Drain the
	# one-shots before freeing their spatial parents.
	await get_tree().create_timer(1.32, true, false, true).timeout
	level.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().create_timer(0.86, true, false, true).timeout
	_check(not is_instance_valid(dog), "shepherd leaves with the level")
	await _camp_check()
	# Let the audio thread release the road's looping wind before quit.
	await get_tree().create_timer(0.42, true, false, true).timeout
	print(name.to_upper(), " failures ", failures)
	get_tree().quit(1 if failures else 0)


func _after_setup() -> void:
	pass


func _cue(id: String, _source: AudioStreamPlayer3D) -> void:
	if id in ["dog_sniff", "dog_whine", "dog_bark"]:
		calls.append(id)
		print("CUE ", Engine.get_frames_drawn(), " ", id)


func _reset() -> void:
	Stealth.clear_scent()
	guard.stand_down()
	dog.stand_down()
	dog.trail_seq = -1
	dog._trail_end_seq = -1
	dog._first_bark_in = -1.0
	dog._bark_cooldown = 0.0
	dog._sniff_in = 0.0
	dog._trail_bark = 0.0
	dog.cast_left = 0.0
	dog._cause = "-"
	dog.expression.reset()
	dog.global_transform = Transform3D(Basis.IDENTITY, HOME)
	dog.velocity = Vector3.ZERO
	dog.gait.speed = 0.0
	dog.gait.swing = 0.0
	dog.gait._phase = 0.0
	dog.gait._has_last = false
	dog.gait._pose(Gait.DOG)
	dog._update_visual_params()
	calls.clear()


func _tick(dt := DT) -> void:
	dog._physics_process(dt)
	dog.gait._physics_process(dt)
	field._process(dt)


func _aim(view: Array, slide := Vector3.ZERO, follow := false) -> void:
	var basis := dog.global_basis if follow else Basis.IDENTITY
	var camera := level.player.camera
	var centre := dog.global_position
	camera.global_position = centre + basis * (view[0] + slide)
	camera.look_at(centre + basis * view[1])
	camera.fov = view[2]
	fill.global_position = centre + basis * Vector3(1.57, 2.03, -1.52)


func _save_pose(label: String, view: Array) -> void:
	_aim(view)
	await _frames(3)
	_still(label)


func _views() -> void:
	_reset()
	for i in 9:
		_tick()
	await _save_pose("calm", SIDE)
	Stealth.emit_noise(HOME + Vector3(2.4, 0, -0.4), 0.14, level.player)
	for i in 9:
		_tick()
	await _save_pose("hear", FRONT)
	await _save_pose("alert", REAR)
	_reset()
	Stealth.lay_scent(HOME)
	for i in 14:
		_tick()
	await _save_pose("sniff", LOW)
	for i in 23:
		_tick()
	await _save_pose("prepare", PROFILE)
	for i in 6:
		_tick()
	await _save_pose("voice", BARK)
	await _save_pose("jaw", PROFILE)
	for i in 34:
		_tick()
	await _save_pose("sweep", SIDE)
	await _save_pose("nose", LOW)
	await _save_pose("low_tail", REAR)


func _film() -> void:
	_reset()
	dog.global_position = HOME + Vector3.BACK * 4.7
	dog.script_goto([HOME])
	var previous := ""
	var start := dog.barks
	var found := false
	var resumed := false
	print("TAKE START ", Engine.get_frames_drawn())
	for i in 720:
		var frame := i % 90
		var t := frame / 89.0
		if i == 108 or i == 197:
			var side := 1.0 if i == 108 else -1.0
			var step := dog.global_position + Vector3(side * 2.24, 0, -0.8)
			Sfx.play_at("step_player", step, 0.9, level.player)
			Stealth.emit_noise(step, 0.14, level.player)
		if i == 270:
			Stealth.lay_scent(dog.global_position)
		if i == 371:
			for k in 5:
				Stealth.lay_scent(dog.global_position + Vector3.FORWARD * (1.78 + k * 0.9))
		if i >= 371 and not found and dog.casting():
			found = not dog._cast_near().is_empty()
			if found:
				_check(i > 371, "one trail waits until the nose turns towards it")
		if found and not resumed and dog.state == Enemy.State.PATROL:
			dog.script_goto([dog.global_position + Vector3.FORWARD * 9.0])
			resumed = true
		_tick()
		var status := str(dog.state, " / ", dog.trail_seq, " / ", dog.casting())
		if previous != status:
			print("AT ", i, " ", status, " ", dog.global_position, " yaw ", dog.rotation.y)
			previous = status
		if i < 90:
			_aim(SIDE, Vector3(0.68 - 0.46 * t, 0.25 - 0.21 * t, -0.9 + 1.3 * t))
		elif i < 180:
			_aim(FRONT, Vector3(0.14 - 0.55 * t, 0.10 - 0.09 * t, -0.07 + 0.045 * t))
		elif i < 270:
			_aim(REAR, Vector3(0.51 * t, 0.29 - 0.24 * t, -0.44 * t))
		elif i < 294:
			_aim(LOW, Vector3(0.19, 0.09, -0.15))
		elif i < 333:
			_aim(PROFILE, Vector3(0.12, 0.11, 0.24 - 0.38 * t))
		elif i < 390:
			_aim([Vector3(0.15, 0.48, -1.99), Vector3(0, 0.38, -0.27), 38.0])
		elif i < 450:
			_aim(SIDE, Vector3(0.45, 0.1, 0.11 - 1.14 * t))
		elif i < 495:
			_aim(LOW, Vector3(0.31, 0.12, -0.32 + 0.5 * t))
		elif i < 585:
			_aim(SIDE, Vector3(0.21, 0.28, 0.35 - 0.013 * (i - 495)))
		else:
			_aim(REAR, Vector3(0.25, 0.004 * (i - 585), 0.015 * (i - 585)))
		await RenderingServer.frame_post_draw
	print("TAKE END ", Engine.get_frames_drawn())
	_check(dog.barks == start + 2 and resumed, "two distinct finds, two barks and a return to the route")
	dog.script_goto([])


func _checks() -> void:
	await get_tree().physics_frame
	_reset()
	var pose := dog.expression
	var head := dog.get_node("Visual/Head") as MeshInstance3D
	var torso := dog.get_node("Visual/Torso") as MeshInstance3D
	var rest := head.transform
	var noise := HOME + Vector3(2.4, 0, -0.4)
	var count := dog.barks
	for i in 12:
		_tick()
	_check(absf(pose.tail.x) > 0.02 and pose.jaw == 0.0, "relaxed tail, jaw closed")
	Stealth.emit_noise(noise, 0.01, level.player)
	_check(pose._listen <= 0.0, "out-of-range sound leaves the ears alone")
	Stealth.emit_noise(noise, 0.14, level.player)
	for i in 9:
		_tick()
	_check(pose.yaw < -0.5 and pose.ears.y > pose.ears.x and pose.tail.y > 0.45,
			"the right ear leads a turn to a sound on the right")
	_check(calls.is_empty() and dog.barks == count and dog.global_basis.is_equal_approx(Basis.IDENTITY),
			"a faint footfall turns only the head and makes no call")
	_reset()
	_check(head.transform.is_equal_approx(rest), "restored skull after a turn")
	Stealth.lay_scent(HOME)
	for i in 14:
		_tick()
	var paw := dog.get_node("Visual/LegFL") as MeshInstance3D
	var feet: Vector3 = paw.get_instance_shader_parameter("feet_origin")
	var height := pose.rig.nose_position().y - feet.y
	_check(absf(paw.global_position.y - 0.21 - 0.02) < 0.002 and absf(feet.y - 0.02) < 0.002,
			"pads and shader both rest on the road after the body settles")
	_check(torso.mesh is ArrayMesh and height > 0.02 and height < 0.15 and calls == ["dog_sniff"],
			"sniff brings the muzzle close to the earth")
	for i in 23:
		_tick()
	_check(pose.brace > 0.45 and pose.jaw < 0.02 and calls == ["dog_sniff", "dog_whine"],
			"neck braces in the whine before the first bark")
	for i in 6:
		_tick()
	_check(pose.jaw > 0.70 and pose.pitch > 0.12 and calls.count("dog_bark") == 1,
			"opening of the jaw follows the actual bark")
	_check(dog.barks == count + 1 and guard._cause == "dog" and guard.last_known.is_equal_approx(HOME),
			"one bark directs the patrol to the last step")
	var left := false
	var right := false
	for i in 151:
		_tick()
		if dog.casting() and pose.nose > 0.85:
			left = left or pose.yaw > 0.29
			right = right or pose.yaw < -0.29
	_check(left and right and pose.jaw < 0.01, "casts both ways over the ground with closed mouth")
	_check(dog.cast_left == 0.0 and dog.state == Enemy.State.PATROL and calls.count("dog_bark") == 1,
			"spent step stays spent, ordinary search ends on schedule")
	_reset()
	Stealth.lay_scent(HOME)
	for i in 70:
		_tick()
	var forward := -dog.global_basis.z.rotated(Vector3.UP, dog.cast_yaw())
	var step := dog.global_position + forward * 1.78
	Stealth.lay_scent(dog.global_position - forward * 1.78)
	_check(dog.casting() and dog._cast_near().is_empty(), "cannot cast behind the head")
	Stealth.lay_scent(step)
	var point := dog._cast_near()
	_check(point.get("pos", Vector3.INF).is_equal_approx(step)
			and step.distance_to(dog.global_position) > dog.trail_pickup_radius,
			"nose locates a fresh footprint just beyond normal reach")
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.36, 1.8, 0.36)
	wall.add_to_group("sound_walls")
	shape.shape = box
	wall.add_child(shape)
	level.add_child(wall)
	wall.global_position = dog.global_position.lerp(step, 0.5) + Vector3.UP * 0.5
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(dog._cast_near().is_empty(), "a wall cuts off the extra reach")
	Stealth.emit_noise(step, 0.2, level.player)
	_check(pose._muffled and pose._listen > 0.0 and dog.casting() and dog.last_known.is_equal_approx(HOME),
			"a muffled sound behind a wall pricks the ears but cannot erase the scent")
	wall.collision_layer = IzbaDoor.DOOR_LAYER
	await get_tree().physics_frame
	_check(dog._cast_near().is_empty(), "a closed door cuts off the extra reach")
	wall.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame
	GameState.settings["reduce_motion"] = true
	GameState.settings["scenery"] = false
	field._apply_settings()
	_check(not (torso.mesh is ArrayMesh) and dog._cast_near() == point and not point.is_empty(),
			"same footprint with simple meshes and reduced motion")
	_tick()
	_check(dog.cast_left == 0.0 and dog.trail_seq >= 0 and dog.last_known.is_equal_approx(step),
			"tracking resumes at the new footprint and leaves the sweep")
	_reset()
	for i in 24:
		_tick()
	_check(pose.tail.x == 0.0 and pose.yaw == 0.0 and pose.pitch == 0.0, "idle sway disabled")
	GameState.settings["reduce_motion"] = false
	GameState.settings["scenery"] = true
	field._apply_settings()
	_reset()
	Stealth.lay_scent(HOME)
	for i in 70:
		_tick()
	Stealth.emit_noise(noise, 0.14, level.player)
	_tick()
	_check(dog.cast_left == 0.0 and pose._listen > 0.0, "a real noise interrupts casting")
	_reset()
	Stealth.lay_scent(HOME)
	for i in 43:
		_tick()
	Stealth.lay_scent(HOME + Vector3.FORWARD * 0.45)
	for i in 10:
		_tick()
	_check(calls == ["dog_sniff", "dog_whine", "dog_bark"], "a quick pickup cannot sniff over a bark")
	dog.passive = true
	var before := dog.barks
	Stealth.lay_scent(HOME)
	for i in 60:
		_tick()
	_check(dog.barks == before and calls.size() == 3, "passive actor emits no delayed trail sounds")
	_check(head.transform.is_equal_approx(rest) and pose._listen == 0.0, "passive actor releases the pose")


func _camp_pair(_other: Dog) -> void:
	pass


func _camp_check() -> void:
	var road := _level(1, Vector3(6, 1, -25), Vector3(7, 0.6, -26), 43.0)
	var other := road.get_node("CampDog") as Dog
	var scenery := road.get_node("FieldScenery")
	var chest := other.get_node("Visual/Torso") as MeshInstance3D
	var head := other.get_node("Visual/Head") as MeshInstance3D
	var rest := head.transform
	_check(other.gait.body == Gait.Body.DOG and chest.mesh is ArrayMesh, "camp dog wears its own dry coat")
	other.expression.sniff()
	for i in 12:
		other.expression.advance(other, DT)
	_check(other.expression.nose > 0.8 and head.position.y < rest.origin.y - 0.25, "camp dog lowers its head")
	GameState.settings["scenery"] = false
	scenery._apply_settings()
	other.expression.advance(other, DT)
	_check(chest.mesh is PrimitiveMesh and head.position.y >= rest.origin.y - 0.16,
			"switching scenery while nose-down keeps the simple head connected")
	GameState.settings["scenery"] = true
	scenery._apply_settings()
	other.expression.reset()
	_check(chest.mesh is ArrayMesh and head.transform.is_equal_approx(rest), "restored camp rig and coat")
	_camp_pair(other)
	road.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	_check(not is_instance_valid(other), "camp rig leaves with its own level")
