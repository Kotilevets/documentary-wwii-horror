extends "res://tools/check_shepherd.gd"
## Reuse the road, isolated save, recorder and sound monitor from the dog
## tests. Move the pair with their own physics and actual patrol points.
const ROAD := Vector3(5.62, 0, 4.12)
const WIDE := [Vector3(3.12, 1.24, -2.52), Vector3(0, 0.94, 0), 35.0]
const HAND := [Vector3(1.42, 1.04, -2.50), Vector3(0.39, 1.04, -0.02), 38.0]
const TRAIL := [Vector3(3.82, 0.82, -0.49), Vector3(0, 0.96, 0), 35.0]
const LOW_WIDE := [Vector3(3.5, 0.48, -1.42), Vector3(0, 0.85, 0), 35.0]
const REJOIN := [Vector3(2.42, 0.94, 3.05), Vector3(0, 0.91, 0), 35.0]
var skin: Node3D
var heard_at: Vector3
var initial: Vector3
var end: Vector3
var events: Array[StringName] = []
var prior: StringName = &""


func _after_setup() -> void:
	dog.handler = guard
	guard.process_mode = Node.PROCESS_MODE_INHERIT
	guard.set_physics_process(false)
	guard.gait.set_physics_process(false)
	guard.show()
	guard.grotesque = 0.0
	guard.torch_on = false
	skin = guard.get_node("Chthonic")
	skin.set_physics_process(false)
	fill.omni_range = 6.7
	fill.light_energy = 1.32
	_pair()


func _pair(at := ROAD, idle := 0.0) -> void:
	_reset()
	dog.handler = guard
	guard.global_transform = Transform3D(Basis.IDENTITY, at)
	dog.global_position = at + Vector3.RIGHT
	guard.velocity = Vector3.ZERO
	guard._route_idx = 1
	guard._wait = idle
	guard._cause = "-"
	guard.last_known = at
	guard.gait._has_last = false
	guard.gait.speed = 0.0
	guard.gait.swing = 0.0
	guard.gait._phase = 0.0
	guard.gait._pose(Gait.HUMAN)
	guard.gait._turn_head(DT, true)
	guard._update_visual_params()
	guard._speech_timer = 59.0
	guard.torch_on = false
	dog.last_known = dog.global_position
	dog._scent_spot = null
	events.clear()
	prior = &""


func _step(dt := DT) -> void:
	guard._physics_process(dt)
	guard.gait._physics_process(dt)
	_tick(dt)
	skin._physics_process(dt)
	if prior != dog.team.cue:
		prior = dog.team.cue
		if prior != &"":
			events.append(prior)
		print("SIGN ", Engine.get_frames_drawn(), " ", prior, " states ", guard.state, " / ", dog.state,
				" positions ", guard.global_position, " ", dog.global_position)


func _rustle() -> void:
	heard_at = dog.global_position + Vector3(2.32, 0, -0.3)
	Sfx.play_at("step_player", heard_at, 0.73, level.player)
	Stealth.emit_noise(heard_at, 0.125, level.player)


func _trail() -> void:
	initial = dog.global_position
	for distance: float in [0.7, 1.68, 2.64]:
		end = initial + Vector3.FORWARD * distance
		Stealth.lay_scent(end)


func _view(spec: Array, slide := Vector3.ZERO, follow_man := false) -> void:
	var camera := level.player.camera
	var centre := guard.global_position if follow_man else guard.global_position.lerp(dog.global_position, 0.5)
	centre.y = 0.0
	camera.global_position = centre + spec[0] + slide
	camera.look_at(centre + spec[1])
	camera.fov = spec[2]
	fill.global_position = centre + Vector3(1.94, 2.32, -1.67)


func _save(label: String, spec: Array, follow_man := false) -> void:
	_view(spec, Vector3.ZERO, follow_man)
	await _frames(3)
	_still(label)


