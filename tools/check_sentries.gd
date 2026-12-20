extends "res://tools/check_kettle_view.gd"
## Staged cameras at the actual gun and gate. The first 240 frames follow
## the normal exchange. Detail shots replay the same clock, including two
## views of the same two seconds, intended to be compared side by side.
const Street := preload("res://src/rendering/garrison_street.gd")
const Stride := preload("res://src/ai/patrol_stride.gd")
const DT := 1.0 / 30.0
const Prints := {
	7:"post", 23:"startle", 41:"look", 68:"pace", 84:"hunch", 121:"walk",
	147:"waiting", 158:"stoop", 165:"cover", 181:"lower", 199:"turn", 212:"answer",
	244:"profile", 271:"forearm", 299:"visor", 331:"recover",
	351:"fear", 381:"guard", 412:"unfold", 439:"gun", 483:"ask", 523:"away",
	559:"gate", 603:"meet", 623:"nod", 688:"road", 723:"brake", 763:"rise", 816:"resume"
}
var scene: LevelBase
var boy: Player
var street: Street
var gun: Enemy
var gate: Enemy
var walker: Enemy
var _cast: Array[Enemy] = []
var _key := OmniLight3D.new()
var _edge := OmniLight3D.new()
var _movie := false
var _roll := false
var _peaks := Vector4.ZERO
var _pace := 1.0
var _paired := 0
var _first := Vector2i(-1, -1)
var _noise := 0
var _ground := 0.0
var _lowest := 1.62
var _home: Transform3D
var _gate_home: Transform3D
var _spots: Array[Vector3] = []


func _run() -> void:
	GameState.settings["graphics_quality"] = 1
	GameState.settings["scenery"] = true
	GameState.settings["reduce_motion"] = false
	GunfireAmbience.muted = false
	scene = _level(2, Vector3(0, 1.41, -86.6), Vector3(-4.5, 1.2, -88), 41)
	boy = scene.player
	boy.breath.set_physics_process(false)
	street = scene.get_node("GarrisonStreet")
	street.set_process(false)
	street.set_physics_process(false)
	scene.stage = scene.Stage.GARRISON
	gun = scene.get_node("GunCrew")
	gate = scene.get_node("ExitGuard")
	walker = scene.get_node("StreetPatrol")
	_cast = [gun, gate, walker]
	for lamp: OmniLight3D in [_key, _edge]:
		lamp.set_meta(&"visual_bounce", true)
		lamp.omni_range = 5.6
		lamp.light_size = 0.52
		scene.add_child(lamp)
	_key.shadow_enabled = true
	Perception.set_act(0, 0)
	for actor in _cast:
		actor.process_mode = Node.PROCESS_MODE_INHERIT
		actor.set_physics_process(false)
		actor.gait.set_physics_process(false)
		actor.get_node("Chthonic").set_physics_process(false)
		actor.show()
		actor.stand_down()
		actor._speech_timer = 60.0
		actor.grotesque = 0.0
		actor._update_visual_params()
		actor.get_node("Chthonic")._sync_visibility()
		actor.gait._physics_process(DT)
		actor.gait._physics_process(DT)
	for i in 12:
		await get_tree().physics_frame
	_home = gun.global_transform
	_gate_home = gate.global_transform
	_check(gun.free_to_brace() and gate.free_to_brace() and walker.free_to_brace(), "the three men are on duty")
	_check(street.guards._across(), "the actual posts have a clear reciprocal view")
	_start_walk()
	Stealth.noise_emitted.connect(_heard)
	_movie = not Engine.get_write_movie_path().is_empty()
	_roll = _movie and OS.get_cmdline_user_args().has("--roll")
	var before: Image
	if _roll:
		print("TAKE START ", Engine.get_frames_drawn())
	for i in 840:
		_shot(i)
		if _roll:
			await RenderingServer.frame_post_draw
		elif _movie and Prints.has(i):
			await _frames(3)
			_still(Prints[i])
			if i in [244, 351, 439, 559]:
				before = get_viewport().get_texture().get_image()
			if i in [299, 381, 483, 603]:
				_compare(before, Prints[i])
	if _roll:
		print("TAKE END ", Engine.get_frames_drawn())
	Stealth.noise_emitted.disconnect(_heard)
	await _checks()
	await get_tree().create_timer(2.85, true, false, true).timeout
	scene.queue_free()
	for i in 5:
		await get_tree().physics_frame
	# An unrendered take can enqueue the entire patrol in a single frame.
	# Let the audio thread release its Ogg players before quitting.
	await get_tree().create_timer(0.45 if _movie else 3.2, true, false, true).timeout
	_check(not is_instance_valid(gun) and not is_instance_valid(gate) and not is_instance_valid(street),
			"leaving the scene releases actors and cues")
	print("SENTRIES failures ", failures)
	get_tree().quit(1 if failures else 0)


