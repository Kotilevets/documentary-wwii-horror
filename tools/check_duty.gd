extends "res://tools/check_field_gear.gd"
## Staged cameras, the same duty cues and the same interrupt path as Act III.
const MARK := Vector3(1.48, 0, -80.25)
const Frames := {
	2:"post", 23:"rise", 39:"brim", 53:"tilt", 79:"lower",
	101:"hands", 117:"join", 135:"warm", 146:"slide", 159:"rub", 183:"palms", 219:"release",
	227:"bore", 256:"check", 275:"turn", 290:"metal", 319:"back",
	342:"tired", 373:"inhale", 398:"yawn", 418:"exhale", 453:"awake",
	468:"both", 487:"ask", 501:"listen", 522:"nod", 533:"answer", 573:"two",
	619:"rest", 645:"inspect", 652:"stop", 665:"startled", 692:"ready", 714:"watch"
}
var posts: Dictionary[String, Enemy] = {}
var reply: Enemy
var lines: Array[String] = []
var mistake := 0.0
var wrist_error := 0.0
var held_high := 0.0
var _moving := 0.0


func _run() -> void:
	await _prepare()
	man.hide()
	# The street scheduler remains live in check_posts. Here its narrative
	# stage is the dugout, so release the clock to this shot list.
	scene.get_node("GarrisonStreet").set_physics_process(false)
	for key in ["SentryLeft", "SentryRight", "YardGuard", "GunCrew", "ExitGuard", "StreetPatrol"]:
		var actor := scene.get_node(key) as Enemy
		posts[key] = actor
		actor.hide()
		actor.process_mode = Node.PROCESS_MODE_INHERIT
		actor.set_physics_process(false)
		actor.gait.set_physics_process(false)
		actor.get_node("Chthonic").set_physics_process(false)
		actor.grotesque = 0.0
		actor._update_visual_params()
		actor.position = MARK
		actor.rotation.y = 0.0
		actor.stand_down()
		actor.gait._physics_process(DT)
		actor.get_node("Chthonic")._physics_process(DT)
	_key.light_size = 0.21
	_edge.light_size = 0.24
	Stealth.noise_emitted.connect(_heard)
	Sfx.played.connect(_line)
	var record := not Engine.get_write_movie_path().is_empty()
	var roll := record and OS.get_cmdline_user_args().has("--roll")
	var before: Image
	if roll:
		print("TAKE START ", Engine.get_frames_drawn())
	for i in 720:
		_act(i)
		_contacts(i)
		if roll:
			await RenderingServer.frame_post_draw
		elif record and Frames.has(i):
			await _frames(3)
			_still(Frames[i])
			if i in [2, 135, 227, 342, 645]:
				before = get_viewport().get_texture().get_image()
			if i in [39, 146, 256, 398, 665]:
				_region(before, Frames[i])
	if roll:
		print("TAKE END ", Engine.get_frames_drawn())
	_check(lines == ["patrol_ask1", "patrol_reply1"], "one question and its reply")
	_check(mistake < 0.0001 and held_high > 1.28, "both grips stay fixed on the raised prop")
	print("WRIST ", wrist_error, " grip ", mistake, " height ", held_high)
	_check(wrist_error < 0.131, "no detached cuffs")
	if not roll:
		_interruptions()
	_check(_noise == 0, "no gameplay noise")
	Stealth.noise_emitted.disconnect(_heard)
	Sfx.played.disconnect(_line)
	await get_tree().create_timer(2.85, true, false, true).timeout
	scene.queue_free()
	await get_tree().create_timer(0.61 if record else 3.2, true, false, true).timeout
	print("DUTY failures ", failures)
	get_tree().quit(1 if failures else 0)


func _line(id: String, audio: AudioStreamPlayer3D) -> void:
	if not Gait.PatrolIdle.VOICE.has(id):
		return
	lines.append(id)
	var actor := audio.get_parent() as Enemy
	_check(actor and audio.global_position.distance_to(actor.global_position + Vector3.UP*1.59) < 0.01
			and Sfx.is_world_bus(audio.bus) and audio.pitch_scale == 1.0, "voice follows " + id)