func _views() -> void:
	_pair()
	_rustle()
	for i in 12:
		_step()
	await _save("stop", WIDE)
	await _save("signal", HAND, true)
	guard.grotesque = 1.0
	Perception.set_act(0.57, 1.0)
	skin._physics_process(0.0)
	await _save("fear", [Vector3(4.5, 1.31, -3.4), Vector3(0, 1.36, 0), 36.0])
	guard.grotesque = 0.0
	Perception.set_act(0.0, 0.0)
	_pair()
	_trail()
	for i in 17:
		_step()
	await _save("nose", LOW_WIDE)
	for i in 38:
		_step()
	await _save("send", TRAIL)
	await _save("sleeve", HAND, true)
	guard.torch_on = true
	for i in 52:
		_step()
	await _save("cover", TRAIL)
	await _save("light", REJOIN)
	guard.torch_on = false
	for i in 302:
		_step()
		if dog.team.cue == &"heel" and dog.team.strength > 0.94:
			await _save("heel", TRAIL)
			await _save("beckon", HAND, true)
			break
	for i in 28:
		_step()
	await _save("together", REJOIN)
	await _save("side", WIDE)


func _film() -> void:
	_pair(ROAD + Vector3.BACK * 5.8)
	dog.global_position += Vector3.BACK * 1.46
	guard.grotesque = 1.0
	dog.grotesque = 1.0
	Perception.set_act(0.52, 1.0)
	var calls_before := dog.barks
	var recalls := 0
	var last := ""
	print("TAKE START ", Engine.get_frames_drawn())
	for i in 630:
		if i == 98:
			_check(events == [&"wait"], "stop signal in the distorted form")
			_pair(ROAD + Vector3.BACK * 3.1)
			guard.grotesque = 0.0
			dog.grotesque = 0.0
			Perception.set_act(0.0, 0.0)
		if i == 63 or i == 112:
			_rustle()
		if i == 203:
			_check(events == [&"wait"], "stop signal in uniform")
			_pair(ROAD, 0.53)
			guard.torch_on = true
			_trail()
		_step()
		var status := str(guard.state, "/", dog.state, "/", dog.casting())
		if last != status:
			print("AT ", i, " phase ", status, " distance ", dog.global_position.distance_to(guard.global_position))
			last = status
		if dog.team.cue == &"heel":
			recalls += 1
		if i < 98:
			_view([Vector3(2.72, 1.18, -5.72), Vector3(0, 1.45, 0), 38.5],
					Vector3(0.012 * i, 0.003 * i, 0.016 * i))
		elif i < 156:
			_view(HAND, Vector3(-0.56 + 0.009 * (i - 98), 0.35, -0.52), true)
		elif i < 203:
			_view(REJOIN, Vector3(0.007 * (i - 156), -0.17, 0.78))
		elif i < 241:
			_view(LOW_WIDE, Vector3(0.31, 0.17, -0.012 * (i - 203)))
		elif i < 291:
			_view(TRAIL, Vector3(0.45, 0.18, 1.46 - 0.012 * (i - 241)))
		elif i < 351:
			_view(REJOIN, Vector3(0.26 + 0.012 * (i - 291), 0.25, -0.5))
		elif i < 400:
			_view([Vector3(2.22, 0.52, -1.42), Vector3(0.13, 0.54, -0.56), 34.0],
					Vector3(0, 0.002 * (i - 351), -0.04))
		elif i < 452:
			_view(WIDE, Vector3(0.55, 0.11, 0.012 * (i - 400)))
		elif i < 525:
			_view([Vector3(2.18, 0.87, -2.41), Vector3(0.34, 0.96, -0.16), 38.5],
					Vector3(0.33, 0.14, 0.009 * (i - 452)), true)
		else:
			_view(REJOIN, Vector3(0.01 * (i - 525), 0.003 * (i - 525), 0.022 * (i - 525)))
		await RenderingServer.frame_post_draw
	print("TAKE END ", Engine.get_frames_drawn())
	_check(events == [&"wait", &"seek", &"heel"] and recalls > 22, "complete sequence on camera")
	_check(dog.barks == calls_before + 1 and guard.state == Enemy.State.PATROL, "one summons, back on patrol")