func _heard(_at: Vector3, _loudness: float, _who: Node) -> void:
	_noise += 1


func _start_walk() -> void:
	walker.position = Vector3(1.5, 0.0, -81.5)
	walker.rotation.y = 0.0
	walker._route_idx = 1
	walker._wait = 0.0
	walker.gait._has_last = false
	walker.gait.speed = walker.walk_speed
	walker.gait._phase = 0.0
	walker.gait._physics_process(DT)


func _camera(man: Enemy, eye: Vector3, at: Vector3, degrees: float, energy := 1.12) -> void:
	var turn := man.global_transform
	boy.camera.global_position = turn * eye
	boy.camera.look_at(turn * at)
	boy.camera.fov = degrees
	_key.global_position = turn * Vector3(1.06, 2.17, -1.72)
	_key.light_energy = energy
	_edge.global_position = turn * Vector3(-1.36, 1.92, 0.76)
	_edge.light_energy = 1.04


func _fear(on: bool) -> void:
	gun.grotesque = 1.0 if on else 0.0
	gun._update_visual_params()
	Perception.set_act(0.38, 1.0 if on else 0.0)
	gun.get_node("Chthonic")._sync_visibility()


func _pose(dt: float, walking: bool) -> void:
	for actor in _cast:
		if actor == walker:
			if not walking:
				continue
			# One continuous take on his existing straight patrol leg.
			# A second test below exercises the navigation agent itself.
			actor.position.z -= actor.walk_speed * actor.gait.pace * dt
		actor._attention.tick(dt)
		actor._attention.pose(actor)
		actor.gait._physics_process(dt)
		actor.get_node("Chthonic")._physics_process(dt)


func _shot(i: int) -> void:
	if i < 240:
		street._process(DT)
		street._physics_process(DT)
		_pose(DT, true)
		_measure(i)
		if i < 67:
			_camera(gun, Vector3(0.89 - i * 0.004, 1.48, -1.75), Vector3(0.0, 1.38, -0.02), 36)
		elif i < 130:
			_camera(walker, Vector3(-1.47, 1.17, -2.35), Vector3(0.0, 0.92, 0.0), 43)
		elif i < 185:
			_camera(gun, Vector3(1.26, 1.49, -1.6), Vector3(0.045, 1.31, -0.08), 36)
		elif i < 209:
			_camera(gun, Vector3(0.78, 1.55, -1.38), Vector3(0.04, 1.51, 0.0), 28)
		else:
			_camera(gate, Vector3(0.54, 1.57, -1.25), Vector3(0.06, 1.52, 0.0), 30)
		return
	if i == 240:
		_observe()
	if i == 345:
		_fear(true)
	if i == 434:
		_fear(false)
	if i == 674:
		_start_walk()
	var dt := DT
	var age: float
	if i < 345:
		dt *= 0.2
		age = (i - 247) * dt
		_camera(gun, Vector3(0.83, 1.47, -0.86), Vector3(0.042, 1.46, -0.122), 36, 1.31)
	elif i < 434:
		dt /= 3.0
		age = (i - 350) * dt
		_camera(gun, Vector3(0.47, 1.72, -2.44), Vector3(0.02, 1.65, -0.13), 41, 0.96)
	elif i < 674:
		dt *= 0.5
		age = 0.56 + float((i - 434) % 120) * dt
		var man := gun if i < 554 else gate
		var angle := -0.15 if man == gun else 1.12
		_camera(man, Vector3(sin(angle) * 1.49, 1.51, -cos(angle) * 1.49),
				Vector3(0.041, 1.49, -0.03), 30, 1.29)
	else:
		age = (i - 711) * dt
		_camera(walker, Vector3(-2.39 - (i - 674) * 0.002, 0.94, -1.92 + (i - 674) * 0.015),
				Vector3(0, 0.91, -0.09), 43, 1.55)
	street._elapsed = Street.BLAST + age
	if _roll and i in [247, 350, 711]:
		Sfx.play_at("garrison_thump", Street.SHELL, 0.74, self)
	street.guards.sample(street)
	_pose(dt, i >= 674)
	if i == 381:
		_check(gun.get_node("Chthonic").visible and gun.gait.brace.y > 0.58, "the second rig receives the same cover")
	if i == 483 or i == 603:
		_spots.append(gun.visual.get_node("Head").position)


