extends Node

# Independent headless check. Only drive the player, with the same options
# as a normal debug launch, then cross the firing trigger on foot.
var voices: Array[String] = []
var speakers: Array[String] = []
var voice_ticks: Array[int] = []
var shots: Array[String] = []
var errors: Array[String] = []
var street: Node
var posts: Array[Enemy] = []
var peak_suspicion := 0.0
var max_drift := 0.0


func _ready() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok and not errors.has(message):
		errors.append(message)
		print("FAIL ", message)


func heard(id: String, audio: AudioStreamPlayer3D) -> void:
	if audio.get_parent() == street and id in ["gunshot_far", "gunfire_burst_far", "garrison_thump"]:
		shots.append(id)
	if not id.begins_with("patrol_ask") and not id.begins_with("patrol_reply"):
		return
	var speaker := "unknown"
	for man in posts:
		if audio.global_position.distance_to(man.global_position + Vector3.UP * man.eye_height) < 0.55:
			speaker = str(man.name)
	voices.append(id)
	speakers.append(speaker)
	voice_ticks.append(Engine.get_physics_frames())
	print("VOICE ", id, " ", speaker, " at ", audio.global_position, " tick ", voice_ticks.back())


func on_state(state: int, man: Enemy) -> void:
	check(state == Enemy.State.PATROL, str(man.name, " changed state to ", state))


func on_sound(_point: Vector3, _muffled: bool, man: Enemy) -> void:
	check(false, str(man.name, " located a sound under cover"))


func _physics_process(_dt: float) -> void:
	for man in posts:
		peak_suspicion = maxf(peak_suspicion, man.suspicion)
		check(man.state == Enemy.State.PATROL and man.suspicion == 0.0, str(man.name, " became suspicious"))
	check(not Stealth.staring, "accidentally focused on a scout target")