func _checks() -> void:
	# CharacterBody3D uses the physics delta in move_and_slide(). Keep
	# the hand, gait and searches on exactly that clock during assertions.
	await get_tree().physics_frame
	var dt := 1.0 / Engine.physics_ticks_per_second
	_pair()
	var sleeve := guard.get_node("Visual/ArmR") as MeshInstance3D
	var rest := sleeve.basis
	var beat := guard._route_idx
	var before := dog.barks
	var goal := guard.last_known
	_rustle()
	_step(dt)
	var frozen := guard.global_position
	for i in 25:
		_step(dt)
	_check(guard.state == Enemy.State.PATROL and guard.suspicion == 0.0 and guard.last_known == goal,
			"only the dog heard the step, no position passed to the handler")
	_check(dog.team.cue == &"wait" and guard.gait.hand_pose.w > 0.95 and not sleeve.basis.is_equal_approx(rest),
			"stop signal raises the actual sleeve")
	_check(guard.gait.look_angles().x < -0.5 and guard.gait.look_angles().y < -0.25,
			"the handler looks down and to the right on seeing the dog react")
	_check(guard.global_position.distance_to(frozen) < 0.02 and guard._route_idx == beat
			and dog.global_position.distance_to(ROAD + Vector3.RIGHT) < 0.075,
			"both stop in place without consuming the waypoint")
	_check(dog.barks == before and calls.is_empty(), "a gesture neither barks nor summons the patrol")
	_rustle()
	for i in 62:
		_step(dt)
	_check(guard.global_position.distance_to(frozen) > 0.4 and events.size() == 1
			and guard.gait.hand_pose == Vector4.ZERO, "repeated sound cannot pin the pair in place")
	_pair()
	_trail()
	_step(dt)
	var contact := guard.last_known
	for i in 60:
		_step(dt)
	_check(dog.trail_seq >= 0 and dog.barks == before and guard.last_known == contact
			and guard.state == Enemy.State.PATROL, "sniff and whine disclose no trail coordinate")
	for i in 18:
		_step(dt)
	_check(dog.barks == before + 1 and events == [&"wait", &"seek"]
			and guard.state == Enemy.State.SUSPICIOUS and guard._cause == "dog"
			and guard.last_known.is_equal_approx(end), "the bark itself sends the handler to the known print")
	for i in 21:
		_step(dt)
	_check(guard.gait.hand_pose.x > 1.0 and guard.gait.hand_pose.w > 0.95, "search signal points forward")
	var joined := false
	var lit := false
	var recalled := false
	var returned := false
	var looked := false
	guard.torch_on = true
	for i in 630:
		_step(dt)
		if guard.state == Enemy.State.SEARCH and dog.casting():
			var gap := dog.global_position.distance_to(guard.global_position)
			joined = joined or (gap > 0.65 and gap < 1.65 and guard.last_known.is_equal_approx(end))
			lit = lit or guard.torch.rotation_degrees.x < Enemy.TORCH_PITCH - 5.0
		if dog.team.cue == &"heel":
			recalled = recalled or (guard.gait.hand_pose.x < -0.44 and guard.gait.hand_pose.w > 0.9)
			looked = looked or dog.expression.pitch > 0.15
			var right := guard.global_position + guard.global_basis.x * dog.team.SIDE
			returned = returned or right.distance_to(dog.global_position) <= 0.46
	_check(joined and lit, "handler leaves space for the nose and dips the chest torch")
	_check(recalled and looked and returned, "recall draws the hand in, dog looks up and rejoins the right side")
	_check(events == [&"wait", &"seek", &"heel"] and guard._route_idx == beat
			and guard.state == Enemy.State.PATROL and dog.state == Enemy.State.PATROL,
			"one ordered set of gestures, same patrol point after search")
	_check(calls.count("dog_bark") == 1 and dog.barks == before + 1, "no second alarm from the team")
	_check(dog.team.returning == 0.0 and guard.gait.hand_pose == Vector4.ZERO, "heel command expires on its own")
	_pair()
	guard.global_position = ROAD + Vector3.BACK * 13.5
	Stealth.lay_scent(dog.global_position)
	var reunited := false
	for i in 560:
		_step(dt)
		if guard.state == Enemy.State.SUSPICIOUS and dog.state == Enemy.State.PATROL \
				and guard.global_position.distance_to(dog.global_position) < 5.2:
			reunited = true
			break
	_check(reunited and not events.has(&"seek"), "no late search command after a distant dog has given up")
	_pair()
	_rustle()
	for i in 18:
		_step(dt)
	guard.alert_to(ROAD + Vector3.FORWARD * 4.0, 0.72)
	_step(dt)
	_check(not dog.team.paused() and guard.gait.hand_pose == Vector4.ZERO and guard.is_listening(),
			"another alert immediately interrupts the gesture")
	_pair()
	guard.script_goto([ROAD + Vector3.FORWARD * 2.4])
	_rustle()
	for i in 12:
		_step(dt)
	_check(events.is_empty() and guard.has_script_route(), "a scripted route always wins")
	guard.script_goto([])
	_pair()
	guard.hold_position = true
	_rustle()
	_step(dt)
	_check(events.is_empty(), "no free commands at a story post")
	guard.hold_position = false
	_pair()
	_rustle()
	for i in 20:
		_step(dt)
	dog.handler = null
	dog.hold_position = true
	dog._post = dog.global_transform
	_step(dt)
	# His shoulder follows the walk and the rifle's breathing pose. Check
	# contact at this instant rather than the angle at an earlier idle frame.
	var grip: Variant = sleeve.get_instance_shader_parameter(&"grasp")
	var joint: Variant = sleeve.get_instance_shader_parameter(&"joint")
	var returned_to_stock := false
	if guard.gait.rifle and grip is Vector4 and joint is Vector4:
		var hand := sleeve.global_transform * Vector3(joint.y, joint.z, joint.w)
		returned_to_stock = grip.y == 1.0 and hand.distance_to(guard.gait.rifle.global_position) < 0.001
	_check(guard.dog_team == null and guard.gait.hand_pose == Vector4.ZERO
			and returned_to_stock, "parking on the threshold returns the free hand to the stock")
	dog.hold_position = false
	_pair()
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.05, 2.0, 2.6)
	shape.shape = box
	wall.add_child(shape)
	level.add_child(wall)
	wall.global_position = ROAD + Vector3(0.5, 0.9, 0.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_rustle()
	for i in 18:
		_step(dt)
	_check(dog.expression._listen > 0.0 and events.is_empty(), "dog reacts behind cover, no gesture through a wall")
	wall.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame
	_pair()
	GameState.settings["reduce_motion"] = true
	_rustle()
	for i in 22:
		_step(dt)
	_check(dog.team.paused() and guard.gait.hand_pose.w > 0.4 and guard.gait.hand_pose.w < 0.6
			and guard.gait.look_angles() == Vector2.ZERO, "reduced motion keeps timing with a smaller signal")
	GameState.settings["reduce_motion"] = false
	guard.stand_down()
	_check(guard.gait.hand_pose == Vector4.ZERO and not dog.team.paused(), "stand down releases both partners")
	_pair()
	guard.grotesque = 1.0
	Perception.set_act(0.57, 1.0)
	_rustle()
	for i in 21:
		_step(dt)
	var modifier := skin.find_child("PatrolHand", true, false) as SkeletonModifier3D
	_check(is_instance_valid(modifier) and modifier.is_visible_in_tree() and modifier.get("gait") == guard.gait
			and modifier.get("_arm") >= 0 and modifier.get("_forearm") >= 0 and guard.gait.hand_pose.w > 0.9,
			"both bones of the distorted form share the real hand signal")
	Perception.set_act(0.0, 0.0)
	guard.grotesque = 0.0
	guard.stand_down()


func _camp_pair(other: Dog) -> void:
	var man := other.handler
	for actor: Enemy in [man, other]:
		actor.process_mode = Node.PROCESS_MODE_INHERIT
		actor.set_physics_process(false)
		actor.gait.set_physics_process(false)
		actor.show()
	var pos := other.global_position + Vector3(2.32, 0, -0.3)
	Stealth.emit_noise(pos, 0.125, Stealth.player)
	for i in 23:
		man._physics_process(1.0 / 60.0)
		man.gait._physics_process(1.0 / 60.0)
		other._physics_process(1.0 / 60.0)
	_check(man.name == &"CampGuard" and other.team.paused() and man.gait.hand_pose.w > 0.9,
			"the camp dog signals only its own handler")
	other.handler = null
	other._physics_process(DT)
	_check(man.dog_team == null and man.gait.hand_pose == Vector4.ZERO, "camp pair detaches cleanly")