func _take(key: String) -> void:
	for actor in posts.values():
		actor.hide()
	man = posts[key]
	man.show()
	man.position = MARK
	man.gait.expression._next = 2.45
	man.gait._physics_process(DT)
	rig = man.gait.rifle
	reply = null


func _act(i: int) -> void:
	match i:
		0: _take("SentryLeft")
		7: man.gait.idle.start(&"helmet")
		97: _take("GunCrew")
		102: man.gait.idle.start(&"rub")
		224: _take("YardGuard")
		230: man.gait.idle.start(&"check")
		337: _take("ExitGuard")
		342: man.gait.idle.start(&"yawn")
		459:
			_take("SentryLeft")
			reply = posts["SentryRight"]
			man.position.x += 0.57
			reply.position.x -= 0.57
			reply.show()
			for tick in 24:
				man.gait._physics_process(DT)
				reply.gait._physics_process(DT)
		463:
			man.gait.idle.start(&"talk", "patrol_ask1", 0.94)
			reply.gait.idle.start(&"talk", "patrol_reply1", -0.91)
		601: _take("StreetPatrol")
		608: man.gait.idle.start(&"check")
		652:
			var step := man.global_transform * Vector3(-3.2, 0, -4.7)
			man._attention.hear(step, false, false)
			Sfx.play_at("floor_creak", step)
		677: man.state = Enemy.State.ALERT
	if i >= 652:
		man._attention.tick(DT)
		man._attention.pose(man)
	man.gait._physics_process(DT)
	man.get_node("Chthonic")._physics_process(DT)
	if reply:
		reply.gait._physics_process(DT)
		reply.get_node("Chthonic")._physics_process(DT)
	_lens(i)


func _lens(i: int) -> void:
	if i < 97:
		var pan := smoothstep(0, 94, i)
		_camera(Vector3(0.59 - 0.30 * pan, 1.59, -1.23 + 0.20 * pan), Vector3(0.048, 1.479, -0.07), 39.0)
	elif i < 224:
		if i >= 140 and i < 189:
			_camera(Vector3(0.129, 1.394, -0.957), Vector3(0.0, 1.303, -0.29), 30.0)
		else:
			_camera(Vector3(-0.52, 1.56, -1.42), Vector3(0, 1.37, -0.08), 39.0)
	elif i < 337:
		if i >= 264 and i < 306:
			_camera(Vector3(-0.47, 1.79, -0.90), Vector3(-0.02, 1.34, -0.32), 30.0)
		else:
			_camera(Vector3(0.59, 1.51, -1.62), Vector3(0, 1.425, -0.13), 34)
	elif i < 459:
		var pan := smoothstep(337, 418, i)
		_camera(Vector3(-0.42, 1.63, -0.87 + 0.13 * pan), Vector3(0.01, 1.58, -0.093), 32.0)
	elif i < 601:
		if i < 479 or i >= 563:
			_camera(Vector3(-0.58, 1.53, -1.87), Vector3(-0.57, 1.44, -0.05), 36)
		elif i < 517:
			_camera(Vector3(-0.274, 1.63, -0.81), Vector3(-0.09, 1.616, -0.04), 28)
		else:
			_camera(Vector3(-0.86, 1.623, -0.81), Vector3(-1.05, 1.616, -0.04), 28)
	else:
		var pan := smoothstep(642, 716, i)
		_camera(Vector3(-0.28 - 0.68 * pan, 1.52, -1.42), Vector3(-0.05, 1.45, -0.14), 36)
	_key.global_position = MARK + Vector3(1.11, 2.14, -1.67)
	_key.light_energy = 1.34
	_edge.global_position = MARK + Vector3(-1.38, 2.01, 0.02)
	_edge.light_energy = 0.21 if reply else 1.02