func _measure(i: int) -> void:
	var pose := gun.gait.brace
	if i < 65:
		_peaks.x = maxf(_peaks.x, pose.x)
	elif i < 145:
		_peaks.y = maxf(_peaks.y, pose.x)
	else:
		_peaks.z = maxf(_peaks.z, pose.x)
		_peaks.w = maxf(_peaks.w, pose.y)
		if _first.x < 0 and pose.x > 0.06:
			_first.x = i
		if _first.y < 0 and gate.gait.brace.x > 0.06:
			_first.y = i
	_pace = minf(_pace, walker.gait.pace)
	var head := gun.visual.get_node("Head") as Node3D
	_lowest = minf(_lowest, head.position.y)
	var leg := gun.visual.get_node("LegR") as Node3D
	_ground = maxf(_ground, absf(leg.position.y - 0.25))
	if i == 165:
		var arm := gun.visual.get_node("ArmR") as MeshInstance3D
		var hinge : Variant = arm.get_instance_shader_parameter(&"joint")
		if hinge is Vector4:
			var palm: Vector3 = arm.transform * (Stride.ELBOW + (Stride.PALM - Stride.ELBOW).rotated(Vector3.RIGHT, hinge.x))
			var local := head.transform.affine_inverse() * palm
			print("Palm relative to head ", local)
			_check(absf(local.x) < 0.052 and absf(local.y) < 0.11 and local.z > -0.26 and local.z < -0.17,
					"the palm reaches eye level and clears the visor")
	if i > 182 and i < 220:
		var peer := gate.visual.get_node("Head") as Node3D
		var along := head.global_position.direction_to(peer.global_position)
		if (-head.global_basis.z).dot(along) > 0.986 and peer.global_basis.z.dot(along) > 0.986:
			_paired += 1


func _observe() -> void:
	print("PEAKS ", _peaks, " paired ", _paired, " first ", _first, " pace ", _pace, " head ", _lowest)
	_check(street.finished and street.dust.hits == 8, "one exchange in the original street scene")
	_check(_peaks.x > 0.08 and _peaks.x < _peaks.y and _peaks.y < _peaks.z, "the three responses differ")
	_check(_peaks.w > 0.58 and _lowest < 1.53, "a tucked chin and a raised forearm")
	_check(_ground < 0.0001, "the fixed sentry keeps his soles on the ground")
	_check(_first.x >= 0 and _first.y > _first.x, "the distant guard reacts a beat later")
	_check(_paired >= 5, "two men face one another after impact")
	_check(_pace < 0.68 and _pace > 0.32 and walker.gait.pace == 1.0, "the patrol slows and recovers")
	_check(gun.global_transform == _home and gate.global_transform == _gate_home,
			"neither post turns a gameplay sight line")
	_check(_noise == 0 and gun.suspicion == 0.0 and gate.suspicion == 0.0 and walker.suspicion == 0.0
			and scene.scouted.is_empty(), "no alarm or free observation")
	_check(walker.gait.steps > 5 and gun.gait.steps == 0 and gate.gait.steps == 0,
			"only the moving guard has footfalls")
	_check(gun.gait.brace == Vector4.ZERO and gun.gait.hand_pose == Vector4.ZERO and gun.pair == null,
			"no pose, command or pair remains")