func run() -> void:
	if DisplayServer.get_name() != "headless":
		print("Run with --headless to preserve the player's save.")
		get_tree().quit(2)
		return
	GameState.settings["reduce_motion"] = false
	GunfireAmbience.muted = false
	var act = load(str(GameState.ACTS[2].scene)).instantiate()
	act.play_intro = false
	add_child(act)
	street = act.get_node("GarrisonStreet")
	for key in ["SentryLeft", "SentryRight", "GunCrew", "ExitGuard", "StreetPatrol", "YardGuard"]:
		var man := act.get_node(key) as Enemy
		posts.append(man)
		man.state_changed.connect(on_state.bind(man))
		man.sound_located.connect(on_sound.bind(man))
	var left := posts[0]
	var right := posts[1]
	var crew := posts[2]
	var boy := act.player as Player
	var spawn := act.get_node("Spawns/Garrison") as Node3D
	var hz := Engine.physics_ticks_per_second
	Sfx.played.connect(heard)
	for _i in 12:
		await get_tree().physics_frame
	if OS.get_cmdline_user_args().has("--approach"):
		# A pass feeds panic. Walking through the checkpoint can put both
		# men in the fear rig even when a direct spawn would not.
		act._on_pass_chosen("pass_c")
		act._apply_options(PackedStringArray(["--spawn=Checkpoint", "--look=0,1.55,-45.2"]))
		Input.action_press("move_forward")
		for i in 4 * hz:
			await get_tree().physics_frame
			if act.guide_stage() == "CHECKPOINT":
				break
		Input.action_release("move_forward")
		check(act.guide_stage() == "CHECKPOINT", "did not reach checkpoint")
		for i in 5 * hz:
			await get_tree().physics_frame
			if act.guide_stage() == "GARRISON":
				break
		# The inspection turned him toward the left guard. Return to the gap.
		boy.look_towards(Vector3(0, 1.5, -58))
		Input.action_press("move_forward")
		for i in 7 * hz:
			await get_tree().physics_frame
			if boy.global_position.z <= -49.99:
				break
		Input.action_release("move_forward")
		boy.look_towards(Vector3(0, 1.55, -45.2))
		check(voices.is_empty(), "premature conversation")
	else:
		act._apply_options(PackedStringArray(["--spawn=Garrison", "--garrison", "--look=0,1.55,-45.2"]))
		check(boy.global_position.is_equal_approx(spawn.global_position), "--garrison displaced the spawn")
	check(act.guide_stage() == "GARRISON" and act.chosen_pass == "pass_c", "missing valid pass")
	var turns := Vector2i.ZERO
	for _i in 9 * hz:
		await get_tree().physics_frame
		max_drift = maxf(max_drift, boy.global_position.distance_to(spawn.global_position))
		if left.gait.idle.action == &"talk":
			turns.x += 1
		if right.gait.idle.action == &"talk":
			turns.y += 1
	check(max_drift < 0.1, "player moved from Garrison marker")
	check(not street.running and not street.finished, "gunfire started at the barrier")
	check(turns.x > 0 and turns.y > 0, "missing talk gestures")
	check(voices.size() == 2, "expected one exchange in 9 seconds")
	if voices.size() == 2:
		check(voices[0].begins_with("patrol_ask") and voices[1].begins_with("patrol_reply"), "wrong voice order")
		check(voice_ticks[0] < voice_ticks[1], "simultaneous lines")
		check(speakers == ["SentryLeft", "SentryRight"], "wrong voice locations")
	print("POSTS talk ticks ", turns, " drift ", max_drift, " voices ", voices, " actors ", speakers)

	# Face north along the road, clear of the GunNest gaze sphere. Wait
	# just south of the firing zone (z=-83.5), over 5 m from the crew.
	act._apply_options(PackedStringArray(["--pos=-1.95,0.04,-83.23", "--look=-1.95,1.5,-95"]))
	var rub_ticks := 0
	var waited := 0
	for i in 30 * hz:
		await get_tree().physics_frame
		waited = i + 1
		rub_ticks = rub_ticks + 1 if crew.gait.idle.action == &"rub" else 0
		if rub_ticks >= ceili(0.25 * hz):
			break
	check(rub_ticks >= ceili(0.25 * hz), "no sustained hand rubbing")
	check(not street.running and not street.finished, "trigger fired before walking")
	print("CREW waited ", waited, " rub ticks ", rub_ticks, " start ", boy.global_position)
	Input.action_press("move_forward")
	var crossed_rubbing := false
	for _i in hz:
		# The street may interrupt the pose in _process before our next
		# physics_frame. Sample the live gesture on the near side.
		var before := boy.global_position.z
		var rubbing: bool = crew.gait.idle.action == &"rub" and not street.running
		await get_tree().physics_frame
		if boy.global_position.z <= -83.5:
			crossed_rubbing = before > -83.5 and rubbing
			break
	Input.action_release("move_forward")
	check(crossed_rubbing, "did not cross on foot during rub")
	for _i in hz:
		if street.running:
			break
		await get_tree().physics_frame
	check(street.running, "street did not start")
	var peak_cover := 0.0
	var overlap := 0
	for _i in 11 * hz:
		await get_tree().physics_frame
		if street.finished:
			break
		peak_cover = maxf(peak_cover, crew.gait.brace.y)
		if street.running and crew.gait.idle.action != &"":
			overlap += 1
	check(overlap == 0, "crew continued an idle action during gunfire")
	check(peak_cover > 0.6, "crew did not take cover")
	check(street.finished and not street.running, "street encounter did not finish")
	check(shots == ["gunshot_far", "gunfire_burst_far", "garrison_thump"], "missing or repeated street cues")
	check(act.guide_stage() == "GARRISON" and act.scouted.is_empty(), "story changed during the check")
	print("DUTY RESULT ", "PASS" if errors.is_empty() else "FAIL", " walk ", boy.global_position,
			" crossed rubbing ", crossed_rubbing, " overlap ", overlap, " shield ", peak_cover,
			" shots ", shots, " suspicion ", peak_suspicion, " errors ", errors)
	Sfx.played.disconnect(heard)
	set_physics_process(false)
	act.queue_free()
	await get_tree().create_timer(3.2, true, false, true).timeout
	get_tree().quit(0 if errors.is_empty() else 1)
