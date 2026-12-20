extends Node

# Use the actual post and collision volume. After the successful interrogation
# even a frightened boy sees the human face throughout the chase.
var failures := 0


func _ready() -> void:
	GameState.save_path = "user://gate-contact-check.json"
	GameState.reset()
	GameState.settings["act1_hints"] = false
	GameState.apply_settings()
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
	print("PASS " if ok else "FAIL ", label)


func _valid(eyes: Vector4, effort: Vector4) -> bool:
	return (eyes.is_finite() and effort.is_finite()
		and eyes.z >= 0.0 and eyes.z <= 1.0 and eyes.w >= 0.0 and eyes.w <= 1.0
		and effort.x >= 0.0 and effort.x <= 1.0 and effort.y >= 0.0 and effort.y <= 1.0
		and absf(effort.z) <= 1.0 and effort.w == 1.0)


func _run() -> void:
	GameState.settings["reduce_motion"] = false
	var act = load(str(GameState.ACTS[2].scene)).instantiate()
	act.play_intro = false
	add_child(act)
	for i in 12:
		await get_tree().physics_frame
	act._apply_story_state({"stage": "RELEASED", "pass": "pass_c", "revealed": true})
	var boy: Player = act.player
	var guard: Enemy = act.get_node("YardGuard")
	var face := guard.gait.expression
	var hz := Engine.physics_ticks_per_second
	boy.global_transform = act.get_node("Spawns/Yard").global_transform
	boy.look_towards(guard.global_position + Vector3.UP * guard.eye_height)
	for i in 8:
		await get_tree().physics_frame
	_check(act.guide_stage() == "RELEASED" and Stealth.cover and not Stealth.exposed(), "on the street with a pass")
	_check(guard.can_see(boy) and guard.is_physics_processing(), "active guard has a clear sight line")
	var valid := true
	var quiet := true
	var visible := true
	var rest := Vector3.ZERO
	var breath := Vector2(1.0, -1.0)
	var closed := 0.0
	var reopened := false
	for i in 8 * hz:
		await get_tree().physics_frame
		var eyes: Vector4 = face.eyes
		var effort: Vector4 = face.effort
		valid = valid and _valid(eyes, effort)
		visible = visible and guard.visual.get_node("Head").is_visible_in_tree()
		quiet = quiet and guard.state == Enemy.State.PATROL and guard.suspicion == 0.0 and not guard._attention.tracking()
		rest = Vector3(maxf(rest.x, effort.x), maxf(rest.y, effort.y), maxf(rest.z, eyes.w))
		breath = Vector2(minf(breath.x, effort.z), maxf(breath.y, effort.z))
		closed = maxf(closed, eyes.z)
		if closed > 0.5 and eyes.z < 0.15:
			reopened = true
	print("STREET ", boy.global_position, " frown/jaw/brow ", rest, " breath ", breath, " blink ", closed)
	_check(quiet and rest.z < 0.05, "seeing a passer-by does not trigger recognition")
	_check(reopened and breath.y - breath.x > 0.1, "blinks, reopens eyes and breathes at rest")

	# Walk just off the centre of the opening. The corner of the eye has
	# to move before the soldier pivots. Never set his heading or state.
	boy.look_towards(Vector3(11.6, boy.head.global_position.y, -71.55))
	Input.action_press("move_forward")
	var walking := true
	var first := -1
	var suspicious := -1
	var alarm := -1
	var raised := 0.0
	var last_lift := 0.0
	var gaze := 0.0
	var idle_x := float(face.eyes.x)
	var approach := Vector2.ZERO
	var alert := Vector2.ZERO
	var alert_frames := 0
	var early := false
	var progress := false
	for i in 5 * hz:
		await get_tree().physics_frame
		if walking and boy.global_position.x >= 11.6:
			Input.action_release("move_forward")
			walking = false
			boy.look_towards(guard.global_position + Vector3.UP * guard.eye_height)
		if guard._caught:
			break
		var eyes: Vector4 = face.eyes
		var effort: Vector4 = face.effort
		valid = valid and _valid(eyes, effort)
		visible = visible and guard.visual.get_node("Head").is_visible_in_tree()
		if first < 0:
			if not guard._attention.tracking():
				early = early or eyes.w > 0.05
				idle_x = eyes.x
				continue
			first = i
			_check(Stealth.in_restricted() and guard.can_see(boy), "first contact inside the gate")
			print("CONTACT ", i, " at ", boy.global_position, " suspicion ", guard.suspicion)
		if guard.state == Enemy.State.ALERT:
			if alarm < 0:
				alarm = i
				_check(guard.suspicion >= 1.0, "alarm threshold")
			alert = Vector2(maxf(alert.x, effort.x), maxf(alert.y, effort.y))
			last_lift = eyes.w
			alert_frames += 1
			if alert_frames >= ceili(0.28 * hz):
				break
		else:
			if guard.state == Enemy.State.SUSPICIOUS and suspicious < 0:
				suspicious = i
				_check(guard.suspicion >= Enemy.SUSPICIOUS_AT and guard.noticed_how == "seen", "he saw the boy")
			if guard.state == Enemy.State.PATROL and guard.suspicion > 0.0:
				progress = true
			raised = maxf(raised, eyes.w)
			gaze = maxf(gaze, absf(eyes.x - idle_x))
			approach = Vector2(maxf(approach.x, effort.x), maxf(approach.y, effort.y))
	Input.action_release("move_forward")
	print("YARD first/suspicious/alarm ", [first, suspicious, alarm], " brow peak/end ", [raised, last_lift], " gaze mm ", gaze,
			" approach ", approach, " alert ", alert, " frames ", alert_frames, " at ", boy.global_position)
	_check(not walking and not early and progress, "walked through the gate without an early reaction")
	_check(first >= 0 and first < suspicious and suspicious < alarm, "first sight, suspicion, then chase")
	_check(raised > 0.5 and last_lift < 0.05 and gaze > 0.05, "first sight briefly lifts the brow and turns the eyes")
	_check(approach.x > rest.x + 0.1 and approach.y > rest.y, "face starts to tense before alarm")
	_check(alert_frames > 2 and alert.x > approach.x and alert.y > approach.y, "frown and jaw tighten further during the chase")
	_check(visible and valid, "human face visible and parameters in range throughout")
	print("NATURAL FACES failures ", failures)
	act.queue_free()
	await get_tree().create_timer(3.2, true, false, true).timeout
	get_tree().quit(0 if failures == 0 else 1)