func _compare(before: Image, label: String) -> void:
	var after := get_viewport().get_texture().get_image()
	var changed := 0
	var samples := 0
	var w := after.get_width()
	var h := after.get_height()
	for y in range(int(h * 0.14), int(h * 0.76), 3):
		for x in range(int(w * 0.31), int(w * 0.69), 3):
			if absf(after.get_pixel(x, y).r - before.get_pixel(x, y).r) > 0.12:
				changed += 1
			samples += 1
	print("Field samples ", label, " ", changed, "/", samples)
	_check(changed > samples * 0.026, "visible movement " + label)


func _checks() -> void:
	_check(_spots.size() == 2 and _spots[0].is_equal_approx(_spots[1]), "both angles replay the same instant")
	street._elapsed = Street.BLAST + 0.39
	street.guards.sample(street)
	_pose(DT, false)
	_check(gun.gait.brace.y > 0.59, "armed for interruption checks")
	Perception.push_suppression()
	_check(gun.gait.brace == Vector4.ZERO and walker.gait.pace == 1.0, "document releases the pose immediately")
	Perception.pop_suppression()
	gun.suspicion = 0.27
	street.guards.sample(street)
	_check(gun.gait.brace == Vector4.ZERO and gate.gait.brace.y > 0.5, "suspicion takes precedence locally")
	gun.suspicion = 0.0
	gun._attention.sight(boy.head.global_position)
	street.guards.sample(street)
	_check(gun.gait.brace == Vector4.ZERO, "existing contact has priority")
	gun.stand_down()
	gun.gait.signal_hand(&"halt", 1.0)
	street.guards.sample(street)
	_check(gun.gait.brace == Vector4.ZERO and gun.gait.hand_pose.w == 1.0, "no interference with orders")
	gun.gait.signal_hand(&"", 0.0)
	var walking := walker.gait.pace
	GameState.settings["reduce_motion"] = true
	street._refresh()
	street.guards.sample(street)
	_check(gate.gait.brace == Vector4.ZERO and gun.gait.brace == Vector4.ZERO
			and is_equal_approx(walker.gait.pace, walking), "quiet mode keeps patrol timing")
	GameState.settings["reduce_motion"] = false
	street._refresh()
	street.guards.sample(street)
	_pose(DT, false)
	_check(gun.gait.brace.y > 0.59, "an idle guard can brace again")
	street.guards.clear()
	var arm := gun.visual.get_node("ArmR") as Node3D
	_check(arm.transform.is_equal_approx(gun.gait._patrol._right_rest), "no drift in the shoulder")
	_gate_home = gate.global_transform
	gate.rotation.y = 0.0
	_check(not street.guards._across(), "the men do not look through the back of a helmet")
	gate.global_transform = _gate_home
	# Run the real navigation branch with the same registered checkpoint
	# before and after the short deceleration, without moving the waypoint.
	_start_walk()
	await get_tree().physics_frame
	street.guards.sample(street)
	walker._patrol(1.0 / 60.0)
	var slow := Vector2(walker.velocity.x, walker.velocity.z).length()
	street.guards.clear()
	await get_tree().physics_frame
	walker._patrol(1.0 / 60.0)
	var full := Vector2(walker.velocity.x, walker.velocity.z).length()
	print("Route ", slow, " to ", full)
	_check(slow > 0.2 and slow < full * 0.71 and is_equal_approx(full, walker.walk_speed),
			"navigation eases back to its authored walking speed")
	_check(walker._route_idx == 1 and walker._wait == 0.0 and walker.state == Enemy.State.PATROL,
			"the next waypoint and patrol task are unchanged")
	street.running = true
	street._physics_process(DT)
	scene.stage = scene.Stage.INTERROGATION
	street._physics_process(DT)
	_check(gun.gait.brace == Vector4.ZERO and walker.gait.pace == 1.0, "detention cancels the last cue")