func _contacts(i: int) -> void:
	var idle := man.gait.idle
	for k in 2:
		var sleeve := man.visual.get_node("ArmL" if k == 0 else "ArmR") as MeshInstance3D
		var grasp: Variant = sleeve.get_instance_shader_parameter(&"grasp")
		if not grasp is Vector4 or grasp.y == 0.0:
			continue
		var joint: Vector4 = sleeve.get_instance_shader_parameter(&"joint")
		var hand := sleeve.transform * Vector3(joint.y, joint.z, joint.w)
		if rig and (k == 0 or idle.reach == 0.0):
			var desired := rig.transform * (Carry.FORE if k == 0 else Vector3.ZERO)
			mistake = maxf(mistake, (man.visual.transform * hand).distance_to(desired))
		var wrist := sleeve.transform * (Stride.ELBOW + (Stride.WRIST - Stride.ELBOW).rotated(Vector3.RIGHT, joint.x))
		wrist_error = maxf(wrist_error, wrist.distance_to(hand))
		if i == 39 and k == 1:
			var brim := (man.visual.get_node("Helmet") as Node3D).position
			_check(hand.distance_to(brim) < 0.194 and idle.tilt > 0.1, "touch the brim")
		if i == 135 and k == 0:
			_moving = hand.y
		if i == 146 and k == 0:
			_check(absf(_moving - hand.y) > 0.012, "palms slide past each other")
	match i:
		219:
			_check(idle.reach == 0 and not man.gait._rubbing, "unarmed hands returned")
		275:
			held_high = rig.position.y
			_check(idle.check.y > 0.8 and man.gait.look_angles().y < -0.42, "turn the prop under his gaze")
		398:
			_check(idle.mouth > 0.86 and man.gait.expression.eyes.z > 0.92, "yawn with closed eyes")
		495:
			_check(man.gait.look_angles().x > 0.88 and reply.gait.look_angles().x < -0.4, "opposite side glances")
		645:
			_check(idle.check.x > 0.9, "examining before the sound")
		652:
			_check(man.state == Enemy.State.PATROL and idle.action == &"" and rig.position.y < 1.17,
					"hearing interrupts before alert")
		714:
			_check(rig.readiness == 1.0, "alert has priority")


func _interruptions() -> void:
	man.stand_down()
	for i in 45:
		man.gait._physics_process(DT)
	man.gait.idle.start(&"helmet")
	for i in 33:
		man.gait._physics_process(DT)
	man.gait.signal_hand(&"halt", 1.0)
	_check(man.gait.idle.action == &"" and man.gait.hand_pose.w == 1.0, "the signal takes over")
	man.gait.signal_hand(&"", 0.0)
	man.gait.idle.start(&"talk", "patrol_ask2", 0.9)
	for i in 23:
		man.gait._physics_process(DT)
	var source := man.gait.idle._sound
	man.suspicion = 0.12
	man.gait._physics_process(DT)
	_check(is_instance_valid(source) and source.is_queued_for_deletion() and man.gait.idle.action == &"",
			"stop the voice on suspicion")
	man.stand_down()
	GameState.settings["reduce_motion"] = true
	man.gait.idle.start(&"talk", "patrol_reply2", -0.9)
	for i in 68:
		man.gait._physics_process(DT)
	_check(lines.has("patrol_reply2") and man.gait.look_angles() == Vector2.ZERO and man.gait.idle.mouth == 0.0,
			"reduced motion keeps the voice only")
	man.gait.idle.stop()
	GameState.settings["reduce_motion"] = false
	_take("GunCrew")
	var sleeve := man.visual.get_node("ArmR") as MeshInstance3D
	var rest := sleeve.basis
	man.gait.idle.start(&"rub")
	for i in 41:
		man.gait._physics_process(DT)
	_check(man.gait._rubbing and not sleeve.basis.is_equal_approx(rest), "hands up before warp")
	man.position.z += 2.0
	man.gait._physics_process(DT)
	_check(man.gait.idle.action == &"" and sleeve.basis.is_equal_approx(rest)
			and sleeve.get_instance_shader_parameter(&"grasp") == Vector4.ZERO, "warp restores empty hands")


func _region(before: Image, label: String) -> void:
	var after := get_viewport().get_texture().get_image()
	var changed := 0
	var total := 0
	for y in range(int(after.get_height()*0.30), int(after.get_height()*0.72), 2):
		for x in range(int(after.get_width()*0.16), int(after.get_width()*0.84), 2):
			if absf(before.get_pixel(x,y).get_luminance() - after.get_pixel(x,y).get_luminance()) > 0.07:
				changed += 1
			total += 1
	print("REGION ", label, " ", float(changed)/total)
	_check(changed > 0.008 * total, "visible movement " + label)
